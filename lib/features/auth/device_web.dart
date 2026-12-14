import 'dart:js_interop';

@JS('doctorUnlock.supported')
external JSPromise<JSBoolean> _supported();
@JS('doctorUnlock.register')
external JSPromise<JSString> _register(JSString uid, JSString name);
@JS('doctorUnlock.verify')
external JSPromise<JSBoolean> _verify(JSString uid, JSString record);

Future<bool> supported() async => (await _supported().toDart).toDart;
Future<String> register(String uid, String name) async =>
    (await _register(uid.toJS, name.toJS).toDart).toDart;
Future<bool> verify(String uid, String record) async =>
    (await _verify(uid.toJS, record.toJS).toDart).toDart;
