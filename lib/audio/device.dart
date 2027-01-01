import 'package:flutter/services.dart';

class SoundOutput {
  static const _channel = MethodChannel('cpu_explorer/sound');

  Future<String?> read() => _channel.invokeMethod<String>('read');
  Future<void> save(String value) => _channel.invokeMethod<void>('save', value);
  Future<List<String>> load(List<String> names) async =>
      await _channel.invokeListMethod<String>('load', names) ?? const [];
  void unlock() {}
  bool get unlocked => true;
  Future<void> play(String name, double gain) =>
      _channel.invokeMethod<void>('play', [name, gain]);
  Future<void> stop() => _channel.invokeMethod<void>('stop');
  Future<void> dispose() => _channel.invokeMethod<void>('dispose');
}
