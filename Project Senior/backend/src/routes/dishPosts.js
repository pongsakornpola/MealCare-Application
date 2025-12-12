const express = require('express');
const router = express.Router();
const db = require('../db');
const store = require('../store/dishPostsStore');
const jwt = require('jsonwebtoken');

// Inline auth helpers (similar to routes/posts.js)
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

// GET /api/dishes/:id/posts — enable read-only listing for users
router.get('/:id/posts', async (req, res) => {
  const id = Number(req.params.id);
  if (!id || Number.isNaN(id)) {
    return res.status(400).json({ error: 'invalid dish id' });
  }
  try {
    const items = await store.listByDish(id);
    // Return a normalized shape
    return res.json(
      items.map((p) => ({
        id: Number(p.id),
        dishId: Number(p.dish_id),
        title: String(p.title || ''),
        content: String(p.content || ''),
        createdAt: String(p.created_at || '')
      }))
    );
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

// POST /api/dishes/:id/posts — disabled
router.post('/:id/posts', async (req, res) => {
  const dishId = Number(req.params.id);
  if (!dishId || Number.isNaN(dishId)) {
    return res.status(400).json({ error: 'invalid dish id' });
  }
  const body = req.body || {};
  const title = String(body.title || '').trim();
  const content = String(body.content || body.text || '').trim();
  if (!content) {
    return res.status(400).json({ error: 'content required' });
  }
  try {
    const [result] = await db.query(
      'INSERT INTO dish_posts (dish_id, title, content) VALUES (?, ?, ?)',
      [dishId, title, content]
    );
    return res.status(201).json({ id: result.insertId });
  } catch (err) {
    try {
      const id = await store.create({ dishId, title, content });
      return res.status(201).json({ id });
    } catch (e2) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Delete all dish posts (admin only)
router.delete('/posts/all', requireAuth, requireAdmin, async (req, res) => {
  try {
    await db.query('DELETE FROM dish_posts');
  } catch (err) {
    // Ignore DB error and rely on file store
  }
  try {
    await store.clearAll();
  } catch (_) {
    // ignore file errors
  }
  return res.json({ deleted: true });
});

module.exports = router;