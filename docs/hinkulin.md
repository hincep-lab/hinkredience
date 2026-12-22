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
- **Offline:** 3D Hinkulín je přibalený celý. Kreslené animace se stáhnou
  jednou při zapnutí kresleného stylu a pak fungují i bez sítě.

## Stahování kreslených animací (zapnuté od sestavení 366)

`hinkulin_clip_store.dart` stahuje 44 kreslených animací z
`hinkredience-login/hinkulin/` (GitHub Pages), každou ověří otiskem SHA-256
z `hinkulin_remote_manifest.dart` a uloží trvale v telefonu. Při změně
animace je potřeba nahrát nový `.webp` a upravit otisk v manifestu.
Bez sítě a bez uložené kopie přehrávač ukáže statický portrét.

## Doporučování receptů

`recommendFor` vybírá podle skupiny receptu (`recipe_groups.dart`): nová
kategorie se musí zařadit tam, jinak ji Hinkulín nabídne ve špatnou dobu.

## 3D pózy (`assets/images/chef-*.webp`, `portrait-*.webp`)

450 × 450 px, 24 snímků/s, smyčka 2 s, neprůhledné pozadí `#120D09`. Přehrávač
z tmavého pozadí udělá průhlednou, takže není vidět na žádné tmavé ploše.
Krájení, míchání, těsto, sůl a pepř mají rozpohybované ruce i náčiní.

## Doporučení a paměť

Doporučený recept vybírá `recommendFor` bez AI: podle části dne, ze dne na den
střídá vhodné recepty, vynechá to, co se vařilo za posledních 10 dní, a po
včerejším kuřeti nenabídne zase kuře. Dva dny ze tří má přednost jídlo, na
jehož hlavní surovinu je ověřená akce (`cookbookDealsProvider`). V chatu
tlačítko „Co je v akci?“ ukáže tři takové recepty s cenou a obchodem.
AI dostane s první otázkou seznam nedávno vařených jídel.
