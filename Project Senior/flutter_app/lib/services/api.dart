import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform, kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Dynamic baseUrl: web uses localhost, Android emulator uses 10.0.2.2
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:5000';
    // หากรันบนเครื่องจริง (Real Device) ต้องใช้ IP ของเครื่องคอมพิวเตอร์ (เช่น 192.168.1.127)
    // หากรันบน Emulator ใช้ 10.0.2.2 ได้ แต่ต้องเช็ค Port ให้ตรงกับ Backend (.env PORT=5000)
    if (defaultTargetPlatform == TargetPlatform.android) {
      // return 'http://10.0.2.2:5000'; // สำหรับ Android Emulator
      return 'http://192.168.1.127:5000'; // สำหรับเครื่องจริง (APK) เชื่อมต่อ WiFi วงเดียวกัน
    }
    return 'http://localhost:5000';
  }

  static const Duration _localTimeout = Duration(seconds: 5);
  static const Duration _externalTimeout = Duration(seconds: 25);

  // Auth helpers
  static Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/register');
    final body = jsonEncode({
      'name': name,
      'email': email,
      'password': password,
    });
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          _localTimeout,
          onTimeout: () => http.Response('{"error":"timeout"}', 599),
        );
    return res.statusCode == 201;
  }

  static Future<AuthResult?> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/login');
    final body = jsonEncode({'email': email, 'password': password});
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          _localTimeout,
          onTimeout: () => http.Response('{"error":"timeout"}', 599),
        );
    if (res.statusCode != 200) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final token = (data['token'] as String?) ?? '';
    final user = (data['user'] as Map<String, dynamic>?) ?? const {};
    if (token.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString('user_email', (user['email']?.toString() ?? ''));
    await prefs.setString('user_name', (user['name']?.toString() ?? ''));
    await prefs.setInt('user_id', ((user['id'] as num?)?.toInt() ?? -1));
    await prefs.setString('user_role', (user['role']?.toString() ?? 'user'));
    return AuthResult(token: token, user: UserInfo.fromJson(user));
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Future<bool> saveHealthProfile(Map<String, dynamic> data) async {
    final token = await getToken();
    if (token == null) return false;
    final uri = Uri.parse('$baseUrl/api/user/health-profile');
    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    );
    return res.statusCode == 200;
  }

  static Future<List<Map<String, dynamic>>> getRecommendations() async {
    final token = await getToken();
    if (token == null) return [];
    final uri = Uri.parse('$baseUrl/api/user/recommendations');
    try {
      final res = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(_externalTimeout);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['recommendations'] != null) {
          return List<Map<String, dynamic>>.from(data['recommendations']);
        }
      }
    } catch (e) {
      if (kDebugMode) print('Error fetching recommendations: $e');
    }
    return [];
  }

  static Future<Map<String, dynamic>?> getHealthProfile() async {
    final token = await getToken();
    if (token == null) return null;
    final uri = Uri.parse('$baseUrl/api/user/health-profile');
    final res = await http.get(
      uri,
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 200) {
      final body = jsonDecode(res.body);
      return body['profile'];
    }
    return null;
  }

  static Future<AuthResult?> adminLogin({required String code}) async {
    final uri = Uri.parse('$baseUrl/api/auth/admin-login');
    final body = jsonEncode({'code': code});
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          _localTimeout,
          onTimeout: () => http.Response('{"error":"timeout"}', 599),
        );
    if (res.statusCode != 200) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final token = (data['token'] as String?) ?? '';
    final user = (data['user'] as Map<String, dynamic>?) ?? const {};
    if (token.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString(
      'user_email',
      (user['email']?.toString() ?? 'admin@local'),
    );
    await prefs.setString(
      'user_name',
      (user['name']?.toString() ?? 'Administrator'),
    );
    await prefs.setInt('user_id', ((user['id'] as num?)?.toInt() ?? -1));
    await prefs.setString('user_role', 'admin');
    return AuthResult(
      token: token,
      user: UserInfo.fromJson({...user, 'role': 'admin'}),
    );
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_email');
    await prefs.remove('user_name');
  }

  static Future<String?> currentToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  // Quick role helpers without network call
  static Future<String> currentRole() async {
    final prefs = await SharedPreferences.getInstance();
    final role = (prefs.getString('user_role') ?? 'user').toLowerCase();
    return role;
  }

  static Future<bool> isAdmin() async {
    final role = await currentRole();
    return role == 'admin';
  }

  static Future<bool> checkEmailRegistered(String email) async {
    final uri = Uri.parse(
      '$baseUrl/api/auth/exists',
    ).replace(queryParameters: {'email': email});
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(
          _localTimeout,
          onTimeout: () => http.Response('{"exists":false}', 599),
        );
    if (res.statusCode != 200) return false;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['exists'] as bool?) ?? false;
  }

  static Future<UserInfo?> me() async {
    final token = await currentToken();
    if (token == null || token.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/api/auth/me');
    final res = await http
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(_localTimeout, onTimeout: () => http.Response('{}', 599));
    if (res.statusCode != 200) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final Map<String, dynamic>? u = data['user'] as Map<String, dynamic>?;
    return u == null ? null : UserInfo.fromJson(u);
  }

  static Future<List<SearchItem>> searchDishes(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    // Internal-only search: query your own dishes and return unique items
    final Uri _intUri = Uri.parse(
      '$baseUrl/api/dishes/search',
    ).replace(queryParameters: {'q': q, 'menuOnly': '1'});
    try {
      final res = await http
          .get(_intUri, headers: {'Accept': 'application/json'})
          .timeout(_localTimeout, onTimeout: () => http.Response('[]', 599));
      if (res.statusCode != 200) return <SearchItem>[];
      final List<dynamic> data = jsonDecode(res.body) as List<dynamic>;
      final items =
          data
              .map((e) => SearchItem.fromJson(e as Map<String, dynamic>))
              .toList()
              .cast<SearchItem>();

      // Deduplicate by id when available, otherwise by lowercased name
      final seen = <String>{};
      final unique = <SearchItem>[];
      for (final it in items) {
        final idKey = it.id != null ? 'id:${it.id}' : null;
        final nameKey =
            it.name.trim().isNotEmpty
                ? 'name:${it.name.trim().toLowerCase()}'
                : null;
        final key = idKey ?? nameKey ?? 'idx:${unique.length}';
        if (!seen.contains(key)) {
          seen.add(key);
          unique.add(it);
        }
      }
      return unique;
    } catch (_) {
      return <SearchItem>[];
    }
  }

  static Future<List<SearchItem>> searchExternal(String query) async {
    final uri = Uri.parse(
      '$baseUrl/api/external/search',
    ).replace(queryParameters: {'q': query});
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(
          _externalTimeout,
          onTimeout: () => http.Response('{"items":[]}', 599),
        );
    if (res.statusCode != 200) {
      return [];
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> items = (data['items'] as List?) ?? const [];
    return items
        .map((e) => SearchItem.fromJson(e as Map<String, dynamic>))
        .toList()
        .cast<SearchItem>();
  }

  // List all external menus to populate the "See All" page
  static Future<List<SearchItem>> listExternalAll() async {
    final uri = Uri.parse('$baseUrl/api/external/all');
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(
          _externalTimeout,
          onTimeout: () => http.Response('{"items":[]}', 599),
        );
    if (res.statusCode != 200) return <SearchItem>[];
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> items = (data['items'] as List?) ?? const [];
    return items
        .map((e) => SearchItem.fromJson(e as Map<String, dynamic>))
        .toList()
        .cast<SearchItem>();
  }

  // AI diabetes-friendly recipe recommendations
  static Future<List<SearchItem>> searchAiRecipes(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final uri = Uri.parse('$baseUrl/api/ai/recommend');
    final body = jsonEncode({'query': q});
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          _externalTimeout,
          onTimeout: () => http.Response('{"recipes":[]}', 599),
        );
    if (res.statusCode != 200) return [];
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> recipes = (data['recipes'] as List?) ?? const [];
    // Map AI recipe -> SearchItem for consistent UI
    return recipes
        .map((e) {
          final m = (e is Map<String, dynamic>) ? e : <String, dynamic>{};
          final nutrition =
              (m['nutrition'] as Map<String, dynamic>?) ?? const {};
          final macros = {
            'calories': nutrition['energy_kcal'],
            'protein': nutrition['protein_g'],
            'carbs': nutrition['carb_g'],
            'fat': nutrition['fat_g'],
          };
          return SearchItem.fromJson({
            'id': null,
            'name':
                (m['title_th'] as String?) ?? (m['title_en'] as String?) ?? '',
            'description':
                (m['description'] as String?) ??
                (m['ingredients'] as String?) ??
                '',
            'image_url': (m['image_url'] as String?) ?? '',
            'ingredients': (m['ingredients'] as String?) ?? '',
            'tags':
                (m['tags'] as List?)
                    ?.map((x) => (x ?? '').toString())
                    .toList() ??
                const [],
            'macros': macros,
          });
        })
        .toList()
        .cast<SearchItem>();
  }

  static Future<List<SearchItem>> listDishes() async {
    final uri = Uri.parse('$baseUrl/api/dishes');
    final res = await http.get(uri, headers: {'Accept': 'application/json'});
    if (res.statusCode != 200) {
      throw Exception('List failed: ${res.statusCode}');
    }
    final List data = jsonDecode(res.body) as List;
    return data
        .map((e) => SearchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<int> createDish({
    required String name,
    String description = '',
    String imageUrl = '',
    List<String> tags = const [],
  }) async {
    final uri = Uri.parse('$baseUrl/api/dishes');
    final body = jsonEncode({
      'name': name,
      'description': description,
      'imageUrl': imageUrl,
      'tags': tags,
    });
    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: body,
    );
    if (res.statusCode != 201) {
      throw Exception('Create failed: ${res.statusCode} ${res.body}');
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['id'] as num).toInt();
  }

  static Future<bool> updateDish(
    int id, {
    String? name,
    String? description,
    String? imageUrl,
    List<String>? tags,
  }) async {
    final uri = Uri.parse('$baseUrl/api/dishes/$id');
    final body = jsonEncode({
      'name': name,
      'description': description,
      'imageUrl': imageUrl,
      'tags': tags,
    });
    final res = await http.put(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: body,
    );
    if (res.statusCode != 200) {
      throw Exception('Update failed: ${res.statusCode} ${res.body}');
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['updated'] as bool?) ?? false;
  }

  static Future<bool> deleteDish(int id) async {
    final uri = Uri.parse('$baseUrl/api/dishes/$id');
    final res = await http.delete(uri, headers: {'Accept': 'application/json'});
    if (res.statusCode != 200) {
      throw Exception('Delete failed: ${res.statusCode} ${res.body}');
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['deleted'] as bool?) ?? false;
  }

  // Dish posts APIs
  static Future<List<DishPost>> getDishPosts(int dishId) async {
    final uri = Uri.parse('$baseUrl/api/dishes/$dishId/posts');
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(_localTimeout, onTimeout: () => http.Response('[]', 599));
    if (res.statusCode != 200) return <DishPost>[];
    final List data = jsonDecode(res.body) as List;
    return data
        .map((e) => DishPost.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<int?> createDishPost(
    int dishId, {
    String title = '',
    required String content,
  }) async {
    final uri = Uri.parse('$baseUrl/api/dishes/$dishId/posts');
    final body = jsonEncode({'title': title, 'content': content});
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(_localTimeout, onTimeout: () => http.Response('{}', 599));
    if (res.statusCode != 201) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['id'] as num?)?.toInt();
  }

  // Autopost: ใช้ข้อมูลจาก External API สร้าง dish + post
  static Future<int?> autoPostFromQuery(String query, {int limit = 1}) async {
    final q = query.trim();
    if (q.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/api/ai/autopost');
    final body = jsonEncode({'query': q, 'limit': limit});
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          _externalTimeout,
          onTimeout: () => http.Response('{"dishIds":[]}', 599),
        );
    if (res.statusCode != 201 && res.statusCode != 200) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List ids = (data['dishIds'] as List?) ?? const [];
    if (ids.isEmpty) return null;
    final first = ids.first;
    return (first is num) ? first.toInt() : int.tryParse(first.toString());
  }

  // Barcode product from Open Food Facts (via backend normalization)
  static Future<BarcodeProduct?> fetchBarcodeProduct(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/api/barcode/$c');
    try {
      final res = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => http.Response('{"error":"timeout"}', 599),
          );

      if (res.statusCode == 200) {
        final Map<String, dynamic> data =
            jsonDecode(res.body) as Map<String, dynamic>;
        return BarcodeProduct.fromJson(data);
      } else if (res.statusCode == 404) {
        return null; // Product not found in DB/OpenFoodFacts
      } else {
        // 599 (Timeout) or 500 (Server Error)
        throw Exception('Connection error: ${res.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to connect: $e');
    }
  }
}

class SearchItem {
  final int? id;
  final String name;
  final String nameTh;
  final String nameEn;
  final String description;
  final String imageUrl;
  final String ingredients;
  final List<String> tags;
  final String categoryTh;
  final String categoryEn;
  final double? calories;
  final double? protein;
  final double? carbs;
  final double? fat;

  SearchItem({
    this.id,
    required this.name,
    this.nameTh = '',
    this.nameEn = '',
    required this.description,
    required this.imageUrl,
    required this.ingredients,
    required this.tags,
    this.categoryTh = '',
    this.categoryEn = '',
    this.calories,
    this.protein,
    this.carbs,
    this.fat,
  });

  factory SearchItem.fromJson(Map<String, dynamic> json) {
    // Support both internal dish schema and external normalized schema
    final rawId = json['id'];
    final id = (rawId is num) ? rawId.toInt() : null;
    final imageUrl =
        (json['image_url'] as String?) ?? (json['imageUrl'] as String?) ?? '';
    final desc = (json['description'] as String?) ?? '';
    final ingredients = (json['ingredients'] as String?) ?? '';
    final tags =
        ((json['tags'] is List)
                ? (json['tags'] as List)
                : ((json['tags'] as String?)?.split(',') ?? []))
            .map((e) => (e ?? '').toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();

    // Parse macros if available
    double? _toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      final s = v.toString();
      return double.tryParse(s);
    }

    final macros =
        (json['macros'] is Map)
            ? (json['macros'] as Map<String, dynamic>)
            : null;

    var calories = _toDouble(macros?['calories'] ?? json['calories']);
    var protein = _toDouble(macros?['protein'] ?? json['protein']);
    var carbs = _toDouble(macros?['carbs'] ?? json['carbs']);
    var fat = _toDouble(macros?['fat'] ?? json['fat']);

    // Fallback: Try to parse from description if null
    if (desc.isNotEmpty) {
      double? _extract(String pattern) {
        try {
          final reg = RegExp(pattern, caseSensitive: false);
          final match = reg.firstMatch(desc);
          if (match != null) {
            return double.tryParse(match.group(1) ?? '');
          }
        } catch (_) {}
        return null;
      }

      if (calories == null)
        calories = _extract(r'(?:แคลอรี่|Calories|Cal)\s*[:=]?\s*([\d\.]+)');
      if (protein == null)
        protein = _extract(r'(?:โปรตีน|Protein)\s*[:=]?\s*([\d\.]+)');
      if (carbs == null)
        carbs = _extract(r'(?:คาร์โบไฮเดรต|คาร์บ|Carbs?)\s*[:=]?\s*([\d\.]+)');
      if (fat == null) fat = _extract(r'(?:ไขมัน|Fat)\s*[:=]?\s*([\d\.]+)');
    }

    return SearchItem(
      id: id,
      name: (json['name'] as String?) ?? '',
      nameTh: (json['nameTh'] as String?) ?? '',
      nameEn: (json['nameEn'] as String?) ?? '',
      description: desc,
      imageUrl: imageUrl,
      ingredients: ingredients,
      tags: tags,
      categoryTh: (json['categoryTh'] as String?) ?? '',
      categoryEn: (json['categoryEn'] as String?) ?? '',
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
    );
  }
}

class BarcodeProduct {
  final String code;
  final String name;
  final String brand;
  final String imageUrl;
  final String ingredients;
  final double? calories;
  final double? protein;
  final double? carbs;
  final double? fat;
  final bool estimated;

  BarcodeProduct({
    required this.code,
    required this.name,
    required this.brand,
    required this.imageUrl,
    required this.ingredients,
    this.calories,
    this.protein,
    this.carbs,
    this.fat,
    this.estimated = false,
  });

  factory BarcodeProduct.fromJson(Map<String, dynamic> json) {
    double? _toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    final macros = (json['macros'] as Map<String, dynamic>?);
    return BarcodeProduct(
      code: (json['code']?.toString() ?? ''),
      name:
          (json['name'] as String?) ?? (json['product_name'] as String?) ?? '',
      brand: (json['brand'] as String?) ?? (json['brands'] as String?) ?? '',
      imageUrl:
          (json['image_url'] as String?) ?? (json['imageUrl'] as String?) ?? '',
      ingredients: (json['ingredients'] as String?) ?? '',
      calories: _toDouble(macros?['calories']),
      protein: _toDouble(macros?['protein']),
      carbs: _toDouble(macros?['carbs']),
      fat: _toDouble(macros?['fat']),
      estimated: (json['estimated'] as bool?) ?? false,
    );
  }
}

class DishPost {
  final int id;
  final int dishId;
  final String title;
  final String content;
  final String createdAt;

  DishPost({
    required this.id,
    required this.dishId,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  factory DishPost.fromJson(Map<String, dynamic> json) {
    int _toInt(dynamic v) =>
        (v is num) ? v.toInt() : int.tryParse('${v ?? 0}') ?? 0;
    return DishPost(
      id: _toInt(json['id']),
      dishId: _toInt(json['dishId'] ?? json['dish_id']),
      title: (json['title']?.toString() ?? ''),
      content: (json['content']?.toString() ?? ''),
      createdAt:
          (json['createdAt']?.toString() ??
              json['created_at']?.toString() ??
              ''),
    );
  }
}

class FeedPost {
  final int id;
  final String title;
  final String content;
  final String imageUrl;
  final List<String> tags;
  final int? dishId;
  final int? authorId;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String createdAt;

  FeedPost({
    required this.id,
    required this.title,
    required this.content,
    required this.imageUrl,
    required this.tags,
    this.dishId,
    this.authorId,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.createdAt,
  });

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    int _toInt(dynamic v) =>
        (v is num) ? v.toInt() : int.tryParse('${v ?? 0}') ?? 0;
    double _toDouble(dynamic v) =>
        (v is num) ? v.toDouble() : double.tryParse('${v ?? 0}') ?? 0.0;
    List<String> _toTags(dynamic v) {
      if (v == null) return const [];
      if (v is List)
        return v.map((e) => (e ?? '').toString()).toList().cast<String>();
      return v
          .toString()
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();
    }

    final dishRaw = json['dishId'] ?? json['dish_id'];
    final authorRaw = json['authorId'] ?? json['author_id'];
    return FeedPost(
      id: _toInt(json['id']),
      title: (json['title']?.toString() ?? ''),
      content: (json['content']?.toString() ?? ''),
      imageUrl:
          (json['imageUrl']?.toString() ?? json['image_url']?.toString() ?? ''),
      tags: _toTags(json['tags']),
      dishId: (dishRaw == null) ? null : _toInt(dishRaw),
      authorId: (authorRaw == null) ? null : _toInt(authorRaw),
      caloriesKcal: _toDouble(json['caloriesKcal'] ?? json['calories_kcal']),
      proteinG: _toDouble(json['proteinG'] ?? json['protein_g']),
      carbsG: _toDouble(json['carbsG'] ?? json['carbs_g']),
      fatG: _toDouble(json['fatG'] ?? json['fat_g']),
      createdAt:
          (json['createdAt']?.toString() ??
              json['created_at']?.toString() ??
              ''),
    );
  }
}

class UserInfo {
  final int? id;
  final String name;
  final String email;
  final String role;

  UserInfo({
    this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = (rawId is num) ? rawId.toInt() : null;
    return UserInfo(
      id: id,
      name: (json['name']?.toString() ?? ''),
      email: (json['email']?.toString() ?? ''),
      role: (json['role']?.toString() ?? 'user'),
    );
  }
}

class AuthResult {
  final String token;
  final UserInfo user;
  AuthResult({required this.token, required this.user});
}

extension ApiServicePosts on ApiService {
  static Future<List<String>> fetchPosts(String query) async {
    // Disabled: always return empty list
    return [];
  }
}

extension ApiServiceFeed on ApiService {
  static Future<List<FeedPost>> listPosts() async {
    final uri = Uri.parse('${ApiService.baseUrl}/api/posts');
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('[]', 599),
        );
    if (res.statusCode != 200) return const [];
    final List data = jsonDecode(res.body) as List;
    return data
        .map((e) => FeedPost.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<bool> clearAllPosts() async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/posts/all');
    final res = await http
        .delete(
          uri,
          headers: {
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{"cleared":false}', 599),
        );
    if (res.statusCode != 200) return false;
    final Map<String, dynamic> data =
        jsonDecode(res.body.isEmpty ? '{}' : res.body) as Map<String, dynamic>;
    // Backend returns {deleted: true}; accept either key
    final cleared = (data['cleared'] as bool?) ?? (data['deleted'] as bool?);
    return cleared ?? true;
  }

  static Future<int> createPost({
    required String title,
    required String content,
    String? imageUrl,
    List<String>? tags,
    int? dishId,
    double? caloriesKcal,
    double? proteinG,
    double? carbsG,
    double? fatG,
  }) async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/posts');
    final body = jsonEncode({
      'title': title,
      'content': content,
      'imageUrl': imageUrl ?? '',
      'tags': tags ?? const [],
      'dishId': dishId,
      if (caloriesKcal != null) 'caloriesKcal': caloriesKcal,
      if (proteinG != null) 'proteinG': proteinG,
      if (carbsG != null) 'carbsG': carbsG,
      if (fatG != null) 'fatG': fatG,
    });
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
          body: body,
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{}', 599),
        );
    if (res.statusCode != 201) {
      throw Exception('Create failed: ${res.statusCode}');
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['id'] as num).toInt();
  }

  static Future<bool> updatePost(
    int id, {
    String? title,
    String? content,
    String? imageUrl,
    List<String>? tags,
    int? dishId,
    double? caloriesKcal,
    double? proteinG,
    double? carbsG,
    double? fatG,
  }) async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/posts/$id');
    final body = jsonEncode({
      'title': title,
      'content': content,
      'imageUrl': imageUrl,
      'tags': tags,
      'dishId': dishId,
      'caloriesKcal': caloriesKcal,
      'proteinG': proteinG,
      'carbsG': carbsG,
      'fatG': fatG,
    });
    final res = await http
        .put(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
          body: body,
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{}', 599),
        );
    if (res.statusCode != 200) return false;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['updated'] as bool?) ?? false;
  }

  static Future<bool> deletePost(int id) async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/posts/$id');
    final res = await http
        .delete(
          uri,
          headers: {
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{}', 599),
        );
    if (res.statusCode != 200) return false;
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return (data['deleted'] as bool?) ?? false;
  }
}

// AI Image Nutrition: analyze photo via backend Gemini+Ninjas
class ImageNutritionResult {
  final int? dishId;
  final String nameTh;
  final String nameEn;
  final int portionG;
  final double energyKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double sugarG;
  final String healthTips;
  final bool isFood;

  ImageNutritionResult({
    required this.dishId,
    required this.nameTh,
    required this.nameEn,
    required this.portionG,
    required this.energyKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.sugarG,
    required this.healthTips,
    this.isFood = true,
  });

  factory ImageNutritionResult.fromJson(Map<String, dynamic> m) {
    final n = (m['nutrition'] as Map<String, dynamic>?) ?? const {};
    return ImageNutritionResult(
      dishId: (m['dishId'] as num?)?.toInt(),
      nameTh: (m['nameTh'] as String?) ?? '',
      nameEn: (m['nameEn'] as String?) ?? '',
      portionG: ((m['portionG'] as num?) ?? 0).toInt(),
      energyKcal: ((n['energyKcal'] as num?) ?? 0).toDouble(),
      proteinG: ((n['proteinG'] as num?) ?? 0).toDouble(),
      carbsG: ((n['carbsG'] as num?) ?? 0).toDouble(),
      fatG: ((n['fatG'] as num?) ?? 0).toDouble(),
      sugarG: ((n['sugarG'] as num?) ?? 0).toDouble(),
      healthTips: (m['healthTips'] as String?) ?? '',
      isFood: (m['isFood'] as bool?) ?? true,
    );
  }
}

extension ApiServiceAI on ApiService {
  // Send base64 image to backend for nutrition analysis.
  // Returns ImageNutritionResult with dishId and macros.
  static Future<ImageNutritionResult?> analyzeImageNutrition({
    required String imageBase64,
    String mimeType = 'image/jpeg',
    String? nameHint,
  }) async {
    final uri = Uri.parse('${ApiService.baseUrl}/api/ai/image-nutrition');
    final body = jsonEncode({
      'imageBase64': imageBase64,
      'mimeType': mimeType,
      if (nameHint != null && nameHint.isNotEmpty) 'nameHint': nameHint,
    });
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(
          ApiService._externalTimeout,
          onTimeout: () => http.Response('{}', 599),
        );
    if (res.statusCode != 200) {
      String msg = 'Server error ${res.statusCode}';
      try {
        final Map<String, dynamic> json = jsonDecode(res.body);
        if (json['error'] != null) {
          msg = json['error'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
    final Map<String, dynamic> data =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ImageNutritionResult.fromJson(data);
  }
}

extension ApiServiceDishPostsAdmin on ApiService {
  static Future<bool> clearAllDishPosts() async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/dishes/posts/all');
    final res = await http
        .delete(
          uri,
          headers: {
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{"cleared":false}', 599),
        );
    if (res.statusCode != 200) return false;
    final Map<String, dynamic> data =
        jsonDecode(res.body.isEmpty ? '{}' : res.body) as Map<String, dynamic>;
    // Backend returns {deleted: true}; accept either key
    final cleared = (data['cleared'] as bool?) ?? (data['deleted'] as bool?);
    return cleared ?? true;
  }
}

// -----------------------------------------------
// Upload helpers: ส่งรูปแบบ Base64 ไปเก็บที่ backend
// -----------------------------------------------
extension ApiServiceUploads on ApiService {
  static Future<String?> uploadImageBase64({
    required Uint8List bytes,
    String? filename,
    String? mimeType,
  }) async {
    final token = await ApiService.currentToken();
    final uri = Uri.parse('${ApiService.baseUrl}/api/uploads/base64');
    final body = jsonEncode({
      'imageBase64': base64Encode(bytes),
      if (mimeType != null && mimeType.isNotEmpty) 'mimeType': mimeType,
      if (filename != null && filename.isNotEmpty) 'filename': filename,
    });
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
          body: body,
        )
        .timeout(
          ApiService._localTimeout,
          onTimeout: () => http.Response('{}', 599),
        );
    if (res.statusCode != 201) return null;
    final Map<String, dynamic> data =
        jsonDecode(res.body.isEmpty ? '{}' : res.body) as Map<String, dynamic>;
    return (data['url'] as String?) ?? (data['path'] as String?);
  }
}
