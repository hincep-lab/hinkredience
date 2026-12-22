import 'material.dart';

/// Barevná paleta HINKredience°: teplé černohnědé pozadí (jako tmavé dřevo
/// a litina), oranžový akcent a teplé, dobře čitelné texty.
///
/// Jediné místo, kde se definují barvy – obrazovky používají jen tyto
/// konstanty (případně barvy z motivu).
abstract final class AppColors {
  /// Pozadí obrazovek.
  static const background = Color(0xFF120D09);

  /// Zatmavení přes fotky a ilustrace (pozadí s průhledností), aby byl
  /// text čitelný. Jednotné odstíny místo ručně psaných barev.
  static const scrimFaint = Color(0x28120D09);
  static const scrimMedium = Color(0xAA120D09);
  static const scrimStrong = Color(0xD9120D09);
  static const scrimSolid = Color(0xFA120D09);

  /// Druhá úroveň (spodní lišta, panely, pole formulářů).
  static const backgroundSecondary = Color(0xFF1E1610);

  /// Karty a dlaždice.
  static const card = Color(0xFF281D15);

  /// Zvýrazněná karta (vybraná položka, hlavička sekce).
  static const cardRaised = Color(0xFF35271C);

  /// Hlavní akcent – oranžová (tlačítka, vybrané filtry, aktivní záložky).
  static const copper = Color(0xFFF4A34F);

  /// Světlejší oranžová pro text a ikony na tmavém pozadí.
  static const copperGold = Color(0xFFFFBB6C);

  /// Tmavá oranžová pro stín a přechody.
  static const copperDeep = Color(0xFFDA792E);

  /// Text a ikony na oranžové ploše.
  static const onAccent = Color(0xFF241307);

  /// Teplá smetanová pro text. I tlumený text má dostatečný kontrast na kartách.
  static const text = Color(0xFFFFF1D9);
  static const textSecondary = Color(0xFFD9C6AE);
  static const textMuted = Color(0xFFBDA890);

  /// Jemný obrys karet a tlačítek.
  static const outline = Color(0xFF59402C);
  static const outlineSoft = Color(0xFF403022);

  /// Tónovaná plocha pod akcentem (vybraný chip, indikátor).
  static const accentTint = Color(0xFF482E14);

  static const danger = Color(0xFFE8655A);
  static const success = Color(0xFF7BC47F);

  /// Srdíčko oblíbených.
  static const favorite = Color(0xFFE5392F);

  /// Hvězdičky hodnocení.
  static const star = Color(0xFFFFB54A);

  static const copperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFB462), copperDeep],
  );

  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF302218), Color(0xFF211810)],
  );

  /// Ztmavení spodní části fotografie pod popiskem.
  static const photoScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x3B0E0804), Color(0xF5100905)],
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

  /// Patkové písmo nadpisů obrazovek a sekcí.
  static const serifFamily = 'NotoSerifHome';

  /// Nadpis obrazovky v horní liště a v dialogu. Velikost musí být uvedená:
  /// styly z `ThemeData.textTheme` ji samy o sobě nemají.
  static const screenTitle = TextStyle(
    fontFamily: serifFamily,
    fontSize: 21,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.text,
  );

  static const script = TextStyle(
    fontFamily: scriptFamily,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    height: 1.0,
  );
}
