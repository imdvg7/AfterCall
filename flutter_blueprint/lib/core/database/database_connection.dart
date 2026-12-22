import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Opens the local SQLite database inside the app's private documents directory.
/// Uses a background isolate via [NativeDatabase.createInBackground] so UI frames
/// never block during call-end lookups or cloud sync writes.
LazyDatabase openAppConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final dbDir = Directory(p.join(dbFolder.path, 'aftercall_db'));
    if (!await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }

    final file = File(p.join(dbDir.path, 'aftercall.sqlite'));
    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        try {
          rawDb.execute('PRAGMA journal_mode = WAL;');
        } catch (_) {
          // Some OEM Android filesystems reject WAL; fall back to default journal mode.
        }
        rawDb.execute('PRAGMA foreign_keys = ON;');
        rawDb.execute('PRAGMA synchronous = NORMAL;');
      },
    );
  });
}
