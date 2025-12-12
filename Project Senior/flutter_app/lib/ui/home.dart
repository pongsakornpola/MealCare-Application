import 'package:flutter/material.dart';
import 'phone_frame.dart';
import 'dish_detail.dart';
import 'search.dart';
import 'favorites.dart';
import 'all_menus.dart';
import 'all_posts.dart';
import 'profile.dart';
import 'camera_ai.dart';
import 'create_post.dart';
import 'post_detail.dart';
import '../services/favorites.dart';
import 'login.dart';
import 'package:flutter_app/services/api.dart';
import 'ai_support.dart';

// Restore auth redirect: require login before showing HomePage

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _chipBg = Color(0xFFF9FAFB);
const Color _brand = Color(0xFFFF8A00);

class _HomePageState extends State<HomePage> {
  int _selectedCategory = 0;
  bool _showOffer = false;
  bool _postsLoading = true;
  List<FeedPost> _posts = const [];
  List<Map<String, dynamic>> _recommendations = [];

  final List<_Category> _categories = const [
    _Category('All', Icons.category),
    _Category('Sweetie', Icons.icecream),
    _Category('Vegetables', Icons.eco),
    _Category('Protein', Icons.egg),
    _Category('Low Carb', Icons.local_dining),
  ];

  List<FeedPost> get _filteredPosts {
    if (_selectedCategory == 0) return _posts;
    final category = _categories[_selectedCategory];
    final label = category.label.toLowerCase();

    return _posts.where((p) {
      final tags = p.tags.map((t) => t.toLowerCase()).toList();
      if (label == 'sweetie') {
        return tags.any(
          (t) =>
              t.contains('sweet') ||
              t.contains('dessert') ||
              t.contains('snack'),
        );
      }
      if (label == 'vegetables') {
        return tags.any((t) => t.contains('veg') || t.contains('salad'));
      }
      if (label == 'protein') {
        return tags.any(
          (t) =>
              t.contains('protein') ||
              t.contains('meat') ||
              t.contains('chicken') ||
              t.contains('fish'),
        );
      }
      if (label == 'low carb') {
        return tags.any((t) => t.contains('low') || t.contains('keto'));
      }
      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    // Ensure user is authenticated before showing HomePage content.
    _ensureLoggedIn();
    // Ensure favorites are loaded for heart icons state.
    FavoritesService.instance.load();
    // Show promotion overlay after first frame so it doesn't block initial build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _showOffer = true);
      _loadPosts();
      _loadRecommendations();
    });
  }

  Future<void> _loadRecommendations() async {
    final recs = await ApiService.getRecommendations();
    if (mounted) {
      setState(() {
        _recommendations = recs;
      });
    }
  }

