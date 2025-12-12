import 'package:flutter/material.dart';
import 'phone_frame.dart';
import '../services/api.dart';
import '../services/favorites.dart';

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _brand = Color(0xFFFF8A00);

class PostDetailPage extends StatefulWidget {
  final FeedPost post;
  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  bool _ctaVisible = true;

  String _timeAgo(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'เมื่อสักครู่';
    try {
      final date = DateTime.parse(dateStr);
      final diff = DateTime.now().difference(date);
      if (diff.inDays > 30) {
        return '${date.day}/${date.month}/${date.year}';
      }
      if (diff.inDays > 0) return '${diff.inDays} วันที่แล้ว';
      if (diff.inHours > 0) return '${diff.inHours} ชม. ที่แล้ว';
      if (diff.inMinutes > 0) return '${diff.inMinutes} นาทีที่แล้ว';
      return 'เมื่อสักครู่';
    } catch (_) {
      return 'เมื่อสักครู่';
    }
  }

  String _proxied(String url) {
    if (url.isEmpty) return url;

    // Handle local paths (e.g. /uploads/...)
    if (!url.startsWith('http') && !url.startsWith('assets/')) {
      if (url.startsWith('/')) {
        return '${ApiService.baseUrl}$url';
      } else {
        return '${ApiService.baseUrl}/$url';
      }
    }

    Uri? u;
    try {
      u = Uri.parse(url);
    } catch (_) {
      u = null;
    }
    if (u == null) return url;
    final host = u.host.toLowerCase();
    const allowed = {
      'images.unsplash.com',
      'source.unsplash.com',
      'pixabay.com',
      'cdn.pixabay.com',
      'images.pexels.com',
      'pexels.com',
    };
    if (!allowed.contains(host)) return url;
    final base = ApiService.baseUrl;
    return '$base/api/image-proxy?url=${Uri.encodeComponent(url)}';
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final hasImage = post.imageUrl.trim().isNotEmpty;
    final imgUrl = _proxied(post.imageUrl.trim());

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
                    Stack(
                      children: [
                        hasImage
                            ? Image.network(
                              imgUrl,
                              height: 300,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (_, __, ___) => const ColoredBox(
                                    color: Color(0xFFF3F4F6),
                                    child: SizedBox(
                                      height: 300,
                                      child: Center(
                                        child: Icon(
                                          Icons.broken_image,
                                          color: Colors.black26,
                                        ),
                                      ),
                                    ),
                                  ),
                            )
                            : Image.asset(
                              'assets/images/Vector.png',
                              height: 300,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (_, __, ___) => const ColoredBox(
                                    color: Color(0xFFF3F4F6),
                                    child: SizedBox(
                                      height: 300,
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
                          top: 16,
                          left: 16,
                          child: Material(
                            color: Colors.white.withOpacity(0.9),
                            shape: const CircleBorder(),
                            elevation: 4,
                            child: IconButton(
                              icon: const Icon(
                                Icons.arrow_back,
                                color: Colors.black87,
                                size: 20,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              padding: EdgeInsets.zero,
                              splashRadius: 24,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ],
                    ),

                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Author Header
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF1E0),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFFF8A00),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.restaurant_menu,
                                  color: Color(0xFFFF8A00),
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'MealCare Chef',
                                    style: TextStyle(
                                      color: _title,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _timeAgo(post.createdAt),
                                    style: const TextStyle(
                                      color: _subtitle,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: const [
                                    Icon(
                                      Icons.star_rounded,
                                      color: Color(0xFFFFC107),
                                      size: 18,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '4.8',
                                      style: TextStyle(
                                        color: _title,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          Text(
                            post.title,
                            style: const TextStyle(
                              color: _title,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Tags
                          if (post.tags.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children:
                                  post.tags
                                      .map(
                                        (t) => Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF9FAFB),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFE5E7EB),
                                            ),
                                          ),
                                          child: Text(
                                            '#$t',
                                            style: const TextStyle(
                                              color: _subtitle,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),

                          const SizedBox(height: 24),

                          // Nutrition Grid
                          if (post.caloriesKcal > 0)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFF3F4F6),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0A000000),
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _DetailMacro(
                                    label: 'แคลอรี่',
                                    value: '${post.caloriesKcal.round()}',
                                    unit: 'kcal',
                                    icon: Icons.local_fire_department_rounded,
                                    color: Colors.orange,
                                  ),
                                  _DetailMacro(
                                    label: 'โปรตีน',
                                    value: '${post.proteinG.round()}',
                                    unit: 'g',
                                    icon: Icons.egg_alt_rounded,
                                    color: Colors.blue,
                                  ),
                                  _DetailMacro(
                                    label: 'คาร์บ',
                                    value: '${post.carbsG.round()}',
                                    unit: 'g',
                                    icon: Icons.grass_rounded,
                                    color: Colors.green,
                                  ),
                                  _DetailMacro(
                                    label: 'ไขมัน',
                                    value: '${post.fatG.round()}',
                                    unit: 'g',
                                    icon: Icons.water_drop_rounded,
                                    color: Colors.redAccent,
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 24),

                          const Text(
                            'รายละเอียด',
                            style: TextStyle(
                              color: _title,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            post.content,
                            style: const TextStyle(
                              color: Color(0xFF4B5563),
                              fontSize: 15,
                              height: 1.8,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Ingredients Section
                          Builder(
                            builder: (context) {
                              final ings = _extractIngredients(post);
                              if (ings.isEmpty) return const SizedBox.shrink();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ส่วนผสมหลัก',
                                    style: TextStyle(
                                      color: _title,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 16,
                                    children:
                                        ings
                                            .map(
                                              (i) => _IngredientBubble(
                                                label: i.label,
                                                icon: i.icon,
                                                allergy: i.allergy,
                                              ),
                                            )
                                            .toList(),
                                  ),
                                ],
                              );
                            },
                          ),

                          SizedBox(height: _ctaVisible ? 120 : 32),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // CTA Floating
              if (_ctaVisible)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20,
                  child: Dismissible(
                    key: const ValueKey('post-fav-cta'),
                    direction: DismissDirection.down,
                    onDismissed: (_) {
                      if (mounted) setState(() => _ctaVisible = false);
                    },
                    child: _FavoriteCTA(post: post),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailMacro extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  const _DetailMacro({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          '$value$unit',
          style: const TextStyle(
            color: _title,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(label, style: const TextStyle(color: _subtitle, fontSize: 11)),
      ],
    );
  }
}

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
              color: Colors.white24,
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

class _IngredientItem {
  final String label;
  final IconData icon;
  final bool allergy;
  _IngredientItem(this.label, this.icon, {this.allergy = false});
}

class _IngredientBubble extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool allergy;
  const _IngredientBubble({
    required this.label,
    required this.icon,
    this.allergy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF2E8),
            borderRadius: BorderRadius.circular(32),
          ),
          child: Icon(icon, color: _brand),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 100,
          child: Text(
            allergy ? '$label (Allergy)' : label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _subtitle,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// แม็ปแท็กและชื่อโพสต์ให้เป็นส่วนผสมเบื้องต้น
List<_IngredientItem> _extractIngredients(FeedPost post) {
  final title = post.title.toLowerCase();
  final tags = post.tags.map((t) => t.toLowerCase()).toList();
  bool has(String key) =>
      title.contains(key) || tags.any((t) => t.contains(key));

  final List<_IngredientItem> out = [];
  void add(String label, IconData icon, {bool allergy = false}) {
    if (out.any((e) => e.label == label)) return;
    out.add(_IngredientItem(label, icon, allergy: allergy));
  }

  // โปรตีน
  if (has('chicken') || has('ไก่') || has('อกไก่'))
    add('Chicken', Icons.set_meal);
  if (has('pork') || has('หมู')) add('Pork', Icons.set_meal);
  if (has('beef') || has('เนื้อ')) add('Beef', Icons.set_meal);
  if (has('shrimp') || has('กุ้ง')) add('Shrimp', Icons.set_meal);
  if (has('fish') || has('ปลา')) add('Fish', Icons.set_meal);
  if (has('tofu') || has('เต้าหู้')) add('Tofu', Icons.set_meal);
  if (has('egg') || has('ไข่') || has('ไข่ดาว')) add('Egg', Icons.egg);

  // คาร์บ/ธัญพืช
  if (has('rice') || has('ข้าว') || has('โจ๊ก') || has('congee'))
    add('Rice', Icons.rice_bowl);
  if (has('noodle') || has('ก๋วยเตี๋ยว') || has('บะหมี่'))
    add('Noodle', Icons.dinner_dining);
  if (has('bread') || has('ขนมปัง')) add('Bread', Icons.bakery_dining);

  // ผัก/สมุนไพร
  if (has('basil') || has('holy basil') || has('กระเพรา') || has('กะเพรา'))
    add('Basil', Icons.eco);
  if (has('onion') || has('หัวหอม') || has('ต้นหอม'))
    add('Onion', Icons.set_meal, allergy: has('allergy') || has('แพ้'));
  if (has('garlic') || has('กระเทียม')) add('Garlic', Icons.restaurant_menu);
  if (has('chilli') || has('chili') || has('พริก'))
    add('Chilli', Icons.local_fire_department);
  if (has('mushroom') || has('เห็ด')) add('Mushroom', Icons.park);
  if (has('broccoli') || has('บร็อคโคลี่')) add('Broccoli', Icons.grass);
  if (has('carrot') || has('แครอท')) add('Carrot', Icons.grass);

  // เครื่องปรุง
  if (has('salt') || has('เกลือ')) add('Salt', Icons.water_drop);
  if (has('pepper') || has('พริกไทย')) add('Pepper', Icons.water_drop);
  if (has('soy sauce') || has('ซีอิ๊ว')) add('Soy Sauce', Icons.soup_kitchen);
  if (has('oyster sauce') || has('น้ำมันหอย'))
    add('Oyster Sauce', Icons.soup_kitchen);
  if (has('oil') || has('น้ำมัน')) add('Cooking Oil', Icons.soup_kitchen);
  if (has('sugar') || has('น้ำตาล')) add('Sugar', Icons.water_drop);

  // จำกัดจำนวนเพื่อความกระชับเหมือนตัวอย่าง
  if (out.length > 6) return out.take(6).toList();
  return out;
}

class _FavoriteCTA extends StatelessWidget {
  final FeedPost post;
  const _FavoriteCTA({required this.post});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Color(0xFFFFF2E8)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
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
          const SizedBox(height: 8),
          Row(
            children: const [
              Icon(Icons.star, color: _brand, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'คุณชอบเมนูนี้หรือไม่ ?\nบันทึกลงเมนูรายการโปรดของคุณสิ',
                  style: TextStyle(
                    color: _subtitle,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _brand,
                shape: const StadiumBorder(),
              ),
              onPressed: () async {
                final item = FavoriteItem(
                  id: 'post:${post.id}',
                  title: post.title,
                  subtitle:
                      post.content.length > 60
                          ? post.content.substring(0, 60) + '…'
                          : post.content,
                  image: post.imageUrl,
                  tags: post.tags,
                );
                await FavoritesService.instance.toggle(item);
                final added = FavoritesService.instance.isFavorite(item.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      added
                          ? 'เพิ่มลงรายการโปรดแล้ว'
                          : 'นำออกจากรายการโปรดแล้ว',
                    ),
                  ),
                );
              },
              child: const Text(
                'เพิ่มลงในรายการโปรด',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
