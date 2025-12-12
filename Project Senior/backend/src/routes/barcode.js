const express = require('express');
const https = require('https');
const { GoogleGenerativeAI } = require('@google/generative-ai');
const router = express.Router();

// Open Food Facts product endpoint
const OFF_PRODUCT = 'https://world.openfoodfacts.org/api/v2/product/';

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

function normFromOffProduct(j) {
  const p = j.product || {};
  const n = p.nutriments || {};
  const kcal = n['energy-kcal_100g'] ?? n.energy_value ?? null;
  
  // Check for non-food categories
  const categories = (p.categories_tags || []).concat(p.categories_hierarchy || []);
  const nonFoodKeywords = ['cleaning', 'detergent', 'cosmetic', 'beauty', 'medicine', 'chemical', 'pet-food', 'stationery', 'household'];
  const isNonFood = categories.some(c => nonFoodKeywords.some(k => c.toLowerCase().includes(k)));

  return {
    id: `off:${p.code || p.id || p._id}`,
    code: p.code || '',
    name: p.product_name || '',
    brand: p.brands || '',
    imageUrl: p.image_front_url || null,
    nutritionGrade: p.nutrition_grades || null,
    is_food: !isNonFood,
    categories: categories,
    macros: {
      calories: kcal,
      protein: n['proteins_100g'] ?? null,
      carbs: n['carbohydrates_100g'] ?? null,
      fat: n['fat_100g'] ?? null,
    },
    nutriments: n,
    offUrl: p.url || (p.code ? `https://world.openfoodfacts.org/product/${p.code}` : null),
    source: 'openfoodfacts',
  };
}

// Function to estimate nutrition using Gemini
async function estimateNutritionWithGemini(productName, brand) {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) return null;

  try {
    const genAI = new GoogleGenerativeAI(apiKey);
    const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
    const prompt = `
      Analyze this product: "${productName}" ${brand ? `by ${brand}` : ''}.
      1. Is it EDIBLE FOOD for humans?
      2. If NO (e.g. cleaning product, soap, cosmetic), return NULL.
      3. If YES, estimate nutrition for one serving.
      Return ONLY a JSON object with keys: calories (kcal), protein (g), fat (g), carbs (g).
      Example: {"calories": 250, "protein": 5, "fat": 10, "carbs": 30}
      If not food, return strict JSON: null
      Do not output markdown.
    `;
    const result = await model.generateContent(prompt);
    const text = result.response.text().replace(/```json/g, '').replace(/```/g, '').trim();
    if (text === 'null' || text.toLowerCase().includes('null')) return null;
    return JSON.parse(text);
  } catch (e) {
    console.error('Gemini estimation failed:', e);
    return null;
  }
}

// GET /api/barcode/:code
// Optional query: fields (comma-separated) and env=staging to use OFF staging
router.get('/:code', async (req, res) => {
  const code = String(req.params.code || '').trim();
  console.log(`[Barcode] Lookup request for: ${code}`); // Added logging

  if (!code) return res.status(400).json({ error: 'barcode is required' });

  // Add categories_tags and categories_hierarchy to requested fields
  const fields = String(req.query.fields || 'product_name,brands,image_front_url,nutriments,nutrition_grades,code,categories_tags,categories_hierarchy');
  const env = String(req.query.env || 'prod');
  const base = env === 'staging'
    ? 'https://world.openfoodfacts.net/api/v2/product/'
    : OFF_PRODUCT;

  try {
    const url = new URL(base + encodeURIComponent(code));
    url.searchParams.set('fields', fields);
    const headers = { 'User-Agent': 'MealCareApp/1.0 (+contact@example.com)' };
    if (env === 'staging') {
      const cred = Buffer.from('off:off').toString('base64');
      headers['Authorization'] = `Basic ${cred}`;
    }
    const j = await getJson(url, headers);
    
    // If product not found in OFF
    if (j.status !== 1) {
       console.log(`[Barcode] Not found in OFF: ${code}`); // Added logging
       // If we had search grounding, we could try to find the product by barcode via search.
       // For now, return 404.
       return res.status(404).json({ error: j.status_verbose || 'product not found' });
    }

    const item = normFromOffProduct(j);

    // If we have a name but no calories (or 0), try Gemini to estimate
    if (item.name && (!item.macros.calories || item.macros.calories === 0)) {
       const estimated = await estimateNutritionWithGemini(item.name, item.brand);
       if (estimated) {
         item.macros = {
           calories: estimated.calories,
           protein: estimated.protein,
           carbs: estimated.carbs,
           fat: estimated.fat
         };
         item.source = 'openfoodfacts+gemini';
         item.estimated = true;
       }
    }

    return res.json(item);
  } catch (e) {
    console.error('barcode lookup failed', e);
    return res.status(502).json({ error: 'Barcode lookup failed' });
  }
});

module.exports = router;