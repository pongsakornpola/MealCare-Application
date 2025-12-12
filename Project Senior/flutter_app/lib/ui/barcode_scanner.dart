import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../services/api.dart';
import 'phone_frame.dart';

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});
  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  late MobileScannerController _controller;
  String? _lastCode;
  BarcodeProduct? _product;
  bool _loading = false;
  bool _notFound = false;
  String? _errorMessage; // New error state
  bool _isTorchOn = false;
  int _quarterTurns = 0; // State to handle manual rotation
  DateTime? _lastScanTime; // Throttling
  double _zoomFactor = 0.0; // Zoom level (0.0 to 1.0)

  @override
  void initState() {
    super.initState();
    // Support all formats by default (QR & Barcode)
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.all],
      autoStart: true,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _takePictureAndAnalyze() async {
    try {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (photo == null) return;

      setState(() {
        _loading = true;
        _errorMessage = null;
        _product = null;
        _notFound = false;
      });

      final bytes = await File(photo.path).readAsBytes();
      final base64Image = base64Encode(bytes);

      // Show processing snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กำลังวิเคราะห์ภาพอาหารด้วย AI...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      final result = await ApiServiceAI.analyzeImageNutrition(
        imageBase64: base64Image,
      );

      if (!mounted) return;

      if (result != null) {
        // Map ImageNutritionResult to BarcodeProduct for display
        final aiProduct = BarcodeProduct(
          code: 'AI-SCAN',
          name: result.nameTh.isNotEmpty ? result.nameTh : result.nameEn,
          brand: 'AI Analysis',
          imageUrl: '', // No URL for local image yet
          ingredients: result.healthTips, // Show tips in ingredients section
          calories: result.energyKcal,
          protein: result.proteinG,
          carbs: result.carbsG,
          fat: result.fatG,
          estimated: true,
        );

        setState(() {
          _product = aiProduct;
          _notFound = false;
        });
      } else {
        setState(() {
          _errorMessage = 'ไม่สามารถวิเคราะห์ภาพได้';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'เกิดข้อผิดพลาดในการวิเคราะห์: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _lookup(String code) async {
    if (_loading) return;

    // Pause camera immediately to prevent freezing/resource issues
    await _controller.stop();

    // Show visual feedback that lookup is starting
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('กำลังค้นหา: $code ...'),
        duration: const Duration(seconds: 1),
        backgroundColor: Colors.blue,
      ),
    );

    setState(() {
      _loading = true;
      _product = null;
      _notFound = false;
      _errorMessage = null;
    });
    try {
      final p = await ApiService.fetchBarcodeProduct(code);
      if (!mounted) return;
      setState(() {
        _product = p;
        _notFound = p == null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          if (e.toString().contains('Connection error') ||
              e.toString().contains('Failed to connect') ||
              e.toString().contains('timeout')) {
            _errorMessage =
                'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้\n(Time out / Connection Error)';
          } else {
            _errorMessage = 'เกิดข้อผิดพลาด: $e';
          }
        });
      }
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
        });
    }
  }

  void _resetScan() {
    setState(() {
      _lastCode = null;
      _product = null;
      _notFound = false;
      _errorMessage = null;
      _loading = false;
    });
    _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // 1. Full screen scanner
            RotatedBox(
              quarterTurns: _quarterTurns,
              child: MobileScanner(
                controller: _controller,
                onDetect: (capture) {
                  final List<Barcode> barcodes = capture.barcodes;
                  if (barcodes.isEmpty) return;
                  final raw = barcodes.first.rawValue ?? '';
                  if (raw.isEmpty) return;

                  // Debug: Show detection immediately
                  // if (_lastCode != raw) {
                  //   debugPrint('Detected: $raw');
                  // }

                  if (_lastCode == raw) return;

                  // Throttle scans to prevent freezing
                  final now = DateTime.now();
                  if (_lastScanTime != null &&
                      now.difference(_lastScanTime!) <
                          const Duration(milliseconds: 1000)) {
                    return;
                  }
                  _lastScanTime = now;

                  setState(() {
                    _lastCode = raw;
                  });
                  _lookup(raw);
                },
              ),
            ),

            // 2. Overlay (Scanner Frame)
            Positioned.fill(
              child: CustomPaint(painter: ScannerOverlayPainter()),
            ),

            // Zoom Slider (New)
            Positioned(
              right: 16,
              top: 100,
              bottom: 100,
              child: RotatedBox(
                quarterTurns: 3, // Vertical slider
                child: SizedBox(
                  width: 300,
                  child: Slider(
                    value: _zoomFactor,
                    min: 0.0,
                    max: 1.0,
                    activeColor: Colors.white,
                    inactiveColor: Colors.white24,
                    onChanged: (value) {
                      setState(() {
                        _zoomFactor = value;
                      });
                      _controller.setZoomScale(value);
                    },
                  ),
                ),
              ),
            ),

            // 3. Top Controls (Back & Flash)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Back Button
                      CircleAvatar(
                        backgroundColor: Colors.black45,
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      // Title
                      const Text(
                        'Scan QR / Barcode',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              blurRadius: 4,
                              color: Colors.black,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          // Rotate Button
                          CircleAvatar(
                            backgroundColor: Colors.black45,
                            child: IconButton(
                              icon: const Icon(
                                Icons.rotate_right,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                setState(() {
                                  _quarterTurns = (_quarterTurns + 1) % 4;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Flash Toggle
                          CircleAvatar(
                            backgroundColor:
                                _isTorchOn ? Colors.white : Colors.black45,
                            child: IconButton(
                              icon: Icon(
                                _isTorchOn ? Icons.flash_on : Icons.flash_off,
                                color: _isTorchOn ? Colors.black : Colors.white,
                              ),
                              onPressed: () {
                                _controller.toggleTorch();
                                setState(() {
                                  _isTorchOn = !_isTorchOn;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Hint for Flash
            Positioned(
              top: 80,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'เปิดไฟฉายหากแสงน้อย',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ),
            ),

            // 4. Loading Indicator
            if (_loading)
              const Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),

            // 5. Result Card (Bottom Sheet style)
            if (_product != null || _notFound || _errorMessage != null)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 10,
                        offset: Offset(0, -5),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_errorMessage != null) ...[
                        const Icon(
                          Icons.wifi_off,
                          color: Colors.orange,
                          size: 48,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'ตรวจสอบ IP และ WiFi ให้ตรงกัน',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _resetScan,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('ลองใหม่'),
                          ),
                        ),
                      ] else if (_notFound) ...[
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 48,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'ไม่พบสินค้า ($_lastCode)',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'สินค้านี้อาจยังไม่มีในฐานข้อมูล',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ElevatedButton(
                              onPressed: _resetScan,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey[200],
                                foregroundColor: Colors.black,
                              ),
                              child: const Text('สแกนใหม่'),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: _takePictureAndAnalyze,
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('ถ่ายรูป (AI)'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ] else if (_product != null) ...[
                        _ProductCard(p: _product!),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _resetScan,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF111827),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('สแกนต่อ'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // 6. Hint Text (if no result)
            if (_product == null &&
                !_notFound &&
                !_loading &&
                _errorMessage == null)
              Positioned(
                bottom: 80,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    const Text(
                      'วางบาร์โค้ดหรือ QR Code ในกรอบ',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        shadows: [
                          Shadow(
                            blurRadius: 4,
                            color: Colors.black,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _lastCode != null ? 'ล่าสุด: $_lastCode' : '',
                      style: const TextStyle(
                        color: Colors.white30,
                        fontSize: 12,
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
}

class ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.fill;

    // Scan Area (Center)
    final scanW = size.width * 0.8;
    final scanH = scanW * 0.6; // Barcode ratio
    final left = (size.width - scanW) / 2;
    final top = (size.height - scanH) / 2;

    final r = Rect.fromLTWH(left, top, scanW, scanH);

    // Draw background with hole
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
        Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(12))),
      ),
      paint,
    );

    // Draw Corners
    final cornerPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;

    final cornerSize = 24.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(r.left, r.top + cornerSize)
        ..lineTo(r.left, r.top)
        ..lineTo(r.left + cornerSize, r.top),
      cornerPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(r.right - cornerSize, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right, r.top + cornerSize),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(r.left, r.bottom - cornerSize)
        ..lineTo(r.left, r.bottom)
        ..lineTo(r.left + cornerSize, r.bottom),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(r.right - cornerSize, r.bottom)
        ..lineTo(r.right, r.bottom)
        ..lineTo(r.right, r.bottom - cornerSize),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ProductCard extends StatelessWidget {
  final BarcodeProduct p;
  const _ProductCard({required this.p});
  @override
  Widget build(BuildContext context) {
    return Container(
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
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (p.estimated)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.auto_awesome, size: 14, color: Colors.amber),
                  SizedBox(width: 4),
                  Text(
                    'ข้อมูลประมาณการโดย AI',
                    style: TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child:
                    p.imageUrl.isNotEmpty
                        ? Image.network(
                          p.imageUrl,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (_, __, ___) =>
                                  const SizedBox(width: 60, height: 60),
                        )
                        : const SizedBox(width: 60, height: 60),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p.brand,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _macro('พลังงาน', p.calories),
              _macro('โปรตีน', p.protein),
              _macro('คาร์บ', p.carbs),
              _macro('ไขมัน', p.fat),
            ],
          ),
          const SizedBox(height: 8),
          if (p.ingredients.isNotEmpty)
            Text(
              'ส่วนผสม: ${p.ingredients}',
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _macro(String label, double? value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        value != null ? '$label - ${value!.round()}' : '$label - ?',
        style: const TextStyle(
          color: Color(0xFF6B7280),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
