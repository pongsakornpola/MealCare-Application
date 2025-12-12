import 'package:flutter/material.dart';
import 'dart:convert';
import '../services/api.dart';
import 'barcode_scanner.dart';
import 'phone_frame.dart';
import 'dish_detail.dart';
import 'post_detail.dart';
import '../screens/create_dish_screen.dart';

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _chipBg = Color(0xFFF9FAFB);
const Color _brand = Color(0xFFFF8A00);

class SearchPage extends StatefulWidget {
  final String? initialQuery;
  const SearchPage({super.key, this.initialQuery});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late TextEditingController _controller;
  bool _searched = false;
  String _query = '';
  bool _loading = false;
  List<_Item> _netResults = const [];
  List<_Item> _allNet = const [];
  bool _isAdmin = false;
  bool _adminMode = false;
  // ผลลัพธ์สำหรับคำค้นหา (Home Feed) ที่ตรงกับคำค้นหา
  List<FeedPost> _postResults = const [];

  // รูปตัวอย่างหลายแบบสำหรับใช้แทนเมื่อไม่มีรูปจากเน็ต
  static const List<String> _placeholderAssets = [
    'assets/images/Main1.png',
    'assets/images/Main2.png',
    'assets/images/Main3.png',
    'assets/images/Main4.png',
    'assets/images/Kraprow.jpg',
    'assets/images/JokeMu.png',
    'assets/images/8792047.png',
    'assets/images/app_icon.png',
  ];

