import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../settings_text.dart';

class SessionPage extends StatelessWidget {
  final SettingsText t;
  final User user;
  const SessionPage({super.key, required this.t, required this.user});
  @override
  Widget build(BuildContext context) {
    final date = user.metadata.lastSignInTime?.toLocal();
    final platform = defaultTargetPlatform.name;
    final providers = user.providerData
        .map(
          (p) => switch (p.providerId) {
            'password' => 'Email',
            'google.com' => 'Google',
            _ => p.providerId,
          },
        )
        .join(' · ');
    return Scaffold(
      appBar: AppBar(title: Text(t('Phiên đăng nhập'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.verified_user_outlined,
                    color: Color(0xff66dfb1),
                  ),
                  title: Text(t('Đang đăng nhập')),
                  subtitle: Text(user.email ?? '—'),
                ),
              ),
              for (final field in <(IconData, String, String)>[
                (
                  Icons.devices,
                  t('Nền tảng'),
                  kIsWeb ? 'Web · $platform' : platform,
                ),
                (
                  Icons.link,
                  t('Phương thức liên kết'),
                  providers.isEmpty ? '—' : providers,
                ),
                (
                  Icons.mark_email_read_outlined,
                  'Email',
                  t(user.emailVerified ? 'Đã xác minh' : 'Chưa xác minh'),
                ),
                (
                  Icons.schedule,
                  t('Đăng nhập gần nhất'),
                  date == null
                      ? '—'
                      : '${date.toString().split(".").first} · ${date.timeZoneName}',
                ),
              ])
                ListTile(
                  leading: Icon(field.$1),
                  title: Text(field.$2),
                  subtitle: Text(field.$3),
                ),
              const Divider(),
              Text(
                t('Chỉ hiển thị phiên trên thiết bị này.'),
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.logout),
                label: Text(t('Đăng xuất')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HelpPage extends StatefulWidget {
  final SettingsText t;
  final bool biometric;
  const HelpPage({super.key, required this.t, this.biometric = false});
  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final faq = <String, String>{
      t('Xác thực sinh trắc học'):
          t('Giải thích khóa thiết bị') +
          ' ' +
          t('Quyền riêng tư sinh trắc học'),
      t('Phiên đăng nhập'): t.pick(
        'Kiểm tra email, phương thức liên kết và giờ đăng nhập gần nhất trong Bảo mật. Nếu không nhận ra hoạt động này, hãy đổi mật khẩu và kiểm tra tài khoản Google liên kết.',
        'Review your email, providers and last sign-in under Security. If unfamiliar, change your password and review Google account activity.',
        'セキュリティでログイン日時を確認。不審な場合はパスワードを変更してください。',
        '보안에서 로그인 시간을 확인하고 의심스러우면 비밀번호를 변경하세요.',
        "请在安全设置中核对邮箱、关联方式及上次登录时间。如有异常，请修改密码并核查Google账户。",
      ),
      t('Đổi mật khẩu'): t.pick(
        'Tài khoản email cần mật khẩu hiện tại và mật khẩu mới từ 8 ký tự. Nếu chỉ dùng Google, hãy đổi mật khẩu trong phần Bảo mật của Google.',
        'Enter your current password and a new one of at least 8 characters. Google-only users should use Google Security.',
        '現在のパスワードと8文字以上の新しいものを入力。Googleの場合はGoogleで変更します。',
        '현재 비밀번호와 8자 이상의 새 비밀번호를 입력하세요. Google 계정은 Google에서 변경하세요.',
        "请输入当前密码和至少8位的新密码。仅使用Google登录时，请在Google账户中修改。",
      ),
      t('Báo cáo tháng'): t.pick(
        'Bật trong Thông báo. Báo cáo tháng trước xuất hiện một lần trên thiết bị này vào ngày 1 hoặc lần mở ứng dụng kế tiếp. Không cộng chuyển ví. Bản mẫu không ghi giao dịch.',
        'Enable under Notifications. See the previous month once on this device on the first or next visit. Transfers are excluded. The sample does not create entries.',
        '通知で有効にすると毎月1日か次の起動時に前月分を一度表示します。振替は除外されます。',
        '알림에서 켜면 매월 1일 또는 다음 실행 시 전월 보고서를 한 번 표시합니다. 이체는 제외됩니다.',
        "启用后，每月1日或下次打开时显示上个月的报告，不含转账。示例不会创建交易。",
      ),
      t('Đơn vị tiền tệ'): t.pick(
        'Chọn ngoại tệ để tự động lấy tỷ giá tham khảo. Khi mất mạng, ứng dụng dùng tỷ giá đã lưu. Chỉ trang chủ hiển thị quy đổi.',
        'Rates refresh automatically. Offline, Home uses cached rates.',
        'レートは自動更新されます。ホームのみ換算します。',
        '환율은 자동으로 업데이트되며 홈에만 적용됩니다.',
        "选择货币后自动获取参考汇率。仅换算首页金额，交易仍以越南盾记录。",
      ),
      t.pick(
        'Thiếu giao dịch?',
        'Missing entries?',
        '取引が見つからない',
        '거래가 보이지 않나요?',
        "找不到交易？",
      ): t.pick(
        'Kiểm tra đúng email, ví và khoảng ngày. Kết nối lại mạng rồi làm mới trang chủ. Tránh nhập lại khi chưa xác nhận để không tạo bản ghi trùng.',
        'Check account, wallet and date range. Reconnect and refresh before entering anything twice.',
        '口座、財布、期間を確認し、再読み込みしてください。',
        '계정, 지갑, 기간을 확인하고 새로고침하세요.',
        "请检查账户、钱包和日期范围，并刷新页面。",
      ),
      t('Sao lưu dữ liệu'): t.pick(
        'Chọn JSON để lưu ví, danh mục tự tạo, ngân sách và giao dịch. Chọn CSV để mở giao dịch trong Excel. Tệp không mã hóa, hãy giữ riêng tư.',
        'JSON includes wallets, custom categories, budgets and transactions. Open CSV in Excel. Keep unencrypted files private.',
        'JSONでデータを保存、CSVで取引を出力。ファイルは暗号化されません。',
        'JSON은 백업용, CSV는 엑셀용입니다. 파일은 암호화되지 않습니다.',
        "JSON备份钱包、分类、预算和交易。CSV用于Excel。文件未加密，请妥善保管。",
      ),
      t('Ngân sách'): t.pick(
        'Vào Ví & ngân sách, chọn Ngân sách rồi đặt hạn mức từng danh mục. Bật cảnh báo để được nhắc khi chi vượt mức trong tháng.',
        'Set category limits under Budgets and turn on budget alerts.',
        '予算で上限を設定し通知を有効にします。',
        '예산에서 한도를 정하고 알림을 켜세요.',
        "在预算中设置分类限额并开启提醒。",
      ),
    };
    final matches = faq.entries.where(
      (e) => ('${e.key} ${e.value}').toLowerCase().contains(query),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t(widget.biometric ? 'Xác thực sinh trắc học' : 'Trung tâm hỗ trợ'),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              if (widget.biometric) ...[
                const Icon(Icons.fingerprint, size: 64, color: Colors.amber),
                const SizedBox(height: 20),
                Text(
                  faq.values.first,
                  style: const TextStyle(fontSize: 16, height: 1.6),
                ),
                const SizedBox(height: 16),
                Text(
                  t.pick(
                    'Ẩn số dư chỉ che số tiền trên trang chủ. Đổi mật khẩu hoặc xóa tài khoản vẫn cần xác minh riêng.',
                    'Hiding amounts only masks Home. Password changes and account deletion require separate verification.',
                    '残高非表示はホームのみです。重要な操作には再認証が必要です。',
                    '잔액 숨기기는 홈에만 적용됩니다. 중요한 작업은 별도 인증이 필요합니다.',
                    "隐藏余额只遮挡首页金额。敏感操作仍需单独验证。",
                  ),
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ] else ...[
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t('Tìm câu hỏi'),
                  ),
                  onChanged: (v) =>
                      setState(() => query = v.trim().toLowerCase()),
                ),
                const SizedBox(height: 18),
                if (matches.isEmpty) Text(t('Không tìm thấy câu hỏi')),
                for (final e in matches)
                  Card(
                    child: ExpansionTile(
                      key: ValueKey(e.key),
                      title: Text(e.key),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      children: [
                        Text(
                          e.value,
                          style: const TextStyle(
                            height: 1.6,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
