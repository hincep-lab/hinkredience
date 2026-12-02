import 'material.dart';

/// Barevná paleta HINKredience°: teplé černohnědé pozadí (jako tmavé dřevo
/// a litina), oranžový akcent a teplé, dobře čitelné texty.
///
/// Jediné místo, kde se definují barvy – obrazovky používají jen tyto
/// konstanty (případně barvy z motivu).
abstract final class AppColors {
  /// Pozadí obrazovek.
  static const background = Color(0xFF110C09);

  /// Druhá úroveň (spodní lišta, panely, pole formulářů).
  static const backgroundSecondary = Color(0xFF1A130F);

  /// Karty a dlaždice.
  static const card = Color(0xFF231A14);

  /// Zvýrazněná karta (vybraná položka, hlavička sekce).
  static const cardRaised = Color(0xFF2D2219);

  /// Hlavní akcent – oranžová (tlačítka, vybrané filtry, aktivní záložky).
  static const copper = Color(0xFFF47B20);

  /// Světlejší oranžová pro text a ikony na tmavém pozadí.
  static const copperGold = Color(0xFFFF9D45);

  /// Tmavá oranžová pro stín a přechody.
  static const copperDeep = Color(0xFFD9600F);

  /// Text a ikony na oranžové ploše.
  static const onAccent = Color(0xFF1C1007);

  /// Teplá bílá pro text.
  static const text = Color(0xFFFFF7EF);
  static const textSecondary = Color(0xFFC2B4A7);
  static const textMuted = Color(0xFF8F8176);

  /// Jemný obrys karet a tlačítek.
  static const outline = Color(0xFF3D2E23);
  static const outlineSoft = Color(0xFF2C2119);

  /// Tónovaná plocha pod akcentem (vybraný chip, indikátor).
  static const accentTint = Color(0xFF3F2815);

  static const danger = Color(0xFFE8655A);
  static const success = Color(0xFF7BC47F);

  /// Srdíčko oblíbených.
  static const favorite = Color(0xFFE5392F);

  /// Hvězdičky hodnocení.
  static const star = Color(0xFFFFB54A);

  static const copperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF9A3D), copperDeep],
  );

  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A1F17), Color(0xFF1E1611)],
  );

  /// Ztmavení spodní části fotografie pod popiskem.
  static const photoScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x22000000), Color(0xE6120C08)],
    stops: [0.35, 0.55, 1],
  );
}

/// Mezery (násobky 4) – používat místo „magických čísel“.
abstract final class AppSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;

  /// Okraj obsahu obrazovky.
  static const page = 16.0;
}

/// Zaoblení.
abstract final class AppRadius {
  static const s = 10.0;
  static const m = 14.0;
  static const l = 18.0;
  static const xl = 24.0;
}

/// Typografie nad rámec motivu.
abstract final class AppText {
  /// Ručně psané akcenty („Dnes vaříme?“). Font je zmenšený jen na české
  /// znaky (≈ 100 kB), proto ho používat jen na krátké nadpisy.
  static const scriptFamily = 'Caveat';

  static const script = TextStyle(
    fontFamily: scriptFamily,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    height: 1.0,
  );
}
