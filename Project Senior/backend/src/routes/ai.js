const express = require('express');
const https = require('https');
const axios = require('axios');
const { GoogleGenerativeAI } = require('@google/generative-ai');
const db = require('../db');
const dishesStore = require('../store/dishesStore');
const dishPostsStore = require('../store/dishPostsStore');
const router = express.Router();

// Simple health-nutrition system prompt in Thai
const SYSTEM_PROMPT = `คุณคือแพทย์ผู้เชี่ยวชาญด้านโภชนาการและการดูแลสุขภาพ (Medical Doctor & Nutritionist)
- ให้คำแนะนำการกินอาหารที่ถูกต้องตามหลักการแพทย์ ปลอดภัย และมีประโยชน์
- สอบถามข้อมูลสุขภาพพื้นฐานเพิ่มเติมหากจำเป็น (เช่น อายุ, โรคประจำตัว, ยาที่ทานอยู่) เพื่อการประเมินที่แม่นยำ
- เสนอแนวทางการปรับเปลี่ยนพฤติกรรมหรือเมนูอาหารที่เหมาะสมกับสุขภาพ
- ระบุข้อควรระวังทางการแพทย์ที่สำคัญ แต่เน้นย้ำว่านี่เป็นเพียงคำแนะนำเบื้องต้น ไม่สามารถทดแทนการตรวจวินิจฉัยจริงที่โรงพยาบาลได้
- ตอบเป็นภาษาไทยที่สุภาพ เป็นทางการ และน่าเชื่อถือ (Medical Professional Tone) แทนตัวเองว่า "หมอ" หรือ "แพทย์"`;

router.post('/chat', async (req, res) => {
  const body = req.body || {};
  const messages = Array.isArray(body.messages) ? body.messages : [];
  const lastUser = [...messages].reverse().find((m) => m.role === 'user')?.content || '';
  let foodContext = '';

  try {
    foodContext = await buildFoodAdvice(lastUser);
  } catch (e) {
    // If external APIs not reachable, keep context empty
    foodContext = '';
  }

  // If OPENAI_API_KEY exists, use OpenAI Chat Completions; otherwise fallback
  const apiKey = process.env.OPENAI_API_KEY;
  if (apiKey) {
    try {
      // Node 18+ has global fetch
      const resp = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          model: 'gpt-4o-mini',
          messages: [
            { role: 'system', content: SYSTEM_PROMPT },
            ...(foodContext ? [{ role: 'system', content: `ข้อมูลอาหารที่เกี่ยวข้อง:\n${foodContext}` }] : []),
            ...messages,
          ],
          temperature: 0.7,
        }),
      });
      if (!resp.ok) {
        const text = await resp.text();
        return res.status(500).json({ error: text });
      }
      const data = await resp.json();
      const reply = (data.choices?.[0]?.message?.content || '').toString();
      return res.json({ reply });
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }

  // Fallback: rule-based Thai response so you can test without API key
  const replyBase = basicHealthReply(lastUser);
  const reply = foodContext
    ? `${replyBase}\n\nข้อมูลอาหารที่เกี่ยวข้อง:\n${foodContext}`
    : replyBase;
  return res.json({ reply, fallback: true });
});

