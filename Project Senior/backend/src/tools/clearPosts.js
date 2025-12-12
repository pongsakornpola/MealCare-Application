require('dotenv').config();
const mysql = require('mysql2/promise');
const path = require('path');
const fs = require('fs');
const fsp = fs.promises;

// Utility: clear file-based posts store
async function clearFileStore() {
  try {
    const dataDir = path.join(__dirname, '..', '..', 'data');
    const dataFile = path.join(dataDir, 'posts.json');
    await fsp.mkdir(dataDir, { recursive: true });
    await fsp.writeFile(dataFile, '[]', 'utf8');
    return true;
  } catch (e) {
    console.error('Failed to clear file store:', e.message);
    return false;
  }
}

(async () => {
  try {
    const host = process.env.DB_HOST || '127.0.0.1';
    const port = process.env.DB_PORT ? Number(process.env.DB_PORT) : 3306;
    const user = process.env.DB_USER || 'root';
    const dbPassword = process.env.DB_PASSWORD || '';
    const database = process.env.DB_NAME || 'mealcare';

    let affected = 0;
    try {
      const conn = await mysql.createConnection({ host, port, user, password: dbPassword, database });
      const [result] = await conn.query('DELETE FROM posts');
      affected = Number(result.affectedRows || 0);
      await conn.end();
      console.log(`Deleted ${affected} rows from DB table 'posts'.`);
    } catch (dbErr) {
      console.warn('DB delete failed (will still clear file store):', dbErr.message);
    }

    const fileCleared = await clearFileStore();
    console.log(`File store cleared: ${fileCleared ? 'yes' : 'no'}`);

    console.log('Clear posts finished.');
    process.exit(0);
  } catch (err) {
    console.error('Clear posts error:', err.message);
    process.exit(1);
  }
})();