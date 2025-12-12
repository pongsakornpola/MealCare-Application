require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { createServer } = require('http');
const { Server } = require('socket.io');
const db = require('./db');
const dishesRouter = require('./routes/dishes');
const authRouter = require('./routes/auth');
const externalRouter = require('./routes/external');
const postsRouter = require('./routes/posts');
const barcodeRouter = require('./routes/barcode');
const dishPostsRouter = require('./routes/dishPosts');
const imageProxyRouter = require('./routes/imageProxy');
const uploadsRouter = require('./routes/uploads');

const app = express();
const { ensureSchema } = require('./dbInit');
// Allow localhost dev ports broadly, and override via CORS_ORIGIN when needed
const defaultOrigins = ['http://localhost:3000', 'http://localhost:3001', 'http://localhost:3002'];
const allowedOrigins = (process.env.CORS_ORIGIN
  ? process.env.CORS_ORIGIN.split(',').map((s) => s.trim())
  : defaultOrigins);
app.use(cors({
  origin: (origin, callback) => {
    // No origin (mobile apps, curl) -> allow
    if (!origin) return callback(null, true);
    if (allowedOrigins.includes(origin)) return callback(null, true);
    // Allow any localhost/127.0.0.1 port during dev
    if (/^http:\/\/localhost:\d+$/.test(origin)) return callback(null, true);
    if (/^http:\/\/127\.0\.0\.1:\d+$/.test(origin)) return callback(null, true);
    // Allow IPv6 loopback [::1] during dev (any port)
    if (/^http:\/\/\[[0-9a-fA-F:]+\]:\d+$/.test(origin)) return callback(null, true);
    // Allow Android emulator webviews hitting host machine
    if (/^http:\/\/10\.0\.2\.2:\d+$/.test(origin)) return callback(null, true);
    callback(new Error('Not allowed by CORS'));
  },
  credentials: true,
}));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ limit: '10mb', extended: true }));

// Routes
app.use('/api/dishes', dishesRouter);
app.use('/api/auth', authRouter);
app.use('/api/external', externalRouter);
app.use('/api/posts', postsRouter);
app.use('/api/barcode', barcodeRouter);
app.use('/api/dishes', dishPostsRouter);
app.use('/api', imageProxyRouter);
// Uploads and static serving
const path = require('path');
app.use('/api/uploads', uploadsRouter);
app.use('/uploads', express.static(path.join(__dirname, '..', 'uploads')));
const aiRouter = require('./routes/ai');
app.use('/api/ai', aiRouter);
const userRouter = require('./routes/user');
app.use('/api/user', userRouter);

// Health check
app.get('/api/health', async (req, res) => {
  try {
    const [rows] = await db.query('SELECT 1 as ok');
    res.json({ ok: true });
  } catch (e) {
    res.status(500).json({ ok: false, error: e.message });
  }
});

// Socket.io for simple chat
const httpServer = createServer(app);
const io = new Server(httpServer, {
  cors: { origin: allowedOrigins }
});

io.on('connection', (socket) => {
  // Receive chat message and broadcast
  socket.on('chat:send', async (payload) => {
    const { userId, sender, text } = payload || {};
    if (!text) return;
    try {
      const [result] = await db.query(
        'INSERT INTO messages (user_id, sender, content) VALUES (?, ?, ?)',
        [userId || null, sender || 'user', text]
      );
      const message = {
        id: result.insertId,
        userId: userId || null,
        sender: sender || 'user',
        content: text,
        createdAt: new Date().toISOString()
      };
      io.emit('chat:new', message);
    } catch (err) {
      console.error('chat insert error', err);
    }
  });
});

const port = process.env.PORT || 5000;

(async () => {
  try {
    await ensureSchema();
    console.log('Database schema ensured for mealcare');
  } catch (e) {
    console.error('DB init failed (continuing):', e.message);
  }
  httpServer.listen(port, '0.0.0.0', () => {
    console.log(`API listening on http://localhost:${port}`);
  });
})();