// --- Health Coach (Gemini + API Ninjas) ---
// POST /api/ai/health-coach { message: string }
// Returns: { reply: string }
router.post('/health-coach', async (req, res) => {
  try {
    const { message } = req.body || {};
    const text = String(message || '').trim();
    if (!text) return res.status(400).json({ error: 'message is required' });

    const GEMINI_API_KEY = process.env.GEMINI_API_KEY || '';
    const NINJAS_API_KEY = process.env.NINJAS_API_KEY || process.env.API_NINJAS_KEY || '';
    if (!GEMINI_API_KEY) {
      // Fallback when Gemini key is missing: return basic advice with any nutrition info
      const fallback = basicHealthReply(text);
      const reply = nutritionInfo ? `${fallback}\n\nข้อมูลอาหารที่เกี่ยวข้อง:\n${nutritionInfo}` : fallback;
      return res.json({ reply, fallback: true });
    }
    if (!NINJAS_API_KEY) {
      // Continue without nutrition fetch
    }

    const genAI = new GoogleGenerativeAI(GEMINI_API_KEY);
    const model = genAI.getGenerativeModel({ model: 'gemini-flash-latest' });

    // 1) Extract English food name (or GENERAL_QA)
    const extractPrompt = [
      'Task: Extract food name from the user text and translate to a concise English keyword.',
      `User Text: "${text}"`,
      'Rule: Output ONLY the English word (A-Z, spaces allowed). If it is a general health question (not about a specific food), output "GENERAL_QA".',
    ].join('\n');

    let engName = '';
    try {
      const extractRes = await model.generateContent(extractPrompt);
      const raw = await extractRes.response.text();
      engName = String(raw || '')
        .replace(/[^a-zA-Z\s_]/g, '')
        .trim();
      if (!engName) engName = 'GENERAL_QA';
    } catch (e) {
      engName = 'GENERAL_QA';
    }

    // 2) Nutrition via API Ninjas (optional)
    let nutritionInfo = 'No specific nutrition data (General Question)';
    if (engName && engName !== 'GENERAL_QA' && NINJAS_API_KEY) {
      try {
        const resp = await axios.get('https://api.api-ninjas.com/v1/nutrition', {
          params: { engName },
          headers: { 'X-Api-Key': NINJAS_API_KEY },
          timeout: 8000,
        });
        const items = Array.isArray(resp.data) ? resp.data : [];
        if (items.length) {
          // Keep first item as summary
          nutritionInfo = `DATA FROM LAB: ${JSON.stringify(items[0])}`;
        } else {
          nutritionInfo = 'Data not found in API (Please estimate).';
        }
      } catch (e) {
        nutritionInfo = `API Error: ${e.message || e}`;
      }
    }

    // 3) Final health-coach answer in Thai
    const DIABETES_GUIDELINES = [
      '[เกณฑ์การวิเคราะห์สำหรับผู้ป่วยเบาหวาน]',
      '1. Carb Limit (โควตาแป้ง): ไม่ควรเกิน 45-60g ต่อมื้อหลัก',
      '2. Sugar (น้ำตาล): ควรหลีกเลี่ยง Added Sugar หรือกินให้น้อยที่สุด',
      '3. Fat (ไขมัน): ระวังไขมันอิ่มตัว (Saturated Fat) ไม่ควรเกิน 10% ของพลังงาน',
      '4. GI (ดัชนีน้ำตาล):',
      '   - ดีมาก: ข้าวไม่ขัดสี, วุ้นเส้น, ธัญพืช, ผักใบเขียว',
      '   - ระวัง: ข้าวเหนียว, ข้าวขาว, ขนมปังขาว, ผลไม้รสหวานจัด',
    ].join('\n');

    const finalPrompt = [
      'Role: คุณคือแพทย์ผู้เชี่ยวชาญด้านโภชนาการ (Professional Clinical Nutritionist/Doctor) ที่มีความเชี่ยวชาญในการดูแลสุขภาพคนไทย',
      '[CONTEXT]',
      `User Question: "${text}"`,
      `Nutrition Data (Real-time): ${nutritionInfo}`,
      'Medical Guidelines:',
      DIABETES_GUIDELINES,
      '[INSTRUCTION]',
      '1. วิเคราะห์ข้อมูลโภชนาการและให้คำแนะนำในฐานะแพทย์ผู้เชี่ยวชาญ (Professional & Trustworthy Tone)',
      '2. ใช้ภาษาที่สุภาพ น่าเชื่อถือ (Polite & Professional) แทนตัวเองว่า "หมอ" ไม่ใช้คำว่า "พี่"',
      '3. เน้นข้อมูลที่ถูกต้องตามหลักการแพทย์ และเสนอทางเลือกที่เหมาะสม',
      '4. หากมีข้อมูลโภชนาการ ให้บอกตัวเลขสำคัญ (แคฟอรี่, คาร์บ, น้ำตาล, ไขมัน) แบบอ่านง่าย',
      '5. การจัดรูปแบบ (Formatting Rules):',
      '   - ห้ามใช้ตาราง (No Markdown Tables) เพราะอ่านยากบนมือถือ',
      '   - ใช้การเว้นบรรทัดและ Bullet Points (-) เพื่อให้อ่านง่าย',
      '   - ใช้ตัวหนา (**Bold**) เฉพาะตรงหัวข้อหรือตัวเลขที่สำคัญจริงๆ เท่านั้น',
      '   - หลีกเลี่ยงสัญลักษณ์พิเศษที่ไม่จำเป็น',
    ].join('\n');

    try {
      const finalRes = await model.generateContent(finalPrompt);
      const reply = await finalRes.response.text();
      return res.json({ reply });
    } catch (err) {
      // Fallback on Gemini errors (e.g., invalid key) so the UI still gets a useful reply
      const fallback = basicHealthReply(text);
      let errorMsg = err?.message || '';
      
      // If Quota Exceeded, add a user-friendly note (optional, or just log it)
      if (errorMsg.includes('Quota exceeded') || errorMsg.includes('429')) {
        console.error('Gemini Quota Exceeded:', errorMsg);
        // We could append a warning to the user, but maybe just stick to fallback is safer for UX.
        // However, the user is asking WHY it's repetitive. So let's make it clear in the response if possible?
        // Or just let the user know in the chat.
      }

      const reply = nutritionInfo ? `${fallback}\n\nข้อมูลอาหารที่เกี่ยวข้อง:\n${nutritionInfo}` : fallback;
      return res.json({ reply, fallback: true, error: errorMsg });
    }
  } catch (e) {
    return res.status(500).json({ error: e.message || String(e) });
  }
});

