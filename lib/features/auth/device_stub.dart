Future<bool> supported() async => false;
Future<String> register(String uid, String name) async =>
    throw UnsupportedError('WebAuthn');
Future<bool> verify(String uid, String record) async => false;
