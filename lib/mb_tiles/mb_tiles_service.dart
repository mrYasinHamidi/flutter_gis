import 'dart:io';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MbTilesService {
  Database? _db;
  final String filePath;

  MbTilesService({required this.filePath});

  Future<void> initialize() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    // Open the MBTiles file as a read-only database
    _db = await openDatabase(filePath, readOnly: true);
  }

  Future<Uint8List?> getTile(int x, int y, int z) async {
    if (_db == null || !_db!.isOpen) return null;

    final int tmsY = (1 << z) - 1 - y;

    final List<Map<String, dynamic>> result = await _db!.query(
      'tiles',
      columns: ['tile_data'],
      where: 'zoom_level = ? AND tile_column = ? AND tile_row = ?',
      whereArgs: [z, x, tmsY],
      limit: 1,
    );

    if (result.isNotEmpty && result.first['tile_data'] != null) {
      return result.first['tile_data'] as Uint8List;
    }

    return null;
  }

  Future<LatLng?> getMapCenter() async {
    if (_db == null || !_db!.isOpen) return null;

    try {
      // 1. Try to get 'bounds' (minLon, minLat, maxLon, maxLat)
      final List<Map<String, dynamic>> boundsResult = await _db!.query(
        'metadata',
        columns: ['value'],
        where: 'name = ?',
        whereArgs: ['bounds'],
        limit: 1,
      );

      if (boundsResult.isNotEmpty) {
        final String boundsStr = boundsResult.first['value'].toString();
        final List<String> parts = boundsStr.split(',');
        if (parts.length == 4) {
          // Parse: left, bottom, right, top
          double minLon = double.parse(parts[0].trim());
          double minLat = double.parse(parts[1].trim());
          double maxLon = double.parse(parts[2].trim());
          double maxLat = double.parse(parts[3].trim());

          // Calculate center
          double centerLat = (minLat + maxLat) / 2;
          double centerLon = (minLon + maxLon) / 2;

          return LatLng(centerLat, centerLon);
        }
      }

      // 2. Fallback: Try to get 'center' (long, lat, zoom)
      final List<Map<String, dynamic>> centerResult = await _db!.query(
        'metadata',
        columns: ['value'],
        where: 'name = ?',
        whereArgs: ['center'],
        limit: 1,
      );

      if (centerResult.isNotEmpty) {
        final String centerStr = centerResult.first['value'].toString();
        final List<String> parts = centerStr.split(',');
        if (parts.length >= 2) {
          double lon = double.parse(parts[0].trim());
          double lat = double.parse(parts[1].trim());
          return LatLng(lat, lon);
        }
      }
    } catch (e) {
      print("Error calculating map center: $e");
    }

    return null;
  }

  Future<MbTilesMetadata> getMetadata() async {
    if (_db == null || !_db!.isOpen) return MbTilesMetadata();

    double? minZoom;
    double? maxZoom;
    LatLng? center;

    try {
      // Query all metadata at once
      final List<Map<String, dynamic>> rows = await _db!.query('metadata');

      // Convert list to a Map for easier lookup
      final Map<String, String> metaMap = {for (var row in rows) row['name']: row['value'].toString()};

      // Parse Zoom Levels
      if (metaMap.containsKey('minzoom')) {
        minZoom = double.tryParse(metaMap['minzoom']!);
      }
      if (metaMap.containsKey('maxzoom')) {
        maxZoom = double.tryParse(metaMap['maxzoom']!);
      }

      // Parse Center/Bounds (Reusing logic from previous step)
      if (metaMap.containsKey('bounds')) {
        final parts = metaMap['bounds']!.split(',');
        if (parts.length == 4) {
          double minLat = double.parse(parts[1].trim());
          double maxLat = double.parse(parts[3].trim());
          double minLon = double.parse(parts[0].trim());
          double maxLon = double.parse(parts[2].trim());
          center = LatLng((minLat + maxLat) / 2, (minLon + maxLon) / 2);
        }
      } else if (metaMap.containsKey('center')) {
        final parts = metaMap['center']!.split(',');
        if (parts.length >= 2) {
          center = LatLng(double.parse(parts[1].trim()), double.parse(parts[0].trim()));
        }
      }
    } catch (e) {
      print("Error reading metadata: $e");
    }

    return MbTilesMetadata(center: center, minZoom: minZoom, maxZoom: maxZoom);
  }

  Future<void> dispose() async {
    await _db?.close();
  }
}

class MbTilesMetadata {
  final LatLng? center;
  final double? minZoom;
  final double? maxZoom;

  MbTilesMetadata({this.center, this.minZoom, this.maxZoom});
}
