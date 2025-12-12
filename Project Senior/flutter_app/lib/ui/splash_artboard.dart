import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// SplashArtboard replicates the Figma vector:
/// - Canvas size: 375 x 812
/// - Rounded corners: 20dp
/// - Fill: white
class SplashArtboard extends StatelessWidget {
  const SplashArtboard({super.key});

  static const double _artboardWidth = 375;
  static const double _artboardHeight = 812;
  static const double _cornerRadius = 20;
  static const Color _titleColor = Color(0xFF3D3D3D);
  static const Color _subtitleColor = Color(0xFF757575);

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: _artboardWidth,
        height: _artboardHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_cornerRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.white),
              // Brand block: [Icon] MealCare + tagline, positioned to match the mockup
              Positioned(
                left: 60,
                top: 360,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Logo box (asset with graceful fallback)
                    FutureBuilder<ByteData>(
                      future: rootBundle.load('assets/images/app_icon.png'),
                      builder: (context, snapshot) {
                        if (snapshot.hasData) {
                          return Image.asset(
                            'assets/images/app_icon.png',
                            width: 56,
                            height: 56,
                            filterQuality: FilterQuality.high,
                          );
                        }
                        return Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF9800), Color(0xFFFF6F00)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x22000000),
                                blurRadius: 12,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.restaurant,
                            color: Colors.white,
                            size: 32,
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'MealCare',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: _titleColor,
                            height: 1.1,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Plan Your Plate Prevent Diseases',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _subtitleColor,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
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