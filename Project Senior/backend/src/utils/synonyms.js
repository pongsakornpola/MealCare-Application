
// English → Thai basic map for common generic foods
function englishToThai(name) {
  const s = String(name || '').trim().toLowerCase();
  if (!s) return '';
  const map = {
    'banana': 'กล้วย',
    'rice, cooked': 'ข้าวสุก',
    'brown rice, cooked': 'ข้าวกล้องสุก',
    'sticky rice, cooked': 'ข้าวเหนียวสุก',
    'chicken breast, roasted': 'อกไก่ย่าง',
    'pork, lean, roasted': 'หมูย่าง (ไม่ติดมัน)',
    'beef, lean, grilled': 'เนื้อย่าง (ไม่ติดมัน)',
    'tilapia, raw': 'ปลาทิลาเปียสด',
    'salmon, raw': 'ปลาแซลมอนสด',
    'egg, boiled': 'ไข่ต้ม',
    'oatmeal': 'โอ๊ตมีล',
    'quinoa, cooked': 'ควินัวสุก',
    'tofu': 'เต้าหู้',
    'broccoli, raw': 'บรอกโคลีสด',
    'tomato': 'มะเขือเทศ',
    'cucumber': 'แตงกวา',
    'lettuce': 'ผักกาดหอม',
    'spinach, raw': 'ผักโขมสด',
    'carrot': 'แครอท',
    'avocado': 'อะโวคาโด',
    'orange': 'ส้ม',
    'apple': 'แอปเปิล',
    'greek yogurt, plain': 'โยเกิร์ตกรีก รสธรรมดา',
    'yogurt, plain': 'โยเกิร์ต รสธรรมดา',
    'milk, low-fat (1%)': 'นมไขมันต่ำ (1%)',
  };
  return map[s] || '';
}

// Simple Thai→English synonym mapping for common foods
function thaiToEnglishSynonyms(query) {
  const t = String(query || '').trim();
  // If no Thai chars, maybe it's already English or Transliterated?
  // But this function is specifically for Thai -> English synonyms.
  // We can also support English -> Thai if needed, but the main issue is Thai search on English DB.
  
  const map = {
    // Grains / staples
    'ข้าว': ['rice'],
    'ข้าวกล้อง': ['brown rice'],
    'ข้าวเหนียว': ['sticky rice'],
    'ควินัว': ['quinoa'],
    'โอ๊ต': ['oatmeal'],
    'ข้าวโอ๊ต': ['oatmeal'],

    // Proteins
    'ไก่': ['chicken'],
    'อกไก่': ['chicken breast'],
    'หมู': ['pork'],
    'เนื้อ': ['beef'],
    'ปลา': ['fish', 'salmon', 'tilapia'],
    'ปลาแซลมอน': ['salmon'],
    'ปลาทิลาเปีย': ['tilapia'],
    'ไข่': ['egg'],
    'เต้าหู้': ['tofu'],
    'โยเกิร์ต': ['yogurt'],
    'โยเกิร์ตกรีก': ['greek yogurt'],
    'นมไขมันต่ำ': ['low-fat milk'],
    'นม': ['milk'],
    'นมถั่วเหลือง': ['soy milk'],

    // Fruits
    'กล้วย': ['banana'],
    'แอปเปิ้ล': ['apple'],
    'มะม่วง': ['mango'],
    'มะละกอ': ['papaya'],
    'ส้ม': ['orange'],
    'แตงโม': ['watermelon'],
    'อะโวคาโด': ['avocado'],

    // Vegetables
    'บรอกโคลี': ['broccoli'],
    'ผักโขม': ['spinach'],
    'แครอท': ['carrot'],
    'กะหล่ำปลี': ['cabbage'],
    'ดอกกะหล่ำ': ['cauliflower'],
    'มะเขือเทศ': ['tomato'],
    'แตงกวา': ['cucumber'],
    'ฟักทอง': ['pumpkin'],
    'มันเทศ': ['sweet potato'],
    'มะเขือ': ['eggplant'],
    'กระเทียม': ['garlic'],
    'หัวหอม': ['onion'],
    'ขิง': ['ginger'],

    // Thai dishes
    'ผัดไทย': ['pad thai'],
    'ต้มยำ': ['tom yum', 'tom yum soup'],
    'แกงเขียวหวาน': ['green curry'],
    'แกงพะแนง': ['panang curry'],
    'แกงมัสมั่น': ['massaman curry'],
    'ผัดกะเพรา': ['pad kra pao', 'kaprao', 'holy basil'],
    'กะเพรา': ['pad kra pao', 'kaprao', 'holy basil', 'basil'],
    'กระเพรา': ['pad kra pao', 'kaprao', 'holy basil', 'basil'], // Common misspelling
    'ข้าวผัด': ['fried rice'],
    'ส้มตำ': ['som tam', 'papaya salad'],
    'ข้าวมันไก่': ['khao man gai'],
    'ข้าวซอย': ['khao soi'],
    'ก๋วยเตี๋ยวเรือ': ['boat noodles'],
    'หมูปิ้ง': ['moo ping'],
    'สะเต๊ะไก่': ['satay chicken', 'chicken satay'],
    'ลาบหมู': ['larb pork', 'larb'],
    'น้ำตกเนื้อ': ['nam tok beef', 'nam tok'],
    'ผัดผักบุ้งไฟแดง': ['stir-fried morning glory', 'morning glory'],
    'ไข่เจียว': ['thai omelet', 'omelet'],
    'ข้าวเหนียวมะม่วง': ['mango sticky rice'],
    'ต้มข่าไก่': ['tom kha gai'],

    // Western / fast-food style
    'แฮมเบอร์เกอร์': ['hamburger', 'burger'],
    'เบอร์เกอร์': ['burger'],
    'ชีสเบอร์เกอร์': ['cheeseburger'],
    'เบอร์เกอร์ไก่': ['chicken burger'],

    // Fruits (Thai names → English)
    'สับปะรด': ['pineapple'],
    'องุ่น': ['grapes', 'red grapes'],
    'สตรอว์เบอร์รี่': ['strawberries'],
    'บลูเบอร์รี่': ['blueberries'],
  };

  // Direct lookup
  if (map[t]) return map[t];

  // Fuzzy or partial match?
  // For now, return empty or try to find if query contains keys?
  // If query is "ข้าวกะเพราไก่ไข่ดาว" (Rice Basil Chicken Fried Egg)
  // We might want to split and map?
  // But complex NLP is hard.
  
  // Try to find if the query *contains* any key?
  // e.g. "กะเพรา" is in "ผัดกะเพรา" -> No, "ผัดกะเพรา" is the key.
  // We want: if query "กะเพราไก่" contains "กะเพรา", return synonyms for "กะเพรา".
  
  let synonyms = [];
  Object.keys(map).forEach(key => {
    if (t.includes(key)) {
      synonyms = synonyms.concat(map[key]);
    }
  });
  
  return [...new Set(synonyms)];
}

module.exports = {
  englishToThai,
  thaiToEnglishSynonyms,
};
