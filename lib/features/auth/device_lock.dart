import 'admin_guard.dart';
import 'session_method.dart';
import 'screens/LoginScreen.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/prefs/UserPrefsService.dart';

import '../page/SettingsPage/settings_text.dart';
import 'device_stub.dart'
    if (dart.library.js_interop) 'device_web.dart'
    as platform;

class DeviceLock {
  static late SharedPreferences prefs;
  static String key(String uid) => 'settings.$uid.deviceCredential';
  static bool enabled(String uid) =>
      SessionMethod.allows(uid) && prefs.containsKey(key(uid));
  static final locked = ValueNotifier<String?>(null);
  static bool prompting = false;
  static bool justEnabled = false;
  static Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    final auth = FirebaseAuth.instance;
    final user = await auth.authStateChanges().first;
    if (user != null && await AdminGuard.blockIfAdmin(user.uid)) {
      await SessionMethod.restore(null);
      return;
    }
    await SessionMethod.restore(user);
    auth.idTokenChanges().listen(SessionMethod.restore);
    lock();
  }

  static void lock() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    // Never reveal a previously locked profile if Firebase cannot restore its provider.
    if (!prompting &&
        uid != null &&
        prefs.containsKey(key(uid)) &&
        (SessionMethod.allows(uid) || SessionMethod.unknown(uid))) {
      locked.value = uid;
    }
  }

  static Future<bool> verify(String uid) async {
    final record = prefs.getString(key(uid));
    if (!SessionMethod.allows(uid) || record == null || prompting) return false;
    prompting = true;
    try {
      return await platform.verify(uid, record) &&
          await SessionMethod.confirm(uid);
    } catch (_) {
      return false;
    } finally {
      prompting = false;
    }
  }

  static Future<bool> change(String uid, bool enable) async {
    if (!SessionMethod.allows(uid)) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid || prompting) return false;
    if (!enable) {
      if (!await verify(uid)) return false;
      return prefs.remove(key(uid));
    }
    if (enabled(uid)) return false;
    prompting = true;
    try {
      final record = await platform.register(uid, user.email ?? 'DoctorĐồng');
      if (!await SessionMethod.confirm(uid)) return false;
      return await prefs.setString(key(uid), record);
    } catch (_) {
      return false;
    } finally {
      prompting = false;
    }
  }
}

class DeviceLockSettings extends StatefulWidget {
  final String uid;
  final SettingsText t;
  const DeviceLockSettings({super.key, required this.uid, required this.t});
  @override
  State<DeviceLockSettings> createState() => _DeviceLockSettingsState();
}

class _DeviceLockSettingsState extends State<DeviceLockSettings> {
  bool? supported;
  bool busy = false;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    bool result = false;
    try {
      result = await platform.supported();
    } catch (_) {}
    if (mounted) setState(() => supported = result);
  }

  Future<void> toggle() async {
    setState(() {
      busy = true;
      failed = false;
    });
    final enabling = !DeviceLock.enabled(widget.uid);
    bool ok = false;
    try {
      ok = await DeviceLock.change(widget.uid, enabling);
      if (ok && enabling && mounted) {
        DeviceLock.justEnabled = true;
        Navigator.of(context).pop();
        DeviceLock.lock();
      }
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          failed = !ok;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (!SessionMethod.allows(widget.uid))
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(t('Chỉ dành cho đăng nhập bằng email và mật khẩu')),
        ),
      );
    final enabled = DeviceLock.enabled(widget.uid);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(t('Xác thực sinh trắc học'))),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  const SizedBox(height: 20),
                  const Icon(
                    Icons.face_retouching_natural,
                    size: 78,
                    color: Color(0xffefc970),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    t('Mở khóa bằng Face ID'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        enabled ? Icons.lock : Icons.lock_open,
                        color: enabled ? Colors.greenAccent : Colors.white60,
                      ),
                      title: Text(
                        t(
                          enabled
                              ? 'Đã bật trên trình duyệt này'
                              : 'Chưa bật trên trình duyệt này',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    t('Giải thích khóa thiết bị'),
                    style: const TextStyle(height: 1.55),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t('Quyền riêng tư sinh trắc học'),
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  if (supported == null || busy)
                    const Center(child: CircularProgressIndicator())
                  else if (supported == false)
                    Text(
                      t('Thiết bị chưa hỗ trợ'),
                      style: const TextStyle(color: Colors.amber),
                    )
                  else ...[
                    FilledButton.icon(
                      onPressed: toggle,
                      icon: const Icon(Icons.fingerprint),
                      label: Text(t(enabled ? 'Tắt xác thực' : 'Bật xác thực')),
                    ),
                    if (enabled)
                      OutlinedButton(
                        onPressed: DeviceLock.lock,
                        child: Text(t('Khóa ngay')),
                      ),
                  ],
                  if (failed)
                    Text(
                      t('Xác minh chưa thành công'),
                      style: const TextStyle(color: Colors.orangeAccent),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProtectedSession extends StatefulWidget {
  final Widget child;
  const ProtectedSession({super.key, required this.child});
  @override
  State<ProtectedSession> createState() => _ProtectedSessionState();
}

class _ProtectedSessionState extends State<ProtectedSession>
    with WidgetsBindingObserver {
  bool busy = false;
  late bool started = DeviceLock.locked.value == null;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeviceLock.locked.addListener(changed);
    SessionMethod.passwordUid.addListener(providerChanged);
  }

  void providerChanged() {
    if (mounted && DeviceLock.locked.value != null) setState(() {});
  }

  void changed() {
    if (DeviceLock.locked.value != null)
      FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (DeviceLock.locked.value == null) {
        started = true;
        DeviceLock.justEnabled = false;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DeviceLock.locked.removeListener(changed);
    SessionMethod.passwordUid.removeListener(providerChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused)
      DeviceLock.lock();
  }

  Future<bool> unlock(String uid) async {
    if (busy) return false;
    busy = true;
    try {
      if (await AdminGuard.blockIfAdmin(uid)) {
        if (mounted) restart();
        return false;
      }
      final valid = await DeviceLock.verify(uid);
      if (!mounted || !valid || DeviceLock.locked.value != uid) return false;
      DeviceLock.locked.value = null;
      return true;
    } finally {
      busy = false;
    }
  }

  void restart() {
    generation++;
    DeviceLock.locked.value = null;
  }

  Future<void> signInAgain() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await FirebaseAuth.instance.signOut();
      await UserPrefsService.clearUser();
      if (mounted) restart();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = DeviceLock.locked.value;

    return Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: uid != null,
          child: ExcludeFocus(
            excluding: uid != null,
            child: TickerMode(
              enabled: uid == null,
              child: started
                  ? KeyedSubtree(key: ValueKey(generation), child: widget.child)
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        if (uid != null)
          ScreenUtilInit(
            designSize: const Size(360, 740),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (_, __) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData.dark(),
              home: PopScope(
                canPop: false,
                child: AbsorbPointer(
                  absorbing: busy,
                  child: LoginScreen(
                    key: ValueKey(uid),
                    justEnabled: DeviceLock.justEnabled,
                    onBiometric: SessionMethod.allows(uid)
                        ? () => unlock(uid)
                        : null,
                    onAuthenticated: restart,
                    onSignOut: signInAgain,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