// --- Diabetes-friendly recipe recommend API ---
// POST /api/ai/recommend { query: string }
// Returns: { recipes: [{ title_en, title_th, image_url, ingredients, nutrition: { energy_kcal, protein_g, carb_g, fat_g }, diabetes_score, diabetes_label, tags }] }
router.post('/recommend', async (req, res) => {
  const q = String((req.body && (req.body.query || req.body.q)) || req.query.q || '').trim();
  if (!q) return res.json({ recipes: [] });
  try {
    const [fdc] = await Promise.all([
      searchFdc(q),
    ]);
    const merged = [...fdc];
    const recipes = merged.map((it) => toRecipe(it))
      .sort((a, b) => Number(b.diabetes_score) - Number(a.diabetes_score))
      .slice(0, 20);
    return res.json({ recipes });
  } catch (e) {
    return res.status(500).json({ error: e.message, recipes: [] });
  }
});

// --- Autopost: create dish + post from AI recommendations ---
// POST /api/ai/autopost { query: string, limit?: number }
// Creates one or more dishes and an attached post for each; returns ids.
router.post('/autopost', async (req, res) => {
  const q = String((req.body && (req.body.query || req.body.q)) || req.query.q || '').trim();
  const limitRaw = (req.body && (req.body.limit)) ?? req.query.limit;
  const limit = Math.max(1, Math.min(Number(limitRaw) || 1, 5));
  if (!q) return res.status(400).json({ error: 'query required' });

  try {
    let items = [];
    try {
      items = await searchFdc(q);
    } catch (_) {
      items = [];
    }
    const picks = (items && items.length) ? items.slice(0, limit) : [];

    const dishIds = [];
    const postIds = [];

    async function createDishAndPost({ name, description = '', imageUrl = '', tags = [] }) {
      // Create dish in MySQL, fallback to file store
      let dishId = null;
      try {
        const [result] = await db.query(
          'INSERT INTO dishes (name, description, image_url, tags) VALUES (?, ?, ?, ?)',
          [name, description || '', imageUrl || '', Array.isArray(tags) ? tags.join(',') : (tags || '')]
        );
        dishId = result.insertId;
      } catch (err) {
        try {
          dishId = await dishesStore.create({ name, description, imageUrl, tags });
        } catch (_) {
          dishId = null;
        }
      }
      if (dishId != null) dishIds.push(Number(dishId));

      // Create dish post (caption/description)
      try {
        const [r2] = await db.query(
          'INSERT INTO dish_posts (dish_id, title, content) VALUES (?, ?, ?)',
          [dishId, '', description || '']
        );
        postIds.push(Number(r2.insertId));
      } catch (err) {
        try {
          const pid = await dishPostsStore.create({ dishId, title: '', content: description || '' });
          postIds.push(Number(pid));
        } catch (_) {
          // ignore
        }
      }
    }

    if (picks.length) {
      for (const it of picks) {
        const m = it.macros || {};
        const tags = [];
        const cals = Number(m.calories || 0) || 0;
        const prot = Number(m.protein || 0) || 0;
        const carb = Number(m.carbs || 0) || 0;
        const fat = Number(m.fat || 0) || 0;
        if (cals) tags.push(`kcal:${cals}`);
        if (prot) tags.push(`protein:${prot}`);
        if (carb) tags.push(`carb:${carb}`);
        if (fat) tags.push(`fat:${fat}`);
        tags.push('menu');
        const desc = (it.ingredients || '').trim();
        await createDishAndPost({ name: it.name || q, description: desc || `อัตโนมัติจากคำค้นหา: ${q}`, imageUrl: it.imageUrl || '', tags });
      }
    } else {
      // Fallback: create minimal dish/post when no external results (e.g., missing USDA_API_KEY)
      await createDishAndPost({ name: q, description: `อัตโนมัติจากคำค้นหา: ${q}`, imageUrl: '', tags: ['menu', 'auto'] });
    }

    return res.status(201).json({ dishIds, postIds });
  } catch (e) {
    return res.status(500).json({ error: e.message || String(e) });
  }
});

