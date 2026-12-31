import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/shopping_photo.dart';
import 'package:image/image.dart' as img;

void main() {
  test('nákupní fotka se zmenší a lze ji zobrazit offline', () {
    final original = img.Image(width: 1300, height: 900);
    final encoded = encodeShoppingPhoto(img.encodePng(original));
    expect(encoded, isNotNull);
    expect(encoded!.length, lessThanOrEqualTo(shoppingPhotoLimit));
    final decoded = img.decodeJpg(decodeShoppingPhoto(encoded)!);
    expect(decoded, isNotNull);
    expect(decoded!.width, 640);
    expect(decoded.height, lessThan(640));
  });

  test('poškozená či nadlimitní fotka se bezpečně odmítne', () {
    expect(decodeShoppingPhoto(null), isNull);
    expect(decodeShoppingPhoto(''), isNull);
    expect(decodeShoppingPhoto('/9j/?'), isNull);
    expect(
      decodeShoppingPhoto('/9j/${List.filled(shoppingPhotoLimit, 'A').join()}'),
      isNull,
    );
  });
}
