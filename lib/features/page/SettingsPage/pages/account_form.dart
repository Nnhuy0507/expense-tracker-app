import 'dart:typed_data';
import '../avatar.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../data/model/UserModel.dart';
import '../../../../data/repositories/prefs/UserPrefsService.dart';
import '../settings_text.dart';

bool validPhone(String input) =>
    input.trim().isEmpty ||
    RegExp(r'^\+?\d{7,15}$').hasMatch(input.replaceAll(RegExp(r'[ ()-]'), ''));
bool validPassword(String old, String next) =>
    next.trim().length >= 8 && next != old;

class AccountForm extends StatefulWidget {
  final UserModel user;
  final bool password;
  final SettingsText text;
  const AccountForm({
    super.key,
    required this.user,
    required this.text,
    this.password = false,
  });
  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final form = GlobalKey<FormState>();
  final fields = List.generate(3, (_) => TextEditingController());
  final visible = [false, false, false];
  bool loading = false, busy = false, failed = false;
  String? error;
  DateTime? dob;
  Uint8List? avatar;
  bool avatarChanged = false;
  SettingsText get t => widget.text;
  bool get password => widget.password;
  String get title => t(password ? 'Đổi mật khẩu' : 'Hồ sơ cá nhân');
  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('Users').doc(widget.user.id);
  @override
  void initState() {
    super.initState();
    if (!password) load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = (await ref.get()).data();
      if (!mounted) return;
      avatar = (data?['avatarJpeg'] as Blob?)?.bytes;
      fields[0].text = data?['name'] as String? ?? widget.user.name;
      fields[1].text = data?['profilePhone'] as String? ?? '';
      dob = DateTime.tryParse(data?['birthDate']?.toString() ?? '');
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in fields) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != widget.user.id)
        throw StateError('session');
      if (password) {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: fields[0].text,
        );
        await user.reauthenticateWithCredential(credential);
        await user.updatePassword(fields[1].text);
        if (mounted) Navigator.pop(context, true);
      } else {
        final name = fields[0].text.trim();
        final phone = fields[1].text.trim();
        await ref.set({
          'name': name,
          if (avatarChanged)
            'avatarJpeg': avatar == null ? FieldValue.delete() : Blob(avatar!),
          'profilePhone': phone.isEmpty ? FieldValue.delete() : phone,
          'birthDate': dob == null
              ? FieldValue.delete()
              : dob!.toIso8601String().split('T').first,
        }, SetOptions(merge: true));
        if (user.displayName != name) await user.updateDisplayName(name);
        final updated = UserModel(
          id: user.uid,
          name: name,
          email: user.email ?? widget.user.email,
          createdAt: widget.user.createdAt,
        );
        await UserPrefsService.saveUser(updated);
        if (mounted) Navigator.pop(context, updated);
      }
    } on FirebaseAuthException catch (e) {
      error = switch (e.code) {
        'wrong-password' ||
        'invalid-credential' => t('Mật khẩu hiện tại không đúng'),
        'weak-password' => t('Ít nhất 8 ký tự và khác mật khẩu cũ'),
        'too-many-requests' => t.pick(
          'Thử lại sau ít phút.',
          'Try again later.',
          '後でもう一度お試しください。',
          '잠시 후 다시 시도하세요.',
          "请稍后重试。",
        ),
        _ => t('Không thể lưu. Kiểm tra kết nối và thử lại.'),
      };
    } catch (_) {
      error = t('Không thể lưu. Kiểm tra kết nối và thử lại.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget input(int i, String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextFormField(
        controller: fields[i],
        obscureText: password && !visible[i],
        enableSuggestions: !password,
        autocorrect: false,
        keyboardType: password
            ? TextInputType.visiblePassword
            : i == 1
            ? TextInputType.phone
            : TextInputType.name,
        autofillHints: password
            ? [i == 0 ? AutofillHints.password : AutofillHints.newPassword]
            : [i == 0 ? AutofillHints.name : AutofillHints.telephoneNumber],
        textInputAction: i == 2 ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: i == 2 ? (_) => save() : null,
        decoration: InputDecoration(
          labelText: t(label),
          prefixIcon: Icon(icon),
          helperMaxLines: 3,
          errorMaxLines: 3,
          helperText: password && i == 1
              ? t('Ít nhất 8 ký tự và khác mật khẩu cũ')
              : !password && i == 1
              ? t('Không bắt buộc')
              : null,
          suffixIcon: password
              ? IconButton(
                  tooltip: t(label),
                  onPressed: () => setState(() => visible[i] = !visible[i]),
                  icon: Icon(
                    visible[i]
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                )
              : null,
        ),
        validator: (value) {
          final v = value ?? '';
          if (!password && i == 1)
            return validPhone(v)
                ? null
                : t.pick(
                    'Nhập 7–15 chữ số',
                    'Enter 7–15 digits',
                    '7～15桁の数字',
                    '숫자 7~15자리',
                    "请输入7至15位数字",
                  );
          if (v.trim().isEmpty || (!password && v.trim().length > 80))
            return t('Kiểm tra lại thông tin');
          if (password && i == 1 && !validPassword(fields[0].text, v))
            return t('Ít nhất 8 ký tự và khác mật khẩu cũ');
          if (password && i == 2 && fields[1].text != v)
            return t('Mật khẩu không khớp');
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final google =
        password &&
        FirebaseAuth.instance.currentUser?.providerData.any(
              (p) => p.providerId == 'password',
            ) !=
            true;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: loading
                  ? const CircularProgressIndicator()
                  : failed
                  ? FilledButton(onPressed: load, child: Text(t('Thử lại')))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: AbsorbPointer(
                        absorbing: busy,
                        child: Form(
                          key: form,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(14),
                                    leading: CircleAvatar(
                                      child: Icon(
                                        password
                                            ? Icons.lock_outline
                                            : Icons.person_outline,
                                      ),
                                    ),
                                    title: Text(widget.user.name),
                                    subtitle: Text(widget.user.email),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                if (google)
                                  Text(
                                    t(
                                      'Đổi mật khẩu trong tài khoản Google đã liên kết.',
                                    ),
                                  )
                                else ...[
                                  if (password) ...[
                                    input(
                                      0,
                                      'Mật khẩu hiện tại',
                                      Icons.lock_outline,
                                    ),
                                    input(1, 'Mật khẩu mới', Icons.key),
                                    input(
                                      2,
                                      'Xác nhận mật khẩu',
                                      Icons.verified_user_outlined,
                                    ),
                                  ] else ...[
                                    AvatarInput(
                                      t: t,
                                      image: avatar,
                                      onChanged: (bytes) => setState(() {
                                        avatarChanged = true;
                                        avatar = bytes;
                                      }),
                                    ),
                                    input(0, 'Họ và tên', Icons.badge_outlined),
                                    input(
                                      1,
                                      'Số điện thoại',
                                      Icons.phone_outlined,
                                    ),
                                    ListTile(
                                      shape: RoundedRectangleBorder(
                                        side: const BorderSide(
                                          color: Colors.white38,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      leading: const Icon(Icons.event),
                                      title: Text(t('Ngày sinh')),
                                      subtitle: Text(
                                        dob == null
                                            ? t('Không bắt buộc')
                                            : dob!
                                                  .toIso8601String()
                                                  .split('T')
                                                  .first,
                                      ),
                                      trailing: dob == null
                                          ? const Icon(Icons.chevron_right)
                                          : IconButton(
                                              icon: const Icon(Icons.clear),
                                              onPressed: () =>
                                                  setState(() => dob = null),
                                            ),
                                      onTap: () async {
                                        final date = await showDatePicker(
                                          context: context,
                                          firstDate: DateTime(1900),
                                          lastDate: DateTime.now(),
                                          initialDate: dob ?? DateTime(2000),
                                          cancelText: t('Đóng'),
                                          helpText: t('Ngày sinh'),
                                        );
                                        if (mounted && date != null)
                                          setState(() => dob = date);
                                      },
                                    ),
                                  ],
                                  if (error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Text(
                                        error!,
                                        style: const TextStyle(
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 28),
                                  FilledButton.icon(
                                    onPressed: busy ? null : save,
                                    icon: busy
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.check),
                                    label: Text(
                                      password ? title : t('Lưu thay đổi'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
