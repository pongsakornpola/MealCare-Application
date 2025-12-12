import 'dart:convert';
import 'dart:typed_data';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/ai_service.dart';
import '../ui/phone_frame.dart';
import '../services/api.dart'; // Import SearchItem

class CreateDishScreen extends StatefulWidget {
  final SearchItem? editItem; // Add optional editItem
  const CreateDishScreen({super.key, this.editItem});

  @override
  State<CreateDishScreen> createState() => _CreateDishScreenState();
}

class _CreateDishScreenState extends State<CreateDishScreen> {
  final _menuNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagsController = TextEditingController();
  final kcalController = TextEditingController();
  final proteinController = TextEditingController();
  final carbController = TextEditingController();
  final fatController = TextEditingController();

  bool _loading = false;
  Uint8List? _imageBytes; // for preview memory
  String? _imageName; // for upload
  String? _imageUrl; // network URL (AI search or existing)

  @override
  void initState() {
    super.initState();
    if (widget.editItem != null) {
      final item = widget.editItem!;
      _menuNameController.text = item.name;
      _descriptionController.text = item.description;
      _tagsController.text = item.tags.join(', ');
      _imageUrl = item.imageUrl;

      // Parse macros if available
      if (item.calories != null) kcalController.text = item.calories.toString();
      if (item.protein != null)
        proteinController.text = item.protein.toString();
      if (item.carbs != null) carbController.text = item.carbs.toString();
      if (item.fat != null) fatController.text = item.fat.toString();
    }
  }

  @override
  void dispose() {
    _menuNameController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    kcalController.dispose();
    proteinController.dispose();
    carbController.dispose();
    fatController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _imageBytes = bytes;
          _imageName = image.name;
          _imageUrl = null; // Clear URL if local image picked
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เลือกรูปภาพไม่สำเร็จ: $e')));
    }
  }

  Future<void> _findImage() async {
    final name = _menuNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกชื่อเมนู (ภาษาไทย)')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final url = await AIService().fetchImageUrlForMenu(name);
      // Use proxy if needed or direct URL
      // For display, we might use proxy, but for saving we use original URL usually
      // But here we just set _imageUrl
      setState(() {
        _imageUrl = url;
        _imageBytes = null;
        _imageName = null;
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ค้นหารูปด้วย AI ล้มเหลว: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _magicFill() async {
    final name = _menuNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกชื่อเมนู (ภาษาไทย)')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await AIService().generateMagicPost(name);
      _descriptionController.text = result['caption'] ?? '';
      kcalController.text = (result['calories'] ?? '0');
      proteinController.text = (result['protein'] ?? '0');
      carbController.text = (result['carbs'] ?? '0');
      fatController.text = (result['fat'] ?? '0');
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Magic Fill ล้มเหลว: $e')));
    } finally {
      setState(() {});
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final name = _menuNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('กรุณากรอกชื่อเมนู')));
      return;
    }

    setState(() => _loading = true);
    try {
      // 1. Upload image if selected from gallery
      String finalImageUrl = _imageUrl ?? '';

      if (_imageBytes != null) {
        final upUrl = await ApiServiceUploads.uploadImageBase64(
          bytes: _imageBytes!,
          filename: _imageName,
        );
        if (upUrl != null) {
          finalImageUrl = upUrl;
        }
      }

      // 2. Prepare data
      final desc = _descriptionController.text.trim();
      final tags =
          _tagsController.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();

      if (widget.editItem != null) {
        // Update
        final success = await ApiService.updateDish(
          widget.editItem!.id!,
          name: name,
          description: desc,
          imageUrl: finalImageUrl,
          tags: tags,
        );
        if (success) {
          if (!mounted) return;
          Navigator.pop(context, true);
        } else {
          throw Exception('Update failed');
        }
      } else {
        // Create
        await ApiService.createDish(
          name: name,
          description: desc,
          imageUrl: finalImageUrl,
          tags: tags,
        );
        if (!mounted) return;
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('บันทึกไม่สำเร็จ: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration decorate(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    filled: true,
    fillColor: Colors.white,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFFF8A00), width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    floatingLabelBehavior: FloatingLabelBehavior.always,
    labelStyle: TextStyle(color: Colors.grey.shade600),
  );

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.editItem != null ? 'แก้ไขเมนู' : 'สร้างเมนูใหม่',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          elevation: 0,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1F2937),
        ),
        backgroundColor: const Color(0xFFF9FAFB),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'รายละเอียดเมนู',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _menuNameController,
                                    decoration: decorate('ชื่อเมนู (ไทย)'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  height: 50,
                                  child: OutlinedButton.icon(
                                    onPressed: _loading ? null : _magicFill,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFFF8A00),
                                      side: const BorderSide(
                                        color: Color(0xFFFF8A00),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.auto_fix_high,
                                      size: 20,
                                    ),
                                    label: const Text(
                                      'Magic Fill',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _descriptionController,
                              maxLines: 5,
                              decoration: decorate('คำอธิบาย (Description)'),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _tagsController,
                              decoration: decorate('Tags (คั่นด้วย , )'),
                            ),
                            const SizedBox(height: 24),

                            const Text(
                              'รูปภาพ',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                            const SizedBox(height: 12),

                            if (_imageBytes != null)
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.memory(
                                      _imageBytes!,
                                      width: double.infinity,
                                      height: 200,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _imageBytes = null;
                                          _imageName = null;
                                        });
                                      },
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                                  ),
                                ],
                              )
                            else if (_imageUrl != null && _imageUrl!.isNotEmpty)
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      _imageUrl!,
                                      width: double.infinity,
                                      height: 200,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (_, __, ___) => Container(
                                            height: 200,
                                            color: Colors.grey.shade100,
                                            alignment: Alignment.center,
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
                                    child: IconButton(
                                      onPressed:
                                          () =>
                                              setState(() => _imageUrl = null),
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                                  ),
                                ],
                              ),

                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _loading ? null : _pickImage,
                                    icon: const Icon(Icons.image_outlined),
                                    label: Text(
                                      _imageBytes != null ||
                                              (_imageUrl != null &&
                                                  _imageUrl!.isNotEmpty)
                                          ? 'เปลี่ยนรูป'
                                          : 'เลือกรูป',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.grey.shade700,
                                      side: BorderSide(
                                        color: Colors.grey.shade300,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _loading ? null : _findImage,
                                    icon: const Icon(Icons.image_search),
                                    label: const Text('หาด้วย AI'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.grey.shade700,
                                      side: BorderSide(
                                        color: Colors.grey.shade300,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'โภชนาการ (ต่อที่เสิร์ฟ)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: kcalController,
                                    decoration: decorate('Cal'),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: proteinController,
                                    decoration: decorate('Protein'),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: carbController,
                                    decoration: decorate('Carb'),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: fatController,
                                    decoration: decorate('Fat'),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.grey.shade600,
                                side: BorderSide(color: Colors.grey.shade300),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                              child: const Text(
                                'ยกเลิก',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: _loading ? null : _save,
                              icon: const Icon(Icons.check_rounded, size: 20),
                              label: Text(
                                _loading ? 'กำลังบันทึก...' : 'บันทึก',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF8A00),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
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
