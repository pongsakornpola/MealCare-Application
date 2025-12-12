import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'phone_frame.dart';
import 'package:flutter_app/services/api.dart';

class AiSupportPage extends StatefulWidget {
  const AiSupportPage({super.key});

  @override
  State<AiSupportPage> createState() => _AiSupportPageState();
}

class _AiSupportPageState extends State<AiSupportPage> {
  final List<_Msg> _messages = [
    _Msg(
      role: 'assistant',
      text:
          'สวัสดีครับ ยินดีให้คำปรึกษาด้านสุขภาพและโภชนาการครับ\n\nผมพร้อมที่จะให้คำแนะนำในการเลือกทานอาหารที่ถูกต้องตามหลักโภชนาการ เพื่อสุขภาพที่ดีของคุณครับ\n\nวันนี้มีเรื่องสุขภาพ หรือเมนูอาหารจานไหนที่กังวลใจ หรืออยากปรึกษาผมเป็นพิเศษไหมครับ?\n\n* ปรึกษาเรื่อง **โภชนาการ** สำหรับโรคประจำตัว?\n* ต้องการคำแนะนำในการ **ควบคุมน้ำหนัก** หรือ **ระดับน้ำตาล**?\n* สอบถามข้อมูล **พลังงาน** และ **สารอาหาร** ในเมนูต่างๆ?\n\nแจ้งผมได้เลยนะครับ ยินดีดูแลเต็มที่ครับ',
    ),
  ];
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;

  static const Color _subtitle = Color(0xFF6B7280);
  static const Color _chipBgLight = Color(0xFFF3F4F6);
  static const Color _userBg = Color(0xFFFF7A00);

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _messages.add(_Msg(role: 'user', text: text));
      _sending = true;
    });
    _controller.clear();

    try {
      final uri = Uri.parse('${ApiService.baseUrl}/api/ai/health-coach');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'message': text}),
      );
      String reply = 'ขออภัย ระบบตอบกลับไม่ได้ในตอนนี้';
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body);
        reply = (j['reply'] ?? '').toString().trim();
      } else {
        reply = 'เกิดข้อผิดพลาด: ${resp.body}';
      }
      setState(() {
        _messages.add(
          _Msg(
            role: 'assistant',
            text: reply.isNotEmpty ? reply : 'ขออภัย ระบบตอบกลับไม่ได้ในตอนนี้',
          ),
        );
      });
    } catch (e) {
      setState(() {
        _messages.add(_Msg(role: 'assistant', text: 'เกิดข้อผิดพลาด: $e'));
      });
    } finally {
      setState(() {
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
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
                      'AI Support',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.smart_toy, color: Color(0xFF8B5CF6)),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: _messages.length,
                  itemBuilder: (context, i) {
                    final m = _messages[i];
                    final isUser = m.role == 'user';
                    return Align(
                      alignment:
                          isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 280),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isUser
                                  ? _userBg
                                  : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          m.text,
                          style: TextStyle(
                            color:
                                isUser
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: 'Write somethings',
                          border: const OutlineInputBorder(
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _sending ? null : _send,
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFFF7A00),
                        child:
                            _sending
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.send, color: Colors.white),
                      ),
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

class _Msg {
  final String role; // 'user' or 'assistant'
  final String text;
  _Msg({required this.role, required this.text});
}
