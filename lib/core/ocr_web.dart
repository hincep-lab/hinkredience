import 'dart:js_interop';

import 'ocr_common.dart';

// Most na window.hinkOcr z web/ocr.js (Tesseract v prohlížeči).

@JS('hinkOcr')
external _HinkOcr? get _ocr;

extension type _HinkOcr._(JSObject _) implements JSObject {
  external JSPromise<JSString> read(String url);
}

/// Ve webové verzi čte text Tesseract přímo v prohlížeči.
bool get ocrAvailable => _ocr != null;

/// Text z fotky. [path] je adresa obrázku z výběru fotky (blob:…).
Future<String> readTextFromImage(String path) async {
  final ocr = _ocr;
  if (ocr == null) {
    throw const OcrException(
      'Čtení textu z fotky se v prohlížeči nenačetlo. Obnov stránku '
      'a zkus to znovu.',
    );
  }
  if (path.isEmpty) {
    throw const OcrException(
      'Fotografii se nepodařilo otevřít. Vyber ji prosím znovu.',
      pickAnother: true,
    );
  }
  try {
    return (await ocr.read(path).toDart).toDart;
  } catch (error) {
    final text = error.toString();
    if (text.contains('HINK_BAD_IMAGE')) {
      throw const OcrException(
        'Tento soubor nejde přečíst jako obrázek. Vyber fotku ve formátu '
        'JPG nebo PNG.',
        pickAnother: true,
      );
    }
    if (text.contains('HINK_LOAD')) {
      throw const OcrException(
        'Nepodařilo se stáhnout čtečku textu. Zkontroluj připojení '
        'k internetu a zkus to znovu.',
      );
    }
    throw const OcrException(
      'Text z fotky se nepodařilo přečíst. Zkus to znovu nebo vyber '
      'ostřejší fotku.',
    );
  }
}
