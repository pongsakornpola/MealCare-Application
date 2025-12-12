import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'phone_frame.dart';
import 'home.dart';
import 'package:flutter_app/services/api.dart';

class HealthInfoPage extends StatefulWidget {
  const HealthInfoPage({super.key});

  @override
  State<HealthInfoPage> createState() => _HealthInfoPageState();
}

class _HealthInfoPageState extends State<HealthInfoPage> {
  final _formKey = GlobalKey<FormState>();

  // Form fields
  final TextEditingController _age = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _height = TextEditingController();
  final TextEditingController _congenitalDisease = TextEditingController();
  final TextEditingController _dietaryRestrictions = TextEditingController();

  String _gender = 'male';
  String _activityLevel = 'moderate';
  String _healthGoal = 'Maintain Weight';

  bool _loading = false;

  static const Color _darkBg = Color(0xFF0E1A2A);

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    final data = {
      'age': int.tryParse(_age.text) ?? 0,
      'gender': _gender,
      'weight': double.tryParse(_weight.text) ?? 0.0,
      'height': double.tryParse(_height.text) ?? 0.0,
      'activity_level': _activityLevel,
      'congenital_disease': _congenitalDisease.text.trim(),
      'dietary_restrictions': _dietaryRestrictions.text.trim(),
      'health_goal': _healthGoal,
    };

    try {
      final success = await ApiService.saveHealthProfile(data);
      if (success) {
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomePage()),
            (route) => false,
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to save profile. Please try again.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: const Color(
          0xFF0E1A2A,
        ), // Changed from Colors.transparent to fix black screen
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(top: 120, bottom: 24),
                child: Container(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.of(context).size.height - 120 - 48,
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 16),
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
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionTitle('ข้อมูลส่วนตัว'),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildNumberInput(_age, 'อายุ (ปี)'),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildDropdown(
                                value: _gender,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'male',
                                    child: Text('ชาย'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'female',
                                    child: Text('หญิง'),
                                  ),
                                ],
                                onChanged: (v) => setState(() => _gender = v!),
                                label: 'เพศ',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildNumberInput(_weight, 'น้ำหนัก (kg)'),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildNumberInput(_height, 'ส่วนสูง (cm)'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _buildSectionTitle('กิจกรรม & เป้าหมาย'),
                        const SizedBox(height: 16),
                        _buildDropdown(
                          value: _activityLevel,
                          items: const [
                            DropdownMenuItem(
                              value: 'sedentary',
                              child: Text('ไม่ออกกำลังกาย (Sedentary)'),
                            ),
                            DropdownMenuItem(
                              value: 'light',
                              child: Text('เล็กน้อย (1-3 วัน/สัปดาห์)'),
                            ),
                            DropdownMenuItem(
                              value: 'moderate',
                              child: Text('ปานกลาง (3-5 วัน/สัปดาห์)'),
                            ),
                            DropdownMenuItem(
                              value: 'active',
                              child: Text('หนัก (6-7 วัน/สัปดาห์)'),
                            ),
                            DropdownMenuItem(
                              value: 'very_active',
                              child: Text('หนักมาก (2 เวลา/วัน)'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _activityLevel = v!),
                          label: 'ระดับกิจกรรม',
                        ),
                        const SizedBox(height: 16),
                        _buildDropdown(
                          value: _healthGoal,
                          items: const [
                            DropdownMenuItem(
                              value: 'Lose Weight',
                              child: Text('ลดน้ำหนัก'),
                            ),
                            DropdownMenuItem(
                              value: 'Maintain Weight',
                              child: Text('รักษาน้ำหนัก'),
                            ),
                            DropdownMenuItem(
                              value: 'Gain Muscle',
                              child: Text('เพิ่มกล้ามเนื้อ'),
                            ),
                            DropdownMenuItem(
                              value: 'General Health',
                              child: Text('เพื่อสุขภาพทั่วไป'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _healthGoal = v!),
                          label: 'เป้าหมายสุขภาพ',
                        ),
                        const SizedBox(height: 24),
                        _buildSectionTitle('ข้อมูลเพิ่มเติม (ถ้ามี)'),
                        const SizedBox(height: 16),
                        _buildTextInput(
                          _congenitalDisease,
                          'โรคประจำตัว (เช่น เบาหวาน, ความดัน)',
                        ),
                        const SizedBox(height: 16),
                        _buildTextInput(
                          _dietaryRestrictions,
                          'ข้อจำกัดอาหาร (เช่น แพ้กุ้ง, มังสวิรัติ)',
                        ),

                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981), // Green
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            child:
                                _loading
                                    ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Text(
                                      'บันทึกและเริ่มใช้งาน',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Header
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 110,
                child: Container(
                  color: _darkBg,
                  padding: const EdgeInsets.fromLTRB(16, 48, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'ข้อมูลสุขภาพ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Color(0xFF374151),
      ),
    );
  }

  Widget _buildNumberInput(TextEditingController controller, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
            validator: (v) => v == null || v.isEmpty ? 'ระบุค่า' : null,
          ),
        ),
      ],
    );
  }

  Widget _buildTextInput(TextEditingController controller, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextFormField(
            controller: controller,
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    required String label,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              items: items,
              onChanged: onChanged,
              isExpanded: true,
              style: const TextStyle(color: Colors.black87, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}
