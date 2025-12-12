import 'package:flutter/material.dart';
import 'phone_frame.dart';
import 'login.dart';
import 'dart:async';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;
  Timer? _autoTimer;

  static const Color _titleColor = Color(0xFF3D3D3D);
  static const Color _subtitleColor = Color(0xFF757575);
  static const List<String> _images = [
    'assets/images/Main1.png',
    'assets/images/Main2.png',
    'assets/images/Main3.png',
    'assets/images/Main4.png',
  ];

  static const List<String> _titles = [
    'จัดมื้ออาหารสำหรับคุณ',
    'เลือกเป้าหมายสุขภาพ',
    'แนะนำเมนูที่เหมาะสม',
    'เริ่มต้นดูแลสุขภาพวันนี้',
  ];

  static const List<String> _descs = [
    'วางแผนมื้ออาหารอย่างสมดุล เพื่อสุขภาพที่ดีในทุกวัน',
    'ควบคุม น้ำตาล ลดน้ำหนัก หรือดูแลร่างกาย แอพพร้อมช่วยคุณ',
    'รับคำแนะนำเมนูอาหารที่ตรงกับความต้องการ และไลฟ์สไตล์ของคุณ',
    'ตั้งค่าความชอบและข้อจำกัด เพื่อเมนูที่ใช่สำหรับคุณ',
  ];

  void _next() {
    if (_index < 3) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } else {
      _autoTimer?.cancel();
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
    }
  }

  void _startAutoSlide() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final int next = (_index + 1) % 4;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _restartAuto() {
    _startAutoSlide();
  }

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _next,
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: 4,
                    onPageChanged: (i) {
                      setState(() => _index = i);
                      _restartAuto();
                    },
                    itemBuilder: (context, i) {
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            _images[i],
                            width: 200,
                            height: 200,
                            filterQuality: FilterQuality.high,
                            errorBuilder:
                                (context, error, stackTrace) => const SizedBox(
                                  width: 200,
                                  height: 200,
                                  child: ColoredBox(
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
                          const SizedBox(height: 48),
                          Text(
                            _titles[i],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: _titleColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              _descs[i],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: _subtitleColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          _DotsIndicator(activeIndex: _index, count: 4),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _GradientButton(
                    label: 'NEXT',
                    onPressed: () {
                      _next();
                      _restartAuto();
                    },
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _autoTimer?.cancel();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    );
                  },
                  child: const Text(
                    'Skip',
                    style: TextStyle(color: _subtitleColor, fontSize: 14),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _GradientButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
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
            child: const Center(
              child: Text(
                'NEXT',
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
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  final int activeIndex;
  final int count;
  const _DotsIndicator({required this.activeIndex, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final bool active = i == activeIndex;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? const Color(0xFFFF8A00) : const Color(0x33FF8A00),
          ),
        );
      }),
    );
  }
}