const express = require('express');
const router = express.Router();
const db = require('../db');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

// Helper: verify JWT from Authorization header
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

router.post('/register', async (req, res) => {
  const { name, email, password } = req.body || {};
  if (!email || !password) return res.status(400).json({ error: 'email and password required' });
  try {
    const [exists] = await db.query('SELECT id FROM User_Account WHERE email = ?', [email]);
    if (exists.length) return res.status(409).json({ error: 'email already exists' });
    const hash = await bcrypt.hash(password, 10);
    const [result] = await db.query('INSERT INTO User_Account (name, email, password_hash) VALUES (?, ?, ?)', [name || '', email, hash]);
    res.status(201).json({ id: result.insertId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

router.post('/login', async (req, res) => {
  const { email, password } = req.body || {};
  if (!email || !password) return res.status(400).json({ error: 'email and password required' });
  try {
    const [rows] = await db.query('SELECT id, name, email, password_hash, role FROM User_Account WHERE email = ?', [email]);
    const user = rows[0];
    if (!user) return res.status(401).json({ error: 'invalid credentials' });
    const stored = user.password_hash || '';
    let ok = false;
    try {
      ok = await bcrypt.compare(password, stored);
    } catch (_) {
      ok = false;
    }
    // Dev-only fallback: allow plain-text password comparison when enabled
    // This is insecure and should NEVER be enabled in production.
    if (!ok && (process.env.ALLOW_PLAIN_PASSWORDS === 'true')) {
      const isBcrypt = /^\$2[aby]\$/.test(stored);
      if (!isBcrypt) {
        ok = password === stored;
      }
    }
    if (!ok) return res.status(401).json({ error: 'invalid credentials' });
    const token = jwt.sign({ sub: user.id, role: user.role || 'user' }, process.env.JWT_SECRET || 'dev_secret', { expiresIn: '7d' });
    res.json({ token, user: { id: user.id, name: user.name, email: user.email, role: user.role } });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Admin login by code (PIN). Issues a JWT with role=admin without DB lookup.
router.post('/admin-login', async (req, res) => {
  try {
    const code = String((req.body && req.body.code) || '').trim();
    const expected = process.env.ADMIN_CODE || 'admin1234';
    if (!code) return res.status(400).json({ error: 'admin code required' });
    if (code !== expected) return res.status(401).json({ error: 'invalid admin code' });
    const token = jwt.sign({ sub: -1, role: 'admin' }, process.env.JWT_SECRET || 'dev_secret', { expiresIn: '7d' });
    return res.json({
      token,
      user: { id: -1, name: 'Administrator', email: 'admin@local', role: 'admin' }
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

module.exports = router;

// Additional endpoints
router.get('/exists', async (req, res) => {
  const email = (req.query.email || '').toString().trim();
  if (!email) return res.status(400).json({ error: 'email required' });
  try {
    const [rows] = await db.query('SELECT id FROM User_Account WHERE email = ?', [email]);
    res.json({ exists: rows.length > 0 });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

router.get('/me', requireAuth, async (req, res) => {
  try {
    const [rows] = await db.query('SELECT id, name, email, role FROM User_Account WHERE id = ?', [req.user.id]);
    const user = rows[0];
    if (!user) return res.status(404).json({ error: 'user not found' });
    res.json({ user });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});