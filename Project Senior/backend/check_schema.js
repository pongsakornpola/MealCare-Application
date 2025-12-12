require('dotenv').config();
const db = require('./src/db');

async function showSchema() {
  try {
    const [cols] = await db.query("SHOW COLUMNS FROM user_health_profiles");
    console.log(cols.map(c => c.Field));
    process.exit(0);
  } catch (e) {
    console.error(e);
    process.exit(1);
  }
}

showSchema();
