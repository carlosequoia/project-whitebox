import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

class SoundOutput {
  static const _key = 'strataxon.sound.v1';
  web.AudioContext? _context;
  final _buffers = <String, web.AudioBuffer>{};
  final _voices = <web.AudioBufferSourceNode>[];

  Future<String?> read() async => web.window.localStorage.getItem(_key);
  Future<void> save(String value) async =>
      web.window.localStorage.setItem(_key, value);

  Future<List<String>> load(List<String> names) async {
    final context = _context = web.AudioContext();
    final failed = <String>[];
    await Future.wait(
      names.map((name) async {
        try {
          final data = await rootBundle.load('assets/sounds/$name.wav');
          // decodeAudioData takes ownership of its buffer. Never detach a bundle view.
          final buffer = Uint8List.fromList(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          ).buffer;
          final sample = await context.decodeAudioData(buffer.toJS).toDart;
          if (_context == context) _buffers[name] = sample;
        } catch (_) {
          failed.add(name);
        }
      }),
    );
    return failed;
  }

  bool get unlocked => _context?.state == 'running';
  void unlock() {
    final context = _context;
    if (context != null && !unlocked) {
      unawaited(
        context.resume().toDart.then<void>((_) {}, onError: (Object _) {}),
      );
    }
  }

  Future<void> play(String name, double gain) async {
    final context = _context;
    final sample = _buffers[name];
    if (context == null || sample == null || !unlocked) return;
    if (_voices.length >= 4) _voices.removeAt(0).stop();
    final volume = context.createGain();
    volume.gain.value = gain;
    volume.connect(context.destination);
    final source = context.createBufferSource()..buffer = sample;
    source.connect(volume);
    source.onended = ((web.Event _) {
      _voices.remove(source);
      source.disconnect();
      volume.disconnect();
      source.onended = null;
    }).toJS;
    _voices.add(source);
    source.start();
  }

  Future<void> stop() async {
    for (final source in _voices) {
      source.stop();
    }
    _voices.clear();
  }

  Future<void> dispose() async {
    final context = _context;
    _context = null;
    _buffers.clear();
    await stop();
    if (context != null) await context.close().toDart;
  }
}
