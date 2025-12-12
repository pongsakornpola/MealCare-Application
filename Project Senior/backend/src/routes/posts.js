const express = require('express');
const router = express.Router();
const db = require('../db');
const store = require('../store/postsStore');
const jwt = require('jsonwebtoken');

// Small inline auth helper (mirrors logic from auth.js)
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

// List posts (for Home feed)
router.get('/', async (req, res) => {
  try {
    const [rows] = await db.query(
      'SELECT id, title, content, image_url, tags, dish_id, author_id, calories_kcal, protein_g, carbs_g, fat_g, created_at FROM posts ORDER BY created_at DESC LIMIT 50'
    );
    return res.json(
      rows.map((r) => ({
        id: Number(r.id),
        title: String(r.title || ''),
        content: String(r.content || ''),
        imageUrl: String(r.image_url || ''),
        tags: String(r.tags || '')
          .split(',')
          .map((t) => t.trim())
          .filter(Boolean),
        dishId: r.dish_id != null ? Number(r.dish_id) : null,
        authorId: r.author_id != null ? Number(r.author_id) : null,
        caloriesKcal: Number(r.calories_kcal || 0),
        proteinG: Number(r.protein_g || 0),
        carbsG: Number(r.carbs_g || 0),
        fatG: Number(r.fat_g || 0),
        createdAt: String(r.created_at || ''),
      }))
    );
  } catch (err) {
    try {
      const items = await store.list();
      return res.json(
        items.map((r) => ({
          id: Number(r.id),
          title: String(r.title || ''),
          content: String(r.content || ''),
          imageUrl: String(r.image_url || ''),
          tags: String(r.tags || '')
            .split(',')
            .map((t) => t.trim())
            .filter(Boolean),
          dishId: r.dish_id != null ? Number(r.dish_id) : null,
          authorId: r.author_id != null ? Number(r.author_id) : null,
          caloriesKcal: Number(r.calories_kcal || 0),
          proteinG: Number(r.protein_g || 0),
          carbsG: Number(r.carbs_g || 0),
          fatG: Number(r.fat_g || 0),
          createdAt: String(r.created_at || ''),
        }))
      );
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Create post (any authenticated user)
router.post('/', requireAuth, async (req, res) => {
  const { title, content, imageUrl, tags, dishId, caloriesKcal, proteinG, carbsG, fatG } = req.body || {};
  if (!title || !content) return res.status(400).json({ error: 'title and content required' });
  try {
    const [result] = await db.query(
      'INSERT INTO posts (title, content, image_url, tags, dish_id, author_id, calories_kcal, protein_g, carbs_g, fat_g) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        title,
        content,
        imageUrl || '',
        Array.isArray(tags) ? tags.join(',') : (tags || ''),
        dishId != null ? Number(dishId) : null,
        req.user ? Number(req.user.id) : null,
        caloriesKcal != null ? Number(caloriesKcal) : 0,
        proteinG != null ? Number(proteinG) : 0,
        carbsG != null ? Number(carbsG) : 0,
        fatG != null ? Number(fatG) : 0,
      ]
    );
    return res.status(201).json({ id: result.insertId });
  } catch (err) {
    try {
      const id = await store.create({ title, content, imageUrl, tags, dishId, authorId: (req.user && req.user.id) || null, caloriesKcal, proteinG, carbsG, fatG });
      return res.status(201).json({ id });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Update post (admin only)
router.put('/:id', requireAuth, requireAdmin, async (req, res) => {
  const id = Number(req.params.id);
  const { title, content, imageUrl, tags, dishId, caloriesKcal, proteinG, carbsG, fatG } = req.body || {};
  try {
    const [result] = await db.query(
      'UPDATE posts SET title = COALESCE(?, title), content = COALESCE(?, content), image_url = COALESCE(?, image_url), tags = COALESCE(?, tags), dish_id = COALESCE(?, dish_id), calories_kcal = COALESCE(?, calories_kcal), protein_g = COALESCE(?, protein_g), carbs_g = COALESCE(?, carbs_g), fat_g = COALESCE(?, fat_g) WHERE id = ?',
      [title, content, imageUrl, Array.isArray(tags) ? tags.join(',') : tags, dishId, caloriesKcal, proteinG, carbsG, fatG, id]
    );
    return res.json({ updated: result.affectedRows > 0 });
  } catch (err) {
    try {
      const ok = await store.update(id, { title, content, imageUrl, tags, dishId, caloriesKcal, proteinG, carbsG, fatG });
      return res.json({ updated: ok });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Delete post (admin only)
router.delete('/:id', requireAuth, requireAdmin, async (req, res) => {
  const id = Number(req.params.id);
  try {
    const [result] = await db.query('DELETE FROM posts WHERE id = ?', [id]);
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

// Delete all posts (admin only)
router.delete('/all', requireAuth, requireAdmin, async (req, res) => {
  try {
    await db.query('DELETE FROM posts');
  } catch (err) {
    // Ignore DB error and fall back to file store
  }
  try {
    await store.clearAll();
  } catch (_) {
    // ignore file errors
  }
  return res.json({ deleted: true });
});

module.exports = router;