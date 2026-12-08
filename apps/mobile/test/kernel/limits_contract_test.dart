import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/limits/limits.dart';
import 'package:yaml/yaml.dart';

void main() {
  // AD6, BR-003: the Dart limits equal the Settings schema of the committed contract copy.
  final contract = loadYaml(File('openapi.yaml').readAsStringSync()) as YamlMap;
  final properties =
      ((contract['components'] as YamlMap)['schemas'] as YamlMap)['Settings']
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

  // AD6, FR-008, FR-006: the product limits equal the ProductInput schema and the search query.
  final schemas = (contract['components'] as YamlMap)['schemas'] as YamlMap;
  final product = (schemas['ProductInput'] as YamlMap)['properties'] as YamlMap;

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

  test('password minimum is 8 characters (FR-001)', () {
    expect(Limits.passwordMinLength, 8);
  });
}
