import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Give lesson and tour widget tests a working device channel. Each test
/// starts with an empty private store and can read back its own writes.
void useMemoryLearningStore(WidgetTester tester) {
  const channel = MethodChannel('cpu_explorer/learning');
  final messenger = tester.binding.defaultBinaryMessenger;
  String? saved;
  messenger.setMockMethodCallHandler(channel, (call) async {
    switch (call.method) {
      case 'read':
        return saved;
      case 'write':
        saved = call.arguments as String;
        return null;
      default:
        throw MissingPluginException();
    }
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}
