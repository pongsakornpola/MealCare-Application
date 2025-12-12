const express = require('express');
const router = express.Router();
const db = require('../db');
const store = require('../store/dishesStore');
const jwt = require('jsonwebtoken');
const { thaiToEnglishSynonyms } = require('../utils/synonyms');

// Inline auth helpers for admin-only mutations
function requireAuth(req, res, next) {
  const auth = req.headers['authorization'] || '';
  const m = auth.match(/^Bearer\s+(.+)$/i);
  if (!m) return res.status(401).json({ error: 'missing bearer token' });
  const token = m[1];
  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET || 'dev_secret');
    req.user = { id: payload.sub, role: payload.role || 'user' };
    next();
  } catch (e) {
    return res.status(401).json({ error: 'invalid token' });
  }
}
function requireAdmin(req, res, next) {
  if (!req.user || req.user.role !== 'admin') {
    return res.status(403).json({ error: 'admin only' });
  }
  next();
}

router.get('/', async (req, res) => {
  try {
    const [rows] = await db.query(
      `SELECT d.id, d.name, d.description, d.image_url, d.tags, d.diet_labels, d.rating_avg, d.rating_count,
              n.calories_kcal, n.protein_g, n.fat_g, n.carbs_g
       FROM dishes d
       LEFT JOIN dish_nutrition n ON d.id = n.dish_id AND n.basis = 'per_serving'
       ORDER BY d.name ASC`
    );
    return res.json(
      rows.map((r) => ({
        ...r,
        tags: (r.tags || '')
          .split(',')
          .map((t) => t.trim())
          .filter(Boolean),
        dietLabels: (r.diet_labels || '')
          .split(',')
          .map((t) => t.trim())
          .filter(Boolean),
        ratingAvg: r.rating_avg != null ? Number(r.rating_avg) : null,
        ratingCount: Number(r.rating_count || 0),
        calories: r.calories_kcal != null ? Number(r.calories_kcal) : null,
        protein: r.protein_g != null ? Number(r.protein_g) : null,
        fat: r.fat_g != null ? Number(r.fat_g) : null,
        carbs: r.carbs_g != null ? Number(r.carbs_g) : null
      }))
    );
  } catch (err) {
    try {
      const rows = await store.list();
      return res.json(rows);
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

router.get('/search', async (req, res) => {
  const q = String(req.query.q || '').trim();
  const menuOnly = String(req.query.menuOnly || req.query.type || '').toLowerCase() === 'menu' || String(req.query.menuOnly || '').trim() === '1';
  if (!q) return res.json([]);
  
  // Split by whitespace to support multi-keyword search
  const parts = q.split(/\s+/).filter(Boolean);
  
  try {
    let whereClauses = [];
    let params = [];

    for (const part of parts) {
      const like = `%${part}%`;
      whereClauses.push(`(
          LOWER(name) LIKE LOWER(?)
          OR LOWER(description) LIKE LOWER(?)
          OR LOWER(tags) LIKE LOWER(?)
       )`);
      params.push(like, like, like);
    }
    
    const whereSql = whereClauses.join(' AND ');

    const sqlBase = `SELECT id, name, description, image_url, tags
       FROM dishes
       WHERE ${whereSql}`;
    
    const sql = menuOnly ? `${sqlBase} AND LOWER(tags) LIKE LOWER('%menu%') ORDER BY name ASC LIMIT 50` : `${sqlBase} ORDER BY name ASC LIMIT 50`;
    
    const [rows] = await db.query(sql, params);
    return res.json(
      rows.map((r) => ({
        ...r,
        tags: (r.tags || '')
          .split(',')
          .map((t) => t.trim())
          .filter(Boolean)
      }))
    );
  } catch (err) {
    try {
      let rows = await store.search(q);
      if (menuOnly) {
        rows = rows.filter((it) => Array.isArray(it.tags) ? it.tags.map((t) => String(t).toLowerCase()).includes('menu') : String(it.tags || '').toLowerCase().includes('menu'));
      }
      return res.json(rows);
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

router.post('/', async (req, res) => {
  const { name, description, imageUrl, tags } = req.body || {};
  if (!name) return res.status(400).json({ error: 'name is required' });
  try {
    const [result] = await db.query(
      'INSERT INTO dishes (name, description, image_url, tags) VALUES (?, ?, ?, ?)',
      [name, description || '', imageUrl || '', Array.isArray(tags) ? tags.join(',') : (tags || '')]
    );
    return res.status(201).json({ id: result.insertId });
  } catch (err) {
    try {
      const id = await store.create({ name, description, imageUrl, tags });
      return res.status(201).json({ id });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

router.put('/:id', async (req, res) => {
  const id = Number(req.params.id);
  const { name, description, imageUrl, tags } = req.body || {};
  try {
    const [result] = await db.query(
      'UPDATE dishes SET name = COALESCE(?, name), description = COALESCE(?, description), image_url = COALESCE(?, image_url), tags = COALESCE(?, tags) WHERE id = ?',
      [name, description, imageUrl, Array.isArray(tags) ? tags.join(',') : tags, id]
    );
    return res.json({ updated: result.affectedRows > 0 });
  } catch (err) {
    try {
      const ok = await store.update(id, { name, description, imageUrl, tags });
      return res.json({ updated: ok });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

router.delete('/:id', async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [result] = await db.query('DELETE FROM dishes WHERE id = ?', [id]);
    return res.json({ deleted: result.affectedRows > 0 });
  } catch (err) {
    try {
      const ok = await store.remove(id);
      return res.json({ deleted: ok });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Delete ALL dishes (admin only)
router.delete('/all', requireAuth, requireAdmin, async (req, res) => {
  try {
    try {
      await db.query('DELETE FROM dishes');
    } catch (_) {
      // ignore DB errors; fall back to file store
    }
    try {
      await store.clearAll();
    } catch (_) {
      // if file store not available, still succeed based on DB
    }
    return res.json({ deleted: true });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

module.exports = router;

// --- Extra endpoints: nutrition & recipe ---

// Get nutrition for a dish (both bases if available)
router.get('/:id/nutrition', async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [rows] = await db.query(
      'SELECT basis, serving_size_g, serving_size_text, calories_kcal, protein_g, carbs_g, sugar_g, fat_g, saturated_fat_g, trans_fat_g, fiber_g, sodium_mg, cholesterol_mg FROM dish_nutrition WHERE dish_id = ?',
      [id]
    );
    const out = { perServing: null, per100g: null };
    for (const r of rows) {
      const obj = {
        servingSizeG: r.serving_size_g,
        servingSizeText: r.serving_size_text,
        caloriesKcal: Number(r.calories_kcal || 0),
        proteinG: Number(r.protein_g || 0),
        carbsG: Number(r.carbs_g || 0),
        sugarG: Number(r.sugar_g || 0),
        fatG: Number(r.fat_g || 0),
        saturatedFatG: Number(r.saturated_fat_g || 0),
        transFatG: Number(r.trans_fat_g || 0),
        fiberG: Number(r.fiber_g || 0),
        sodiumMg: Number(r.sodium_mg || 0),
        cholesterolMg: Number(r.cholesterol_mg || 0),
      };
      if (String(r.basis) === 'per_serving') out.perServing = obj;
      if (String(r.basis) === 'per_100g') out.per100g = obj;
    }
    return res.json(out);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Upsert nutrition (admin only)
router.put('/:id/nutrition', requireAuth, requireAdmin, async (req, res) => {
  const id = Number(req.params.id);
  const {
    basis = 'per_serving',
    servingSizeG,
    servingSizeText,
    caloriesKcal,
    proteinG,
    carbsG,
    sugarG,
    fatG,
    saturatedFatG,
    transFatG,
    fiberG,
    sodiumMg,
    cholesterolMg,
  } = req.body || {};
  const allowedBasis = ['per_serving', 'per_100g'];
  if (!allowedBasis.includes(String(basis))) {
    return res.status(400).json({ error: 'basis must be per_serving or per_100g' });
  }
  try {
    await db.query(
      `INSERT INTO dish_nutrition (
        dish_id, basis, serving_size_g, serving_size_text, calories_kcal, protein_g, carbs_g, sugar_g, fat_g, saturated_fat_g, trans_fat_g, fiber_g, sodium_mg, cholesterol_mg
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE
        serving_size_g = VALUES(serving_size_g),
        serving_size_text = VALUES(serving_size_text),
        calories_kcal = VALUES(calories_kcal),
        protein_g = VALUES(protein_g),
        carbs_g = VALUES(carbs_g),
        sugar_g = VALUES(sugar_g),
        fat_g = VALUES(fat_g),
        saturated_fat_g = VALUES(saturated_fat_g),
        trans_fat_g = VALUES(trans_fat_g),
        fiber_g = VALUES(fiber_g),
        sodium_mg = VALUES(sodium_mg),
        cholesterol_mg = VALUES(cholesterol_mg)
      `,
      [
        id,
        basis,
        servingSizeG != null ? Number(servingSizeG) : null,
        servingSizeText || null,
        caloriesKcal != null ? Number(caloriesKcal) : null,
        proteinG != null ? Number(proteinG) : null,
        carbsG != null ? Number(carbsG) : null,
        sugarG != null ? Number(sugarG) : null,
        fatG != null ? Number(fatG) : null,
        saturatedFatG != null ? Number(saturatedFatG) : null,
        transFatG != null ? Number(transFatG) : null,
        fiberG != null ? Number(fiberG) : null,
        sodiumMg != null ? Number(sodiumMg) : null,
        cholesterolMg != null ? Number(cholesterolMg) : null,
      ]
    );
    return res.json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Get recipe for a dish
router.get('/:id/recipe', async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [rows] = await db.query(
      'SELECT cooking_method, cooking_time_min, difficulty, ingredients_json, steps_json, allergens, notes FROM dish_recipe WHERE dish_id = ? LIMIT 1',
      [id]
    );
    const r = rows[0];
    if (!r) return res.json({});
    let ingredients = [];
    let steps = [];
    try { ingredients = JSON.parse(r.ingredients_json || '[]'); } catch (_) {}
    try { steps = JSON.parse(r.steps_json || '[]'); } catch (_) {}
    return res.json({
      cookingMethod: r.cooking_method || '',
      cookingTimeMin: r.cooking_time_min != null ? Number(r.cooking_time_min) : null,
      difficulty: r.difficulty || 'easy',
      ingredients,
      steps,
      allergens: (r.allergens || ''),
      notes: r.notes || ''
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Upsert recipe (admin only)
router.put('/:id/recipe', requireAuth, requireAdmin, async (req, res) => {
  const id = Number(req.params.id);
  const {
    cookingMethod,
    cookingTimeMin,
    difficulty,
    ingredients, // array
    steps,       // array
    allergens,
    notes,
  } = req.body || {};
  const diff = String(difficulty || 'easy').toLowerCase();
  const allowedDiff = ['easy', 'medium', 'hard'];
  if (!allowedDiff.includes(diff)) return res.status(400).json({ error: 'difficulty must be easy|medium|hard' });
  let ingredientsJson = '[]';
  let stepsJson = '[]';
  try { ingredientsJson = JSON.stringify(Array.isArray(ingredients) ? ingredients : []); } catch (_) {}
  try { stepsJson = JSON.stringify(Array.isArray(steps) ? steps : []); } catch (_) {}
  try {
    await db.query(
      `INSERT INTO dish_recipe (
        dish_id, cooking_method, cooking_time_min, difficulty, ingredients_json, steps_json, allergens, notes
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE
        cooking_method = VALUES(cooking_method),
        cooking_time_min = VALUES(cooking_time_min),
        difficulty = VALUES(difficulty),
        ingredients_json = VALUES(ingredients_json),
        steps_json = VALUES(steps_json),
        allergens = VALUES(allergens),
        notes = VALUES(notes)
      `,
      [
        id,
        cookingMethod || '',
        cookingTimeMin != null ? Number(cookingTimeMin) : null,
        diff,
        ingredientsJson,
        stepsJson,
        allergens || null,
        notes || null,
      ]
    );
    return res.json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// --- Details / labels / ratings ---

// Get single dish details including rating and labels
router.get('/:id', async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [rows] = await db.query(
      'SELECT id, name, description, image_url, tags, diet_labels, rating_avg, rating_count FROM dishes WHERE id = ? LIMIT 1',
      [id]
    );
    const r = rows[0];
    if (!r) return res.status(404).json({ error: 'not found' });
    return res.json({
      id: r.id,
      name: r.name,
      description: r.description,
      imageUrl: r.image_url,
      tags: (r.tags || '').split(',').map((t) => t.trim()).filter(Boolean),
      dietLabels: (r.diet_labels || '').split(',').map((t) => t.trim()).filter(Boolean),
      ratingAvg: r.rating_avg != null ? Number(r.rating_avg) : null,
      ratingCount: Number(r.rating_count || 0),
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Get labels for a dish
router.get('/:id/labels', async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [rows] = await db.query('SELECT diet_labels FROM dishes WHERE id = ? LIMIT 1', [id]);
    const r = rows[0];
    if (!r) return res.json([]);
    const labels = (r.diet_labels || '').split(',').map((t) => t.trim()).filter(Boolean);
    return res.json(labels);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Update labels (admin)
router.put('/:id/labels', requireAuth, requireAdmin, async (req, res) => {
  const id = Number(req.params.id);
  const { labels } = req.body || {};
  const text = Array.isArray(labels) ? labels.join(',') : String(labels || '');
  try {
    const [result] = await db.query('UPDATE dishes SET diet_labels = ? WHERE id = ?', [text, id]);
    return res.json({ updated: result.affectedRows > 0 });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Rate a dish (per-user, aggregates stored on dishes)
router.post('/:id/rate', requireAuth, async (req, res) => {
  const id = Number(req.params.id);
  const userId = Number(req.user?.id || 0);
  const rating = Number(req.body?.rating);
  if (!userId) return res.status(401).json({ error: 'unauthorized' });
  if (!Number.isFinite(rating) || rating < 0.5 || rating > 5.0) {
    return res.status(400).json({ error: 'rating must be 0.5 - 5.0' });
  }
  try {
    await db.query(
      `INSERT INTO dish_ratings (dish_id, user_id, rating)
       VALUES (?, ?, ?)
       ON DUPLICATE KEY UPDATE rating = VALUES(rating), created_at = CURRENT_TIMESTAMP`,
      [id, userId, rating]
    );
    const [aggRows] = await db.query('SELECT COUNT(*) AS cnt, AVG(rating) AS avgRating FROM dish_ratings WHERE dish_id = ?', [id]);
    const cnt = Number(aggRows[0]?.cnt || 0);
    const avg = aggRows[0]?.avgRating != null ? Number(aggRows[0].avgRating.toFixed(1)) : null;
    await db.query('UPDATE dishes SET rating_avg = ?, rating_count = ? WHERE id = ?', [avg, cnt, id]);
    return res.json({ ok: true, ratingAvg: avg, ratingCount: cnt });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});