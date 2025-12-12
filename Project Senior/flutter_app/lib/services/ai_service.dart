import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';

class AIService {
  // ==================================================
  // 🔑 ใส่ API KEY ของคุณตรงนี้ (ห้ามลืม!)
  // ==================================================
  static const _geminiKey =
      'AIzaSyBgjG3tDGK18Q_5YWVMZEEDfwTYD_--wtk'; // ใส่ Gemini Key
  static const _ninjasKey =
      'ibn8QNFrkMHoolCBzzY7Ew==QeExw9ZwEgBvmfhi'; // ใส่ API Ninjas Key
  // Optional image providers (set via --dart-define)
  static const _pixabayKey = String.fromEnvironment(
    'PIXABAY_API_KEY',
    defaultValue: '',
  );
  static const _pexelsKey = String.fromEnvironment(
    'PEXELS_API_KEY',
    defaultValue: '',
  );

  // ฟังก์ชันหลักที่หน้า UI (Create Dish) จะเรียกใช้
  // คืนค่าเป็น Map ที่มี Key: caption, calories, protein, carbs, fat (ทั้งหมดเป็น String)
  Future<Map<String, String>> generateMagicPost(String menuName) async {
    try {
      // 1. แปลไทย -> อังกฤษ (เพื่อเอาไปค้น API)
      final engName = await _translateThaiToEnglish(menuName);

      // 2. ดึงข้อมูลโภชนาการ (API Ninja)
      // เราประกาศตัวแปร nutrition รอไว้รับค่า (ไม่ว่าจาก Ninja หรือ Gemini)
      Map<String, int> nutrition;
      final ninjaData = await _fetchNutritionFromNinja(engName);
      nutrition = ninjaData ?? await _estimateNutritionWithGemini(menuName);

      // ถ้าค่าที่ได้ยังว่าง/ศูนย์ ให้ใช้ Heuristic เติมให้เสมอ
      nutrition = _fillWithHeuristicIfEmpty(menuName, nutrition);

      // 4. ให้ Gemini เขียน Caption ภาษาไทย โดยอิงจากข้อมูลที่ได้
      final caption = await _generateThaiCaption(menuName, engName, nutrition);

      // 5. ส่งค่ากลับ (แปลงเป็น String ให้หมด เพื่อใส่ใน TextField)
      return {
        'caption': caption,
        'calories': (nutrition['calories'] ?? 0).toString(),
        'protein': (nutrition['protein'] ?? 0).toString(),
        'carbs': (nutrition['carbs'] ?? 0).toString(),
        'fat': (nutrition['fat'] ?? 0).toString(),
      };
    } catch (e) {
      // กรณี Error จริงๆ ให้คืนค่าว่างๆ ไปกันแอปเด้ง
      return {
        'caption': 'เกิดข้อผิดพลาด: $e',
        'calories': '0',
        'protein': '0',
        'carbs': '0',
        'fat': '0',
      };
    }
  }

