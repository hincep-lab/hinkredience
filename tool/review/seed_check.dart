// Kopíruje se do test/ až po přípravě izolovaného sestavení pro Android.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/data/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('Náhled naplní jen prázdnou databázi, po restartu udrží změny', () async {
    sqfliteFfiInit();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dir = await Directory.systemTemp.createTemp('hink-preview-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/nakuk.db';
    String? changed;
    for (final first in [true, false]) {
      final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      final box = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith((ref) async => db),
        ],
      );
      try {
        expect(box.read(supabaseClientProvider), isNull);
        final repo = await box.read(recipeRepositoryProvider.future);
        final list = await repo.getAll();
        expect(list, hasLength(allSaleDishes.length));
        expect(list, hasLength(57));
        expect(list.map((r) => r.id).toSet(), hasLength(57));
        expect(list.where((r) => r.tags.contains('Pro děti')), hasLength(4));
        if (first) {
          expect(list.where((r) => r.isFavorite), hasLength(3));
          changed = list.firstWhere((r) => !r.isFavorite).id;
          await repo.setFavorite(changed, true);
        } else {
          expect(list.singleWhere((r) => r.id == changed).isFavorite, isTrue);
          expect(list.where((r) => r.isFavorite), hasLength(4));
        }
      } finally {
        box.dispose();
        await db.close();
      }
    }
  });
}