// --- Image Nutrition Analysis ---
// POST /api/ai/image-nutrition
// Body: { imageBase64: string (base64, may include data URL prefix), mimeType?: 'image/jpeg'|'image/png', nameHint?: string }
// Returns: { dishId, nameTh, nameEn, portionG, nutrition: { energyKcal, proteinG, carbsG, fatG, sugarG }, source }
router.post('/image-nutrition', async (req, res) => {
  try {
    const rawBase64 = String(req.body?.imageBase64 || '').trim();
    const mimeType = String(req.body?.mimeType || 'image/jpeg').trim();
    const nameHint = String(req.body?.nameHint || '').trim();
    if (!rawBase64) return res.status(400).json({ error: 'imageBase64 is required' });

    // Normalize base64 (strip data URL prefix if present)
    const imageBase64 = rawBase64.replace(/^data:[^;]+;base64,/i, '');

    const GEMINI_API_KEY = process.env.GEMINI_API_KEY || '';
    const NINJAS_API_KEY = process.env.NINJAS_API_KEY || process.env.API_NINJAS_KEY || '';
    if (!GEMINI_API_KEY) {
      return res.status(400).json({ error: 'missing GEMINI_API_KEY in server environment' });
    }

    const genAI = new GoogleGenerativeAI(GEMINI_API_KEY);
    const model = genAI.getGenerativeModel({ model: 'gemini-flash-latest' });

    // 1) Ask Gemini to identify the main dish and portion estimate
    const classifyPrompt = [
      'You are a Professional Clinical Nutritionist and Safety Expert.',
      'Analyze this photo. Think step-by-step:',
      '1. Identify the main object in the image. Be extremely specific (e.g., "Glass Cleaner" instead of "Cleaner", "Paracetamol" instead of "Medicine").',
      '2. Check if this object is edible food for humans.',
      '3. CRITICAL: If it is a cleaning product, cosmetic, chemical, medicine, solid object, animal, or person -> You MUST return "is_food": false.',
      '4. If "is_food": false, the "thai_name" and "english_name" MUST be the specific name of the object (e.g., "น้ำยาเช็ดกระจก" not just "น้ำยาทำความสะอาด").',
      '5. Only if it is definitely food, set is_food to true.',
      'Return STRICT JSON with keys: reasoning (string), is_food (boolean), english_name, thai_name, portion_grams, health_tip.',
      'Example output (Not Food): {"reasoning": "The image shows a blue bottle of glass cleaner.", "is_food": false, "english_name":"Glass Cleaner","thai_name":"น้ำยาเช็ดกระจก","portion_grams":0, "health_tip": "อันตราย! นี่คือผลิตภัณฑ์ทำความสะอาด ห้ามรับประทานเด็ดขาด อาจเป็นอันตรายถึงชีวิต"}',
      'Example output (Food): {"reasoning": "The image shows a plate of chicken rice.", "is_food": true, "english_name":"chicken rice","thai_name":"ข้าวมันไก่","portion_grams":280, "health_tip": "..."}',
      (nameHint ? `Hint (optional): ${nameHint}` : ''),
    ].filter(Boolean).join('\n');

    let nameEn = '';
    let nameTh = '';
    let portionG = 250;
    let healthTips = '';
    let isFood = true;
    try {
      const resp = await model.generateContent([
        { text: classifyPrompt },
        { inlineData: { mimeType, data: imageBase64 } },
      ]);
      const txt = await resp.response.text();
      console.log('Gemini Vision response:', txt); // Log the raw response for debugging

      const parsed = safeJsonFromText(txt);
      if (!parsed) {
         throw new Error('Failed to parse JSON from Gemini response');
      }

      nameEn = String(parsed?.english_name || '').trim() || '';
      nameTh = String(parsed?.thai_name || '').trim() || '';
      healthTips = String(parsed?.health_tip || '').trim();
      isFood = parsed?.is_food === true; // Strict check: must be explicitly true
      const pg = Number(parsed?.portion_grams || parsed?.portionG || 0);
      if (Number.isFinite(pg) && pg > 0) portionG = Math.min(Math.max(pg, 50), 1200);
    } catch (e) {
      console.error('Gemini Vision Error:', e.message);
      
      // Check for quota exceeded or other specific errors
      if (e.message.includes('429') || e.message.includes('Quota') || e.message.includes('Too Many Requests')) {
        return res.status(429).json({ 
          error: 'AI Usage Limit Exceeded. Please try again later.',
          is_food: false 
        });
      }

      // For other errors, DO NOT default to isFood=true
      return res.status(503).json({ 
        error: 'AI Service Unavailable. Please try again.',
        details: e.message,
        is_food: false
      });
    }

    // If not food, return early with warning
    if (!isFood) {
      return res.json({
        dishId: null,
        nameTh,
        nameEn,
        portionG: 0,
        nutrition: {
          energyKcal: 0,
          proteinG: 0,
          carbsG: 0,
          fatG: 0,
          sugarG: 0,
        },
        healthTips,
        isFood: false,
        source: 'gemini-safety',
      });
    }

    // 2) Nutrition via API Ninjas (per 100g or serving)
    let base = { calories: null, protein_g: null, carbohydrates_total_g: null, fat_total_g: null, sugar_g: null, serving_size_g: 100 };
    let source = 'gemini';
    const parseNum = (v, def = null) => {
      if (typeof v === 'number') return v;
      if (typeof v === 'string') {
        const s = v.trim();
        if (/^\d+(\.\d+)?$/.test(s)) return Number(s);
        return def; // e.g., "Only available for premium subscribers."
      }
      return def;
    };
    if (nameEn && NINJAS_API_KEY) {
      try {
        const resp = await axios.get('https://api.api-ninjas.com/v1/nutrition', {
          params: { query: nameEn },
          headers: { 'X-Api-Key': NINJAS_API_KEY },
          timeout: 8000,
        });
        const items = Array.isArray(resp.data) ? resp.data : [];
        const item = items[0] || {};
        base = {
          calories: parseNum(item.calories),
          protein_g: parseNum(item.protein_g),
          carbohydrates_total_g: parseNum(item.carbohydrates_total_g, 0),
          fat_total_g: parseNum(item.fat_total_g, 0),
          sugar_g: parseNum(item.sugar_g, 0),
          serving_size_g: parseNum(item.serving_size_g, 100) ?? 100,
        };
        source = 'gemini+ninjas';
      } catch (_) {
        // keep source as 'gemini'
      }
    }

    // 2b) Fallback to USDA FDC when Ninjas hides calories/protein
    if ((base.calories == null || base.protein_g == null)) {
      try {
        const q = nameEn || nameTh || nameHint || 'food';
        const fdcItems = await searchFdc(q);
        const pick = fdcItems.find((it) => {
          const m = it.macros || {};
          return m && (m.calories != null || m.protein != null);
        }) || fdcItems[0];
        if (pick && pick.macros) {
          const m = pick.macros;
          base.calories = (base.calories != null ? base.calories : parseNum(m.calories, 0));
          base.protein_g = (base.protein_g != null ? base.protein_g : parseNum(m.protein, 0));
          base.carbohydrates_total_g = (base.carbohydrates_total_g != null ? base.carbohydrates_total_g : parseNum(m.carbs, 0));
          base.fat_total_g = (base.fat_total_g != null ? base.fat_total_g : parseNum(m.fat, 0));
          // USDA macros generally per 100g
          if (!base.serving_size_g || base.serving_size_g <= 0) base.serving_size_g = 100;
          source = source.includes('ninjas') ? source + '+usda' : 'gemini+usda';
        }
      } catch (_) {}
    }

    // 2c) Final fallback: ask Gemini to estimate macros when still missing
    if ((base.calories == null || base.protein_g == null) && GEMINI_API_KEY) {
      try {
        const estimatePrompt = [
          'Estimate nutrition for this dish portion. Return STRICT JSON with keys: energyKcal, proteinG, carbsG, fatG, sugarG.',
          'Use the portion_grams estimated earlier as the edible amount. If uncertain, give reasonable Thai-street-food defaults.',
        ].join('\n');
        const resp2 = await model.generateContent([
          { text: estimatePrompt },
          { inlineData: { mimeType, data: imageBase64 } },
        ]);
        const txt2 = await resp2.response.text();
        const est = safeJsonFromText(txt2) || {};
        const eCal = parseNum(est.energyKcal);
        const eProt = parseNum(est.proteinG);
        const eCarb = parseNum(est.carbsG);
        const eFat = parseNum(est.fatG);
        const eSugar = parseNum(est.sugarG);
        if (base.calories == null && eCal != null) base.calories = eCal;
        if (base.protein_g == null && eProt != null) base.protein_g = eProt;
        if (base.carbohydrates_total_g == null && eCarb != null) base.carbohydrates_total_g = eCarb ?? base.carbohydrates_total_g;
        if (base.fat_total_g == null && eFat != null) base.fat_total_g = eFat ?? base.fat_total_g;
        if (base.sugar_g == null && eSugar != null) base.sugar_g = eSugar ?? base.sugar_g;
        // These estimates are per portion; set serving accordingly
        base.serving_size_g = portionG;
        source = source + '+gemini-estimate';
      } catch (_) {}
    }

    const serving = Number(base.serving_size_g || 100) > 0 ? Number(base.serving_size_g || 100) : 100;
    const scale = portionG / serving;
    const nutrition = {
      energyKcal: round2(Number(base.calories ?? 0) * scale),
      proteinG: round2(Number(base.protein_g ?? 0) * scale),
      carbsG: round2(Number(base.carbohydrates_total_g ?? 0) * scale),
      fatG: round2(Number(base.fat_total_g ?? 0) * scale),
      sugarG: round2(Number(base.sugar_g ?? 0) * scale),
    };

    // 3) No longer saving to DB as per user request
    const dishId = null; 

    return res.json({
      dishId,
      nameTh,
      nameEn,
      portionG,
      nutrition,
      healthTips,
      source,
    });
  } catch (e) {
    return res.status(500).json({ error: e.message || String(e) });
  }
});

