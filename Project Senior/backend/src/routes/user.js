const express = require('express');
const router = express.Router();
const db = require('../db');
const jwt = require('jsonwebtoken');
const { GoogleGenerativeAI } = require('@google/generative-ai');

// Middleware to require auth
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

// GET /api/user/health-profile
router.get('/health-profile', requireAuth, async (req, res) => {
  try {
    const [rows] = await db.query('SELECT * FROM user_health_profiles WHERE user_id = ?', [req.user.id]);
    if (!rows.length) return res.json({ profile: null });
    res.json({ profile: rows[0] });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/user/health-profile
// Body: { age, gender, weight, height, activity_level, congenital_disease, dietary_restrictions, health_goal }
router.post('/health-profile', requireAuth, async (req, res) => {
  const {
    age, gender, weight, height, activity_level,
    congenital_disease, dietary_restrictions, health_goal
  } = req.body || {};

  if (!age || !weight || !height) {
    return res.status(400).json({ error: 'age, weight, height are required' });
  }

  // Calculate BMI
  const hM = height / 100;
  const bmi = weight / (hM * hM);

  // Calculate BMR (Mifflin-St Jeor)
  let bmr = 10 * weight + 6.25 * height - 5 * age;
  if (gender === 'male') bmr += 5;
  else bmr -= 161;

  // Calculate TDEE
  const activityMultipliers = {
    sedentary: 1.2,
    light: 1.375,
    moderate: 1.55,
    active: 1.725,
    very_active: 1.9
  };
  const tdee = bmr * (activityMultipliers[activity_level] || 1.2);

  // AI Recommendation
  let ai_recommendation = '';
  const GEMINI_API_KEY = process.env.GEMINI_API_KEY;
  if (GEMINI_API_KEY) {
    try {
      const genAI = new GoogleGenerativeAI(GEMINI_API_KEY);
      const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
      
      const prompt = `
        Act as a professional nutritionist.
        User Profile:
        - Age: ${age}
        - Gender: ${gender}
        - Weight: ${weight} kg
        - Height: ${height} cm
        - BMI: ${bmi.toFixed(1)}
        - BMR: ${bmr.toFixed(0)} kcal
        - TDEE: ${tdee.toFixed(0)} kcal
        - Activity Level: ${activity_level}
        - Congenital Disease: ${congenital_disease || 'None'}
        - Dietary Restrictions: ${dietary_restrictions || 'None'}
        - Health Goal: ${health_goal || 'General Health'}

        Provide:
        1. Analysis of their current health status based on BMI and stats.
        2. Daily calorie and macro targets (Protein, Carb, Fat) to meet their goal.
        3. 3 recommended Thai dishes that suit their profile.
        4. Specific advice for their congenital disease (if any).
        
        Format nicely in Markdown or clear text sections. Language: Thai.
      `;

      const result = await model.generateContent(prompt);
      ai_recommendation = result.response.text();
    } catch (e) {
      console.error('Gemini Error:', e);
      ai_recommendation = 'ไม่สามารถประมวลผลคำแนะนำได้ในขณะนี้ (AI Error)';
    }
  }

  // Upsert into user_health_profiles
  try {
    const [existing] = await db.query('SELECT id FROM user_health_profiles WHERE user_id = ?', [req.user.id]);
    if (existing.length > 0) {
      await db.query(`
        UPDATE user_health_profiles 
        SET age=?, gender=?, weight=?, height=?, activity_level=?, 
            congenital_disease=?, dietary_restrictions=?, health_goal=?,
            bmi=?, bmr=?, tdee=?, ai_recommendation=?, updated_at=NOW()
        WHERE user_id=?
      `, [
        age, gender, weight, height, activity_level,
        congenital_disease, dietary_restrictions, health_goal,
        bmi, bmr, tdee, ai_recommendation,
        req.user.id
      ]);
    } else {
      await db.query(`
        INSERT INTO user_health_profiles 
        (user_id, age, gender, weight, height, activity_level, congenital_disease, dietary_restrictions, health_goal, bmi, bmr, tdee, ai_recommendation)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `, [
        req.user.id, age, gender, weight, height, activity_level,
        congenital_disease, dietary_restrictions, health_goal,
        bmi, bmr, tdee, ai_recommendation
      ]);
    }
    
    // Return the updated profile
    const [rows] = await db.query('SELECT * FROM user_health_profiles WHERE user_id = ?', [req.user.id]);
    res.json({ profile: rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: err.message });
  }
});

// GET /api/user/recommendations
// Returns 3 menu items suitable for the user based on their profile
router.get('/recommendations', requireAuth, async (req, res) => {
  try {
    // 1. Get User Profile
    const [profiles] = await db.query('SELECT * FROM user_health_profiles WHERE user_id = ?', [req.user.id]);
    const profile = profiles[0] || {};

    // 2. Get Candidates Dishes (limit to 100 random ones to avoid token limits if DB is huge)
    // We select basic info for AI to decide
    const [dishes] = await db.query(
      `SELECT d.id, d.name, d.tags, n.calories_kcal
       FROM dishes d
       LEFT JOIN dish_nutrition n ON d.id = n.dish_id AND n.basis = 'per_serving'
       WHERE d.image_url IS NOT NULL AND d.image_url != ''
       ORDER BY RAND()
       LIMIT 50`
    );

    if (dishes.length === 0) return res.json({ recommendations: [] });

    // 3. AI Selection
    let recommendedDishIds = [];
    const GEMINI_API_KEY = process.env.GEMINI_API_KEY;

    if (GEMINI_API_KEY && profile.age) {
      try {
        const genAI = new GoogleGenerativeAI(GEMINI_API_KEY);
        const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
        
        const prompt = `
          Act as a nutritionist. Select exactly 3 dishes from the list below that are most suitable for this user.
          
          User Profile:
          - Age: ${profile.age}, Gender: ${profile.gender}
          - Weight: ${profile.weight}kg, Height: ${profile.height}cm
          - Goal: ${profile.health_goal || 'General Health'}
          - Restrictions: ${profile.dietary_restrictions || 'None'}
          - Disease: ${profile.congenital_disease || 'None'}

          Dishes List (JSON):
          ${JSON.stringify(dishes.map(d => ({ id: d.id, name: d.name, tags: d.tags, kcal: d.calories_kcal })))}

          Return ONLY a JSON array of 3 dish IDs. Example: [1, 5, 12].
          Do NOT output markdown.
        `;

        const result = await model.generateContent(prompt);
        const text = result.response.text();
        const cleaned = text.replace(/```json/g, '').replace(/```/g, '').trim();
        recommendedDishIds = JSON.parse(cleaned);
      } catch (e) {
        console.error('AI Rec Error:', e);
        // Fallback to random if AI fails will be handled below
      }
    }

    // 4. Fallback: If AI didn't return valid IDs or we have < 3 dishes
    let finalDishes = [];
    if (Array.isArray(recommendedDishIds) && recommendedDishIds.length > 0) {
      finalDishes = dishes.filter(d => recommendedDishIds.includes(d.id));
    }

    if (finalDishes.length < 3) {
      const remaining = dishes.filter(d => !finalDishes.includes(d));
      // remaining is already random due to ORDER BY RAND()
      finalDishes = [...finalDishes, ...remaining.slice(0, 3 - finalDishes.length)];
    }

    // 5. Fetch Full Details for the selected 3 dishes
    const ids = finalDishes.map(d => d.id);
    if (ids.length === 0) return res.json({ recommendations: [] });

    const [fullDetails] = await db.query(
      `SELECT d.id, d.name, d.description, d.image_url, d.tags, 
              n.calories_kcal, n.protein_g, n.fat_g, n.carbs_g,
              r.ingredients_json
       FROM dishes d
       LEFT JOIN dish_nutrition n ON d.id = n.dish_id AND n.basis = 'per_serving'
       LEFT JOIN dish_recipe r ON d.id = r.dish_id
       WHERE d.id IN (?)`,
      [ids]
    );

    // Map to frontend format
    const formatted = fullDetails.map(d => {
      let ingredients = [];
      try {
        if (d.ingredients_json) {
          const parsed = JSON.parse(d.ingredients_json);
          if (Array.isArray(parsed)) ingredients = parsed;
        }
      } catch (e) {
        // ignore parse error
      }
      
      return {
        id: d.id,
        title: d.name,
        subtitle: (d.tags || '').split(',')[0] || 'Recommended',
        fat: Math.round(d.fat_g || 0),
        carb: Math.round(d.carbs_g || 0),
        protein: Math.round(d.protein_g || 0),
        kcal: Math.round(d.calories_kcal || 0),
        asset: d.image_url,
        ingredients: ingredients
      };
    });

    res.json({ recommendations: formatted });

  } catch (err) {
    console.error(err);
    res.status(500).json({ error: err.message });
  }
});

module.exports = router;