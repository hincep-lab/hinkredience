"""Upraví pouze jednorázovou pracovní kopii kontrolního sestavení."""
import os
from pathlib import Path

if os.environ.get("GITHUB_REF") != "refs/heads/codex/hinkredience-kakao-346":
    raise SystemExit("Jen pro kontrolní větev v CI.")
if Path("android/key.properties").exists():
    raise SystemExit("Testovací sestavení nepoužívá produkční klíč.")


def change(filename, old, new):
    p = Path(filename)
    s = p.read_text()
    if s.count(old) != 1:
        raise ValueError(f"{filename}: je potřeba aktualizovat sestavení náhledu")
    p.write_text(s.replace(old, new))


change("android/app/build.gradle.kts", 'applicationId = "cz.hink.hinkredience"',
       'applicationId = "cz.hink.hinkredience.kakao"')
change("android/app/src/main/AndroidManifest.xml", 'android:label="HINKredience°"',
       'android:label="HINK • Náhled"')
change("lib/main.dart", "final config = AppConfig.load(prefs);",
       "const config = AppConfig(supabaseUrl: '', supabaseAnonKey: '', fromBuild: true);")
change("lib/features/more/connection_screen.dart",
       "'Připojení je pevně nastavené při sestavení aplikace '",
       "'Zkušební verze pracuje jen s daty v tomto telefonu. Připojení '")
change("lib/features/more/connection_screen.dart",
       "'a tady ho nelze změnit.'",
       "'ke skutečnému účtu je v náhledu vypnuté.'")
change("lib/app/providers.dart", "import 'dart:async';",
       "import 'dart:async';\nimport '../core/sale_dishes.dart';")
change("lib/app/providers.dart", "  return repository;\n});\n\n/// Kuchařský deník", """
  final prefs = ref.read(sharedPreferencesProvider);
  if (userId == null && !(prefs.getBool('kakao_initialized') ?? false)) {
    if ((await repository.getAll()).isEmpty) {
      for (final dish in allSaleDishes) {
        final recipe = dishToRecipe(dish, newId: repository.newId, now: repository.now());
        await repository.create(recipe);
      }
    }
    await prefs.setBool('kakao_initialized', true);
  }
  return repository;
});

/// Kuchařský deník""")
