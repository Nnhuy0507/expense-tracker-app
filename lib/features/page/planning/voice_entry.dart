import 'package:flutter/material.dart';
import '../../../data/model/TransactionModel.dart';
import '../add_transaction/formatters/vnd_formatter.dart';
import 'speech_stub.dart'
    if (dart.library.js_interop) 'speech_web.dart'
    as speech;

class VoiceDraft {
  final String note;
  final int amount;
  final TransactionType type;
  final String? category;
  const VoiceDraft(this.note, this.amount, this.type, this.category);
  static VoiceDraft? parse(String input) {
    final text = input.toLowerCase().trim();
    final matches = RegExp(
      r'(?:\d{1,3}(?:[., ]\d{3})+|\d+(?:[.,]\d{1,2})?)\s*(triệu|nghìn|ngàn|k|đồng|vnđ|vnd|đ)?',
    ).allMatches(text).toList();
    if (matches.length != 1 || RegExp(r'-\s*\d').hasMatch(text)) return null;
    final m = matches.single;
    final unit = m[1];
    final raw = m[0]!.replaceAll(RegExp(r'[^0-9.,]'), '');
    final multiplier = unit == 'triệu'
        ? 1000000
        : const ['k', 'ngàn', 'nghìn'].contains(unit)
        ? 1000
        : 1;
    final decimal = RegExp(r'^\d+[.,]\d{1,2}$').hasMatch(raw);
    if (decimal && multiplier == 1) return null;
    final n = double.tryParse(
      decimal ? raw.replaceAll(',', '.') : raw.replaceAll(RegExp(r'[.,]'), ''),
    );
    if (n == null || !n.isFinite || n <= 0 || n * multiplier > 999999999999999)
      return null;
    final income = RegExp(
      r'lương|thưởng|thu nhập|nhận tiền|^thu ',
    ).hasMatch(text);
    String? cat;
    if (income) {
      if (text.contains('thưởng'))
        cat = '8';
      else if (text.contains('lương'))
        cat = '7';
    } else {
      for (final entry in {
        '1': 'ăn|cà phê|cafe|phở|bún|trà sữa',
        '3': 'xăng|taxi|grab|xe buýt',
        '4': 'thuốc|khám bệnh',
        '6': 'thuê nhà',
        '9': 'tiền điện|tiền nước|internet',
        '10': 'học phí',
        '2': 'mua sắm|quần áo',
      }.entries) {
        if (RegExp(
          r'(?:^|[\s,.:;!?])(?:' + entry.value + r')(?=$|[\s,.:;!?])',
        ).hasMatch(text)) {
          cat = entry.key;
          break;
        }
      }
    }
    return VoiceDraft(
      input.trim(),
      (n * multiplier).round(),
      income ? TransactionType.income : TransactionType.expense,
      cat,
    );
  }
}

class VoiceEntry extends StatefulWidget {
  const VoiceEntry({super.key});
  @override
  State<VoiceEntry> createState() => _VoiceEntryState();
}

class _VoiceEntryState extends State<VoiceEntry> {
  final controller = TextEditingController();
  bool listening = false;
  String? error;
  @override
  void dispose() {
    if (listening) speech.stop();
    controller.dispose();
    super.dispose();
  }

  Future<void> record() async {
    setState(() {
      listening = true;
      error = null;
    });
    try {
      final result = await speech.listen();
      if (mounted) controller.text = result;
    } catch (_) {
      error =
          'Không nghe rõ hoặc chưa có quyền micro. Hãy thử lại hoặc nhập bằng bàn phím.';
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = VoiceDraft.parse(controller.text);
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: AlertDialog(
        scrollable: true,
        title: const Text('Nhập nhanh một giao dịch'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ví dụ “Ăn sáng 35 nghìn” hoặc “Nhận lương 12 triệu”.'),
            if (speech.supported()) ...[
              const SizedBox(height: 10),
              const Text(
                'Trình duyệt có thể gửi âm thanh đến dịch vụ nhận dạng. Không đọc số thẻ hoặc mật khẩu.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              TextButton.icon(
                onPressed: listening ? () => speech.stop() : record,
                icon: Icon(listening ? Icons.stop : Icons.mic),
                label: Text(listening ? 'Đang nghe · Dừng' : 'Bắt đầu nói'),
              ),
            ] else
              const Text(
                'Trình duyệt này chưa hỗ trợ micro. Bạn có thể nhập câu bên dưới.',
              ),
            TextField(
              controller: controller,
              enabled: !listening,
              maxLines: 2,
              onChanged: (_) => setState(() => error = null),
              decoration: const InputDecoration(
                labelText: 'Nội dung nhận được',
              ),
            ),
            const SizedBox(height: 10),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.orangeAccent))
            else if (draft != null)
              Text(
                '${draft.type == TransactionType.income ? "Thu" : "Chi"} · ${VndFormatter.format(draft.amount)} ₫',
                style: const TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.bold,
                ),
              )
            else if (controller.text.isNotEmpty)
              const Text('Vui lòng nhập một số tiền rõ ràng bằng chữ số.'),
            const SizedBox(height: 8),
            const Text(
              'Thông tin sẽ điền vào biểu mẫu. Kiểm tra ví, ngày và danh mục trước khi lưu.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: draft == null || listening
                ? null
                : () => Navigator.pop(context, draft),
            child: const Text('Điền vào mẫu'),
          ),
        ],
      ),
    );
  }
}
