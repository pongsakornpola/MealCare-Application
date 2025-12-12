import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'phone_frame.dart';
import 'package:flutter_app/services/api.dart';
import 'package:flutter_app/services/ai_service.dart';

class CreatePostScreen extends StatefulWidget {
  final FeedPost? editItem;
  const CreatePostScreen({super.key, this.editItem});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _menuCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _proCtrl = TextEditingController();
  final _carbCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;

  bool _posting = false;
  bool _aiBusy = false;

  @override
  void initState() {
    super.initState();
    if (widget.editItem != null) {
      final item = widget.editItem!;
      _titleCtrl.text = item.title;
      _contentCtrl.text = item.content;
      _imageCtrl.text = item.imageUrl;
      _tagsCtrl.text = item.tags.join(', ');
      if (item.caloriesKcal != null)
        _calCtrl.text = item.caloriesKcal.toString();
      if (item.proteinG != null) _proCtrl.text = item.proteinG.toString();
      if (item.carbsG != null) _carbCtrl.text = item.carbsG.toString();
      if (item.fatG != null) _fatCtrl.text = item.fatG.toString();
    }
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _pickedImageBytes = bytes;
          _pickedImageName = image.name;
          _imageCtrl.text = ''; // Clear URL if local image picked
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เลือกรูปภาพไม่สำเร็จ: $e')));
    }
  }

  Future<void> _autofillWithAI() async {
    final name = _menuCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('กรอกชื่อเมนู/หัวข้อก่อน')));
      return;
    }
    setState(() => _aiBusy = true);
    try {
      final ai = AIService();
      // ดึงข้อมูลโภชนาการแบบสุขภาพ และสร้าง "วิธีทำ" แทนแคปชัน
      final magic = await ai.generateMagicPost(name);
      final recipeText = await ai.generateThaiRecipeText(name);
      final img = await ai.fetchImageUrlForMenu(name);
      if (!mounted) return;
      if (_titleCtrl.text.trim().isEmpty) {
        _titleCtrl.text = name;
      }
      // ใช้ข้อความสูตร/วิธีทำจาก AI แทนแคปชันเดิม
      _contentCtrl.text =
          recipeText.isNotEmpty
              ? recipeText
              : (magic['caption'] ?? _contentCtrl.text);

      // Only set image URL if user hasn't picked one
      if (_pickedImageBytes == null) {
        _imageCtrl.text = img;
      }

      _calCtrl.text = (magic['calories'] ?? '0');
      _proCtrl.text = (magic['protein'] ?? '0');
      _carbCtrl.text = (magic['carbs'] ?? '0');
      _fatCtrl.text = (magic['fat'] ?? '0');
      final tags =
          name
              .split(' ')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
      if (tags.isNotEmpty && _tagsCtrl.text.trim().isEmpty) {
        _tagsCtrl.text = tags.join(', ');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('เติมเนื้อหาด้วย AI เรียบร้อย')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('AI ไม่พร้อม: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    String imageUrl = _imageCtrl.text.trim();
    final tags =
        _tagsCtrl.text
            .split(',')
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .toList();
    double? _toDouble(String s) {
      final t = s.trim();
      if (t.isEmpty) return null;
      return double.tryParse(t);
    }

    final calories = _toDouble(_calCtrl.text);
    final protein = _toDouble(_proCtrl.text);
    final carbs = _toDouble(_carbCtrl.text);
    final fat = _toDouble(_fatCtrl.text);
    if (title.isEmpty || content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรอกหัวข้อและเนื้อหาให้ครบ')),
      );
      return;
    }
    setState(() => _posting = true);
    try {
      // Upload image if picked
      if (_pickedImageBytes != null) {
        final uploadedUrl = await ApiServiceUploads.uploadImageBase64(
          bytes: _pickedImageBytes!,
          filename: _pickedImageName,
        );
        if (uploadedUrl != null) {
          imageUrl = uploadedUrl;
        }
      }

      if (widget.editItem != null) {
        final success = await ApiServiceFeed.updatePost(
          widget.editItem!.id,
          title: title,
          content: content,
          imageUrl: imageUrl,
          tags: tags,
          caloriesKcal: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
        );
        if (!mounted) return;
        if (success) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('แก้ไขโพสต์สำเร็จ')));
          Navigator.of(context).pop(true);
        } else {
          throw Exception('Update failed');
        }
      } else {
        final id = await ApiServiceFeed.createPost(
          title: title,
          content: content,
          imageUrl: imageUrl,
          tags: tags,
          caloriesKcal: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('โพสต์สำเร็จ (ID: $id)')));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึกไม่สำเร็จ: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration decorate(String label, {String? hint, Widget? suffix}) =>
        InputDecoration(
          labelText: label,
          hintText: hint,
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFFF8A00), width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          floatingLabelBehavior: FloatingLabelBehavior.always,
          labelStyle: TextStyle(color: Colors.grey.shade600),
        );

    return PhoneFrame(
      child: Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(50),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      widget.editItem != null ? 'แก้ไขโพสต์' : 'เพิ่มโพสต์ใหม่',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Section 1: Main Content
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'รายละเอียดโพสต์',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _menuCtrl,
                              decoration: decorate(
                                'ชื่อเมนู',
                                hint: 'เช่น โจ๊กข้าวโอ๊ตไก่ฉีก',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _titleCtrl,
                                    decoration: decorate('หัวข้อโพสต์'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  height: 50,
                                  child: OutlinedButton.icon(
                                    onPressed: _aiBusy ? null : _autofillWithAI,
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
                                      Icons.auto_awesome_rounded,
                                      size: 20,
                                    ),
                                    label: Text(
                                      _aiBusy ? '...' : 'AI',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _contentCtrl,
                              decoration: decorate('วิธีทำ/สูตร (โฟกัสสุขภาพ)'),
                              maxLines: 5,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _imageCtrl,
                              decoration: decorate(
                                'รูปภาพ URL (ถ้ามี)',
                                suffix: IconButton(
                                  onPressed: _pickImage,
                                  icon: const Icon(Icons.image),
                                  color:
                                      _pickedImageBytes != null
                                          ? Colors.green
                                          : Colors.grey.shade600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _tagsCtrl,
                              decoration: decorate('Tags (คั่นด้วย , )'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Section 2: Nutrition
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
                                    controller: _calCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: decorate('แคลอรี่ (kcal)'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _proCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: decorate('โปรตีน (g)'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _carbCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: decorate('คาร์บ (g)'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _fatCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: decorate('ไขมัน (g)'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Action Buttons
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
                              onPressed: _posting ? null : _submit,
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
                              icon: const Icon(Icons.check_rounded, size: 20),
                              label: Text(
                                _posting ? 'กำลังบันทึก...' : 'บันทึก',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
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
