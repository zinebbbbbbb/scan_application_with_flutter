import 'package:auth/database/counter_db.dart';
import 'package:auth/database/counter_model.dart';
import 'package:csv/csv.dart';
import 'package:flutter/services.dart';
import 'dart:developer' as dev;

class CSVLoader {
  /// Load CSV and merge it with local DB.
  /// Preserves user data (value, imagePath, isComplete).
  static Future<void> loadCSV(String path) async {
    dev.log('CSVLoader: Starting CSV load process...');

    try {
      final rawData = await rootBundle.loadString(path);
      final csvData = const CsvToListConverter().convert(rawData);

      if (csvData.isEmpty) {
        dev.log('CSVLoader: CSV file is empty');
        return;
      }

      final headers = csvData[0]
          .map((h) => h.toString().toLowerCase().trim())
          .toList();
      dev.log('CSVLoader: CSV headers: $headers');

      final nameIndex = headers.indexOf('name');
      final cityIndex = headers.indexOf('city');
      final neighborhoodIndex = headers.indexOf('neighborhood');
      final valueIndex = headers.indexOf('value'); // optional

      if (nameIndex == -1) {
        throw Exception('CSV must have a "name" column');
      }

      List<Counter> counters = [];

      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];

        if (row.length <= nameIndex || row[nameIndex] == null) continue;

        final counterName = row[nameIndex].toString().trim();
        if (counterName.isEmpty) continue;

        String? city;
        String? neighborhood;

        if (cityIndex != -1 &&
            row.length > cityIndex &&
            row[cityIndex] != null) {
          city = row[cityIndex].toString().trim();
          if (city.isEmpty) city = null;
        }

        if (neighborhoodIndex != -1 &&
            row.length > neighborhoodIndex &&
            row[neighborhoodIndex] != null) {
          neighborhood = row[neighborhoodIndex].toString().trim();
          if (neighborhood.isEmpty) neighborhood = null;
        }

        counters.add(
          Counter(
            name: counterName,
            city: city,
            neighborhood: neighborhood,
            value: null, // preserve user value in DB
            imagePath: null, // preserve user image in DB
            isComplete: false, // preserve user completion in DB
          ),
        );
      }

      dev.log('CSVLoader: Parsed ${counters.length} counters from CSV');

      await _mergeCounters(counters);
      dev.log('CSVLoader: Merge completed successfully');
    } catch (e, stackTrace) {
      dev.log('CSVLoader: Error loading CSV: $e');
      dev.log('CSVLoader: Stack trace: $stackTrace');
      throw Exception('Failed to load CSV: $e');
    }
  }

  /// Merge counters with existing DB data.
  static Future<void> _mergeCounters(List<Counter> counters) async {
    final dbCounters = await CounterDB.getCounters();

    for (var csvCounter in counters) {
      // Check if counter already exists
      final existing = dbCounters.firstWhere(
        (c) => c.name == csvCounter.name,
        orElse: () => Counter(name: ''),
      );

      if (existing.id != null) {
        // Update only city/neighborhood, preserve value/image/isComplete
        final updated = Counter(
          id: existing.id,
          name: csvCounter.name,
          city: csvCounter.city ?? existing.city,
          neighborhood: csvCounter.neighborhood ?? existing.neighborhood,
          value: existing.value,
          imagePath: existing.imagePath,
          isComplete: existing.isComplete,
        );

        await CounterDB.insertCounters([updated]); // conflictAlgorithm: replace
      } else {
        // Insert new counter
        await CounterDB.insertCounters([csvCounter]);
      }
    }
  }
}
