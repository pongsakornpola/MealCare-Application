const express = require('express');
const axios = require('axios');

const router = express.Router();

// Allow only known image hosts to reduce SSRF risk
const ALLOWED_HOSTS = new Set([
  'images.unsplash.com',
  'source.unsplash.com',
  'pixabay.com',
  'cdn.pixabay.com',
  'images.pexels.com',
  'pexels.com',
]);

function isAllowedUrl(raw) {
  try {
    const u = new URL(raw);
    if (!(u.protocol === 'http:' || u.protocol === 'https:')) return false;
    return ALLOWED_HOSTS.has(u.hostname);
  } catch {
    return false;
  }
}

// GET /api/image-proxy?url=<remote>
router.get('/image-proxy', async (req, res) => {
  const url = (req.query.url || '').toString();
  if (!url || !isAllowedUrl(url)) {
    return res.status(400).json({ error: 'invalid or disallowed url' });
  }
  try {
    const resp = await axios.get(url, { responseType: 'arraybuffer' });
    const ct = resp.headers['content-type'] || 'image/jpeg';
    res.setHeader('Content-Type', ct);
    res.setHeader('Cache-Control', 'public, max-age=3600');
    // CORS is handled by global middleware, no need to set here explicitly
    return res.status(200).send(Buffer.from(resp.data));
  } catch (e) {
    return res.status(502).json({ error: 'fetch failed', detail: String(e?.message || e) });
  }
});

module.exports = router;