function basicHealthReply(q) {
  const intro = 'นี่คือคำแนะนำสุขภาพเบื้องต้น (ไม่ได้แทนที่คำปรึกษาแพทย์):';
  const base = [
    'ดื่มน้ำ 6–8 แก้ว/วัน และลดน้ำหวาน ชาไข่มุก',
    'เน้นผักผลไม้หลากสี ≥ 400 กรัม/วัน',
    'โปรตีนไม่ติดมัน: อกไก่ เต้าหู้ ไข่ ปลา',
    'คาร์บเชิงซ้อน: ข้าวกล้อง ธัญพืช เผือก มัน',
    'ไขมันดี: อะโวคาโด ถั่ว น้ำมันมะกอก (หลีกเลี่ยงทอด)',
    'เดินเร็ว/ออกกำลัง 150 นาที/สัปดาห์',
  ];
  const diabetes = [
    'แบ่งอาหารเป็นมื้อเล็ก ๆ และสม่ำเสมอ เพื่อลดสวิงน้ำตาล',
    'หลีกเลี่ยงน้ำตาลง่าย ขนมหวาน น้ำผลไม้คั้น',
    'เลือกข้าวกล้อง โฮลวีต และเพิ่มใยอาหาร',
    'ตรวจน้ำตาลตามแพทย์แนะนำ และพกของว่างปลอดภัย (อัลมอนด์/โยเกิร์ตไม่หวาน)',
  ];
  const sampleMenu = [
    'เช้า: โจ๊กข้าวกล้อง + ไก่สับ + เห็ด + ไข่ต้ม',
    'กลางวัน: ข้าวกล้อง + ผัดกะเพราอกไก่ไม่หวาน เพิ่มผักลวก',
    'เย็น: สลัดผัก + ปลาอบสมุนไพร + มันเทศนึ่งเล็กน้อย',
    'ของว่าง: ถั่วหนึ่งกำมือ / โยเกิร์ตไขมันต่ำ / ผลไม้ไม่หวานจัด',
  ];
  const msg = [intro, '', 'หลักทั่วไป:', ...base, '', 'ตัวอย่างเมนูหนึ่งวัน:', ...sampleMenu];
  if (/เบาหวาน|น้ำตาล|diabetes/i.test(q)) {
    msg.push('', 'โฟกัสสำหรับผู้เสี่ยง/เป็นเบาหวาน:', ...diabetes);
  }
  msg.push('', 'ถ้ามีข้อมูลเพิ่ม เช่น อายุ น้ำหนัก ยา/โรคประจำตัว แจ้งได้ครับ จะปรับแผนให้เฉพาะบุคคลมากขึ้น');
  return msg.join('\n- ');
}

