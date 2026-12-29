import 'package:flutter/services.dart';

const _channel = MethodChannel('cpu_explorer/learning');
Future<String?> readLearning() => _channel.invokeMethod<String>('read');
Future<void> writeLearning(String json) =>
    _channel.invokeMethod<void>('write', json);
