const fs = require('fs');
const fsp = fs.promises;
const path = require('path');

const DATA_DIR = path.join(__dirname, '..', '..', 'data');
const DATA_FILE = path.join(DATA_DIR, 'dishes.json');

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

function normalize(item) {
  return {
    id: Number(item.id),
    name: String(item.name || ''),
    description: String(item.description || ''),
    image_url: String(item.imageUrl || item.image_url || ''),
    tags: Array.isArray(item.tags)
      ? item.tags.map((t) => String(t || '').trim()).filter(Boolean)
      : String(item.tags || '')
          .split(',')
          .map((t) => t.trim())
          .filter(Boolean),
  };
}

exports.list = async function list() {
  const items = await readAll();
  return items.map(normalize).sort((a, b) => a.name.localeCompare(b.name));
};

exports.search = async function search(q) {
  const query = String(q || '').trim().toLowerCase();
  if (!query) return [];
  const items = await readAll();
  return items
    .map(normalize)
    .filter((it) =>
      it.name.toLowerCase().includes(query) ||
      it.description.toLowerCase().includes(query) ||
      it.tags.join(',').toLowerCase().includes(query)
    )
    .sort((a, b) => a.name.localeCompare(b.name))
    .slice(0, 50);
};

exports.create = async function create({ name, description = '', imageUrl = '', tags = [] }) {
  const items = await readAll();
  const nextId = (items.reduce((m, it) => Math.max(m, Number(it.id || 0)), 0) || 0) + 1;
  const item = { id: nextId, name, description, imageUrl, tags };
  items.push(item);
  await writeAll(items);
  return nextId;
};

exports.update = async function update(id, patch = {}) {
  const items = await readAll();
  const idx = items.findIndex((it) => Number(it.id) === Number(id));
  if (idx < 0) return false;
  const old = items[idx];
  const updated = {
    ...old,
    name: patch.name != null ? patch.name : old.name,
    description: patch.description != null ? patch.description : old.description,
    imageUrl: patch.imageUrl != null ? patch.imageUrl : (old.imageUrl || old.image_url || ''),
    tags: patch.tags != null ? patch.tags : old.tags,
  };
  items[idx] = updated;
  await writeAll(items);
  return true;
};

exports.remove = async function remove(id) {
  const items = await readAll();
  const next = items.filter((it) => Number(it.id) !== Number(id));
  const changed = next.length !== items.length;
  if (changed) await writeAll(next);
  return changed;
};

// Clear all dishes (used by admin delete-all endpoint)
exports.clearAll = async function clearAll() {
  await writeAll([]);
};