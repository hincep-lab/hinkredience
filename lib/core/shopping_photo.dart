import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Maximálně 96 KiB JPEG, po zakódování 128 KiB v synchronizované položce.
const shoppingPhotoLimit = 131072;

/// Vytvoří malou fotografii bez EXIF, čitelnou i bez připojení.
/// Funkce je vhodná pro compute a nepřistupuje k souborům.
String? encodeShoppingPhoto(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    for (final size in [640, 480, 320, 240]) {
      final landscape = oriented.width >= oriented.height;
      final longer = landscape ? oriented.width : oriented.height;
      final resized = longer <= size
          ? oriented
          : img.copyResize(
              oriented,
              width: landscape ? size : null,
              height: landscape ? null : size,
              interpolation: img.Interpolation.average,
            );
      // Nový obraz bez metadat původní fotografie.
      final clean = img.Image(width: resized.width, height: resized.height);
      img.compositeImage(clean, resized);
      final encoded = base64Encode(img.encodeJpg(clean, quality: 76));
      if (encoded.length <= shoppingPhotoLimit) return encoded;
    }
  } catch (_) {
    return null;
  }
  return null;
}

/// Neplatná nebo příliš velká data nesmí shodit seznam.
Uint8List? decodeShoppingPhoto(String? encoded) {
  if (encoded == null ||
      !encoded.startsWith('/9j/') ||
      encoded.length > shoppingPhotoLimit) {
    return null;
  }
  try {
    return base64Decode(encoded);
  } on FormatException {
    return null;
  }
}
