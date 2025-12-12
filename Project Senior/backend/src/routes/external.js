const express = require('express');
const https = require('https');
const fs = require('fs');
const path = require('path');
const router = express.Router();
const db = require('../db');
const dishesStore = require('../store/dishesStore');
const dishPostsStore = require('../store/dishPostsStore');

const { thaiToEnglishSynonyms, englishToThai } = require('../utils/synonyms');

// Expect USDA API Key from environment. Do NOT hardcode keys in client.
const USDA_API_KEY = process.env.USDA_API_KEY || process.env.API_KEY || '';
const EDAMAM_APP_ID = process.env.EDAMAM_APP_ID || '';
const EDAMAM_APP_KEY = process.env.EDAMAM_APP_KEY || '';

const FDC_SEARCH = 'https://api.nal.usda.gov/fdc/v1/foods/search';

// Normalize FoodData Central item to common schema
function normFromFdc(food) {
  const ln = food.labelNutrients || {};
  // Try to derive macros from foodNutrients if labelNutrients is missing
  const fn = Array.isArray(food.foodNutrients) ? food.foodNutrients : [];
  const getFromFn = (names) => {
    const found = fn.find((n) => {
      const nm = String(n.nutrientName || '').toLowerCase();
      return names.some((k) => nm.includes(k));
    });
    return found ? Number(found.value) : null;
  };

  const calories = ln.calories?.value ?? getFromFn(['energy', 'kilocalories']);
  const protein = ln.protein?.value ?? getFromFn(['protein']);
  const carbs = ln.carbohydrates?.value ?? getFromFn(['carbohydrate']);
  const fat = ln.fat?.value ?? getFromFn(['fat', 'lipid']);

  return {
    id: `fdc:${food.fdcId}`,
    name: food.description || food.foodName || '',
    brand: food.brandName || '',
    macros: { calories, protein, carbs, fat },
    ingredients: food.ingredients || '',
    imageUrl: null,
    source: 'fdc',
  };
}

// NOTE: Open Food Facts products are NO LONGER used in search results.
// We keep barcode support in a separate route, but exclude OFF here to
// avoid irrelevant packaged goods appearing in general menu searches.

function getJson(url, headers = {}) {
  return new Promise((resolve, reject) => {
    const req = https.request(url, { method: 'GET', headers }, (res) => {
      let data = '';
      res.on('data', (chunk) => (data += chunk));
      res.on('end', () => {
        try {
          const j = JSON.parse(data);
          resolve(j);
        } catch (err) {
          reject(err);
        }
      });
    });
    req.on('error', reject);
    req.end();
  });
}

async function searchFdc(query) {
  if (!USDA_API_KEY) return [];
  const url = new URL(FDC_SEARCH);
  // Prefer English synonym for Thai queries when available
  const syn = thaiToEnglishSynonyms(query);
  url.searchParams.set('query', query);
  if (syn[0]) url.searchParams.set('query', syn[0]);
  url.searchParams.set('pageSize', '10');
  // Limit to generic datasets to avoid packaged branded products
  url.searchParams.set('dataType', 'Survey (FNDDS),SR Legacy');
  url.searchParams.set('api_key', USDA_API_KEY);
  const j = await getJson(url);
  const foods = Array.isArray(j.foods) ? j.foods : [];
  return foods.map(normFromFdc);
}

// async function searchOff(query, lang = 'th') { /* disabled */ return []; }

// Normalize Edamam Food Database hint
function normFromEdamam(h) {
  const f = h.food || {};
  const n = f.nutrients || {};
  // foodId may come from uri like "http://www.edamam.com/ontologies/edamam.owl#food_XXXX"
  const foodId = f.foodId || (String(f.uri || '').split('#food_')[1] || '');
  const nameEn = f.label || '';
  const nameTh = englishToThai(nameEn);
  const cat = classifyCategory(nameEn, nameTh);
  return {
    id: `edamam:${foodId}`,
    // Keep backward compatibility: name stays original (English)
    name: nameEn,
    nameEn,
    nameTh,
    brand: f.brand || '',
    macros: {
      calories: n.ENERC_KCAL ?? null,
      protein: n.PROCNT ?? null,
      carbs: n.CHOCDF ?? null,
      fat: n.FAT ?? null,
    },
    ingredients: f.foodContentsLabel || '',
    imageUrl: f.image || null,
    source: 'edamam',
    category: Array.isArray(f.category) ? (f.category[0] || '') : (f.category || ''),
    categoryEn: cat.en,
    categoryTh: cat.th,
  };
}

