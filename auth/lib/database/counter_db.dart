import 'package:auth/database/counter_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:developer' as dev;

class CounterDB {
  static Database? _db;

  static Future<Database> getDatabase() async {
    if (_db != null) return _db!;

    String path = join(await getDatabasesPath(), 'counter.db');
    dev.log('Database path: $path');

    _db = await openDatabase(
      path,
      version: 2, // Increment version for schema changes
      onCreate: (db, version) async {
        dev.log('Creating counters table...');
        await _createTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        dev.log('Upgrading database from version $oldVersion to $newVersion');
        if (oldVersion < 2) {
          // Add new columns to existing table
          try {
            await db.execute('ALTER TABLE counters ADD COLUMN city TEXT');
            await db.execute(
              'ALTER TABLE counters ADD COLUMN neighborhood TEXT',
            );
            await db.execute(
              'ALTER TABLE counters ADD COLUMN isComplete INTEGER DEFAULT 0',
            );
            dev.log('Database upgrade completed');
          } catch (e) {
            dev.log('Error during database upgrade: $e');
            // If alter table fails, recreate the table
            await db.execute('DROP TABLE IF EXISTS counters');
            await _createTable(db);
          }
        }
      },
    );
    return _db!;
  }

  static Future<void> _createTable(Database db) async {
    await db.execute('''
      CREATE TABLE counters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        value TEXT,
        imagePath TEXT,
        city TEXT,
        neighborhood TEXT,
        isComplete INTEGER DEFAULT 0
      )
    ''');
    dev.log('Counters table created successfully');
  }

  static Future<void> insertCounters(List<Counter> counters) async {
    final db = await getDatabase();
    dev.log('Inserting ${counters.length} counters...');

    for (var counter in counters) {
      try {
        final id = await db.insert(
          'counters',
          counter.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        dev.log('Inserted counter: ${counter.name} with ID: $id');
        counter.id = id;
      } catch (e) {
        dev.log('Error inserting counter ${counter.name}: $e');
        throw e;
      }
    }
  }

  // Get all counters with optional filtering
  static Future<List<Counter>> getCounters({
    String? city,
    String? neighborhood,
    bool? isComplete,
  }) async {
    try {
      final db = await getDatabase();

      String whereClause = '';
      List<dynamic> whereArgs = [];

      // Build filter conditions
      List<String> conditions = [];

      if (city != null && city.isNotEmpty) {
        conditions.add('city = ?');
        whereArgs.add(city);
      }

      if (neighborhood != null && neighborhood.isNotEmpty) {
        conditions.add('neighborhood = ?');
        whereArgs.add(neighborhood);
      }

      if (isComplete != null) {
        conditions.add('isComplete = ?');
        whereArgs.add(isComplete ? 1 : 0);
      }

      if (conditions.isNotEmpty) {
        whereClause = conditions.join(' AND ');
      }

      final res = await db.query(
        'counters',
        where: whereClause.isNotEmpty ? whereClause : null,
        whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
        orderBy: 'id ASC',
      );

      dev.log(
        'Retrieved ${res.length} counters from database with filters: city=$city, neighborhood=$neighborhood, isComplete=$isComplete',
      );

      List<Counter> counters = res.map((e) {
        final counter = Counter.fromMap(e);
        dev.log(
          'Counter loaded: ID=${counter.id}, Name=${counter.name}, Value=${counter.value}, Complete=${counter.isComplete}',
        );
        return counter;
      }).toList();

      return counters;
    } catch (e) {
      dev.log('Error getting counters: $e');
      throw e;
    }
  }

  static Future<bool> updateCounterValue(int id, String newValue) async {
    try {
      final db = await getDatabase();
      dev.log('Attempting to update counter ID: $id with value: $newValue');

      // First, check if the counter exists
      final existing = await db.query(
        'counters',
        where: 'id = ?',
        whereArgs: [id],
      );

      if (existing.isEmpty) {
        dev.log('ERROR: Counter with ID $id not found in database');
        return false;
      }

      dev.log('Counter exists: ${existing.first}');

      // Update both value and isComplete status
      final rowsAffected = await db.update(
        'counters',
        {
          'value': newValue,
          'isComplete': newValue.trim().isNotEmpty
              ? 1
              : 0, // Mark as complete if value is not empty
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      dev.log('Rows affected by update: $rowsAffected');

      if (rowsAffected > 0) {
        // Verify the update
        final updated = await db.query(
          'counters',
          where: 'id = ?',
          whereArgs: [id],
        );
        dev.log('Updated counter: ${updated.first}');
        return true;
      } else {
        dev.log('ERROR: No rows were updated');
        return false;
      }
    } catch (e) {
      dev.log('ERROR updating counter value: $e');
      throw e;
    }
  }

  static Future<void> updateCounterImage(int id, String imagePath) async {
    try {
      final db = await getDatabase();
      final rowsAffected = await db.update(
        'counters',
        {'imagePath': imagePath},
        where: 'id = ?',
        whereArgs: [id],
      );
      dev.log(
        'Updated image path for counter $id, rows affected: $rowsAffected',
      );
    } catch (e) {
      dev.log('Error updating counter image: $e');
      throw e;
    }
  }

  // Get unique cities for filter dropdown
  static Future<List<String>> getCities() async {
    try {
      final db = await getDatabase();
      final res = await db.rawQuery(
        'SELECT DISTINCT city FROM counters WHERE city IS NOT NULL AND city != "" ORDER BY city',
      );
      return res.map((row) => row['city'] as String).toList();
    } catch (e) {
      dev.log('Error getting cities: $e');
      return [];
    }
  }

  // Get unique neighborhoods for a city
  static Future<List<String>> getNeighborhoods({String? city}) async {
    try {
      final db = await getDatabase();
      String query =
          'SELECT DISTINCT neighborhood FROM counters WHERE neighborhood IS NOT NULL AND neighborhood != ""';
      List<dynamic> args = [];

      if (city != null && city.isNotEmpty) {
        query += ' AND city = ?';
        args.add(city);
      }

      query += ' ORDER BY neighborhood';

      final res = await db.rawQuery(query, args);
      return res.map((row) => row['neighborhood'] as String).toList();
    } catch (e) {
      dev.log('Error getting neighborhoods: $e');
      return [];
    }
  }

  // Get statistics
  static Future<Map<String, int>> getCounterStats() async {
    try {
      final db = await getDatabase();
      final totalRes = await db.rawQuery(
        'SELECT COUNT(*) as count FROM counters',
      );
      final completeRes = await db.rawQuery(
        'SELECT COUNT(*) as count FROM counters WHERE isComplete = 1',
      );

      final total = totalRes.first['count'] as int;
      final complete = completeRes.first['count'] as int;

      return {
        'total': total,
        'complete': complete,
        'incomplete': total - complete,
      };
    } catch (e) {
      dev.log('Error getting counter stats: $e');
      return {'total': 0, 'complete': 0, 'incomplete': 0};
    }
  }

  static Future<Counter?> getCounterById(int id) async {
    try {
      final db = await getDatabase();
      final res = await db.query('counters', where: 'id = ?', whereArgs: [id]);

      if (res.isNotEmpty) {
        return Counter.fromMap(res.first);
      }
      return null;
    } catch (e) {
      dev.log('Error getting counter by ID: $e');
      throw e;
    }
  }

  static Future<void> clearAllCounters() async {
    try {
      final db = await getDatabase();
      await db.delete('counters');
      dev.log('All counters deleted from database');
    } catch (e) {
      dev.log('Error clearing counters: $e');
      throw e;
    }
  }
}
