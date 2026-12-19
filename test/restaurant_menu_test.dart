import 'package:flutter_test/flutter_test.dart';
import 'package:n_krepted_flutter/core/utils/menu_file.dart';
import 'package:n_krepted_flutter/data/models/deal_model.dart';

void main() {
  const mb = 1024 * 1024;

  test('a menu is one PDF up to 10 MB or one image up to 20 MB', () {
    expect(menuFileError('karte.pdf', 10 * mb), isNull);
    expect(menuFileError('karte.PDF', 10 * mb + 1), contains('10 MB'));
    expect(menuFileError('karte.jpg', 20 * mb), isNull);
    expect(menuFileError('karte.png', 20 * mb + 1), contains('20 MB'));
    expect(menuFileError('karte.docx', 1), contains('PDF oder Bild'));
  });

  test('menu files are sent with their real MIME type', () {
    expect(menuMimeType('karte.pdf'), 'application/pdf');
    expect(menuMimeType('foto.JPG'), 'image/jpeg');
    expect(menuMimeType('foto.webp'), 'image/webp');
    expect(menuMimeType('karte.heic'), isNull);
  });

  test('restaurants read their menu from the API', () {
    final menu = RestaurantMenu.fromJson({
      'url': 'https://example.com/karte.pdf',
      'type': 'pdf',
      'uploadedAt': '2026-12-19T10:00:00.000Z',
    });
    expect(menu?.isPdf, isTrue);
    expect(menu?.uploadedAt, DateTime.utc(2026, 12, 19, 10));
    expect(
      RestaurantMenu.fromJson({
        'url': 'https://e.com/k.png',
        'type': 'image',
      })?.isPdf,
      isFalse,
    );
    expect(RestaurantMenu.fromJson(null), isNull);
    expect(RestaurantMenu.fromJson({'url': ''}), isNull);
  });
}
