import 'package:flutter/material.dart';
// import removed to avoid web compile errors
import 'phone_frame.dart';
import '../services/api.dart';
import '../services/favorites.dart';

class DishDetailPage extends StatefulWidget {
  final int? dishId;
  final String title;
  final String subtitle;
  final int fat;
  final int carb;
  final int protein;
  final int kcal;
  final String asset;
  final List<String>? ingredients;

  const DishDetailPage({
    super.key,
    this.dishId,
    required this.title,
    required this.subtitle,
    required this.fat,
    required this.carb,
    required this.protein,
    required this.kcal,
    required this.asset,
    this.ingredients,
  });

  @override
  State<DishDetailPage> createState() => _DishDetailPageState();
}

const Color _title = Color(0xFF111827);
const Color _subtitleColor = Color(0xFF6B7280);
const Color _brand = Color(0xFFFF8A00);

class _DishDetailPageState extends State<DishDetailPage> {
  bool _fav = false;
  List<DishPost> _posts = const [];
  bool _loadingPosts = false;
  bool _ctaVisible = true;

  @override
  void initState() {
    super.initState();
    FavoritesService.instance.load().then((_) {
      if (mounted) {
        setState(() {
          _fav = FavoritesService.instance.isFavorite(widget.title);
        });
      }
    });
    // Removed loading user posts for dish detail per request
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadPosts(int dishId) async {
    setState(() {
      _loadingPosts = true;
    });
    try {
      final items = await ApiService.getDishPosts(dishId);
      if (mounted) {
        setState(() {
          _posts = items;
        });
      }
    } catch (_) {
      // silent
    } finally {
      if (mounted) {
        setState(() {
          _loadingPosts = false;
        });
      }
    }
  }

  Widget _buildLikeCTA() {
    if (!_ctaVisible) return const SizedBox.shrink();
    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: Dismissible(
        key: const ValueKey('dish-like-cta'),
        direction: DismissDirection.down,
        onDismissed: (_) {
          if (mounted) setState(() => _ctaVisible = false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            final dy = details.delta.dy;
            if (dy > 14) {
              if (mounted) setState(() => _ctaVisible = false);
            }
          },
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FBFF),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: const [
                    Icon(Icons.star_border, color: _brand),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'คุณชอบเมนูนี้หรือไม่ ?\nบันทึกลงเมนูรายการโปรดของคุณสิ',
                        style: TextStyle(
                          color: _subtitleColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF9800), Color(0xFFFF6F00)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
                        onTap: () async {
                          await FavoritesService.instance.add(
                            FavoriteItem(
                              id: widget.title,
                              title: widget.title,
                              subtitle: widget.subtitle,
                              image: widget.asset,
                              kcal: widget.kcal.toDouble(),
                              fat: widget.fat.toDouble(),
                              carb: widget.carb.toDouble(),
                              protein: widget.protein.toDouble(),
                              dishId: widget.dishId,
                              ingredients: widget.ingredients ?? const [],
                            ),
                          );
                          if (mounted) setState(() => _fav = true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('เพิ่มลงในรายการโปรดแล้ว'),
                              duration: Duration(milliseconds: 900),
                            ),
                          );
                        },
                        child: const Center(
                          child: Text(
                            'เพิ่มลงในรายการโปรด',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAsset = widget.asset.startsWith('assets/');
    String imgUrl = widget.asset;
    if (!isAsset && !imgUrl.startsWith('http')) {
      if (imgUrl.startsWith('/')) {
        imgUrl = '${ApiService.baseUrl}$imgUrl';
      } else {
        imgUrl = '${ApiService.baseUrl}/$imgUrl';
      }
    }

    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top image with overlay buttons
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                      child: Stack(
                        children: [
                          if (!isAsset)
                            Image.network(
                              imgUrl,
                              height: 280,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (context, error, stackTrace) =>
                                      const ColoredBox(
                                        color: Color(0xFFF3F4F6),
                                        child: SizedBox(
                                          height: 280,
                                          child: Center(
                                            child: Icon(
                                              Icons.broken_image,
                                              color: Colors.black26,
                                            ),
                                          ),
                                        ),
                                      ),
                            )
                          else
                            Image.asset(
                              widget.asset,
                              height: 280,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (context, error, stackTrace) =>
                                      const ColoredBox(
                                        color: Color(0xFFF3F4F6),
                                        child: SizedBox(
                                          height: 280,
                                          child: Center(
                                            child: Icon(
                                              Icons.broken_image,
                                              color: Colors.black26,
                                            ),
                                          ),
                                        ),
                                      ),
                            ),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: Colors.black87,
                                ),
                                splashRadius: 22,
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 12,
                            right: 12,
                            child: Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              child: IconButton(
                                icon: Icon(
                                  _fav ? Icons.favorite : Icons.favorite_border,
                                  color: _brand,
                                ),
                                splashRadius: 22,
                                onPressed: () async {
                                  final item = FavoriteItem(
                                    id: widget.title,
                                    title: widget.title,
                                    subtitle: widget.subtitle,
                                    image: widget.asset,
                                    kcal: widget.kcal.toDouble(),
                                    fat: widget.fat.toDouble(),
                                    carb: widget.carb.toDouble(),
                                    protein: widget.protein.toDouble(),
                                    dishId: widget.dishId,
                                    ingredients: widget.ingredients ?? const [],
                                  );
                                  await FavoritesService.instance.toggle(item);
                                  final nowFav = FavoritesService.instance
                                      .isFavorite(widget.title);
                                  if (mounted) setState(() => _fav = nowFav);
                                  final msg =
                                      nowFav
                                          ? 'เพิ่มลงในรายการโปรด'
                                          : 'นำออกจากรายการโปรด';
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(msg),
                                      duration: const Duration(
                                        milliseconds: 900,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          color: _title,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: const [
                          Icon(Icons.adjust, color: Colors.redAccent, size: 18),
                          SizedBox(width: 6),
                          Text(
                            'อาหารไขมันน้อย',
                            style: TextStyle(
                              color: _subtitleColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: const [
                          Icon(Icons.star, color: _brand, size: 18),
                          SizedBox(width: 6),
                          Text(
                            '4.7',
                            style: TextStyle(
                              color: _title,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          _OrangeChip(label: 'ไขมัน', value: '${widget.fat}'),
                          _OrangeChip(label: 'คาร์บ', value: '${widget.carb}'),
                          _OrangeChip(
                            label: 'โปรตีน',
                            value: '${widget.protein}',
                          ),
                          _OrangeChip(
                            label: 'พลังงาน',
                            value: '${widget.kcal}',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'ส่วนผสม',
                        style: TextStyle(
                          color: _title,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 120,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children:
                            (widget.ingredients == null ||
                                    widget.ingredients!.isEmpty)
                                ? const [
                                  _Ingredient(
                                    icon: Icons.ramen_dining,
                                    label: 'Chicken',
                                  ),
                                  SizedBox(width: 16),
                                  _Ingredient(icon: Icons.egg, label: 'Egg'),
                                  SizedBox(width: 16),
                                  _Ingredient(icon: Icons.spa, label: 'Basil'),
                                ]
                                : [
                                  for (final ing in widget.ingredients!) ...[
                                    _Ingredient(
                                      icon: Icons.local_dining,
                                      label: ing,
                                    ),
                                    const SizedBox(width: 16),
                                  ],
                                ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'วิธีทำ',
                        style: TextStyle(
                          color: _title,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'เมนูแนะนำ! อร่อยและดีต่อสุขภาพ',
                        style: TextStyle(
                          color: _subtitleColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.6,
                        ),
                      ),
                    ),
                    // Removed user posts section per request
                    const SizedBox(height: 24),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'เมนูที่คล้ายๆกัน',
                        style: TextStyle(
                          color: _title,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: const [
                          _Pill(label: 'Burger', active: true),
                          SizedBox(width: 12),
                          _Pill(label: 'Sandwich'),
                          SizedBox(width: 12),
                          _Pill(label: 'Pizza'),
                          SizedBox(width: 12),
                          _Pill(label: 'Rice'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 190,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: const [
                          _SimilarDishCard(
                            title: 'โจ๊กหมูสับ',
                            restaurant: 'Spicy Restaurant',
                            price: '40',
                            asset: 'assets/images/JokeMu.png',
                          ),
                          SizedBox(width: 16),
                          _SimilarDishCard(
                            title: 'ข้าวต้มหมูสับ',
                            restaurant: 'Cafecafachino',
                            price: '40',
                            asset: 'assets/images/Kraprow.jpg',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: _ctaVisible ? 120 : 16,
                    ), // space for bottom CTA
                  ],
                ),
              ),

              _buildLikeCTA(),
            ],
          ),
        ),
      ),
    );
  }
}

// removed extension; moved _buildLikeCTA into state class above

class _OrangeChip extends StatelessWidget {
  final String label;
  final String value;
  const _OrangeChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _brand,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ingredient extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Ingredient({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 32,
          backgroundColor: const Color(0xFFFFF2E8),
          child: Icon(icon, color: _brand),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 100,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _subtitleColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final bool active;
  const _Pill({required this.label, this.active = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFFFF2E8) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: active ? _brand : const Color(0xFFE5E7EB)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? _brand : _subtitleColor,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SimilarDishCard extends StatelessWidget {
  final String title;
  final String restaurant;
  final String price;
  final String asset;
  const _SimilarDishCard({
    required this.title,
    required this.restaurant,
    required this.price,
    required this.asset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Image.asset(
              asset,
              height: 90,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder:
                  (context, error, stackTrace) => const ColoredBox(
                    color: Color(0xFFF3F4F6),
                    child: SizedBox(
                      height: 90,
                      child: Center(
                        child: Icon(Icons.broken_image, color: Colors.black26),
                      ),
                    ),
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                  restaurant,
                  style: const TextStyle(
                    color: _subtitleColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      ' $price',
                      style: const TextStyle(
                        color: _title,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: _brand,
                      child: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final DishPost post;
  const _PostCard({required this.post});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.chat_bubble_outline, color: _brand, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  post.title.isNotEmpty ? post.title : 'ความคิดเห็นผู้ใช้',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _title,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            post.content,
            style: const TextStyle(
              color: _subtitleColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            post.createdAt,
            style: const TextStyle(
              color: Colors.black26,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
