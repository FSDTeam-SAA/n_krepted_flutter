import 'package:flutter_test/flutter_test.dart';
import 'package:n_krepted_flutter/core/utils/signature_order.dart';
import 'package:n_krepted_flutter/data/models/deal_model.dart';

void main() {
  const others = [
    (name: 'Mutton Rezala', position: 1),
    (name: 'Morog Polao', position: 2),
  ];

  test('a position is required and limited to 1-3', () {
    expect(
      validateSignaturePosition(null, others),
      signaturePositionRequiredMessage,
    );
    expect(
      validateSignaturePosition(4, others),
      signaturePositionRequiredMessage,
    );
    expect(validateSignaturePosition(3, others), isNull);
  });

  test('a taken position names the dish that holds it', () {
    expect(
      validateSignaturePosition(2, others),
      signaturePositionTakenMessage(2, 'Morog Polao'),
    );
    expect(validateSignaturePosition(2, others), contains('Morog Polao'));
  });

  test('dishes read their position from the API', () {
    DealDish dish(Map<String, dynamic> extra) =>
        DealDish.fromJson({'_id': 'd', 'name': 'Shahi Tukra', ...extra});
    expect(
      dish({'isSignatureDish': true, 'signatureOrder': 3}).signatureOrder,
      3,
    );
    expect(dish({'signatureOrder': null}).signatureOrder, isNull);
    expect(dish({}).signatureOrder, isNull);
  });
}
