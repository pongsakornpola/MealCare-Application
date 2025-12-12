import 'package:flutter/material.dart';
import 'phone_frame.dart';
import '../services/api.dart';
import 'post_detail.dart';

const Color _title = Color(0xFF111827);
const Color _subtitle = Color(0xFF6B7280);
const Color _chipBg = Color(0xFFF9FAFB);
const Color _brand = Color(0xFFFF8A00);

class AllPostsPage extends StatefulWidget {
  const AllPostsPage({super.key});

  @override
  State<AllPostsPage> createState() => _AllPostsPageState();
}

class _AllPostsPageState extends State<AllPostsPage> {
  bool _loading = true;
  List<FeedPost> _posts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ApiServiceFeed.listPosts();
      if (!mounted) return;
      setState(() => _posts = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _posts = const []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Material(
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
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'โพสต์ทั้งหมด',
                          style: TextStyle(
                            color: _title,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        child: IconButton(
                          icon: const Icon(
                            Icons.refresh,
                            color: Colors.black87,
                          ),
                          splashRadius: 22,
                          onPressed: _load,
                        ),
                      ),
                    ],
                  ),
                ),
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
                      if (!_loading && _posts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'ยังไม่มีโพสต์ในระบบ',
                            style: TextStyle(
                              color: _subtitle,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else ...[
                        for (final p in _posts) ...[
                          _PostCard(post: p),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final FeedPost post;
  const _PostCard({required this.post});

  @override
  Widget build(BuildContext context) {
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

    final hasImage = post.imageUrl.trim().isNotEmpty;
    final imgUrl = _proxied(post.imageUrl.trim());

    return InkWell(
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => PostDetailPage(post: post)));
      },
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
            if (hasImage)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Image.network(
                  imgUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, __, ___) => SizedBox(
                        height: 180,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: const TextStyle(
                      color: _title,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    post.content.length > 160
                        ? post.content.substring(0, 160) + '…'
                        : post.content,
                    style: const TextStyle(color: _subtitle, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: -8,
                    children:
                        post.tags
                            .take(6)
                            .map(
                              (t) => Chip(
                                label: Text(t),
                                backgroundColor: _chipBg,
                              ),
                            )
                            .toList(),
                  ),
                  const SizedBox(height: 8),
                  if (post.caloriesKcal > 0 ||
                      post.proteinG > 0 ||
                      post.carbsG > 0 ||
                      post.fatG > 0)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              _Macro(label: 'ไขมัน', value: post.fatG.round()),
                              _Macro(
                                label: 'คาร์บ',
                                value: post.carbsG.round(),
                              ),
                              _Macro(
                                label: 'โปรตีน',
                                value: post.proteinG.round(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'พลังงาน - ${post.caloriesKcal.round()}',
                          style: const TextStyle(
                            color: _subtitle,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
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