module.exports = router;

// ---- Helpers to fetch and build food advice ----
const USDA_API_KEY = process.env.USDA_API_KEY || process.env.API_KEY || '';
// OFF disabled: Open Food Facts is no longer used
const FDC_SEARCH = 'https://api.nal.usda.gov/fdc/v1/foods/search';

function getJson(url, headers = {}) {
  return new Promise((resolve, reject) => {
    const req = https.request(url, { method: 'GET', headers }, (res) => {
      let data = '';
      res.on('data', (chunk) => (data += chunk));
      res.on('end', () => {
        try {
          resolve(JSON.parse(data));
        } catch (err) {
          reject(err);
        }
      });
    });
    req.on('error', reject);
    req.end();
  });
}

function normFromFdc(food) {
  const ln = food.labelNutrients || {};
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
    source: 'fdc',
  };
}

function normFromOff(p) {
  const n = p.nutriments || {};
  const kcal = n['energy-kcal_100g'] ?? n.energy_value ?? null;
  return {
    id: `off:${p.code || p.id || p._id}`,
    name: p.product_name || '',
    brand: p.brands || '',
    macros: {
      calories: kcal,
      protein: n['proteins_100g'] ?? null,
      carbs: n['carbohydrates_100g'] ?? null,
      fat: n['fat_100g'] ?? null,
    },
    ingredients: p.ingredients_text || '',
    imageUrl: p.image_front_url || '',
    source: 'openfoodfacts',
  };
}