  Future<void> _ensureLoggedIn() async {
    try {
      final token = await ApiService.currentToken();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
      }
    } catch (_) {
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
    }
  }

  Future<void> _loadPosts() async {
    setState(() => _postsLoading = true);
    try {
      final items = await ApiServiceFeed.listPosts();
      if (!mounted) return;
      setState(() => _posts = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _posts = const []);
    } finally {
      if (mounted) setState(() => _postsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        drawer: const _AppDrawer(),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const AiSupportPage()));
          },
          backgroundColor: _brand,
          child: const Icon(Icons.smart_toy_outlined, color: Colors.white),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Header(onPromo: () => setState(() => _showOffer = true)),
                    const SizedBox(height: 16),
                    const Text(
                      'Hey Usertest123, Good Morning!',
                      style: TextStyle(
                        color: _title,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SearchBox(),
                    const SizedBox(height: 24),
                    _SectionHeader(title: 'All Categories'),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemBuilder: (context, i) {
                          final c = _categories[i];
                          final bool active = i == _selectedCategory;
                          return _CategoryChip(
                            label: c.label,
                            icon: c.icon,
                            active: active,
                            onTap: () {
                              if (i == 0) {
                                setState(() => _selectedCategory = 0);
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder:
                                        (_) =>
                                            SearchPage(initialQuery: c.label),
                                  ),
                                );
                              }
                            },
                          );
                        },
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemCount: _categories.length,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_recommendations.isNotEmpty) ...[
                      _SectionHeader(title: 'Recommend Menu'),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 260,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _recommendations.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(width: 16),
                          itemBuilder: (context, index) {
                            return _RecommendCard(
                              item: _recommendations[index],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    _SectionHeader(
                      title: 'All Menu',
                      onSeeAll: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AllPostsPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_postsLoading)
                      const LinearProgressIndicator(minHeight: 3)
                    else if (_filteredPosts.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 48,
                                color: _subtitle.withOpacity(0.5),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'ไม่พบรายการในหมวดหมู่นี้',
                                style: TextStyle(
                                  color: _subtitle,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      for (final p in _filteredPosts.take(10)) ...[
                        _PostCard(post: p),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ],
                ),
              ),
              if (_showOffer) ...[
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => setState(() => _showOffer = false),
                    onVerticalDragUpdate: (details) {
                      // Swipe down to dismiss the promotion overlay.
                      if (details.primaryDelta != null &&
                          details.primaryDelta! > 12) {
                        setState(() => _showOffer = false);
                      }
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(color: const Color(0x8C000000)),
                  ),
                ),
                Center(
                  child: _OfferCard(
                    onClose: () => setState(() => _showOffer = false),
                  ),
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: 0,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
            NavigationDestination(
              icon: Icon(Icons.favorite_outline),
              selectedIcon: Icon(Icons.favorite),
              label: 'Favorites',
            ),
            NavigationDestination(
              icon: Icon(Icons.camera_alt_outlined),
              selectedIcon: Icon(Icons.camera_alt),
              label: 'Camera',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
          onDestinationSelected: (i) {
            switch (i) {
              case 1:
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const SearchPage()));
                break;
              case 2:
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FavoritesPage()),
                );
                break;
              case 3:
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const CameraAiPage()));
                break;
              case 4:
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
                break;
              default:
                // Stay on Home.
                break;
            }
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback? onPromo;
  const _Header({super.key, this.onPromo});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Scaffold.of(context).openDrawer(),
          child: CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFFF3F4F6),
            child: const Icon(Icons.menu, color: Colors.black87),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MEALCARE',
              style: TextStyle(
                color: Colors.black87,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Plan Your Plate',
              style: TextStyle(
                color: _subtitle,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.star_border, color: Colors.black87),
          splashRadius: 20,
          onPressed: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const FavoritesPage()));
          },
        ),
      ],
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer();
  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text(
                'Profile',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text(
                'Create Post',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                );
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text(
                'Favorites',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FavoritesPage()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const SearchPage(),
            transitionsBuilder:
                (_, a, __, c) => FadeTransition(opacity: a, child: c),
          ),
        );
      },
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.transparent),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: const [
            Icon(Icons.search, color: _subtitle),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'ค้นหาเมนูอาหาร...',
                style: TextStyle(color: _subtitle, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _title,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        if (onSeeAll != null)
          InkWell(
            onTap: onSeeAll,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: const [
                  Text(
                    'See All',
                    style: TextStyle(
                      color: _brand,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: _brand, size: 18),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFF8A00) : Colors.white,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: active ? const Color(0xFFFF8A00) : const Color(0xFFE5E7EB),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color:
                    active ? const Color(0xFFFF8A00) : const Color(0xFF9CA3AF),
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: active ? Colors.white : const Color(0xFF4B5563),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Category {
  final String label;
  final IconData icon;
  const _Category(this.label, this.icon);
}

class _Dish {
  final String title;
  final String subtitle;
  final int fat;
  final int carb;
  final int protein;
  final int kcal;
  final String asset;
  const _Dish({
    required this.title,
    required this.subtitle,
    required this.fat,
    required this.carb,
    required this.protein,
    required this.kcal,
    required this.asset,
  });
}

class _DishCard extends StatelessWidget {
  final _Dish dish;
  final VoidCallback? onTap;
  const _DishCard({required this.dish, this.onTap});

  @override
  Widget build(BuildContext context) {
    final bool isAsset = dish.asset.startsWith('assets/');
    String imgUrl = dish.asset;
    if (!isAsset && !imgUrl.startsWith('http')) {
      if (imgUrl.startsWith('/')) {
        imgUrl = '${ApiService.baseUrl}$imgUrl';
      } else {
        imgUrl = '${ApiService.baseUrl}/$imgUrl';
      }
    }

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child:
                      !isAsset
                          ? Image.network(
                            imgUrl,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (context, error, stackTrace) => SizedBox(
                                  height: 200,
                                  width: double.infinity,
                                  child: const ColoredBox(
                                    color: Color(0xFFF3F4F6),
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
                            dish.asset,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (context, error, stackTrace) => SizedBox(
                                  height: 200,
                                  width: double.infinity,
                                  child: const ColoredBox(
                                    color: Color(0xFFF3F4F6),
                                    child: Center(
                                      child: Icon(
                                        Icons.broken_image,
                                        color: Colors.black26,
                                      ),
                                    ),
                                  ),
                                ),
                          ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          color: Color(0xFFFF8A00),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${dish.kcal} kcal',
                          style: const TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          dish.title,
                          style: const TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<List<FavoriteItem>>(
                        valueListenable: FavoritesService.instance.listenable,
                        builder: (context, list, _) {
                          final bool isFav = FavoritesService.instance
                              .isFavorite(dish.title);
                          return GestureDetector(
                            onTap: () async {
                              await FavoritesService.instance.toggle(
                                FavoriteItem(
                                  id: dish.title,
                                  title: dish.title,
                                  subtitle: dish.subtitle,
                                  image: dish.asset,
                                  kcal: dish.kcal.toDouble(),
                                  fat: dish.fat.toDouble(),
                                  carb: dish.carb.toDouble(),
                                  protein: dish.protein.toDouble(),
                                ),
                              );
                            },
                            child: Icon(
                              isFav ? Icons.favorite : Icons.favorite_border,
                              color:
                                  isFav
                                      ? const Color(0xFFFF8A00)
                                      : const Color(0xFF9CA3AF),
                              size: 24,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dish.subtitle,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Macro(
                        icon: Icons.water_drop_rounded,
                        label: '${dish.fat}g Fat',
                        color: Colors.redAccent,
                      ),
                      const SizedBox(width: 12),
                      _Macro(
                        icon: Icons.grass_rounded,
                        label: '${dish.carb}g Carb',
                        color: Colors.green,
                      ),
                      const SizedBox(width: 12),
                      _Macro(
                        icon: Icons.egg_alt_rounded,
                        label: '${dish.protein}g Protein',
                        color: Colors.blue,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final FeedPost post;
  const _PostCard({required this.post});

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

  @override
  Widget build(BuildContext context) {
    String _proxied(String url) {
      if (url.isEmpty) return url;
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

    final hasImage = post.imageUrl.trim().isNotEmpty;
    final imgUrl = _proxied(post.imageUrl.trim());

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => PostDetailPage(post: post)));
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Section
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child:
                      hasImage
                          ? Image.network(
                            imgUrl,
                            height: 220,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, __, ___) => Container(
                                  height: 220,
                                  color: Colors.grey.shade100,
                                  child: const Icon(
                                    Icons.image_not_supported,
                                    color: Colors.grey,
                                  ),
                                ),
                          )
                          : Container(
                            height: 140,
                            width: double.infinity,
                            color: const Color(0xFFFFF8E1),
                            child: const Icon(
                              Icons.restaurant,
                              size: 48,
                              color: Color(0xFFFF8A00),
                            ),
                          ),
                ),
                // Tags Overlay
                if (post.tags
                    .where((t) => !['ai', 'photo'].contains(t.toLowerCase()))
                    .isNotEmpty)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Wrap(
                      spacing: 6,
                      children:
                          post.tags
                              .where(
                                (t) =>
                                    !['ai', 'photo'].contains(t.toLowerCase()),
                              )
                              .take(2)
                              .map(
                                (t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '#$t',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _title,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Content Preview
                  if (post.content.isNotEmpty)
                    Text(
                      post.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _subtitle,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),

                  const SizedBox(height: 16),

                  // Nutrition Stats (Compact)
                  if (post.caloriesKcal > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF9F0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 18,
                            color: Colors.orange,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${post.caloriesKcal.round()} kcal',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _title,
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            width: 1,
                            height: 12,
                            color: Colors.orange.withOpacity(0.3),
                          ),
                          Text(
                            'P ${post.proteinG.round()}g',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _subtitle,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 16),
                  const Divider(height: 1, color: Color(0xFFF3F4F6)),
                  const SizedBox(height: 12),

                  // Footer
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1E0),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFFF8A00),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Color(0xFFFF8A00),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MealCare Chef',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _title,
                              ),
                            ),
                            Text(
                              _timeAgo(post.createdAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {},
                        child: const Icon(
                          Icons.favorite_border_rounded,
                          size: 22,
                          color: _subtitle,
                        ),
                      ),
                      const SizedBox(width: 16),
                      InkWell(
                        onTap: () {},
                        child: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 22,
                          color: _subtitle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicroMacro extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MicroMacro({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: _title,
          ),
        ),
      ],
    );
  }
}

class _Macro extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Macro({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: _title,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _OfferCard extends StatelessWidget {
  final VoidCallback onClose;
  const _OfferCard({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFD26A), Color(0xFFFF8A00)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (details) {
            if (details.primaryDelta != null && details.primaryDelta! > 12) {
              onClose();
            }
          },
          child: Stack(
            children: [
              Positioned(
                top: 10,
                right: 10,
                child: InkWell(
                  onTap: onClose,
                  child: const CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.close, size: 18, color: Colors.black87),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Benefits Offer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Sale 10%',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Premium',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 48,
                      width: 180,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white, width: 2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onClose,
                        child: const Text(
                          'GOT IT',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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

class _RecommendCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _RecommendCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final String title = item['title'] ?? '';
    final String subtitle = item['subtitle'] ?? '';
    final String asset = item['asset'] ?? '';
    final int kcal = item['kcal'] ?? 0;
    final int fat = item['fat'] ?? 0;
    final int carb = item['carb'] ?? 0;
    final int protein = item['protein'] ?? 0;
    final List<String> ingredients =
        (item['ingredients'] as List<dynamic>?)?.map((e) => '$e').toList() ??
        [];

    String imgUrl = asset;
    final bool isAsset = asset.startsWith('assets/');
    if (!isAsset && !imgUrl.startsWith('http')) {
      imgUrl = '${ApiService.baseUrl}/${imgUrl.replaceAll(RegExp(r'^/*'), '')}';
    }

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder:
                (_) => DishDetailPage(
                  dishId: int.tryParse(item['id'].toString()),
                  title: title,
                  subtitle: subtitle,
                  fat: fat,
                  carb: carb,
                  protein: protein,
                  kcal: kcal,
                  asset: asset,
                  ingredients: ingredients,
                ),
          ),
        );
      },
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child:
                      isAsset
                          ? Image.asset(
                            asset,
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                          : Image.network(
                            imgUrl,
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, __, ___) => Container(
                                  height: 120,
                                  color: Colors.grey.shade100,
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Colors.grey,
                                  ),
                                ),
                          ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          color: Color(0xFFFF8A00),
                          size: 14,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '$kcal',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _title,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _subtitle, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _MicroMacro(
                        label: 'Fat',
                        value: '$fat',
                        color: Colors.red,
                      ),
                      _MicroMacro(
                        label: 'Carb',
                        value: '$carb',
                        color: Colors.green,
                      ),
                      _MicroMacro(
                        label: 'Pro',
                        value: '$protein',
                        color: Colors.blue,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
