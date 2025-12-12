import 'package:flutter/material.dart';
import 'phone_frame.dart';
import 'login.dart';
import 'health_info.dart';
import 'package:flutter_app/services/api.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _password2 = TextEditingController();

  bool _showPassword = false;
  bool _showPassword2 = false;
  bool _loading = false;

  static const Color _darkBg = Color(0xFF0E1A2A);
  static const Color _hint = Color(0xFFAEB4BE);
  static const Color _label = Color(0xFF6B7280);

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: _darkBg, // Changed from Colors.transparent to _darkBg
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(
                  top: 180,
                  left: 16,
                  right: 16,
                  bottom: 24,
                ),
                child: Container(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.of(context).size.height - 180 - 48,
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
                        'NAME',
                        style: TextStyle(
                          color: _label,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InputBox(
                        child: TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'John doe',
                            hintStyle: TextStyle(color: _hint),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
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
                      const SizedBox(height: 16),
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
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _password,
                                obscureText: !_showPassword,
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: '••••••••',
                                  hintStyle: TextStyle(color: _hint),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'RE-TYPE PASSWORD',
                        style: TextStyle(
                          color: _label,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InputBox(
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _password2,
                                obscureText: !_showPassword2,
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: '••••••••',
                                  hintStyle: TextStyle(color: _hint),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  () => setState(
                                    () => _showPassword2 = !_showPassword2,
                                  ),
                              icon: Icon(
                                _showPassword2
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _GradientButton(
                        label: _loading ? 'SIGNING UP...' : 'SIGN UP',
                        onPressed:
                            _loading
                                ? null
                                : () async {
                                  final name = _name.text.trim();
                                  final email = _email.text.trim();
                                  final p1 = _password.text;
                                  final p2 = _password2.text;
                                  if (email.isEmpty ||
                                      p1.isEmpty ||
                                      p2.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'กรุณากรอกข้อมูลให้ครบถ้วน',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (p1 != p2) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('รหัสผ่านไม่ตรงกัน'),
                                      ),
                                    );
                                    return;
                                  }
                                  setState(() => _loading = true);
                                  try {
                                    final exists =
                                        await ApiService.checkEmailRegistered(
                                          email,
                                        );
                                    if (exists) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'สมัครสมาชิกไม่สำเร็จ: อีเมลนี้ถูกใช้แล้ว',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    final ok = await ApiService.register(
                                      name: name,
                                      email: email,
                                      password: p1,
                                    );
                                    if (!ok) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'สมัครสมาชิกไม่สำเร็จ อีเมลอาจถูกใช้แล้ว',
                                          ),
                                        ),
                                      );
                                    } else {
                                      // Auto login after registration
                                      final auth = await ApiService.login(
                                        email: email,
                                        password: p1,
                                      );
                                      if (auth != null) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('สมัครสมาชิกสำเร็จ'),
                                          ),
                                        );
                                        if (!mounted) return;
                                        Navigator.of(context).pushReplacement(
                                          MaterialPageRoute(
                                            builder:
                                                (_) => const HealthInfoPage(),
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'สมัครสมาชิกสำเร็จ กรุณาเข้าสู่ระบบ',
                                            ),
                                          ),
                                        );
                                        if (!mounted) return;
                                        Navigator.of(context).pushReplacement(
                                          MaterialPageRoute(
                                            builder: (_) => const LoginPage(),
                                          ),
                                        );
                                      }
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
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 180,
                child: Container(
                  width: double.infinity,
                  color: _darkBg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Colors.black,
                            ),
                            splashRadius: 20,
                            onPressed:
                                () => Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const LoginPage(),
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Sign Up',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Please sign up to get started',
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
  const _GradientButton({required this.label, required this.onPressed});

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
            onTap: onPressed,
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
