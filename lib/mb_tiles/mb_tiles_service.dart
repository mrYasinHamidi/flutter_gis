import 'dart:io';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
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

  Future<void> dispose() async {
    await _db?.close();
  }
}
