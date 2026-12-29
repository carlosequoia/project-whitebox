// Rebuild the original, schematic GLB from the repository root with
// dart run tool/build_package.dart. All instances share one indexed unit box.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:game1_betabuild/explorer/data.dart';

void main() {
  final nodes = <Map<String, Object>>[];
  const materials = [
    ('Nickel', [.78, .81, .86, 1.0], .91, .31),
    ('Solder mask', [.012, .16, .108, 1.0], .05, .6),
    ('Silicon', [.07, .13, .22, 1.0], .62, .23),
    ('Ceramic', [.06, .08, .11, 1.0], .1, .52),
  ];
  void box(
    String name,
    int material,
    double x,
    double y,
    double z,
    double w,
    double h,
    double d,
  ) {
    nodes.add({
      'name': name,
      'mesh': material,
      'translation': [x, y, z],
      'scale': [w, h, d],
    });
  }

  box('Board', 1, 0, -.12, 0, 4.5, .24, 4.5);
  box('Lid', 0, 0, .335, 0, 3.10, .27, 3.10);
  for (final a in [-1, 1]) {
    box('Tab X $a', 0, a * 1.795, .235, 0, .49, .47, .56);
    box('Tab Z $a', 0, 0, .235, a * 1.795, .56, .47, .49);
    for (final b in [-1, 1]) {
      // Join the corners to the plate without overlapping volumes.
      box('Corner $a $b', 0, a * 1.71, .235, b * 1.795, .66, .47, .49);
      box('Return $a $b', 0, a * 1.795, .235, b * 1.465, .49, .47, .17);
      for (int i = 0; i < 3; i++) {
        final along = b * (.52 + .32 * i);
        box('Cap X $a $b $i', 3, a * 1.85, .06, along, .32, .12, .195);
        box('Cap Z $a $b $i', 3, along, .06, a * 1.85, .195, .12, .32);
      }
    }
  }
  for (final p in dies) {
    // Leave clearance under the plate and inside the ring of capacitors.
    const fit = .80;
    box(
      p.name,
      2,
      p.x * fit,
      .097,
      p.z * fit,
      p.width * fit,
      .194,
      p.depth * fit,
    );
  }

  final data = BytesBuilder();
  final positions = Float32List(24);
  for (int i = 0; i < 8; i++) {
    for (int axis = 0; axis < 3; axis++) {
      positions[i * 3 + axis] = ((i >> axis) & 1) - .5;
    }
  }
  final indices = Uint16List.fromList([
    0,
    2,
    1,
    1,
    2,
    3,
    4,
    5,
    6,
    5,
    7,
    6,
    0,
    4,
    2,
    2,
    4,
    6,
    1,
    3,
    5,
    5,
    3,
    7,
    0,
    1,
    4,
    4,
    1,
    5,
    2,
    6,
    3,
    3,
    6,
    7,
  ]);
  data
    ..add(positions.buffer.asUint8List())
    ..add(indices.buffer.asUint8List());
  final json = utf8.encode(
    jsonEncode({
      'asset': {
        'version': '2.0',
        'generator': 'CPU Explorer · illustrative package',
      },
      'scene': 0,
      'scenes': [
        {'nodes': List.generate(nodes.length, (i) => i)},
      ],
      'nodes': nodes,
      'materials': [
        for (final (name, color, metal, rough) in materials)
          {
            'name': name,
            'pbrMetallicRoughness': {
              'baseColorFactor': color,
              'metallicFactor': metal,
              'roughnessFactor': rough,
            },
          },
      ],
      'meshes': [
        for (int i = 0; i < materials.length; i++)
          {
            'primitives': [
              {
                'attributes': {'POSITION': 0},
                'indices': 1,
                'material': i,
              },
            ],
          },
      ],
      'buffers': [
        {'byteLength': data.length},
      ],
      'bufferViews': [
        {'buffer': 0, 'byteLength': positions.lengthInBytes, 'target': 34962},
        {
          'buffer': 0,
          'byteOffset': positions.lengthInBytes,
          'byteLength': indices.lengthInBytes,
          'target': 34963,
        },
      ],
      'accessors': [
        {
          'bufferView': 0,
          'componentType': 5126,
          'count': 8,
          'type': 'VEC3',
          'min': [-.5, -.5, -.5],
          'max': [.5, .5, .5],
        },
        {'bufferView': 1, 'componentType': 5123, 'count': 36, 'type': 'SCALAR'},
      ],
    }),
  );
  final padding = (4 - json.length % 4) % 4;
  final header = Uint32List.fromList([
    0x46546c67,
    2,
    28 + json.length + padding + data.length,
    json.length + padding,
    0x4e4f534a,
  ]);
  final binary = Uint32List.fromList([data.length, 0x004e4942]);
  final glb = BytesBuilder()
    ..add(header.buffer.asUint8List())
    ..add(json)
    ..add(List.filled(padding, 32))
    ..add(binary.buffer.asUint8List())
    ..add(data.takeBytes());
  File('assets/prototype/ryzen.glb').writeAsBytesSync(glb.takeBytes());
}
