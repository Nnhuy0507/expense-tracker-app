import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/data/firebase/AuthFirestore.dart';
import 'package:expense_tracker/data/repositories/prefs/UserPrefsService.dart';
import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_bloc.dart';
import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_state.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/ManageWalletsScreen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/model/UserModel.dart';
import '../../../data/model/CategoryModel.dart';
import '../../auth/screens/LoginScreen.dart';
import 'constants/settings_colors.dart';
import 'models/setting_item.dart';
import 'widgets/danger_buttons.dart';
import 'widgets/profile_card.dart';
import 'widgets/settings_section.dart';
import 'widgets/settings_toggle.dart';
import '../add_transaction/models/sample_data.dart';
import 'pages/BudgetScreen.dart';
import 'pages/DataExportScreen.dart';
import 'pages/AppRatingDialog.dart';
import 'pages/CategoryManagementScreen.dart';

class SettingsPage extends StatefulWidget {
  final UserModel user;
  final List<CategoryModel> categories;
  final VoidCallback onCategoriesChanged;

  const SettingsPage({
    super.key,
    required this.user,
    this.categories = const [],
    required this.onCategoriesChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  bool _notifTransaction = true;
  bool _notifBudget      = true;
  bool _notifReport      = false;
  bool _biometric        = false;
  bool _hideBalance      = false;

  late UserModel _currentUser;

  @override
  void initState() {
    _currentUser = widget.user;
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    _fadeCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifTransaction = prefs.getBool('notif_transaction') ?? true;
      _notifBudget = prefs.getBool('notif_budget') ?? true;
      _notifReport = prefs.getBool('notif_report') ?? false;
      _hideBalance = prefs.getBool('hide_balance') ?? false;
      _biometric = prefs.getBool('biometric') ?? false;
    });
  }

  Future<void> _saveSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Actions ──────────────────────────────────────────────────────
  Future<void> _logout() async {
    final confirmed = await _showConfirmDialog(
      title:        'Đăng xuất',
      message:      'Bạn có chắc muốn đăng xuất khỏi tài khoản không?',
      confirmText:  'Đăng xuất',
      confirmColor: SettingsColors.red,
    );
    if (!confirmed) return;
    await FirebaseAuth.instance.signOut();
    await UserPrefsService.clearUser();
    if (!mounted) return;
    AuthFireStore.signOut();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _showConfirmDialog(
      title:        'Xoá tài khoản',
      message:      'Hành động này không thể hoàn tác. Tất cả dữ liệu sẽ bị xoá vĩnh viễn.',
      confirmText:  'Xoá tài khoản',
      confirmColor: SettingsColors.red,
    );
    if (!confirmed) return;

    // Xoá tài khoản khỏi Firebase Auth
    // TODO: xoá account từ Firebase
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Phiên đăng nhập đã hết hạn');

      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();
      for (final collectionName in ['Transactions', 'Wallets', 'Users', 'Categories']) {
        final snapshot = await firestore
            .collection(collectionName)
            .where('userId', isEqualTo: user.uid)
            .get();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
      }
      await batch.commit();
      await firestore.collection('Users').doc(user.uid).delete();
      await user.delete();
      await UserPrefsService.clearUser();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showSnack(
        e.code == 'requires-recent-login'
            ? 'Vui lòng đăng nhập lại trước khi xoá tài khoản'
            : 'Không thể xoá tài khoản: ${e.message}',
        color: SettingsColors.red,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Không thể xoá tài khoản: $e', color: SettingsColors.red);
    }
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SettingsColors.card,
        title: const Text('Đổi mật khẩu', style: TextStyle(color: SettingsColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu hiện tại')),
            TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu mới')),
            TextField(controller: confirmCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Xác nhận mật khẩu')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Huỷ')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cập nhật')),
        ],
      ),
    );

