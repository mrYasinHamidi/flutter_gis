import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'dart:typed_data';

import 'mb_tiles_service.dart';

class MbTilesImageProvider extends ImageProvider<MbTilesImageProvider> {
  final MbTilesService service;
  final TileCoordinates coordinates;

  MbTilesImageProvider(this.service, this.coordinates);

  @override
  Future<MbTilesImageProvider> obtainKey(ImageConfiguration configuration) {
    return Future.value(this);
  }

  @override
  ImageStreamCompleter loadImage(MbTilesImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<String>('Path', service.filePath),
        DiagnosticsProperty<String>('Coords', 'x=${coordinates.x}, y=${coordinates.y}, z=${coordinates.z}'),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(MbTilesImageProvider key, ImageDecoderCallback decode) async {
    // Fetch the bytes from our Generic Service
    final Uint8List? bytes = await service.getTile(key.coordinates.x, key.coordinates.y, key.coordinates.z);

    if (bytes == null || bytes.isEmpty) {
      // Return a 1x1 transparent pixel if no tile exists to prevent errors
      // Or throw an exception depending on desired behavior
      return decode(await _getTransparentPixel());
    }

    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  Future<ui.ImmutableBuffer> _getTransparentPixel() async {
    // A tiny transparent PNG
    final Uint8List transparent = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0xB4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);
    return ui.ImmutableBuffer.fromUint8List(transparent);
  }

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) return false;
    return other is MbTilesImageProvider && other.service == service && other.coordinates == coordinates;
  }

  @override
  int get hashCode => Object.hash(service, coordinates);
}

class MbTilesTileProvider extends TileProvider {
  final MbTilesService service;

  MbTilesTileProvider({required this.service});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MbTilesImageProvider(service, coordinates);
  }
}
