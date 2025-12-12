const fs = require('fs');
const fsp = fs.promises;
const path = require('path');

const DATA_DIR = path.join(__dirname, '..', '..', 'data');
const DATA_FILE = path.join(DATA_DIR, 'dish_posts.json');

async function ensureFile() {
  await fsp.mkdir(DATA_DIR, { recursive: true });
  try {
    await fsp.access(DATA_FILE, fs.constants.F_OK);
  } catch (_) {
    await fsp.writeFile(DATA_FILE, '[]', 'utf8');
  }
}

async function readAll() {
  await ensureFile();
  const raw = await fsp.readFile(DATA_FILE, 'utf8');
  const list = JSON.parse(raw || '[]');
  return Array.isArray(list) ? list : [];
}

async function writeAll(items) {
  await ensureFile();
  await fsp.writeFile(DATA_FILE, JSON.stringify(items, null, 2), 'utf8');
}

exports.listByDish = async function listByDish(dishId) {
  const id = Number(dishId);
  const items = await readAll();
  return items
    .filter((p) => Number(p.dish_id) === id)
    .sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime())
    .slice(0, 20);
};

exports.create = async function create({ dishId, title = '', content = '' }) {
  const items = await readAll();
  const nextId = (items.reduce((m, it) => Math.max(m, Number(it.id || 0)), 0) || 0) + 1;
  const now = new Date().toISOString();
  const post = { id: nextId, dish_id: Number(dishId), title, content, created_at: now };
  items.push(post);
  await writeAll(items);
  return nextId;
};

// Clear all dish posts
exports.clearAll = async function clearAll() {
  await writeAll([]);
};