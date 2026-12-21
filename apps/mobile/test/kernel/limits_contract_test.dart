import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/limits/limits.dart';
import 'package:yaml/yaml.dart';

void main() {
  // AD6, BR-003: the Dart limits equal the SyncSettings schema of the committed contract copy.
  final contract = loadYaml(File('openapi.yaml').readAsStringSync()) as YamlMap;
  final properties =
      ((contract['components'] as YamlMap)['schemas']
              as YamlMap)['SyncSettings']
          as YamlMap;
  final goals = properties['properties'] as YamlMap;

  void expectRange(String property, int min, int max) {
    final schema = goals[property] as YamlMap;
    expect(schema['minimum'], min, reason: '$property minimum');
    expect(schema['maximum'], max, reason: '$property maximum');
  }

  test('goal_kcal range equals Limits (BR-003)', () {
    expectRange('goal_kcal', Limits.goalKcalMin, Limits.goalKcalMax);
  });

  test('macro goal ranges equal Limits (BR-003)', () {
    for (final property in ['goal_protein_g', 'goal_fat_g', 'goal_carbs_g']) {
      expectRange(property, Limits.goalMacroMin, Limits.goalMacroMax);
    }
  });

  // AD6, FR-008, FR-006: the product limits equal the SyncOwnProduct schema and the search query.
  final schemas = (contract['components'] as YamlMap)['schemas'] as YamlMap;
  final product =
      (schemas['SyncOwnProduct'] as YamlMap)['properties'] as YamlMap;

  test('product text lengths equal Limits (FR-008)', () {
    final name = product['name'] as YamlMap;
    expect(name['minLength'], Limits.productNameMin);
    expect(name['maxLength'], Limits.productNameMax);
    expect((product['brand'] as YamlMap)['maxLength'], Limits.productBrandMax);
    final barcode = product['barcode'] as YamlMap;
    expect(barcode['minLength'], Limits.barcodeMin);
    expect(barcode['maxLength'], Limits.barcodeMax);
  });

  test('product value ranges equal Limits (FR-008)', () {
    void expectNumberRange(String property, num min, num max) {
      final schema = product[property] as YamlMap;
      expect(schema['minimum'], min, reason: '$property minimum');
      expect(schema['maximum'], max, reason: '$property maximum');
    }

    expectNumberRange(
      'kcal_per_100',
      Limits.productKcalMin,
      Limits.productKcalMax,
    );
    for (final property in [
      'protein_per_100',
      'fat_per_100',
      'carbs_per_100',
    ]) {
      expectNumberRange(
        property,
        Limits.productMacroMin,
        Limits.productMacroMax,
      );
    }
    expectNumberRange(
      'serving_size',
      Limits.servingSizeMin,
      Limits.servingSizeMax,
    );
  });

  test('search query length equals Limits (FR-006)', () {
    final get =
        ((contract['paths'] as YamlMap)['/v1/products/search']
                as YamlMap)['get']
            as YamlMap;
    final q =
        ((get['parameters'] as YamlList).first as YamlMap)['schema'] as YamlMap;
    expect(q['minLength'], Limits.searchQueryMin);
    expect(q['maxLength'], Limits.searchQueryMax);
  });

  YamlMap schema(String name) => schemas[name] as YamlMap;
  YamlMap property(String schemaName, String name) =>
      (schema(schemaName)['properties'] as YamlMap)[name] as YamlMap;

  test('sync record caps equal Limits (FR-013)', () {
    for (final name in ['entries', 'products', 'favorites', 'recents']) {
      expect(
        property('SyncPush', name)['maxItems'],
        Limits.syncPushMax,
        reason: 'SyncPush.$name',
      );
      expect(
        property('SyncChanges', name)['maxItems'],
        Limits.syncPageMax,
        reason: 'SyncChanges.$name',
      );
    }
    expect(
      property('SyncPushResult', 'rejected')['maxItems'],
      Limits.syncPushMax,
    );
    expect(property('SyncEntryPage', 'items')['maxItems'], Limits.syncPageMax);
  });

  test('product key length equals Limits (FR-009, FR-010)', () {
    for (final name in ['SyncFavorite', 'SyncRecent']) {
      final key = property(name, 'product_key');
      expect(key['minLength'], Limits.productKeyMin, reason: name);
      expect(key['maxLength'], Limits.productKeyMax, reason: name);
    }
  });

  test('entry quantity and snapshot ranges equal Limits (BR-003)', () {
    final quantity = property('SyncEntry', 'quantity');
    expect(quantity['minimum'], Limits.quantityMin);
    expect(quantity['maximum'], Limits.quantityMax);
    final recent = property('SyncRecent', 'last_quantity');
    expect(recent['minimum'], Limits.quantityMin);
    expect(recent['maximum'], Limits.quantityMax);
    final name = property('SyncEntry', 'product_name');
    expect(name['minLength'], Limits.productNameMin);
    expect(name['maxLength'], Limits.productNameMax);
  });

  test('password minimum is 8 characters (FR-001)', () {
    expect(Limits.passwordMinLength, 8);
  });

  // AD6, BR-005: the meal limits equal the SyncMeal schema.
  final meal = (schemas['SyncMeal'] as YamlMap)['properties'] as YamlMap;

  test('meal id, name and position equal Limits (BR-005)', () {
    final id = meal['id'] as YamlMap;
    expect(id['minLength'], Limits.mealIdMin);
    expect(id['maxLength'], Limits.mealIdMax);
    final name = meal['name'] as YamlMap;
    expect(name['minLength'], Limits.mealNameMin);
    expect(name['maxLength'], Limits.mealNameMax);
    final position = meal['position'] as YamlMap;
    expect(position['minimum'], Limits.mealPositionMin);
    expect(position['maximum'], Limits.mealPositionMax);
  });

  // AD6, SEC1: the per-user sync caps equal x-user-limits of the SyncPush schema.
  test('per-user sync caps equal Limits (SEC1)', () {
    final userLimits =
        (schemas['SyncPush'] as YamlMap)['x-user-limits'] as YamlMap;
    expect(userLimits['entries'], Limits.syncEntriesMax);
    expect(userLimits['products'], Limits.syncOwnProductsMax);
    expect(userLimits['favorites'], Limits.syncFavoritesMax);
    expect(userLimits['meals'], Limits.syncMealsMax);
    expect(userLimits['pushes_per_minute'], Limits.syncPushPerMinute);
    expect(userLimits.length, 5);
  });
}
