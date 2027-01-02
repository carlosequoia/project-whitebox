import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

import '../camera.dart';
import '../data.dart';

Vector3 _xyz(List<dynamic> v) => Vector3(
  (v[0] as num).toDouble(),
  (v[1] as num).toDouble(),
  (v[2] as num).toDouble(),
);

class PackageInstance {
  PackageInstance(this.name, this.material, this.center, this.radius);
  final String name;
  final int material;
  final Vector3 center, radius;
  double get top => center.y + radius.y;
  double get outer => center.x + radius.x;
}

/// A deliberately small GLB profile for the package model. Shared indexed
/// unit boxes, axis-aligned positive scales, linear PBR colors, no extensions.
/// Rendering uses exact slab intersections in place of triangle traversal.
class PackageModel {
  PackageModel._(this.parts, this.materials, this.byteLength);

  final Map<String, PackageInstance> parts;
  late final _instances = parts.values.toList(growable: false);
  final List<double> materials;
  final int byteLength;

  factory PackageModel.decode(ByteData bytes) {
    int word(int offset) => bytes.getUint32(offset, Endian.little);
    if (bytes.lengthInBytes < 28 ||
        word(0) != 0x46546c67 ||
        word(4) != 2 ||
        word(8) != bytes.lengthInBytes ||
        word(16) != 0x4e4f534a) {
      throw const FormatException('Expected a GLB 2.0 package');
    }
    final end = 20 + word(12);
    if (end + 8 > bytes.lengthInBytes ||
        word(end + 4) != 0x004e4942 ||
        end + 8 + word(end) != bytes.lengthInBytes) {
      throw const FormatException('Invalid binary chunk');
    }
    final doc = jsonDecode(
      utf8.decode(Uint8List.sublistView(bytes, 20, end)),
    ) as Map<String, dynamic>;
    final positions = doc['accessors'][0];
    if (positions['componentType'] != 5126 ||
        positions['count'] != 8 ||
        positions['type'] != 'VEC3') {
      throw const FormatException('Expected a shared unit box');
    }
    final data =
        end +
        8 +
        (doc['bufferViews'][positions['bufferView']]['byteOffset'] as int? ??
            0);
    for (int i = 0; i < 24; i++) {
      final component = bytes.getFloat32(data + i * 4, Endian.little);
      if (component != (((i ~/ 3) >> (i % 3)) & 1) - .5) {
        throw const FormatException('Unsupported box geometry');
      }
    }
    final parts = <String, PackageInstance>{};
    for (final node in doc['nodes']) {
      final primitive = doc['meshes'][node['mesh']]['primitives'][0];
      final radius = _xyz(node['scale'])..scale(.5);
      if (node['rotation'] != null ||
          node['matrix'] != null ||
          primitive['attributes']['POSITION'] != 0 ||
          radius.x <= 0 ||
          radius.y <= 0 ||
          radius.z <= 0) {
        throw const FormatException('Unsupported package instance');
      }
      final name = node['name'] as String;
      parts[name] = PackageInstance(
        name,
        primitive['material'],
        _xyz(node['translation']),
        radius,
      );
    }
    final colors = <double>[];
    for (final m in doc['materials']) {
      final pbr = m['pbrMetallicRoughness'];
      colors.addAll(_xyz(pbr['baseColorFactor']).storage);
      colors.add((pbr['roughnessFactor'] as num).toDouble());
    }
    if (colors.length != 16 ||
        parts.length != 41 ||
        ![
          'Board',
          'Lid',
          'Tab X 1',
          'Corner 1 1',
          'Cap X 1 1 0',
          'Cap X 1 1 1',
          for (final p in dies) p.name,
        ].every(parts.containsKey)) {
      throw const FormatException('Incomplete CPU package');
    }
    return PackageModel._(parts, colors, bytes.lengthInBytes);
  }

