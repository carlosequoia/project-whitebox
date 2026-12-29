import 'dart:js_interop';

@JS('localStorage.getItem')
external JSString? _read(JSString key);
@JS('localStorage.setItem')
external void _write(JSString key, JSString value);
const _key = 'cpu_explorer.learning.v1';
Future<String?> readLearning() async => _read(_key.toJS)?.toDart;
Future<void> writeLearning(String json) async => _write(_key.toJS, json.toJS);
