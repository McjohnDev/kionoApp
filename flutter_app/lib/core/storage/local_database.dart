import "dart:convert";

import "package:flutter/foundation.dart";
import "package:path/path.dart";
import "package:sqflite/sqflite.dart";

/// Q1-E3-S5: Local offline cache (profile + preferences snapshots).
/// Falls back to in-memory storage when sqflite is unavailable (e.g. hot restart before full rebuild).
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;
  bool _memoryMode = false;
  final Map<String, Map<String, dynamic>> _profileMemory = {};
  final Map<String, Map<String, dynamic>> _preferencesMemory = {};

  Future<void> _ensureReady() async {
    if (_db != null || _memoryMode) return;
    try {
      _db = await openDatabase(
        join(await getDatabasesPath(), "koino_local.db"),
        version: 1,
        onCreate: (db, version) async {
          await db.execute("""
            CREATE TABLE profile_cache (
              user_id TEXT PRIMARY KEY,
              payload_json TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          """);
          await db.execute("""
            CREATE TABLE preferences_cache (
              user_id TEXT PRIMARY KEY,
              payload_json TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          """);
        },
      );
    } catch (e) {
      _memoryMode = true;
      if (kDebugMode) {
        // ignore: avoid_print
        print("[LocalDatabase] sqflite unavailable, using in-memory cache: $e");
      }
    }
  }

  Future<void> saveProfileCache(String userId, Map<String, dynamic> payload) async {
    try {
      await _ensureReady();
      if (_memoryMode || _db == null) {
        _profileMemory[userId] = payload;
        return;
      }
      await _db!.insert(
        "profile_cache",
        {
          "user_id": userId,
          "payload_json": jsonEncode(payload),
          "updated_at": DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      _profileMemory[userId] = payload;
    }
  }

  Future<Map<String, dynamic>?> loadProfileCache(String userId) async {
    try {
      await _ensureReady();
      if (_memoryMode || _db == null) {
        return _profileMemory[userId];
      }
      final rows = await _db!.query(
        "profile_cache",
        where: "user_id = ?",
        whereArgs: [userId],
        limit: 1,
      );
      if (rows.isEmpty) return _profileMemory[userId];
      return jsonDecode(rows.first["payload_json"] as String) as Map<String, dynamic>;
    } catch (_) {
      return _profileMemory[userId];
    }
  }

  Future<void> savePreferencesCache(String userId, Map<String, dynamic> payload) async {
    try {
      await _ensureReady();
      if (_memoryMode || _db == null) {
        _preferencesMemory[userId] = payload;
        return;
      }
      await _db!.insert(
        "preferences_cache",
        {
          "user_id": userId,
          "payload_json": jsonEncode(payload),
          "updated_at": DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      _preferencesMemory[userId] = payload;
    }
  }

  Future<Map<String, dynamic>?> loadPreferencesCache(String userId) async {
    try {
      await _ensureReady();
      if (_memoryMode || _db == null) {
        return _preferencesMemory[userId];
      }
      final rows = await _db!.query(
        "preferences_cache",
        where: "user_id = ?",
        whereArgs: [userId],
        limit: 1,
      );
      if (rows.isEmpty) return _preferencesMemory[userId];
      return jsonDecode(rows.first["payload_json"] as String) as Map<String, dynamic>;
    } catch (_) {
      return _preferencesMemory[userId];
    }
  }

  Future<void> clearAll() async {
    _profileMemory.clear();
    _preferencesMemory.clear();
    try {
      await _ensureReady();
      if (_db != null) {
        await _db!.delete("profile_cache");
        await _db!.delete("preferences_cache");
      }
    } catch (_) {}
  }
}