// English → Thai basic map for common generic foods (now imported)

function classifyCategory(nameEn, nameTh) {
  const s = `${String(nameEn || '')} ${String(nameTh || '')}`.toLowerCase();
  const has = (arr) => arr.some((k) => s.includes(k));
  const fruit = ['banana','apple','orange','avocado','grape','salacca','กล้วย','แอปเปิล','ส้ม','อะโวคาโด','สละ'];
  const veg = ['broccoli','spinach','lettuce','cucumber','carrot','tomato','บรอกโคลี','ผักโขม','ผักกาดหอม','แตงกวา','แครอท','มะเขือเทศ'];
  const grain = ['rice','brown rice','sticky rice','quinoa','oat','oatmeal','ข้าว','ควินัว','โอ๊ต'];
  const meat = ['chicken','pork','beef','turkey','duck','ไก่','หมู','เนื้อ'];
  const seafood = ['salmon','tilapia','fish','shrimp','ปล','แซลมอน','กุ้ง'];
  const egg = ['egg','ไข่'];
  const dairy = ['milk','yogurt','greek yogurt','ชีส','นม','โยเกิร์ต'];
  const legume = ['tofu','soy','bean','lentil','เต้าหู้','ถั่ว','ถั่วเหลือง'];
  const drink = ['juice','tea','coffee','น้ำผลไม้','ชา','กาแฟ'];
  const dessert = ['cake','ice cream','dessert','ขนม','ไอศกรีม','เค้ก'];
  if (has(fruit)) return { en: 'Fruit', th: 'ผลไม้' };
  if (has(veg)) return { en: 'Vegetables', th: 'ผัก' };
  if (has(grain)) return { en: 'Grains', th: 'ธัญพืช/ข้าว' };
  if (has(meat)) return { en: 'Meat', th: 'เนื้อสัตว์' };
  if (has(seafood)) return { en: 'Seafood', th: 'อาหารทะเล' };
  if (has(egg)) return { en: 'Eggs', th: 'ไข่' };
  if (has(dairy)) return { en: 'Dairy', th: 'นม/โยเกิร์ต' };
  if (has(legume)) return { en: 'Legumes', th: 'ถั่ว/พัลส์' };
  if (has(drink)) return { en: 'Drinks', th: 'เครื่องดื่ม' };
  if (has(dessert)) return { en: 'Dessert', th: 'ของหวาน' };
  return { en: 'General', th: 'อาหารทั่วไป' };
}

function normalizeText(s) {
  return String(s || '').toLowerCase().replace(/[^a-z0-9ก-๙]+/g, ' ').trim();
}

function levenshtein(a, b) {
  const s = normalizeText(a);
  const t = normalizeText(b);
  const m = s.length, n = t.length;
  if (!m) return n;
  if (!n) return m;
  const dp = new Array(n + 1);
  for (let j = 0; j <= n; j++) dp[j] = j;
  for (let i = 1; i <= m; i++) {
    let prev = i - 1;
    dp[0] = i;
    for (let j = 1; j <= n; j++) {
      const temp = dp[j];
      const cost = s[i - 1] === t[j - 1] ? 0 : 1;
      dp[j] = Math.min(
        dp[j] + 1,
        dp[j - 1] + 1,
        prev + cost
      );
      prev = temp;
    }
  }
  return dp[n];
}

function similarEnough(a, b) {
  const dist = levenshtein(a, b);
  const len = Math.max(normalizeText(a).length, normalizeText(b).length);
  if (!len) return false;
  const ratio = 1 - dist / len;
  return ratio >= 0.68; // allow close matches
}