  /// Flatten the repeated instances into the symmetric shape parameters
  /// consumed by package.frag. Pose and camera vary separately each frame.
  List<double> get uniforms {
    final plate = parts['Lid']!,
        edge = parts['Tab X 1']!,
        corner = parts['Corner 1 1']!;
    final board = parts['Board']!, cap = parts['Cap X 1 1 0']!;
    final chips = [for (final p in dies) parts[p.name]!];
    return [
      plate.radius.x,
      edge.radius.z,
      corner.center.x - corner.radius.x,
      edge.outer,
      plate.top,
      plate.center.y - plate.radius.y,
      board.radius.x,
      board.radius.y * 2,
      for (final d in chips) ...[
        d.center.x,
        d.center.z,
        d.radius.x,
        d.radius.z,
      ],
      cap.center.x,
      cap.center.z,
      parts['Cap X 1 1 1']!.center.z - cap.center.z,
      cap.top,
      cap.radius.x,
      cap.radius.z,
      chips.first.top,
      0,
      ...materials,
    ];
  }

  // Match the shader's signed reciprocal for near-parallel slab tests.
  static double _inverse(double x) =>
      (x < 0 ? -1.0 : 1.0) / math.max(x.abs(), .000001);

  // Match the schematic land grid in assets/prototype/package.frag.
  // Use the mid-point of the shader's antialiased edge for picking.
  static const _pitch = .10;
  static const contactAnchor = 15 * _pitch;
  static bool _onLand(double x, double z) {
    final u = x.abs() / _pitch, v = z.abs() / _pitch;
    final i = u.round(), j = v.round();
    if (i > 21 || j > 21 || (i < 6 && j < 5)) return false;
    final du = u - i, dv = v - j;
    return du * du + dv * dv <= .37 * .37;
  }

  String? hit(
    OrbitCamera orbit,
    double u,
    double v,
    double lid,
    double board,
    double die, {
    bool refined = false,
  }) {
    final c = math.cos(orbit.yaw), s = math.sin(orbit.yaw);
    final up = math.sin(orbit.pitch), f = math.cos(orbit.pitch);
    final x = s * f * OrbitCamera.distance;
    final y = up * OrbitCamera.distance;
    final z = c * f * OrbitCamera.distance;
    final dx = c * u + s * up * v - s * f;
    final dy = -f * v - up;
    final dz = -s * u + c * up * v - c * f;
    final ix = _inverse(dx), iy = _inverse(dy), iz = _inverse(dz);
    var best = double.infinity;
    PackageInstance? hit;
    final instances = _instances;
    for (int i = 0; i < instances.length; i++) {
      final part = instances[i];
      final lift = switch (part.material) {
        0 => lid,
        2 => die,
        _ => board,
      };
      final tx = (part.center.x - x) * ix, rx = part.radius.x * ix.abs();
      final tz = (part.center.z - z) * iz, rz = part.radius.z * iz.abs();
      final near = math.max(tx - rx, tz - rz);
      final far = math.min(tx + rx, tz + rz);
      if (near >= far || near >= best) continue;
      final ty = (part.center.y + lift - y) * iy, ry = part.radius.y * iy.abs();
      final distance = math.max(near, ty - ry);
      if (distance >= 0 &&
          distance < best &&
          distance < math.min(far, ty + ry)) {
        best = distance;
        hit = part;
      }
    }
    if (refined && hit != null && hit.material == 1) {
      final bottom = board + hit.center.y - hit.radius.y;
      final underside = dy > 0 && (y + best * dy - bottom).abs() < .00001;
      return underside && _onLand(x + best * dx, z + best * dz)
          ? 'AM5 contact field'
          : packageParts[1].name;
    }
    return switch (hit?.material) {
      0 => packageParts.first.name,
      1 => orbit.pitch < 0 ? 'AM5 contact field' : packageParts[1].name,
      2 => hit!.name,
      3 => 'Capacitor',
      _ => null,
    };
  }
}
