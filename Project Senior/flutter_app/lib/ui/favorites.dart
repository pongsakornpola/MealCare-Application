import 'package:flutter/material.dart';
import 'phone_frame.dart';
import '../services/favorites.dart';
import '../services/api.dart';
import 'dish_detail.dart';

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _brand = Color(0xFFFF8A00);

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  bool _editMode = false;

  @override
  void initState() {
    super.initState();
    // Ensure favorites are loaded from storage.
    FavoritesService.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFFF3F4F6),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'รายการโปรด',
                      style: TextStyle(
                        color: _title,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(() => _editMode = !_editMode),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: Text(
                          _editMode ? 'DONE' : 'EDIT',
                          style: const TextStyle(
                            color: _brand,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ValueListenableBuilder<List<FavoriteItem>>(
                    valueListenable: FavoritesService.instance.listenable,
                    builder: (context, items, _) {
                      if (items.isEmpty) {
                        return _EmptyState(editMode: _editMode);
                      }
                      return ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, i) {
                          final it = items[i];
                          return _FavoriteTile(
                            item: it,
                            editMode: _editMode,
                            onDelete: () async {
                              await FavoritesService.instance.removeById(it.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'ลบ "${it.title}" ออกจากรายการโปรดแล้ว',
                                    ),
                                  ),
                                );
                              }
                            },
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder:
                                      (_) => DishDetailPage(
                                        dishId: it.dishId,
                                        title: it.title,
                                        subtitle: it.subtitle,
                                        fat: it.fat.toInt(),
                                        carb: it.carb.toInt(),
                                        protein: it.protein.toInt(),
                                        kcal: it.kcal.toInt(),
                                        asset: it.image,
                                        ingredients: it.ingredients,
                                      ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  final FavoriteItem item;
  final bool editMode;
  final VoidCallback onDelete;
  final VoidCallback? onTap;
  const _FavoriteTile({
    required this.item,
    required this.editMode,
    required this.onDelete,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildImage(item.image),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _title,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (editMode)
                        IconButton(
                          icon: const Icon(
                            Icons.delete_forever,
                            color: Colors.redAccent,
                          ),
                          onPressed: onDelete,
                        )
                      else
                        const Icon(Icons.chevron_right, color: _brand),
                    ],
                  ),
                  if (item.subtitle.isNotEmpty)
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _subtitle,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (item.kcal > 0)
                    Row(
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                          color: Color(0xFFFF8A00),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${item.kcal.toInt()} kcal',
                          style: const TextStyle(
                            color: _title,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 4),
                  if (item.protein > 0 || item.fat > 0 || item.carb > 0)
                    Text(
                      'P: ${item.protein.toInt()}g  F: ${item.fat.toInt()}g  C: ${item.carb.toInt()}g',
                      style: const TextStyle(
                        color: _subtitle,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(String path) {
    if (path.isNotEmpty) {
      String url = path;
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
          width: 120,
          height: 90,
          fit: BoxFit.cover,
          errorBuilder:
              (context, error, stackTrace) => const ColoredBox(
                color: Color(0xFFF3F4F6),
                child: SizedBox(
                  width: 120,
                  height: 90,
                  child: Center(
                    child: Icon(Icons.broken_image, color: Colors.black26),
                  ),
                ),
              ),
        );
      }
    }
    return Image.asset(
      path,
      width: 120,
      height: 90,
      fit: BoxFit.cover,
      errorBuilder:
          (context, error, stackTrace) => const ColoredBox(
            color: Color(0xFFF3F4F6),
            child: SizedBox(
              width: 120,
              height: 90,
              child: Center(
                child: Icon(Icons.broken_image, color: Colors.black26),
              ),
            ),
          ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool editMode;
  const _EmptyState({required this.editMode});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(
            Icons.favorite_border_rounded,
            color: Color(0xFFE5E7EB),
            size: 64,
          ),
          SizedBox(height: 16),
          Text(
            'ยังไม่มีรายการโปรด',
            style: TextStyle(
              color: _title,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'แตะหัวใจในหน้าเมนู เพื่อเพิ่มลงรายการโปรด',
            style: TextStyle(
              color: _subtitle,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
