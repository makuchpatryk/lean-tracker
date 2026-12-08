import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/product_values.dart';

import '../product_fakes.dart';

ProductValidation validate({
  String name = 'Skyr',
  String brand = '',
  String barcode = '',
  String kcal = '63',
  String protein = '11',
  String fat = '0.2',
  String carbs = '4',
  String servingSize = '',
}) => validateProduct(
  name: name,
  brand: brand,
  barcode: barcode,
  unit: ProductUnit.g,
  kcal: kcal,
  protein: protein,
  fat: fat,
  carbs: carbs,
  servingSize: servingSize,
);

/// The single error of [result], or null when valid.
(ProductField, ProductError)? errorOf(ProductValidation result) =>
    switch (result) {
      ProductValid() => null,
      ProductInvalid(:final errors) => (
        errors.keys.single,
        errors.values.single,
      ),
    };

void main() {
  group('FR-008 limits', () {
    test('a plain product is valid and optional fields are null', () {
      final result = validate();

      final values = (result as ProductValid).values;
      expect(values.name, 'Skyr');
      expect(values.brand, isNull);
      expect(values.barcode, isNull);
      expect(values.servingSize, isNull);
      expect(values.kcalPer100, 63);
    });

    test('name is required and at most 120 characters', () {
      expect(errorOf(validate(name: '  ')), (
        ProductField.name,
        ProductError.required,
      ));
      expect(validate(name: 'ż' * 120), isA<ProductValid>());
      expect(errorOf(validate(name: 'ż' * 121)), (
        ProductField.name,
        ProductError.tooLong,
      ));
    });

    test('brand is at most 80 characters', () {
      expect(validate(brand: 'a' * 80), isA<ProductValid>());
      expect(errorOf(validate(brand: 'a' * 81)), (
        ProductField.brand,
        ProductError.tooLong,
      ));
    });

    test('barcode is 8 to 13 digits', () {
      expect(validate(barcode: '12345678'), isA<ProductValid>());
      expect(validate(barcode: '1234567890123'), isA<ProductValid>());
      for (final bad in ['1234567', '12345678901234', '1234567a']) {
        expect(errorOf(validate(barcode: bad)), (
          ProductField.barcode,
          ProductError.invalidBarcode,
        ), reason: bad);
      }
    });

    test('kcal is 0 to 9999', () {
      expect(validate(kcal: '0'), isA<ProductValid>());
      expect(validate(kcal: '9999'), isA<ProductValid>());
      expect(errorOf(validate(kcal: '10000')), (
        ProductField.kcal,
        ProductError.outOfRange,
      ));
      expect(errorOf(validate(kcal: '')), (
        ProductField.kcal,
        ProductError.required,
      ));
      expect(errorOf(validate(kcal: '-1')), (
        ProductField.kcal,
        ProductError.notANumber,
      ));
    });

    test('protein, fat and carbs are 0 to 100', () {
      expect(
        validate(protein: '100', fat: '0', carbs: '100'),
        isA<ProductValid>(),
      );
      expect(errorOf(validate(protein: '100.1')), (
        ProductField.protein,
        ProductError.outOfRange,
      ));
      expect(errorOf(validate(fat: '101')), (
        ProductField.fat,
        ProductError.outOfRange,
      ));
      expect(errorOf(validate(carbs: 'abc')), (
        ProductField.carbs,
        ProductError.notANumber,
      ));
    });

    test('serving size is optional, 0.1 to 10000', () {
      expect(validate(servingSize: '0.1'), isA<ProductValid>());
      expect(validate(servingSize: '10000'), isA<ProductValid>());
      expect(errorOf(validate(servingSize: '0')), (
        ProductField.servingSize,
        ProductError.outOfRange,
      ));
      expect(errorOf(validate(servingSize: '10001')), (
        ProductField.servingSize,
        ProductError.outOfRange,
      ));
    });

    test(
      'comma works as the decimal separator and values round to one decimal',
      () {
        final values = (validate(fat: '0,24') as ProductValid).values;

        expect(values.fatPer100, 0.2);
      },
    );

    test('every failing field is reported', () {
      final result =
          validate(name: '', kcal: '', protein: 'x') as ProductInvalid;

      expect(result.errors.keys, {
        ProductField.name,
        ProductField.kcal,
        ProductField.protein,
      });
    });
  });

  group('Product.key (PRD §13)', () {
    test('own products are keyed by id, OFF products by barcode', () {
      expect(ownProduct(id: 'abc').key, 'own:abc');
      expect(offProduct(barcode: '5901234123457').key, 'off:5901234123457');
    });
  });
}