async function searchEdamamFoods(query) {
  // Try live Edamam first; if not available, fallback to mock data
  const syn = thaiToEnglishSynonyms(query);
  const term = syn[0] || query;
  try {
    if (!EDAMAM_APP_ID || !EDAMAM_APP_KEY) throw new Error('missing edamam credentials');
    const base = 'https://api.edamam.com/api/food-database/v2/parser';
    const urlGeneric = new URL(base);
    urlGeneric.searchParams.set('app_id', EDAMAM_APP_ID);
    urlGeneric.searchParams.set('app_key', EDAMAM_APP_KEY);
    urlGeneric.searchParams.set('ingr', term);
    urlGeneric.searchParams.set('nutrition-type', 'logging');
    urlGeneric.searchParams.set('category', 'generic-foods');
    const jg = await getJson(urlGeneric);
    const hintsG = Array.isArray(jg.hints) ? jg.hints : [];
    return hintsG.map(normFromEdamam).filter((x) => String(x.brand || '').trim() === '');
  } catch (e) {
    // Fallback: load mock Edamam hints from local file and filter by term
    const mockPath = path.join(__dirname, '..', '..', 'data', 'edamam_mock.json');
    try {
      const raw = fs.readFileSync(mockPath, 'utf8');
      const j = JSON.parse(raw || '{}');
      const hints = Array.isArray(j.hints) ? j.hints : [];
      const items = hints.map(normFromEdamam).filter((x) => String(x.brand || '').trim() === '');
      const tokens = [String(term || '').toLowerCase(), ...thaiToEnglishSynonyms(query).map((s) => String(s || '').toLowerCase())]
        .filter((s) => s);
      return items.filter((x) => {
        const name = String(x.name || '').toLowerCase();
        return tokens.some((t) => name.includes(t));
      });
    } catch (_) {
      return [];
    }
  }
}

// Decide item relevance against query/synonyms
function shouldKeep(item, query) {
  const lower = (s) => normalizeText(s);
  const name = `${lower(item.name)} ${lower(item.nameTh)} ${lower(item.nameEn)}`.trim();
  const ing = lower(item.ingredients || '');
  const tokens = [lower(query), ...thaiToEnglishSynonyms(query).map(lower)].filter((t) => t);
  const words = name.split(' ').filter(Boolean);
  const matchesText = tokens.some((t) => {
    if (name.includes(t) || ing.includes(t)) return true;
    return words.some((w) => similarEnough(w, t) || similarEnough(name, t));
  });
  if (!matchesText) return false;
  // Exclude explicit branded goods
  if (String(item.brand || '').trim() !== '') return false;
  // Exclude obvious non-foods for general queries
  const banned = ['water', 'mineral water'];
  if (!tokens.some((t) => banned.includes(t))) {
    if (banned.some((b) => name.includes(b))) return false;
  }
  return true;
}

// Perform search and return only menu/food items, excluding packaged goods
async function searchMenusOnly(q) {
  // Use USDA FDC only (Edamam disabled)
  try {
    const fdc = await searchFdc(q);
    let merged = [...fdc];
    merged = merged.filter((item) => shouldKeep(item, q));
    const seen = new Set();
    const unique = merged.filter((item) => {
      const key = String(item.name || '').trim().toLowerCase();
      if (!key) return false;
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    });
    return unique;
  } catch (e) {
    console.warn('fdc search failed', e);
    return [];
  }
}

router.get('/search', async (req, res) => {
  const q = String(req.query.q || '').trim();
  if (!q) return res.json({ items: [] });

  try {
    const items = await searchMenusOnly(q);
    res.json({ items });
  } catch (e) {
    console.error('external search failed', e);
    res.status(502).json({ error: 'External search failed' });
  }
});

// List all generic menu items (mock Edamam when credentials missing)
router.get('/all', async (req, res) => {
  try {
    const seeds = ['rice', 'brown rice', 'sticky rice', 'quinoa', 'oatmeal', 'chicken', 'pork', 'beef', 'tofu', 'egg', 'banana', 'apple', 'orange', 'broccoli', 'spinach', 'yogurt', 'milk'];
    let items = [];
    for (const term of seeds) {
      const resTerm = await searchFdc(term);
      items.push(...resTerm);
    }
    const seen = new Set();
    const unique = items.filter((it) => {
      const key = String(it.name || '').trim().toLowerCase();
      if (!key || seen.has(key)) return false;
      seen.add(key);
      return true;
    });
    return res.json({ items: unique.slice(0, 300) });
  } catch (e) {
    console.error('external all failed', e);
    return res.json({ items: [] });
  }
});

// Create dishes and posts from external search results (menus only)
router.post('/autopost', async (req, res) => {
  // Disabled per request: no posts
  return res.status(501).json({ error: 'Autopost disabled' });
});

module.exports = router;