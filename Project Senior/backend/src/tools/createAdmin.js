eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeerequire('dotenv').config();
const mysql = require('mysql2/promise');
const bcrypt = require('bcryptjs');

/**
 * Seed or reset an admin account in User_Account.
 * Usage:
 *   node src/tools/createAdmin.js --email admin@example.com --password YourSecret --name "Admin"
 *   Optional: add --plain to store the password as plain text (DEV ONLY).
 * If the email exists, updates password_hash and role='admin'. Otherwise inserts a new admin user.
 */
(async () => {
  try {
    const args = process.argv.slice(2);
    const getArg = (key) => {
      const idx = args.findIndex((a) => a === `--${key}`);
      if (idx !== -1 && idx + 1 < args.length) return args[idx + 1];
      const pair = args.find((a) => a.startsWith(`--${key}=`));
      return pair ? pair.split('=')[1] : undefined;
    };
    const hasFlag = (key) => args.includes(`--${key}`) || args.some((a) => a.startsWith(`--${key}=`));

    const email = (getArg('email') || 'admin@local').trim();
    const password = (getArg('password') || '').toString();
    const name = (getArg('name') || 'Administrator').trim();
    const plain = hasFlag('plain');

    if (!password) {
      console.error('ERROR: Please provide --password for the admin user');
      process.exit(2);
    }

    const host = process.env.DB_HOST || '127.0.0.1';
    const port = process.env.DB_PORT ? Number(process.env.DB_PORT) : 3306;
    const user = process.env.DB_USER || 'root';
    const dbPassword = process.env.DB_PASSWORD || '';
    const database = process.env.DB_NAME || 'mealcare';

    const conn = await mysql.createConnection({ host, port, user, password: dbPassword, database });

    const hash = plain ? password : await bcrypt.hash(password, 10);

    const [rows] = await conn.query('SELECT id FROM User_Account WHERE email = ?', [email]);
    if (rows.length) {
      const id = rows[0].id;
      await conn.query(
        'UPDATE User_Account SET name = ?, password_hash = ?, role = ? WHERE id = ?',
        [name, hash, 'admin', id]
      );
      console.log(`Updated existing admin: ${email} (id=${id})${plain ? ' [PLAIN PASSWORD STORED - DEV ONLY]' : ''}`);
    } else {
      const [result] = await conn.query(
        'INSERT INTO User_Account (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
        [name, email, hash, 'admin']
      );
      console.log(`Created admin user: ${email} (id=${result.insertId})${plain ? ' [PLAIN PASSWORD STORED - DEV ONLY]' : ''}`);
    }

    await conn.end();
    console.log('Done.');
  } catch (err) {
    console.error('Admin seed error:', err.message);
    process.exit(1);
  }
})();