  String _assetForIndexAndTitle(int index, String title) {
    int h = 0;
    for (final c in title.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    final i = (index + h) % _placeholderAssets.length;
    return _placeholderAssets[i];
  }

  final List<_Item> _popular = const <_Item>[];

  // ปิดรายการตัวอย่างในเครื่องเพื่อหลีกเลี่ยงการขึ้นการ์ดมั่ว ๆ ระหว่าง
  final List<_Item> _desserts = const [];

  // ไม่ใช้ fallback ในเครื่องอีกต่อไป: ผลลัพธ์ว่างเม่อไม่มีข้อมูลจาก backend
  List<_Item> get _results => const [];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    _loadAllDishes();
    _loadAdminRole();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _performSearchAsync(widget.initialQuery!);
    }
  }

  Future<void> _loadAdminRole() async {
    try {
      final ok = await ApiService.isAdmin();
      if (mounted) setState(() => _isAdmin = ok);
    } catch (_) {
      // ignore errors; default user
    }
  }

  Future<void> _loadAllDishes() async {
    try {
      final items = await ApiService.listDishes();
      final mapped =
          items.asMap().entries.map((entry) {
            final i = entry.key;
            final e = entry.value;
            return _Item(
              id: e.id,
              title: e.name,
              subtitle: (e.description.isNotEmpty ? e.description : 'เมนู'),
              asset: _assetForIndexAndTitle(i, e.name),
              imageUrl: e.imageUrl,
              ingredients: e.ingredients,
              calories: e.calories,
              protein: e.protein,
              carbs: e.carbs,
              fat: e.fat,
              tags: e.tags,
            );
          }).toList();
      if (mounted) {
        setState(() {
          _allNet = mapped;
        });
      }
    } catch (_) {
      // เงียบไว้ ใช้ข้อมูลในเครื่องแทน
    }
  }

  Future<void> _performSearchAsync(String value) async {
    final q = value.trim();
    setState(() {
      _query = q;
      _searched = true;
      _loading = true;
      _netResults = const [];
      _postResults = const [];
    });
    try {
      // ใช้ข้อมูลจาก API ภายใน + ภายนอก (กรองสินค้าแล้วจาก backend)
      final items = await ApiService.searchDishes(q);
      final mapped =
          items.asMap().entries.map((entry) {
            final i = entry.key;
            final e = entry.value;
            return _Item(
              id: e.id,
              title: e.name,
              subtitle: (e.description.isNotEmpty ? e.description : 'เมนู'),
              asset: _assetForIndexAndTitle(i, e.name),
              imageUrl: e.imageUrl,
              ingredients: e.ingredients,
              calories: e.calories,
              protein: e.protein,
              carbs: e.carbs,
              fat: e.fat,
              tags: e.tags,
            );
          }).toList();
      // Deduplicate by lowercased title
      final seen = <String>{};
      final unique = <_Item>[];
      for (final it in mapped) {
        final key = it.title.trim().toLowerCase();
        if (key.isEmpty) {
          unique.add(it);
        } else if (!seen.contains(key)) {
          seen.add(key);
          unique.add(it);
        }
      }
      if (mounted) {
        setState(() {
          _netResults = unique;
        });
      }
      // ดึงโพสต์ทั้งหมดแล้วกรองแบบ client-side ตามคำค้นหา
      try {
        final posts = await ApiServiceFeed.listPosts();
        final qLower = q.toLowerCase();
        final filtered =
            posts.where((p) {
              if (qLower.isEmpty) return true;
              final inTitle = p.title.toLowerCase().contains(qLower);
              final inContent = p.content.toLowerCase().contains(qLower);
              final inTags = p.tags.any(
                (t) => t.toLowerCase().contains(qLower),
              );
              return inTitle || inContent || inTags;
            }).toList();
        if (mounted) setState(() => _postResults = filtered);
      } catch (_) {
        // ถ้าดึงโพสต์ไม่สำเร็จ ให้คงผลลัพธ์ว่างไว้
      }
    } catch (_) {
      // เงียบไว้และ fallback เป็นผลลัพธ์ในเครื่องอีกต่อไป (_results)
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _autoPostFromQuery() async {
    final q = _query.trim().isEmpty ? _controller.text.trim() : _query.trim();
    if (q.isEmpty || _loading) return;
    setState(() {
      _loading = true;
    });
    try {
      final dishId = await ApiService.autoPostFromQuery(q, limit: 1);
      if (dishId != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('สร้างโพสต์อัตโนมัติสำเร็จ (เมนู #$dishId)')),
        );
        await _loadAllDishes();
        await _performSearchAsync(q);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ระบบไม่สามารถสร้างโพสต์ได้')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ผิดพลาด: ${e.toString()}')));
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
        });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: _searched ? _buildResultsView() : _buildLandingView(),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    String title = 'Search',
    List<Widget> actions = const [],
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.black87),
              splashRadius: 22,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _title,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: actions),
        ],
      ),
    );
  }

  Widget _buildSearchField({String hint = 'ขุ่นเม่นน้ำตาลน้อย'}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.search, color: _subtitle),
              onPressed: () => _performSearchAsync(_controller.text),
              splashRadius: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: hint,
                  border: InputBorder.none,
                ),
                onSubmitted: _performSearchAsync,
              ),
            ),
            if (_controller.text.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close, color: _subtitle),
                onPressed: () {
                  _controller.clear();
                  setState(() {
                    _query = '';
                    _searched = false;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandingView() {
    // Populate popular items from _allNet if _popular is empty
    final displayPopular =
        _popular.isNotEmpty ? _popular : _allNet.take(3).toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopBar(title: 'Search'),
          _buildSearchField(),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'หมวดหม่แนะนำ',
              style: TextStyle(
                color: _title,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _Chip(
                  label: 'ของหวาน',
                  active: _query.contains('หวาน') || _query.contains('dessert'),
                  onTap: () => _performSearchAsync('Sweetie'),
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: 'ผัก',
                  active: _query.contains('ผัก') || _query.contains('veg'),
                  onTap: () => _performSearchAsync('Vegetables'),
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: 'โปรตีน',
                  active:
                      _query.contains('โปรตีน') || _query.contains('protein'),
                  onTap: () => _performSearchAsync('Protein'),
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: 'คาร์บต่ำ',
                  active: _query.contains('low') || _query.contains('carb'),
                  onTap: () => _performSearchAsync('Low Carb'),
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: 'ผลไม้',
                  onTap: () => _performSearchAsync('Fruit'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          if (displayPopular.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'เมนูยอดนิยม',
                style: TextStyle(
                  color: _title,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...displayPopular.map((e) => _PopularRow(item: e)).toList(),
          ],

          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'AI แนะนำสำหรับคุณ',
              style: TextStyle(
                color: _title,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (_allNet.isNotEmpty)
                  _AICard(
                    title: _allNet.first.title,
                    subtitle: 'แคลอรี่ต่ำ',
                    asset: _allNet.first.asset,
                    imageUrl: _allNet.first.imageUrl,
                    item: _allNet.first,
                  ),
                const SizedBox(width: 16),
                if (_allNet.length > 1)
                  _AICard(
                    title: _allNet[1].title,
                    subtitle: 'โปรตีนสูง',
                    asset: _allNet[1].asset,
                    imageUrl: _allNet[1].imageUrl,
                    item: _allNet[1],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildResultsView() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopBar(
            title: _query.isEmpty ? 'เมนูทั้งหมด' : 'ผลลัพธ์สำหรับ "$_query"',
            actions: [
              _CircleIcon(
                icon: Icons.search,
                onPressed: () => _performSearchAsync(_controller.text),
              ),
              const SizedBox(width: 8),
              _CircleIcon(
                icon: Icons.camera_alt,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BarcodeScannerPage(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              _CircleIcon(icon: Icons.tune),
              if (_isAdmin) const SizedBox(width: 8),
              if (_isAdmin)
                Material(
                  color: Colors.white,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _adminMode = !_adminMode),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.admin_panel_settings,
                            color: _adminMode ? _brand : Colors.black87,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _adminMode ? 'Admin ON' : 'Admin OFF',
                            style: TextStyle(
                              color: _adminMode ? _brand : _subtitle,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          _buildSearchField(hint: _query.isEmpty ? 'ค้นหา...' : _query),

          // remove auto-post button per request
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: LinearProgressIndicator(minHeight: 3),
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children:
                      (_query.isEmpty
                              ? (_allNet.isNotEmpty ? _allNet : _netResults)
                              : _netResults)
                          .map(
                            (e) => _ResultCard(
                              item: e,
                              adminMode: _adminMode && _isAdmin,
                              onAdminEdit: _onAdminEdit,
                              onAdminDelete: _onAdminDelete,
                              onAdminCreate: _onAdminCreate,
                            ),
                          )
                          .toList(),
                ),
                if (_query.isNotEmpty && _netResults.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'ไม่พบผลลัพธ์ตามคำค้นหา',
                      style: TextStyle(
                        color: _subtitle,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (_postResults.isNotEmpty) ...[
                  const Text(
                    'โพสต์ที่ตรงกับคำค้นหา',
                    style: TextStyle(
                      color: _title,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final p in _postResults.take(10)) ...[
                    _PostSearchCard(post: p),
                    const SizedBox(height: 12),
                  ],
                ] else if (_query.isNotEmpty) ...[
                  const Text(
                    'ไม่พบโพสต์ที่ตรงกับคำค้นหา',
                    style: TextStyle(
                      color: _subtitle,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  List<String> _tokenizeIngredients(String s) {
    final t = s.trim();
    if (t.isEmpty) return const [];
    final replaced = t
        .replaceAll('(', ' ')
        .replaceAll(')', ' ')
        .replaceAll('[', ' ')
        .replaceAll(']', ' ');
    final parts = replaced.split(RegExp(r"[,;•|]\s*"));
    return parts.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  Future<void> _onAdminCreate(_Item item) async {
    try {
      final id = await ApiService.createDish(
        name: item.title,
        description: item.subtitle,
        imageUrl: item.imageUrl,
        tags: _tokenizeIngredients(item.ingredients),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เพิ่มเมนูเข้า DB สำเร็จ (#$id)')));
      await _loadAllDishes();
      if (_searched) await _performSearchAsync(_query);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เพิ่มเมนูไม่สำเร็จ: ${e.toString()}')),
      );
    }
  }

  Future<void> _onAdminDelete(_Item item) async {
    final id = item.id;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('เมนูนี้ยังไม่ได้อยู่ในฐานข้อมูล')),
      );
      return;
    }
    final ok =
        await showDialog<bool>(
          context: context,
          builder:
              (_) => AlertDialog(
                title: const Text('ลบเมนู'),
                content: Text('คุณต้องการลบ "${item.title}" หรือไม่?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('ยกเลิก'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('ลบ'),
                  ),
                ],
              ),
        ) ??
        false;
    if (!ok) return;
    try {
      final res = await ApiService.deleteDish(id);
      if (!mounted) return;
      if (res) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ลบเมนูสำเร็จ')));
        await _loadAllDishes();
        if (_searched) await _performSearchAsync(_query);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ลบเมนูไม่สำเร็จ')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ลบเมนูไม่สำเร็จ: ${e.toString()}')),
      );
    }
  }

  Future<void> _onAdminEdit(_Item item) async {
    final id = item.id;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาเพิ่มเมนูเข้า DB ก่อนแก้ไข')),
      );
      return;
    }

    // Convert _Item back to SearchItem for editing
    final searchItem = SearchItem(
      id: id,
      name: item.title,
      description: item.subtitle,
      imageUrl: item.imageUrl,
      ingredients: item.ingredients,
      tags: item.tags,
      calories: item.calories,
      protein: item.protein,
      carbs: item.carbs,
      fat: item.fat,
    );

    final bool? result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateDishScreen(editItem: searchItem)),
    );

    if (result == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('แก้ไขเมนูสำเร็จ')));
      await _loadAllDishes();
      if (_searched) await _performSearchAsync(_query);
    }
  }
}

class _CircleIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  const _CircleIcon({required this.icon, this.onPressed});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon, color: Colors.black87),
        splashRadius: 22,
        onPressed: onPressed ?? () {},
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  const _Chip({required this.label, this.active = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFFF2E8) : _chipBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: _subtitle,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PopularRow extends StatelessWidget {
  final _Item item;
  const _PopularRow({required this.item});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _ImageMaybeNetwork(
              asset: item.asset,
              imageUrl: item.imageUrl,
              width: 52,
              height: 52,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: _title,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                // Subtitle (Description)
                Row(
                  children: [
                    const Icon(Icons.star, color: _brand, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.subtitle,
                        style: const TextStyle(
                          color: _subtitle,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2, // Allow 2 lines for description
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Ingredients
                if (item.ingredients.isNotEmpty)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: const Icon(
                          Icons.circle,
                          color: Colors.redAccent,
                          size: 8,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.ingredients,
                          style: const TextStyle(
                            color: _subtitle,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          // Allow unlimited lines
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                // tag chip ถูกนำออกตามข้อเสนอของผู้ใช้
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AICard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String asset;
  final String imageUrl;
  final _Item? item;
  const _AICard({
    required this.title,
    required this.subtitle,
    required this.asset,
    this.imageUrl = '',
    this.item,
  });
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: () {
          if (item != null) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder:
                    (_) => DishDetailPage(
                      dishId: item!.id,
                      title: item!.title,
                      subtitle: item!.subtitle,
                      fat: (item!.fat ?? 0).round(),
                      carb: (item!.carbs ?? 0).round(),
                      protein: (item!.protein ?? 0).round(),
                      kcal: (item!.calories ?? 0).round(),
                      asset: item!.asset,
                      ingredients:
                          item!.ingredients.isNotEmpty
                              ? item!.ingredients.split(RegExp(r"[,;•|]\s*"))
                              : [],
                    ),
              ),
            );
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: _ImageMaybeNetwork(
                  asset: asset,
                  imageUrl: imageUrl,
                  height: 110,
                  width: double.infinity,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _title,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _subtitle,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final _Item item;
  final bool adminMode;
  final Future<void> Function(_Item item)? onAdminEdit;
  final Future<void> Function(_Item item)? onAdminDelete;
  final Future<void> Function(_Item item)? onAdminCreate;
  const _ResultCard({
    required this.item,
    this.adminMode = false,
    this.onAdminEdit,
    this.onAdminDelete,
    this.onAdminCreate,
  });
  @override
  Widget build(BuildContext context) {
    // tokenized ingredients from item.ingredients (comma/semicolon/bullet separated)
    List<String> _tokens() {
      final s = item.ingredients.trim();
      if (s.isEmpty) return const [];
      final replaced = s
          .replaceAll('(', ' ')
          .replaceAll(')', ' ')
          .replaceAll('[', ' ')
          .replaceAll(']', ' ');
      final parts = replaced.split(RegExp(r"[,;•|]\s*"));
      return parts.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }

    final tokens = _tokens();
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder:
                (_) => DishDetailPage(
                  dishId: item.id,
                  title: item.title,
                  subtitle: item.subtitle,
                  fat: (item.fat ?? 0).round(),
                  carb: (item.carbs ?? 0).round(),
                  protein: (item.protein ?? 0).round(),
                  kcal: (item.calories ?? 0).round(),
                  asset: item.asset,
                  ingredients: tokens,
                ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 160,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: _ImageMaybeNetwork(
                asset: item.asset,
                imageUrl: item.imageUrl,
                height: 90,
                width: double.infinity,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _title,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _subtitle,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (item.hasMacros)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MacroChip(label: 'ไขมัน', value: item.fat),
                        _MacroChip(label: 'คาร์บ', value: item.carbs),
                        _MacroChip(label: 'โปรตีน', value: item.protein),
                        Text(
                          item.calories != null
                              ? 'พลังงาน - ${item.calories!.round()}'
                              : 'พลังงาน - ?',
                          style: const TextStyle(
                            color: _subtitle,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  if (tokens.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children:
                          tokens
                              .take(3)
                              .map(
                                (t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    t,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _subtitle,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ],
                  // ซ่อนปุ่มบวกในการ์ดเพื่อหลีกเลี่ยงความสับสน
                  if (adminMode) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: const [
                        SizedBox(width: 8),
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: _brand,
                          child: Icon(Icons.add, color: Colors.white, size: 18),
                        ),
                      ],
                    ),
                  ],
                  if (adminMode) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (item.id != null)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('แก้ไข'),
                            onPressed: () => onAdminEdit?.call(item),
                          ),
                        const SizedBox(width: 8),
                        if (item.id != null)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.delete, size: 16),
                            label: const Text('ลบ'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                            onPressed: () => onAdminDelete?.call(item),
                          ),
                        if (item.id == null) ...[
                          OutlinedButton.icon(
                            icon: const Icon(Icons.add_box, size: 16),
                            label: const Text('เพิ่มเข้า DB'),
                            onPressed: () => onAdminCreate?.call(item),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item {
  final int? id;
  final String title;
  final String subtitle;
  final String asset;
  final String imageUrl;
  final String ingredients;
  final double? calories;
  final double? protein;
  final double? carbs;
  final double? fat;
  final List<String> posts;
  final List<String> tags;
  const _Item({
    this.id,
    required this.title,
    required this.subtitle,
    required this.asset,
    this.imageUrl = '',
    this.ingredients = '',
    this.calories,
    this.protein,
    this.carbs,
    this.fat,
    this.posts = const [],
    this.tags = const [],
  });

  bool get hasMacros =>
      calories != null || protein != null || carbs != null || fat != null;
  _Item copyWith({List<String>? posts, List<String>? tags}) => _Item(
    id: id,
    title: title,
    subtitle: subtitle,
    asset: asset,
    imageUrl: imageUrl,
    ingredients: ingredients,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    posts: posts ?? this.posts,
    tags: tags ?? this.tags,
  );
}

class _ImageMaybeNetwork extends StatelessWidget {
  final String asset;
  final String imageUrl;
  final double? width;
  final double? height;
  const _ImageMaybeNetwork({
    required this.asset,
    required this.imageUrl,
    this.width,
    this.height,
  });
  @override
  Widget build(BuildContext context) {
    final Widget fallback = Image.asset(
      asset,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder:
          (context, error, stackTrace) => ColoredBox(
            color: const Color(0xFFF3F4F6),
            child: SizedBox(
              width: width,
              height: height,
              child: const Center(
                child: Icon(Icons.broken_image, color: Colors.black26),
              ),
            ),
          ),
    );

    if (imageUrl.isNotEmpty) {
      String url = imageUrl;
      if (!url.startsWith('http') && !url.startsWith('assets/')) {
        if (url.startsWith('/')) {
          url = '${ApiService.baseUrl}$url';
        } else {
          url = '${ApiService.baseUrl}/$url';
        }
      }
      if (url.startsWith('http')) {
        return Image.network(
          url,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      }
    }
    return fallback;
  }
}

class _MacroChip extends StatelessWidget {
  final String label;
  final double? value;
  const _MacroChip({required this.label, this.value});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        value != null ? '$label - ${value!.round()}' : '$label - ?',
        style: const TextStyle(
          color: _subtitle,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PostSearchCard extends StatelessWidget {
  final FeedPost post;
  const _PostSearchCard({required this.post});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => PostDetailPage(post: post)));
      },
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                style: const TextStyle(
                  color: _title,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                post.content.length > 120
                    ? post.content.substring(0, 120) + '…'
                    : post.content,
                style: const TextStyle(color: _subtitle, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: -8,
                children:
                    post.tags
                        .take(4)
                        .map(
                          (t) => Chip(label: Text(t), backgroundColor: _chipBg),
                        )
                        .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