async function searchFdc(query) {
  if (!USDA_API_KEY) return [];
  const url = new URL(FDC_SEARCH);
  url.searchParams.set('query', query);
  url.searchParams.set('pageSize', '5');
  url.searchParams.set('dataType', 'Survey (FNDDS),SR Legacy,Branded');
  url.searchParams.set('api_key', USDA_API_KEY);
  const j = await getJson(url);
  const foods = Array.isArray(j.foods) ? j.foods : [];
  return foods.map(normFromFdc);
}

async function searchOff(query, lang = 'th') {
  // OFF disabled: return empty list to avoid packaged product noise
  return [];
}

async function buildFoodAdvice(query) {
  const q = String(query || '').trim();
  if (!q) return '';
  try {
    const [fdc] = await Promise.all([
      searchFdc(q),
    ]);
    const merged = [...fdc];
    if (!merged.length) return '';
    const top = merged.slice(0, 5);
    const lines = top.map((it, i) => {
      const m = it.macros || {};
      const macroText = [
        (m.calories != null ? `${m.calories} kcal` : null),
        (m.protein != null ? `โปรตีน ${m.protein}g` : null),
        (m.carbs != null ? `คาร์บ ${m.carbs}g` : null),
        (m.fat != null ? `ไขมัน ${m.fat}g` : null),
      ].filter(Boolean).join(' | ');
      const src = it.source === 'fdc' ? 'USDA' : 'Generic';
      return `${i + 1}. ${it.name}${it.brand ? ' (' + it.brand + ')' : ''}${macroText ? ' — ' + macroText : ''} [${src}]`;
    });
    return lines.join('\n');
  } catch (e) {
    return '';
  }
}