  // New Method: Get Personalized Health Tip
  Future<String> getHealthTip(Map<String, dynamic> profile) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _geminiKey,
      );

      final weight = profile['weight'] ?? 'unknown';
      final height = profile['height'] ?? 'unknown';
      final age = profile['age'] ?? 'unknown';
      final bmi = profile['bmi'] ?? 'unknown';
      final tdee = profile['tdee'] ?? 'unknown';

      final prompt = '''
        You are a friendly nutritionist AI. 
        Generate a SHORT, personalized, and encouraging health tip (max 2 sentences) in Thai language for a user with the following profile:
        Weight: $weight kg
        Height: $height cm
        Age: $age years
        BMI: $bmi
        TDEE: $tdee calories/day

        Focus on actionable advice like "Try to walk 10 mins", "Drink more water", or specific dietary advice based on their BMI (e.g., if high BMI, suggest reducing sugar; if low, suggest more protein).
        Keep it warm and friendly. Do not use markdown.
      ''';

      final res = await model.generateContent([Content.text(prompt)]);
      return res.text?.trim() ??
          'ดูแลสุขภาพด้วยการทานอาหารให้ครบ 5 หมู่และออกกำลังกายสม่ำเสมอนะคะ';
    } catch (e) {
      return 'พักผ่อนให้เพียงพอและดื่มน้ำเยอะๆ เพื่อสุขภาพที่ดีนะคะ';
    }
  }

  // ----------------------------------------------------------
  // Helper Functions (ฟังก์ชันย่อยทำงานเบื้องหลัง)
  // ----------------------------------------------------------

  // ฟังก์ชัน 1: แปลภาษา
  Future<String> _translateThaiToEnglish(String thaiName) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _geminiKey,
      );
      final prompt =
          'Translate this Thai dish name to a simple English keyword (A-Z only). Input: "$thaiName"';
      final res = await model.generateContent([Content.text(prompt)]);
      // ล้างอักขระพิเศษออก เอาแค่ตัวหนังสือภาษาอังกฤษ
      return res.text?.replaceAll(RegExp(r'[^a-zA-Z\s]'), '').trim() ?? 'food';
    } catch (_) {
      return 'food'; // กันตาย
    }
  }

  // ฟังก์ชัน 2: ดึงจาก API Ninjas
  Future<Map<String, int>?> _fetchNutritionFromNinja(String engName) async {
    try {
      final uri = Uri.parse(
        'https://api.api-ninjas.com/v1/nutrition?query=$engName',
      );
      final resp = await http.get(uri, headers: {'X-Api-Key': _ninjasKey});

      if (resp.statusCode == 200) {
        final List data = jsonDecode(resp.body);
        if (data.isNotEmpty) {
          final item = data[0];
          // Normalize keys to: calories, protein, carbs, fat (int)
          int _toInt(dynamic v) {
            if (v == null) return 0;
            if (v is int) return v;
            if (v is double) return v.round();
            final parsed = int.tryParse(v.toString().split('.')[0]);
            return parsed ?? 0;
          }

          return {
            'calories': _toInt(item['calories']),
            'protein': _toInt(item['protein_g']),
            'carbs': _toInt(item['carbohydrates_total_g']),
            'fat': _toInt(item['fat_total_g']),
          };
        }
      }
    } catch (_) {
      // เงียบไว้ ถ้า Error เดี๋ยวไปใช้ Fallback แทน
    }
    return null; // ส่ง null กลับไปบอกว่า "หาไม่เจอ"
  }

  // ฟังก์ชัน 3: ให้ Gemini เดาค่าโภชนาการ (Fallback)
  Future<Map<String, int>> _estimateNutritionWithGemini(String menuName) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _geminiKey,
      );
      final prompt =
          "Task: Estimate nutrition for '$menuName'.\nOutput: JSON only. Keys: calories, protein, carbs, fat. Values: Integers only. No markdown.";

      final res = await model.generateContent([Content.text(prompt)]);
      String text = res.text ?? '{}';
      text = text.replaceAll('```json', '').replaceAll('```', '').trim();
      final raw = jsonDecode(text) as Map<String, dynamic>;
      int _toInt(dynamic v) {
        if (v == null) return 0;
        if (v is int) return v;
        if (v is double) return v.round();
        final parsed = int.tryParse(v.toString().split('.')[0]);
        return parsed ?? 0;
      }

      return {
        'calories': _toInt(raw['calories']),
        'protein': _toInt(raw['protein']),
        'carbs': _toInt(raw['carbs']),
        'fat': _toInt(raw['fat']),
      };
    } catch (_) {
      // ถ้า Gemini ก็เดาไม่ได้ ให้คืนค่า 0
      return {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
    }
  }

  // ฟังก์ชัน 4: เขียน Caption
  Future<String> _generateThaiCaption(
    String thai,
    String eng,
    Map<String, int> nut,
  ) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _geminiKey,
      );
      final prompt = """
      Write a short, engaging Social Media Caption (Thai language) for the menu: '$thai' ($eng).
      
      Nutrition Data:
      - Cal: ${nut['calories']}
      - Protein: ${nut['protein']}g
      - Carbs: ${nut['carbs']}g
      - Fat: ${nut['fat']}g
      
      Style: Friendly, Health-conscious, Use Emoji.
      Include hashtags at the end.
      """;

      final res = await model.generateContent([Content.text(prompt)]);
      return res.text ?? 'เมนูเพื่อสุขภาพ อร่อยดีมีประโยชน์!';
    } catch (_) {
      return 'เมนูแนำ! อร่อยและดีต่อสุขภาพ #HealthyFood';
    }
  }

  // ฟังก์ชัน 5: เติมค่าด้วย Heuristic ถ้าเป็นศูนย์/ว่าง
  Map<String, int> _fillWithHeuristicIfEmpty(
    String name,
    Map<String, int> src,
  ) {
    int getOrZero(String k) => src[k] ?? 0;
    final sum =
        getOrZero('calories') +
        getOrZero('protein') +
        getOrZero('carbs') +
        getOrZero('fat');
    final guess = _heuristicEstimate(name);
    if (sum == 0) return guess;
    return {
      'calories':
          getOrZero('calories') == 0
              ? guess['calories']!
              : getOrZero('calories'),
      'protein':
          getOrZero('protein') == 0 ? guess['protein']! : getOrZero('protein'),
      'carbs': getOrZero('carbs') == 0 ? guess['carbs']! : getOrZero('carbs'),
      'fat': getOrZero('fat') == 0 ? guess['fat']! : getOrZero('fat'),
    };
  }

  // ฟังก์ชัน 6: ประเมินโภชนาการแบบง่ายตามประเภทเมนู (ไม่มี AI)
  Map<String, int> _heuristicEstimate(String name) {
    final n = name.toLowerCase();
    bool has(List<String> kws) => kws.any((k) => n.contains(k));

    if (has(['ทอด', 'ทอด', 'deep fry', 'fried'])) {
      return {'calories': 650, 'protein': 22, 'carbs': 55, 'fat': 30};
    }
    if (has(['ผัด', 'stir-fry'])) {
      return {'calories': 550, 'protein': 25, 'carbs': 60, 'fat': 20};
    }
    if (has(['แกง', 'curry'])) {
      return {'calories': 450, 'protein': 20, 'carbs': 40, 'fat': 18};
    }
    if (has(['ต้ม', 'ซุป', 'soup'])) {
      return {'calories': 250, 'protein': 15, 'carbs': 20, 'fat': 8};
    }
    if (has(['ยำ', 'ส้มตำ'])) {
      return {'calories': 300, 'protein': 20, 'carbs': 25, 'fat': 10};
    }
    if (has(['สลัด', 'salad'])) {
      return {'calories': 220, 'protein': 10, 'carbs': 15, 'fat': 12};
    }
    if (has(['ก๋วยเตี๋ยว', 'เส้น', 'noodle'])) {
      return {'calories': 450, 'protein': 18, 'carbs': 60, 'fat': 12};
    }
    if (has(['ข้าว', 'rice'])) {
      return {'calories': 550, 'protein': 20, 'carbs': 75, 'fat': 15};
    }
    if (has(['ผลไม้', 'fruit'])) {
      return {'calories': 120, 'protein': 2, 'carbs': 30, 'fat': 1};
    }
    if (has(['ขนม', 'หวาน', 'เค้ก', 'ไอศกรีม', 'dessert'])) {
      return {'calories': 500, 'protein': 6, 'carbs': 70, 'fat': 20};
    }
    // ค่าเริ่มต้นทั่วไป
    return {'calories': 450, 'protein': 20, 'carbs': 55, 'fat': 15};
  }

  // ----------------------------------------------------------
  // Image helpers: ค้นหารูปตามคีย์เวิร์ด (Pixabay/Pexels/Unsplash)
  // ----------------------------------------------------------
  Future<String> fetchImageUrlForMenu(String thaiName) async {
    String query;
    try {
      final eng = await _translateThaiToEnglish(thaiName);
      query = (eng.isNotEmpty) ? eng : thaiName;
    } catch (_) {
      query = thaiName;
    }
    final pix = await _fetchFromPixabay(query);
    if (pix != null) return pix;
    final pex = await _fetchFromPexels(query);
    if (pex != null) return pex;
    final sig = DateTime.now().millisecondsSinceEpoch;
    return 'https://source.unsplash.com/featured/?${Uri.encodeComponent(query)}&sig=$sig';
  }

  Future<String?> _fetchFromPixabay(String query) async {
    if (_pixabayKey.isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://pixabay.com/api/?key=$_pixabayKey&q=${Uri.encodeComponent(query)}&image_type=photo&per_page=3',
      );
      final resp = await http.get(uri);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final hits = (data['hits'] as List?) ?? [];
        if (hits.isNotEmpty) {
          final h = hits.first as Map<String, dynamic>;
          return (h['largeImageURL'] ?? h['webformatURL']) as String?;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _fetchFromPexels(String query) async {
    if (_pexelsKey.isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://api.pexels.com/v1/search?query=${Uri.encodeComponent(query)}&per_page=1',
      );
      final resp = await http.get(uri, headers: {'Authorization': _pexelsKey});
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final photos = (data['photos'] as List?) ?? [];
        if (photos.isNotEmpty) {
          final p = photos.first as Map<String, dynamic>;
          final src = (p['src'] as Map<String, dynamic>?);
          return (src?['large'] ?? src?['medium'] ?? src?['original'])
              as String?;
        }
      }
    } catch (_) {}
    return null;
  }
}

extension AIServiceRecipe on AIService {
  Future<String> generateThaiRecipeText(String menuName) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: AIService._geminiKey,
      );
      final prompt = """
      สร้างสูตรอาหารภาษาไทยสำหรับเมนู: "$menuName"
      รูปแบบที่ต้องการ:
      - ชื่อเมนู
      - ส่วนผสม (รายการ)
      - วิธีทำ (ขั้นตอนสั้นๆ 4-6 ขั้นตอน)
      - เคล็ดลับเพื่อสุขภาพ (1-2 ข้อ)
      กรุณาเขียนให้กระชับ อ่านง่าย และไม่มี Markdown code block
      """;
      final res = await model.generateContent([Content.text(prompt)]);
      return res.text ?? 'สูตร: $menuName\nส่วนผสม: ...\nวิธีทำ: ...';
    } catch (_) {
      return 'สูตร: $menuName\nส่วนผสม: ...\nวิธีทำ: ...';
    }
  }
}
