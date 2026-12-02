# Hinkulín – pravidla pro grafiku a animace

Platí pro další vývoj (hlídají je testy `test/hinkulin_assets_test.dart`
a CI krok „Kontrola nárůstu velikosti APK“).

- **Formát:** animované WebP s průhledností, **450 × 450 px, 24 snímků/s**
  (libwebp ztrátově, q 70, metoda 6). Jedno rozlišení pro všechny obrazovky –
  žádné další varianty stejné animace.
- **Export:** z vektorového zdroje balíčku Hinkulína
  (`zdroj/export-webp.cjs`) s `SIZE=450 FPS=24 Q=70 M=6`. Vektorové animace
  se v aplikaci přímo nevykreslují: jde o program v JavaScriptu, který
  každý snímek kreslí znovu – v telefonu by to stálo výkon i baterii.
- **Všech 44 animací** zůstává (`lib/features/hinkulin/hinkulin_clips.dart`).
- **Žádné duplicity** ani zdrojové soubory (SVG, PNG předlohy, náhledy,
  skripty) v `assets/` – do balíčku patří jen to, co aplikace přehrává:
  `assets/hinkulin/anim/*.webp` a statický portrét `assets/hinkulin/hinkulin.webp`.
- **Velikost:** animace mají rozpočet 30 MB (teď 27,8 MB). CI při každém
  sestavení porovná APK s vydanou verzí a varuje při nárůstu nad 10 MB.
- **Offline:** všechny animace jsou přibalené, aplikace funguje bez sítě.

## Připraveno: stahování animací podle potřeby (vypnuté)

`hinkulin_clip_store.dart` umí animaci s `delivery: HinkulinClipDelivery.remote`
stáhnout při prvním použití z `hinkulinRemoteClipsBase` a uložit do mezipaměti
telefonu (`hinkulin_cache_io.dart`). Zapnutí:

1. nahrát vybrané `.webp` do `hinkredience-login/hinkulin/` (GitHub Pages);
2. u těch animací v katalogu nastavit `delivery: HinkulinClipDelivery.remote`
   a odebrat je z `assets/hinkulin/anim/`;
3. `hinkulinRemoteClipsEnabled = true`.

Bez sítě a bez uložené kopie přehrávač ukáže statický portrét, nic se nerozbije.
Vhodné kandidáty jsou vtípky (kategorie humor) – ušetří asi 15 MB.
