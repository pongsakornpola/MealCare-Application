import 'package:flutter/material.dart';
import 'phone_frame.dart';
import 'forgot_password.dart';
import 'sign_up.dart';
import 'home.dart';
import 'profile.dart';
import 'package:flutter_app/services/api.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _remember = false;
  bool _obscure = true;
  bool _loading = false;

  static const Color _darkBg = Color(0xFF0E1A2A);
  static const Color _hint = Color(0xFFAEB4BE);
  static const Color _label = Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();
    _email.addListener(_onInputChanged);
    _password.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor:
            _darkBg, // Changed from Colors.transparent to _darkBg to fix black screen issue
        body: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 180,
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(color: _darkBg),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SizedBox(height: 16),
                      Text(
                        'Log In',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Please sign in to your existing account',
                        style: TextStyle(
                          color: Color(0xFFCBD5E1),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.only(
                  top: 180,
                  left: 16,
                  right: 16,
                  bottom: 24,
                ),
                child: Container(
                  width: double.infinity, // Ensure container takes full width
                  constraints: BoxConstraints(
                    minHeight:
                        MediaQuery.of(context).size.height -
                        180 -
                        48, // Ensure it fills remaining space if needed
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 20,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'EMAIL',
                        style: TextStyle(
                          color: _label,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InputBox(
                        child: TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'example@gmail.com',
                            hintStyle: TextStyle(color: _hint),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'PASSWORD',
                        style: TextStyle(
                          color: _label,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InputBox(
                        child: TextField(
                          controller: _password,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '•••••••••••',
                            hintStyle: const TextStyle(color: _hint),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: const Color(0xFF9CA3AF),
                              ),
                              onPressed:
                                  () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Checkbox(
                            value: _remember,
                            onChanged:
                                (v) => setState(() => _remember = v ?? false),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                          const Text(
                            'Remember me',
                            style: TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordPage(),
                                ),
                              );
                            },
                            child: const Text(
                              'Forgot Password',
                              style: TextStyle(
                                color: Color(0xFFFF8A00),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _GradientButton(
                        label: _loading ? 'LOGGING IN...' : 'LOG IN',
                        enabled: !_loading,
                        onPressed:
                            _loading
                                ? null
                                : () async {
                                  final email = _email.text.trim();
                                  final pass = _password.text;
                                  if (email.isEmpty || pass.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'กรุณากรอกอีเมลและรหัสผ่านให้ครบถ้วน',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  setState(() => _loading = true);
                                  try {
                                    await ApiService.logout();
                                    final result = await ApiService.login(
                                      email: email,
                                      password: pass,
                                    );
                                    if (result == null) {
                                      // ลองตรวจสอบว่าอีเมลมีอยู่จริงหรือไม่ เพื่อแจ้งข้อความที่เหมาะสม
                                      final exists =
                                          await ApiService.checkEmailRegistered(
                                            email,
                                          );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            exists
                                                ? 'เข้าสู่ระบบไม่สำเร็จ อีเมลหรือรหัสผ่านไม่ถูกต้อง'
                                                : 'อีเมลนี้ยังไม่ได้สมัครสมาชิก กรุณาสมัครก่อนเข้าสู่ระบบ',
                                          ),
                                        ),
                                      );
                                    } else {
                                      final meInfo = await ApiService.me();
                                      final role =
                                          (meInfo?.role ?? result.user.role)
                                              .toLowerCase();
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'ยินดีต้อนรับ ${result.user.name.isEmpty ? result.user.email : result.user.name}',
                                          ),
                                        ),
                                      );
                                      if (!mounted) return;
                                      // เปลี่ยนให้ทุกบทบาทไปที่หน้า Home ก่อน
                                      // เพื่อให้เข้าถึงเมนูหลักและแถบนำทางด้านล่างได้ทันที
                                      Navigator.of(context).pushReplacement(
                                        MaterialPageRoute(
                                          builder: (_) => const HomePage(),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'เกิดข้อผิดพลาด: ${e.toString()}',
                                        ),
                                      ),
                                    );
                                  } finally {
                                    if (mounted)
                                      setState(() => _loading = false);
                                  }
                                },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account? ",
                            style: TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 14,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SignUpPage(),
                                ),
                              );
                            },
                            child: const Text(
                              'SIGN UP',
                              style: TextStyle(
                                color: Color(0xFFFF8A00),
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Or',
                          style: TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          _SocialIcon(
                            color: Color(0xFF3B5998),
                            icon: Icons.facebook,
                          ),
                          SizedBox(width: 24),
                          _SocialIcon(
                            color: Color(0xFF1DA1F2),
                            icon: Icons.alternate_email,
                          ),
                          SizedBox(width: 24),
                          _SocialIcon(color: Colors.black, icon: Icons.apple),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InputBox extends StatelessWidget {
  final Widget child;
  const _InputBox({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  const _GradientButton({
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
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
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialIcon extends StatelessWidget {
  final Color color;
  final IconData icon;
  const _SocialIcon({required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 28,
      backgroundColor: color,
      child: Icon(icon, color: Colors.white),
    );
  }
}
