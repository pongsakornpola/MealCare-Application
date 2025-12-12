import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_app/services/api.dart';
import 'package:flutter_app/ui/camera_screen.dart';
import 'phone_frame.dart';

class ImageNutritionPage extends StatefulWidget {
  const ImageNutritionPage({super.key});

  @override
  State<ImageNutritionPage> createState() => _ImageNutritionPageState();
}

class _ImageNutritionPageState extends State<ImageNutritionPage> {
  Uint8List? _imageBytes;
  String? _mimeType;
  bool _loading = false;
  ImageNutritionResult? _result;
  final TextEditingController _nameHint = TextEditingController();

  Future<void> _openCamera() async {
    try {
      final path = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const CameraScreen()),
      );
      if (path != null) {
        final file = XFile(path);
        final bytes = await file.readAsBytes();
        setState(() {
          _imageBytes = bytes;
          _mimeType = file.mimeType ?? 'image/jpeg';
          _result = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error opening camera: $e')));
    }
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: src,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _imageBytes = bytes;
        _mimeType = file.mimeType ?? 'image/jpeg';
        _result = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เลือก/ถ่ายรูปไม่สำเร็จ: $e')));
    }
  }

  Future<void> _analyze() async {
    if (_imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาเลือกรูปหรือถ่ายรูปก่อน')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final b64 = base64Encode(_imageBytes!);
      final res = await ApiServiceAI.analyzeImageNutrition(
        imageBase64: b64,
        mimeType: _mimeType ?? 'image/jpeg',
        nameHint: _nameHint.text.trim().isEmpty ? null : _nameHint.text.trim(),
      );
      if (!mounted) return;
      if (res == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('วิเคราะห์ไม่สำเร็จหรือเซิร์ฟเวอร์ตอบกลับผิดพลาด'),
          ),
        );
      }
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceAll('Exception: ', '');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('วิเคราะห์ภาพไม่สำเร็จ: $msg')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _macroChip(String title, double? value, {String unit = ''}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value == null ? '-' : value.toStringAsFixed(1),
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w700,
            ),
          ),
          if (unit.isNotEmpty)
            Text(
              ' $unit',
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameHint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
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
                    const Text(
                      'AI Nutrition',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: double.infinity,
                            height: 220,
                            color: const Color(0xFFF3F4F6),
                            child:
                                _imageBytes == null
                                    ? const Center(
                                      child: Icon(
                                        Icons.image,
                                        size: 64,
                                        color: Color(0xFF9CA3AF),
                                      ),
                                    )
                                    : Image.memory(
                                      _imageBytes!,
                                      fit: BoxFit.cover,
                                    ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('ถ่ายภาพ'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF8A00),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: _openCamera,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.photo_library),
                                label: const Text('เลือกรูปจากเครื่อง'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  side: const BorderSide(
                                    color: Color(0xFFFF8A00),
                                  ),
                                  foregroundColor: const Color(0xFFFF8A00),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => _pick(ImageSource.gallery),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _nameHint,
                          decoration: const InputDecoration(
                            labelText: 'ชื่อเมนู (ถ้ามี) เพื่อช่วย AI',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.insights),
                            label: const Text('วิเคราะห์โภชนาการ'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF111827),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _loading ? null : _analyze,
                          ),
                        ),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(minHeight: 3),
                          ),
                        const SizedBox(height: 16),
                        if (_result != null) ...[
                          if (!_result!.isFood)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.red.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.warning_amber_rounded,
                                        color: Colors.red,
                                        size: 32,
                                      ),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Text(
                                          'แจ้งเตือน: ไม่ใช่อาหาร',
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _result!.healthTips.isNotEmpty
                                        ? _result!.healthTips
                                        : 'วัตถุนี้อาจเป็นอันตรายและไม่ใช่อาหาร',
                                    style: TextStyle(
                                      color: Colors.red.shade900,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'AI ตรวจพบว่าเป็น: ${_result!.nameTh.isNotEmpty ? _result!.nameTh : _result!.nameEn}',
                                    style: const TextStyle(
                                      color: Color(0xFF111827),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
                            Row(
                              children: [
                                const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF10B981),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _result!.dishId != null
                                      ? 'บันทึกในระบบแล้ว (dishId: ${_result!.dishId})'
                                      : 'วิเคราะห์สำเร็จ',
                                  style: TextStyle(
                                    color:
                                        _result!.dishId != null
                                            ? Colors.green
                                            : Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF9FAFB),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (_result!.nameTh.isNotEmpty
                                        ? _result!.nameTh
                                        : _result!.nameEn),
                                    style: const TextStyle(
                                      color: Color(0xFF111827),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'portion ~ ${_result!.portionG}g' +
                                        (_mimeType != null
                                            ? '  ($_mimeType)'
                                            : ''),
                                    style: const TextStyle(
                                      color: Color(0xFF6B7280),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_result!.dishId != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'dishId: ${_result!.dishId}',
                                      style: const TextStyle(
                                        color: Color(0xFF6B7280),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  if (_result!.healthTips.isNotEmpty) ...[
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.green.shade200,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.tips_and_updates,
                                                color: Colors.green.shade700,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'คำแนะนำสุขภาพ',
                                                style: TextStyle(
                                                  color: Colors.green.shade900,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _result!.healthTips,
                                            style: TextStyle(
                                              color: Colors.green.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _macroChip(
                                        'พลังงาน',
                                        _result!.energyKcal,
                                        unit: 'kcal',
                                      ),
                                      _macroChip(
                                        'โปรตีน',
                                        _result!.proteinG,
                                        unit: 'g',
                                      ),
                                      _macroChip(
                                        'คาร์บ',
                                        _result!.carbsG,
                                        unit: 'g',
                                      ),
                                      _macroChip(
                                        'ไขมัน',
                                        _result!.fatG,
                                        unit: 'g',
                                      ),
                                      _macroChip(
                                        'น้ำตาล',
                                        _result!.sugarG,
                                        unit: 'g',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 24),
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
