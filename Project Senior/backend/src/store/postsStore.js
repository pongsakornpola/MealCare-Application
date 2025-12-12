const fs = require('fs');
const fsp = fs.promises;
const path = require('path');

const DATA_DIR = path.join(__dirname, '..', '..', 'data');
const DATA_FILE = path.join(DATA_DIR, 'posts.json');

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

// Clear all posts
exports.clearAll = async function clearAll() {
  await writeAll([]);
};

exports.list = async function list() {
  const items = await readAll();
  return items
    .slice()
    .sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime())
    .slice(0, 50);
};

exports.create = async function create({ title = '', content = '', imageUrl = '', tags = [], dishId = null, authorId = null, caloriesKcal = 0, proteinG = 0, carbsG = 0, fatG = 0 }) {
  const items = await readAll();
  const nextId = (items.reduce((m, it) => Math.max(m, Number(it.id || 0)), 0) || 0) + 1;
  const now = new Date().toISOString();
  const post = {
    id: nextId,
    title,
    content,
    image_url: imageUrl || '',
    tags: Array.isArray(tags) ? tags.join(',') : (tags || ''),
    dish_id: dishId != null ? Number(dishId) : null,
    author_id: authorId != null ? Number(authorId) : null,
    calories_kcal: Number(caloriesKcal || 0),
    protein_g: Number(proteinG || 0),
    carbs_g: Number(carbsG || 0),
    fat_g: Number(fatG || 0),
    created_at: now,
  };
  items.push(post);
  await writeAll(items);
  return nextId;
};

exports.update = async function update(id, { title, content, imageUrl, tags, dishId, caloriesKcal, proteinG, carbsG, fatG }) {
  const items = await readAll();
  const idx = items.findIndex((it) => Number(it.id) === Number(id));
  if (idx < 0) return false;
  const cur = items[idx];
  items[idx] = {
    ...cur,
    title: title != null ? title : cur.title,
    content: content != null ? content : cur.content,
    image_url: imageUrl != null ? imageUrl : cur.image_url,
    tags: tags != null ? (Array.isArray(tags) ? tags.join(',') : tags) : cur.tags,
    dish_id: dishId != null ? Number(dishId) : cur.dish_id,
    calories_kcal: caloriesKcal != null ? Number(caloriesKcal) : cur.calories_kcal,
    protein_g: proteinG != null ? Number(proteinG) : cur.protein_g,
    carbs_g: carbsG != null ? Number(carbsG) : cur.carbs_g,
    fat_g: fatG != null ? Number(fatG) : cur.fat_g,
  };
  await writeAll(items);
  return true;
};

exports.remove = async function remove(id) {
  const items = await readAll();
  const filtered = items.filter((it) => Number(it.id) !== Number(id));
  const changed = filtered.length !== items.length;
  if (changed) await writeAll(filtered);
  return changed;
};