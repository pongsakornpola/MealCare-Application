import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoriteItem {
  final String id; // unique key (e.g., from title)
  final String title;
  final String subtitle;
  final String image; // asset or network
  final List<String> tags;
  final double kcal;
  final double fat;
  final double carb;
  final double protein;
  final int? dishId;
  final List<String> ingredients;

  const FavoriteItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.image,
    this.tags = const [],
    this.kcal = 0,
    this.fat = 0,
    this.carb = 0,
    this.protein = 0,
    this.dishId,
    this.ingredients = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'image': image,
    'tags': tags,
    'kcal': kcal,
    'fat': fat,
    'carb': carb,
    'protein': protein,
    'dishId': dishId,
    'ingredients': ingredients,
  };

  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
    id: json['id'] as String,
    title: json['title'] as String,
    subtitle: (json['subtitle'] ?? '') as String,
    image: (json['image'] ?? '') as String,
    tags:
        (json['tags'] is List)
            ? (json['tags'] as List).map((e) => e.toString()).toList()
            : const [],
    kcal: (json['kcal'] is num) ? (json['kcal'] as num).toDouble() : 0.0,
    fat: (json['fat'] is num) ? (json['fat'] as num).toDouble() : 0.0,
    carb: (json['carb'] is num) ? (json['carb'] as num).toDouble() : 0.0,
    protein:
        (json['protein'] is num) ? (json['protein'] as num).toDouble() : 0.0,
    dishId: json['dishId'] as int?,
    ingredients:
        (json['ingredients'] is List)
            ? (json['ingredients'] as List).map((e) => e.toString()).toList()
            : const [],
  );
}

class FavoritesService {
  FavoritesService._internal();
  static final FavoritesService instance = FavoritesService._internal();

  static const _prefsKey = 'favorites_items';
  final ValueNotifier<List<FavoriteItem>> _favorites =
      ValueNotifier<List<FavoriteItem>>([]);

  ValueListenable<List<FavoriteItem>> get listenable => _favorites;
  List<FavoriteItem> get items => List.unmodifiable(_favorites.value);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      _favorites.value = [];
      return;
    }
    try {
      final list =
          (jsonDecode(raw) as List)
              .map((e) => FavoriteItem.fromJson(e as Map<String, dynamic>))
              .toList();
      _favorites.value = list;
    } catch (_) {
      _favorites.value = [];
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(_favorites.value.map((e) => e.toJson()).toList());
    await prefs.setString(_prefsKey, raw);
  }

  bool isFavorite(String id) => _favorites.value.any((e) => e.id == id);

  Future<void> add(FavoriteItem item) async {
    if (isFavorite(item.id)) return;
    _favorites.value = [..._favorites.value, item];
    await _save();
  }

  Future<void> removeById(String id) async {
    _favorites.value = _favorites.value.where((e) => e.id != id).toList();
    await _save();
  }

  Future<void> toggle(FavoriteItem item) async {
    if (isFavorite(item.id)) {
      await removeById(item.id);
    } else {
      await add(item);
    }
  }
}
