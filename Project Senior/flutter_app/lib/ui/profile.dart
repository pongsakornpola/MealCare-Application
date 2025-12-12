// Profile Page
import 'package:flutter/material.dart';
import 'phone_frame.dart';
import 'ai_support.dart';
import 'settings.dart';
import 'package:flutter_app/services/api.dart';
import 'package:flutter_app/services/ai_service.dart';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'home.dart';
import 'search.dart';
import 'favorites.dart';
import 'camera_ai.dart';
import 'package:flutter_app/screens/admin_menu_screen.dart';
import 'healthy_detail.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const Color _subtitleHint = Color(0xFF6B7280);
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    try {
      final me = await ApiService.me();
      final role = (me?.role ?? 'user').toLowerCase();
      if (!mounted) return;
      setState(() => _isAdmin = role == 'admin');
    } catch (_) {
      if (!mounted) return;
      setState(() => _isAdmin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        child: Icon(
                          Icons.arrow_back_ios_new,
                          color: Theme.of(context).colorScheme.onSurface,
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Profile',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      child: Icon(
                        Icons.more_horiz,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFFFA726), Color(0xFFFF8A00)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Image.asset(
                          'assets/images/8792047.png',
                          width: 52,
                          height: 52,
                          fit: BoxFit.contain,
                          errorBuilder:
                              (context, error, stackTrace) => Icon(
                                Icons.person,
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 32,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Usertest123',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'I Love Thai Food',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withOpacity(0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  children: [
                    _MenuItem(
                      icon: Icons.person_outline,
                      iconColor: const Color(0xFFFF6B3D),
                      label: 'Personal Info',
                      onTap: () => _showPending(context, 'Personal Info'),
                    ),
                    _MenuItem(
                      icon: Icons.health_and_safety_outlined,
                      iconColor: const Color(0xFF22C55E),
                      label: 'Healthy Detail',
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const HealthyDetailPage(),
                            ),
                          ),
                    ),
                    _MenuItem(
                      icon: Icons.help_outline,
                      iconColor: const Color(0xFFFF6B3D),
                      label: 'Support Center',
                      onTap: () => _showPending(context, 'Support Center'),
                    ),
                    _MenuItem(
                      icon: Icons.smart_toy_outlined,
                      iconColor: const Color(0xFF8B5CF6),
                      label: 'AI Support',
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AiSupportPage(),
                            ),
                          ),
                    ),
                    if (_isAdmin) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          'Admin Tools',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withOpacity(0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _MenuItem(
                        icon: Icons.admin_panel_settings_outlined,
                        iconColor: const Color(0xFFFF8A00),
                        label: 'จัดการข้อมูลหลังบ้าน (Admin)',
                        onTap:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AdminMenuScreen(),
                              ),
                            ),
                      ),
                    ],
                    _MenuItem(
                      icon: Icons.settings_outlined,
                      iconColor: const Color(0xFF3B82F6),
                      label: 'Settings',
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsPage(),
                            ),
                          ),
                    ),
                    _MenuItem(
                      icon: Icons.logout,
                      iconColor: const Color(0xFFEF4444),
                      label: 'Log Out',
                      onTap: () => _showPending(context, 'Log Out'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: 4,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.search),
              selectedIcon: Icon(Icons.search),
              label: 'Search',
            ),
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
              case 0:
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const HomePage()));
                break;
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
              default:
                // Stay on Profile
                break;
            }
          },
        ),
      ),
    );
  }

  void _showPending(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('กำลังเปิด $feature...'),
        duration: const Duration(milliseconds: 800),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData? icon;
  final String? assetPath;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  const _MenuItem({
    super.key,
    this.icon,
    this.assetPath,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (iconColor ?? Theme.of(context).primaryColor)
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child:
                    assetPath != null
                        ? Image.asset(
                          assetPath!,
                          width: 24,
                          height: 24,
                          color: iconColor,
                        )
                        : Icon(
                          icon ?? Icons.circle,
                          color: iconColor ?? Theme.of(context).primaryColor,
                          size: 24,
                        ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