    if (submitted != true) return;
    if (newCtrl.text != confirmCtrl.text || newCtrl.text.length < 8) {
      _showSnack('Mật khẩu mới chưa hợp lệ', color: SettingsColors.red);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) throw Exception('Phiên đăng nhập không hợp lệ');
      final credential = EmailAuthProvider.credential(email: user.email!, password: oldCtrl.text);
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newCtrl.text);
      _showSnack('Đổi mật khẩu thành công');
    } on FirebaseAuthException catch (e) {
      _showSnack('Không thể đổi mật khẩu: ${e.message}', color: SettingsColors.red);
    } catch (e) {
      _showSnack('Không thể đổi mật khẩu: $e', color: SettingsColors.red);
    } finally {
      oldCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _editProfile() async {
    final nameCtrl = TextEditingController(text: _currentUser.name);
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SettingsColors.card,
        title: const Text('Cập nhật hồ sơ', style: TextStyle(color: SettingsColors.textPrimary)),
        content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Họ và tên')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Huỷ')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Lưu')),
        ],
      ),
    );

    if (submitted != true) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      _showSnack('Tên không được để trống', color: SettingsColors.red);
      return;
    }

    try {
      final authUser = FirebaseAuth.instance.currentUser;
      if (authUser == null) throw Exception('Chưa đăng nhập');
      await authUser.updateDisplayName(name);
      await FirebaseFirestore.instance.collection('Users').doc(authUser.uid).update({'name': name});

      final updated = UserModel(id: authUser.uid, name: name, email: _currentUser.email, createdAt: _currentUser.createdAt);
      await UserPrefsService.saveUser(updated);
      if (!mounted) return;
      setState(() => _currentUser = updated);
      _showSnack('Cập nhật hồ sơ thành công');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Không thể cập nhật hồ sơ: $e', color: SettingsColors.red);
    } finally {
      nameCtrl.dispose();
    }
  }

  Future<void> _openDetailPage(String title, List<String> items) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SettingsDetailPage(title: title, items: items),
      ),
    );
  }

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmText,
    required Color  confirmColor,
  }) async {
    return await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: SettingsColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56.w, height: 56.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: confirmColor.withValues(alpha: 0.12),
                ),
                child: Icon(Icons.warning_amber_rounded,
                    color: confirmColor, size: 28.sp),
              ),
              SizedBox(height: 16.h),
              Text(title,
                  style: TextStyle(
                    fontSize: 18.sp, fontWeight: FontWeight.w700,
                    color: SettingsColors.textPrimary,
                  )),
              SizedBox(height: 8.h),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp, color: SettingsColors.textSecondary,
                    height: 1.5,
                  )),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SettingsColors.textSecondary,
                        side: BorderSide(color: SettingsColors.border, width: 1.w),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                        padding: EdgeInsets.symmetric(vertical: 13.h),
                      ),
                      child: Text('Huỷ', style: TextStyle(fontSize: 14.sp)),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: confirmColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                        padding: EdgeInsets.symmetric(vertical: 13.h),
                      ),
                      child: Text(confirmText,
                          style: TextStyle(
                            fontSize: 14.sp, fontWeight: FontWeight.w700,
                          )),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ) ?? false;
  }

  void _showSnack(String msg, {Color color = SettingsColors.green}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg,
            style: TextStyle(color: SettingsColors.textPrimary, fontSize: 13.sp)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        margin: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader()),
              SliverToBoxAdapter(child: SizedBox(height: 20.h)),
              SliverToBoxAdapter(
                child: ProfileCard(
                  user:          _currentUser,
                  onEditAvatar:  _editProfile,
                  onEditProfile: _editProfile,
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 24.h)),
              SliverToBoxAdapter(
                  child: SettingsSection(
                title: '💳  Tài khoản & Ví',
                items: [
                  SettingItem(
                    icon: Icons.account_balance_wallet_rounded,
                    color: SettingsColors.gold,
                    label: 'Quản lý ví',
                    subtitle: context.watch<WalletBloc>().state is WalletLoaded
                                ? '${(context.watch<WalletBloc>().state as WalletLoaded).wallets.length} ví đang hoạt động'
                                : '...',
                    onTap: () {
                      final walletBloc = context.read<WalletBloc>();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BlocProvider.value(
                            value: walletBloc,
                            child: ManageWalletsScreen(
                              userId: widget.user.id,
                              walletBloc: walletBloc,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  SettingItem(
                    icon: Icons.category_rounded,
                    color: SettingsColors.purple,
                    label: 'Danh mục chi tiêu',
                    subtitle: 'Tuỳ chỉnh danh mục',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoryManagementScreen(
                            userId: widget.user.id,
                            categories: widget.categories.isNotEmpty
                                ? widget.categories
                                : SampleData.categories,
                            onChanged: widget.onCategoriesChanged,
                          ),
                        ),
                      );
                    },
                  ),
                  SettingItem(
                    icon: Icons.savings_rounded,
                    color: SettingsColors.green,
                    label: 'Ngân sách',
                    subtitle: 'Thiết lập hạn mức chi tiêu',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BudgetScreen(
                            userId: widget.user.id,
                            categories: widget.categories.isNotEmpty
                                ? widget.categories
                                : SampleData.categories,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              )),
              SliverToBoxAdapter(child: SizedBox(height: 16.h)),
              SliverToBoxAdapter(child: SettingsSection(
                title: '🔔  Thông báo',
                items: [
                  SettingItem(
                    icon: Icons.receipt_long_rounded,
                    color: SettingsColors.blue,
                    label: 'Giao dịch mới',
                    subtitle: 'Thông báo khi có giao dịch',
                    trailing: SettingsToggle(
                      value: _notifTransaction,
                      onChanged: (v) {
                        setState(() => _notifTransaction = v);
                        _saveSetting('notif_transaction', v);
                      },
                    ),
                  ),
                  SettingItem(
                    icon: Icons.pie_chart_rounded,
                    color: SettingsColors.red,
                    label: 'Cảnh báo ngân sách',
                    subtitle: 'Khi chi tiêu vượt hạn mức',
                    trailing: SettingsToggle(
                      value: _notifBudget,
                      onChanged: (v) {
                        setState(() => _notifBudget = v);
                        _saveSetting('notif_budget', v);
                      },
                    ),
                  ),
                  SettingItem(
                    icon: Icons.bar_chart_rounded,
                    color: SettingsColors.gold,
                    label: 'Báo cáo định kỳ',
                    subtitle: 'Tổng kết hàng tuần / tháng',
                    trailing: SettingsToggle(
                      value: _notifReport,
                      onChanged: (v) {
                        setState(() => _notifReport = v);
                        _saveSetting('notif_report', v);
                      },
                    ),
                  ),
                ],
              )),
              SliverToBoxAdapter(child: SizedBox(height: 16.h)),
              SliverToBoxAdapter(child: SettingsSection(
                title: '🔒  Bảo mật & Quyền riêng tư',
                items: [
                  SettingItem(
                    icon: Icons.fingerprint_rounded,
                    color: SettingsColors.green,
                    label: 'Xác thực sinh trắc học',
                    subtitle: 'Vân tay / Face ID',
                    trailing: SettingsToggle(
                      value: _biometric,
                      onChanged: (v) {
                        setState(() => _biometric = v);
                        _saveSetting('biometric', v);
                      },
                    ),
                  ),
                  SettingItem(
                    icon: Icons.visibility_off_rounded,
                    color: SettingsColors.textSecondary,
                    label: 'Ẩn số dư khi mở app',
                    subtitle: 'Bảo vệ thông tin tài chính',
                    trailing: SettingsToggle(
                      value: _hideBalance,
                      onChanged: (v) {
                        setState(() => _hideBalance = v);
                        _saveSetting('hide_balance', v);
                      },
                    ),
                  ),
                  SettingItem(
                    icon: Icons.lock_reset_rounded,
                    color: SettingsColors.blue,
                    label: 'Đổi mật khẩu',
                    onTap: _changePassword,
                  ),
                  SettingItem(
                    icon: Icons.shield_rounded,
                    color: SettingsColors.purple,
                    label: 'Phiên đăng nhập',
                    subtitle: 'Quản lý thiết bị đã đăng nhập',
                    onTap: () => _openDetailPage('Phiên đăng nhập', const [
                      'Phiên hiện tại đang đăng nhập bằng Firebase Authentication.',
                    ]),
                  ),
                ],
              )),
              SliverToBoxAdapter(child: SizedBox(height: 16.h)),
              SliverToBoxAdapter(child: SettingsSection(
                title: '⚙️  Ứng dụng',
                items: [
                  SettingItem(
                    icon: Icons.language_rounded,
                    color: SettingsColors.blue,
                    label: 'Ngôn ngữ',
                    subtitle: 'Tiếng Việt',
                    onTap: () => _openDetailPage('Ngôn ngữ', const ['Tiếng Việt']),
                  ),
                  SettingItem(
                    icon: Icons.attach_money_rounded,
                    color: SettingsColors.gold,
                    label: 'Đơn vị tiền tệ',
                    subtitle: 'VND — ₫',
                    onTap: () => _openDetailPage('Đơn vị tiền tệ', const ['VND — ₫']),
                  ),
                  SettingItem(
                    icon: Icons.cloud_upload_rounded,
                    color: SettingsColors.green,
                    label: 'Sao lưu dữ liệu',
                    subtitle: 'Dữ liệu đang đồng bộ với Firebase',
                    onTap: () => _openDetailPage('Sao lưu dữ liệu', const [
                      'Ví và giao dịch được lưu trong Cloud Firestore.',
                      'Dữ liệu hiển thị sau khi làm mới hoặc đăng nhập lại.',
                    ]),
                  ),
                  SettingItem(
                    icon: Icons.download_rounded,
                    color: SettingsColors.purple,
                    label: 'Xuất dữ liệu',
                    subtitle: 'Xuất file Excel / PDF',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DataExportScreen(userId: widget.user.id),
                        ),
                      );
                    },
                  ),
                ],
              )),
              SliverToBoxAdapter(child: SizedBox(height: 16.h)),
              SliverToBoxAdapter(child: SettingsSection(
                title: '❓  Hỗ trợ',
                items: [
                  SettingItem(
                    icon: Icons.help_outline_rounded,
                    color: SettingsColors.blue,
                    label: 'Trung tâm trợ giúp',
                    onTap: () => _openDetailPage('Trung tâm trợ giúp', const [
                      'Nếu quên mật khẩu, dùng chức năng đặt lại mật khẩu của Firebase.',
                      'Nếu giao dịch không hiển thị, kéo xuống để làm mới dữ liệu.',
                      'Liên hệ quản trị viên nếu dữ liệu ví hoặc giao dịch bị sai.',
                    ]),
                  ),
                  SettingItem(
                    icon: Icons.star_rounded,
                    color: SettingsColors.gold,
                    label: 'Đánh giá ứng dụng',
                    onTap: () => showAppRatingDialog(context),
                  ),
                  SettingItem(
                    icon: Icons.info_outline_rounded,
                    color: SettingsColors.textSecondary,
                    label: 'Về ứng dụng',
                    subtitle: 'DoctorĐồng v1.0.0',
                    onTap: () => _openDetailPage('Về ứng dụng', const [
                      'DoctorĐồng — Quản lý tài chính cá nhân.',
                      'Phiên bản: v1.0.0',
                      'Nền tảng: Flutter + Firebase',
                    ]),
                  ),
                ],
              )),
              SliverToBoxAdapter(child: SizedBox(height: 20.h)),
              SliverToBoxAdapter(child: LogoutButton(onTap: _logout)),
              SliverToBoxAdapter(child: SizedBox(height: 12.h)),
              SliverToBoxAdapter(child: DeleteAccountButton(onTap: _deleteAccount)),
              SliverToBoxAdapter(child: SizedBox(height: 32.h)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
      child: Row(
        children: [
          Text('Cài đặt',
              style: TextStyle(
                fontSize: 24.sp, fontWeight: FontWeight.w800,
                color: SettingsColors.textPrimary, letterSpacing: -0.5,
              )),
          const Spacer(),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
            decoration: BoxDecoration(
              color: SettingsColors.gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(
                  color: SettingsColors.gold.withValues(alpha: 0.3), width: 1.w),
            ),
            child: Text('v1.0.0',
                style: TextStyle(
                  fontSize: 11.sp, color: SettingsColors.gold,
                  fontWeight: FontWeight.w600,
                )),
          ),
        ],
      ),
    );
  }
}

