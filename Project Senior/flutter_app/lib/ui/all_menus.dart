import 'package:flutter/material.dart';
import 'phone_frame.dart';
import '../services/api.dart';
import '../services/favorites.dart';

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _brand = Color(0xFFFF8A00);

class AllMenusPage extends StatefulWidget {
  final List<SearchItem>? preloadedItems;
  final String? pageTitle;

  const AllMenusPage({super.key, this.preloadedItems, this.pageTitle});

  @override
  State<AllMenusPage> createState() => _AllMenusPageState();
}

class _AllMenusPageState extends State<AllMenusPage> {
  bool _loading = false;
  List<SearchItem> _items = const [];
  bool _isAdmin = false;
  bool _adminMode = false;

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

  @override
  void initState() {
    super.initState();
    debugPrint(
      'DEBUG: AllMenusPage initState. Preloaded items: ${widget.preloadedItems?.length}, Title: ${widget.pageTitle}',
    );
    if (widget.preloadedItems != null) {
      _items = widget.preloadedItems!;
      _loading = false;
    } else {
      _loadAllMenus();
    }
    FavoritesService.instance.load();
    _loadAdminRole();
  }

  Future<void> _loadAdminRole() async {
    try {
      final ok = await ApiService.isAdmin();
      if (mounted) setState(() => _isAdmin = ok);
    } catch (_) {}
  }

  Future<void> _loadAllMenus() async {
    setState(() {
      _loading = true;
    });
    try {
      final items = await ApiService.listExternalAll();
      if (mounted)
        setState(() {
          _items = items;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _items = const [];
        });
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(
                title: widget.pageTitle ?? 'See All',
                actions: [
                  if (_isAdmin && widget.preloadedItems == null)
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
              Expanded(
                child:
                    _loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          itemBuilder: (context, i) {
                            final it = _items[i];
                            final asset = _assetForIndexAndTitle(i, it.name);
                            return _SearchItemCard(
                              item: it,
                              fallbackAsset: asset,
                              adminMode: _adminMode && _isAdmin,
                              onAdminCreate: () => _onAdminCreate(it),
                            );
                          },
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 12),
                          itemCount: _items.length,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onAdminCreate(SearchItem item) async {
    try {
      final id = await ApiService.createDish(
        name: item.name,
        description: item.description,
        imageUrl: item.imageUrl,
        tags: item.tags,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เพิ่มเมนูเข้า DB สำเร็จ (#$id)')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เพิ่มเมนูไม่สำเร็จ: ${e.toString()}')),
      );
    }
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  const _TopBar({required this.title, this.actions = const []});

  @override
  Widget build(BuildContext context) {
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
}

class _SearchItemCard extends StatelessWidget {
  final SearchItem item;
  final String fallbackAsset;
  final bool adminMode;
  final VoidCallback? onAdminCreate;
  const _SearchItemCard({
    required this.item,
    required this.fallbackAsset,
    this.adminMode = false,
    this.onAdminCreate,
  });

  Widget _buildImage() {
    if (item.imageUrl.isNotEmpty) {
      String url = item.imageUrl;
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
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder:
              (context, error, stackTrace) => SizedBox(
                height: 180,
                width: double.infinity,
                child: const ColoredBox(
                  color: Color(0xFFF3F4F6),
                  child: Center(
                    child: Icon(Icons.broken_image, color: Colors.black26),
                  ),
                ),
              ),
        );
      }
    }
    return Image.asset(
      fallbackAsset,
      height: 180,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder:
          (context, error, stackTrace) => SizedBox(
            height: 180,
            width: double.infinity,
            child: const ColoredBox(
              color: Color(0xFFF3F4F6),
              child: Center(
                child: Icon(Icons.broken_image, color: Colors.black26),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favs = FavoritesService.instance;
    final isFav = favs.isFavorite(item.name);
    return Container(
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: _buildImage(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (item.nameTh.isNotEmpty ? item.nameTh : item.name),
                            style: const TextStyle(
                              color: _title,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (item.nameEn.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                item.nameEn,
                                style: const TextStyle(
                                  color: _subtitle,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (item.categoryTh.isNotEmpty ||
                              item.categoryEn.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _Category(
                                    label:
                                        item.categoryTh.isNotEmpty
                                            ? item.categoryTh
                                            : 'หมวด',
                                  ),
                                  if (item.categoryEn.isNotEmpty)
                                    _Category(label: item.categoryEn),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        await FavoritesService.instance.toggle(
                          FavoriteItem(
                            id: item.name,
                            title: item.name,
                            subtitle: item.description,
                            image:
                                item.imageUrl.isNotEmpty
                                    ? item.imageUrl
                                    : fallbackAsset,
                            tags: item.tags,
                          ),
                        );
                        final msg =
                            isFav
                                ? 'นำออกจากรายการโปรด'
                                : 'เพิ่มลงในรายการโปรด';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(msg),
                            duration: const Duration(milliseconds: 900),
                          ),
                        );
                      },
                      icon: Icon(
                        isFav ? Icons.favorite : Icons.favorite_border,
                        color: _brand,
                      ),
                    ),
                  ],
                ),
                if (item.description.isNotEmpty)
                  Text(
                    item.description,
                    style: const TextStyle(
                      color: _subtitle,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (item.fat != null)
                            _Macro(label: 'ไขมัน', value: item.fat!.round()),
                          if (item.carbs != null)
                            _Macro(label: 'คาร์บ', value: item.carbs!.round()),
                          if (item.protein != null)
                            _Macro(
                              label: 'โปรตีน',
                              value: item.protein!.round(),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (item.calories != null)
                      Text(
                        'พลังงาน - ${item.calories!.round()}',
                        style: const TextStyle(
                          color: _subtitle,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                if (adminMode && item.id == null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add_box, size: 16),
                        label: const Text('เพิ่มเข้า DB'),
                        onPressed: onAdminCreate,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  final String label;
  final int value;
  const _Macro({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label - $value',
        style: const TextStyle(
          color: _subtitle,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Category extends StatelessWidget {
  final String label;
  const _Category({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1E6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFFE1C2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _brand,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