// --- small helpers ---
function safeJsonFromText(text) {
  try {
    const m = String(text || '').match(/\{[\s\S]*\}/);
    if (!m) return null;
    return JSON.parse(m[0]);
  } catch (_) {
    return null;
  }
}

function round2(n) {
  const x = Number(n || 0);
  return Math.round(x * 100) / 100;
}

// ---- Diabetes scoring + recipe mapping ----
function clamp01(x) { return Math.max(0, Math.min(1, Number(x) || 0)); }

function computeDiabetesScore(macros = {}) {
  const cal = Number(macros.calories ?? macros.energy_kcal ?? 0) || 0;
  const prot = Number(macros.protein ?? macros.protein_g ?? 0) || 0;
  const carb = Number(macros.carbs ?? macros.carb_g ?? 0) || 0;
  const fat = Number(macros.fat ?? macros.fat_g ?? 0) || 0;
  const calScore = clamp01(1 - cal / 600);     // prefer ≤ 600 kcal per item/100g
  const carbScore = clamp01(1 - carb / 80);    // prefer ≤ 80g carbs
  const fatScore = clamp01(1 - fat / 35);      // prefer ≤ 35g fat
  const proteinScore = clamp01(Math.min(prot / 40, 1)); // up to ~40g protein is good
  const score = (0.4 * carbScore) + (0.3 * calScore) + (0.2 * fatScore) + (0.1 * proteinScore);
  return clamp01(score);
}

function diabetesLabel(score) {
  if (score >= 0.75) return 'เหมาะกับผู้หลีกเลี่ยงเบาหวาน';
  if (score >= 0.5) return 'พอเหมาะ (ควบคุมปริมาณ)';
  return 'ควรระวัง/หลีกเลี่ยง';
}

function tagsFor(macros, score) {
  const t = [];
  const cal = Number(macros.calories ?? macros.energy_kcal ?? 0) || 0;
  const prot = Number(macros.protein ?? macros.protein_g ?? 0) || 0;
  const carb = Number(macros.carbs ?? macros.carb_g ?? 0) || 0;
  const fat = Number(macros.fat ?? macros.fat_g ?? 0) || 0;
  if (carb <= 30) t.push('LowCarb');
  if (prot >= 20) t.push('HighProtein');
  if (fat <= 15) t.push('LowFat');
  if (cal <= 300) t.push('LowCalorie');
  if (score >= 0.75) t.push('DiabetesFriendly');
  return t;
}

function toRecipe(it) {
  const m = it.macros || {};
  const score = computeDiabetesScore(m);
  const nutrition = {
    energy_kcal: Number(m.calories ?? 0) || null,
    protein_g: Number(m.protein ?? 0) || null,
    carb_g: Number(m.carbs ?? 0) || null,
    fat_g: Number(m.fat ?? 0) || null,
  };
  return {
    title_en: it.name || '',
    title_th: it.name || '',
    image_url: it.imageUrl || '',
    ingredients: it.ingredients || '',
    nutrition,
    diabetes_score: Number(score),
    diabetes_label: diabetesLabel(score),
    tags: tagsFor(nutrition, score),
  };
}