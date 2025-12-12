const express = require('express');
const fs = require('fs');
const path = require('path');
const jwt = require('jsonwebtoken');

const router = express.Router();

// Ensure uploads directory exists
const uploadDir = path.join(__dirname, '..', '..', 'uploads');
try { fs.mkdirSync(uploadDir, { recursive: true }); } catch (_) {}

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

// POST /api/uploads/base64
// Body: { imageBase64: string, mimeType?: string, filename?: string }
router.post('/base64', requireAuth, async (req, res) => {
  try {
    const { imageBase64, mimeType, filename } = req.body || {};
    if (!imageBase64 || typeof imageBase64 !== 'string') {
      return res.status(400).json({ error: 'imageBase64 required' });
    }
    const buf = Buffer.from(imageBase64, 'base64');
    if (!buf || buf.length === 0) {
      return res.status(400).json({ error: 'invalid image bytes' });
    }
    // Determine extension
    const map = {
      'image/jpeg': 'jpg',
      'image/jpg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
      'image/gif': 'gif',
    };
    let ext = map[(mimeType || '').toLowerCase()] || null;
    if (!ext && typeof filename === 'string') {
      const m = filename.toLowerCase().match(/\.([a-z0-9]+)$/);
      if (m) ext = m[1];
    }
    if (!ext) ext = 'bin';

    const stamp = Date.now();
    const rand = Math.random().toString(36).slice(2, 8);
    const fileName = `${stamp}-${rand}.${ext}`;
    const filePath = path.join(uploadDir, fileName);
    await fs.promises.writeFile(filePath, buf);

    const publicPath = `/uploads/${fileName}`;
    const fullUrl = `${req.protocol}://${req.get('host')}${publicPath}`;
    return res.status(201).json({ url: fullUrl, path: publicPath, size: buf.length });
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

module.exports = router;