class _SettingsDetailPage extends StatelessWidget {
  final String title;
  final List<String> items;

  const _SettingsDetailPage({
    Key? key,
    required this.title,
    required this.items,
  }) : super(key: key);

  Color _parseCategoryColor(String hexColor) {
    final buffer = StringBuffer();
    if (hexColor.length == 6 || hexColor.length == 7) {
      buffer.write('FF');
      buffer.write(hexColor.replaceFirst('#', ''));
    } else if (hexColor.length == 8) {
      buffer.write(hexColor.replaceFirst('#', ''));
    } else {
      throw Exception('Invalid color hex code');
    }
    return Color(int.parse(buffer.toString(), radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        title: Text(title),
        centerTitle: true,
      ),
      body: title == 'Danh mục chi tiêu'
          ? GridView.builder(
              padding: EdgeInsets.all(16.w),
              itemCount: SampleData.categories.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10.w,
                mainAxisSpacing: 10.h,
                mainAxisExtent: 112.h,
              ),
              itemBuilder: (_, index) {
                final category = SampleData.categories[index];
                final color = _parseCategoryColor(category.colorHex);
                final isIncome = category.type.name == 'income';

                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: SettingsColors.card,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: color.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 46.w,
                        height: 46.w,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        child: Center(
                          child: Text(category.icon, style: TextStyle(fontSize: 21.sp)),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: SettingsColors.textPrimary,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        isIncome ? 'Thu nhập' : 'Chi tiêu',
                        style: TextStyle(
                          color: color,
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            )
          : ListView.separated(
              padding: EdgeInsets.all(20.w),
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(height: 10.h),
              itemBuilder: (_, index) => Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: SettingsColors.card,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: SettingsColors.border),
                ),
                child: Text(
                  items[index],
                  style: TextStyle(
                    color: SettingsColors.textPrimary,
                    fontSize: 14.sp,
                    height: 1.5,
                  ),
                ),
              ),
            ),
    );
  }
}