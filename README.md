# HINKredience°

**Dvě hlavy. Jedna dokonalá chuť.**

Osobní inteligentní kuchařka Pavla Hinka pro Android a iOS. Flutter aplikace
s místní databází v telefonu a synchronizací přes Supabase.

| Úvod | Domů | Kategorie | Detail receptu |
| --- | --- | --- | --- |
| ![Úvodní obrazovka](docs/screenshots/01-uvod.png) | ![Hlavní obrazovka](docs/screenshots/03-domu.png) | ![Kategorie receptů](docs/screenshots/05-kategorie.png) | ![Detail receptu](docs/screenshots/07-detail.png) |

Snímky generuje přímo z aplikace `flutter test tool/screenshots --update-goldens`
(v testovacím prostředí bez fotografií jídel a emoji).

## Stav projektu

Všechny čtyři plánované etapy jsou v appce a na serveru:

| Oblast | Co umí |
| --- | --- |
| Recepty | úpravy s historií verzí, fotky, koš, přepočet porcí, hledání i podle surovin, provoz bez internetu |
| Synchronizace a rodina | více zařízení, sdílené recepty, plán a nákup, přání rodiny |
| ChatGPT | MCP server nad stejnou databází, postup v [docs/chatgpt.md](docs/chatgpt.md) |
| Vaření | režim krok za krokem, minutky, deník |
| Plán a nákup | plán vaření, nákupní seznamy, nejvýhodnější nákup v Sušici |
| Akce z letáků | ranní načtení cen, jídelníček z akcí i z vlastních receptů, upozornění na slevy |
| Hinkulín | 3D maskot, doporučení podle denní doby, chat, hlas pevných hlášek ([docs/hinkulin.md](docs/hinkulin.md)) |

AI funkce jsou volitelné a běží na bezplatném Google Gemini. Klíče jsou jen
v tajných proměnných serveru, v appce ani v repozitáři žádný tajný klíč není.
Bez AI fungují recepty, synchronizace, plán, nákup i jídelníček z akcí.

Při každém sestavení se automaticky spouští testy appky, serverových funkcí
a databázových oprávnění. Automatické testy nenahrazují zkoušku na telefonu
(fotoaparát, oznámení, instalace aktualizace).

## Instalace do telefonu s Androidem

1. V telefonu otevřete [hinkredience.apk](https://hincep-lab.github.io/hinkredience-login/app/hinkredience.apk).
2. Otevřete stažený soubor a povolte instalaci z tohoto zdroje.

Další verze si appka na Wi-Fi stáhne sama a nabídne tlačítko „Nainstalovat“.
Sestavení mají stejný podpis, takže recepty v telefonu zůstanou.

Do prohlížeče: <https://hincep-lab.github.io/hinkredience-login/app/>.

## Supabase (účet, záloha, synchronizace)

Projekt **hinkredience** (region West EU, plán Free) používá migrace ze složky
[`supabase/migrations`](supabase/migrations). Serverové funkce: `ai`, `mcp`,
`prices`, `sale-ideas`, `push`, `recipe-covers` a `hinkulin-voice`.

Adresa projektu a veřejný (*publishable*) klíč jsou výchozí hodnotou sestavení
v [.github/workflows/build.yml](.github/workflows/build.yml), takže APK
z Releases je k projektu připojené rovnou. Klíč `service_role` / *secret*
do aplikace ani do repozitáře nikdy nepatří.

1. V aplikaci se zaregistrujte e-mailem a heslem.
2. Potvrďte účet odkazem, který přijde e-mailem (stránka po kliknutí se
   nemusí načíst – účet je i tak potvrzený), a přihlaste se.
3. Recepty vytvořené bez účtu se po prvním přihlášení převezmou a odešlou.
4. Výchozí vybavení a chuťové preference Pavla Hinka vloží po přihlášení
   funkce `select public.seed_hink_defaults();` (obrazovka pro ně přijde v další etapě).

Pro jiný projekt Supabase spusťte migrace v jeho SQL Editoru v pořadí podle
názvu a nastavte v GitHubu secrets `SUPABASE_URL` a `SUPABASE_ANON_KEY`.

## Vývoj

Potřebujete [Flutter](https://docs.flutter.dev/get-started/install) 3.50 (stable).

```bash
flutter pub get
flutter run            # spuštění na připojeném telefonu nebo emulátoru
flutter analyze
flutter test           # na Linuxu vyžaduje balíček libsqlite3-dev

# testy databázových oprávnění
cd supabase/tests && npm ci && npm test

# testy serverových funkcí (AI a MCP)
deno test supabase/functions
```

### Sestavení Android APK

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=váš_veřejný_klíč
# výsledek: build/app/outputs/flutter-apk/app-release.apk
```

Totéž dělá automaticky GitHub Actions při každém pushi do `main`
([.github/workflows/build.yml](.github/workflows/build.yml)).

### Sestavení pro iOS

V tomto prostředí iOS aplikaci sestavit nelze – je k tomu potřeba macOS
a Xcode. Projekt je na to připravený:

1. Na Macu: `flutter pub get`, potom `open ios/Runner.xcworkspace`.
2. V Xcode u cíle *Runner* → *Signing & Capabilities* zvolte svůj tým.
   Identifikátor aplikace je `cz.hink.hinkredience`.
3. Spuštění na připojeném iPhonu: `flutter run --release`.
4. Balíček pro TestFlight / App Store: `flutter build ipa --release`
   a nahrání přes Xcode nebo aplikaci Transporter.

Kontrolní sestavení bez podpisu (ověří, že se iOS část přeloží) spustíte
v GitHubu ručně přes **Actions → build → Run workflow**, nebo commitem,
jehož zpráva obsahuje `[ios]`.

## Architektura

```
lib/
  main.dart              start: nastavení, Supabase, složka pro fotky
  app/                   konfigurace, stav aplikace (Riverpod), navigace (GoRouter)
  core/                  design systém: barvy, motiv, společné komponenty, formátování
  data/                  model receptu, místní databáze, synchronizace, fotografie
  features/              obrazovky: splash, auth, home, recipes, photos, sync, ai, more, shell
supabase/
  migrations/            SQL migrace: schéma, RLS, úložiště, výchozí data, počítadlo AI
  functions/ai/          serverová funkce AI kuchaře a její testy (Deno)
  functions/mcp/         MCP server pro ChatGPT a jeho testy (Deno)
login/                   kopie přihlašovací stránky (nasazená z repozitáře hinkredience-login)
web/                     webová verze aplikace (Flutter web, nasazená do hinkredience-login/app/)
docs/chatgpt.md          návod na propojení s ChatGPT
  tests/                 testy oprávnění nad skutečnými migracemi
test/                    unit a widget testy aplikace
tool/make_icons.py       generování ikony a obrázků z loga
```

- **Offline-first.** Aplikace čte a zapisuje jen do SQLite v telefonu.
  Fotky ze serveru se stahují do telefonu (i s náhledy), takže fungují i bez
  internetu.
- **Automatická synchronizace** po otevření aplikace, po každé změně (za 2 s),
  po návratu z pozadí, po obnovení připojení a na upozornění Supabase
  Realtime (změna z ChatGPT nebo druhého telefonu). Po chybě se sama
  zopakuje s rostoucí prodlevou (5 s až 5 min). Stahují se jen změny
  (kurzor `synced_at`), nikdy celá databáze.
- **Nic se nepřepíše potichu.** Neodeslaná úprava v telefonu se nikdy
  nepřepíše. Když se recept mezitím změnil i jinde, vznikne konflikt:
  v detailu receptu vyberete, kterou podobu ponechat, a ta druhá se uloží
  do historie verzí. Recept s konfliktem se do rozhodnutí neodesílá.
- **Trvale smazané recepty se nevracejí.** Server si vede náhrobky
  (`recipe_tombstones`, migrace 08); ostatní zařízení recept smažou také
  a server odmítne jeho znovuzaložení. Neodeslané úpravy takového receptu
  se zachrání jako kopie.
- **Každý účet má vlastní databázi v telefonu**, data dvou uživatelů jednoho
  zařízení se nesmíchají.
- **Zabezpečení** je na straně databáze (Row Level Security). V aplikaci není
  žádný tajný klíč.

## Potřebné služby a provozní náklady

Ceny se mění – před rozhodnutím ověřte aktuální ceníky.

| Služba | K čemu | Cena (stav 11/2026) |
| --- | --- | --- |
| GitHub | zdrojový kód, sestavení APK | zdarma; soukromé repozitáře mají měsíční limit minut Actions |
| [Supabase](https://supabase.com/pricing) | databáze, účty, fotografie | Free 0 USD (500 MB databáze, projekt se po 7 dnech nečinnosti uspí); Pro od 25 USD měsíčně |
| Apple Developer Program | instalace na iPhone, TestFlight | 99 USD ročně |
| Google Play (volitelné) | vydání v obchodě | jednorázový registrační poplatek |
| [OpenAI API](https://developers.openai.com/api/docs/pricing) | AI kuchař, hledání na internetu | podle spotřeby: `gpt-6.1-terra` 1 USD / 5 USD za milion vstupních / výstupních tokenů; webové vyhledávání 10 USD za 1000 volání + tokeny |

Pro rodinnou kuchařku plán Supabase Free kapacitně stačí. Počítejte ale
s uspáváním nečinného projektu: po týdnu bez použití je potřeba ho
v administraci znovu probudit, jinak synchronizace neproběhne (recepty
v telefonu fungují dál).

## Poznámky k bezpečnosti

- Podpisový klíč APK v repozitáři není. Sestavení na GitHubu ho bere ze
  secretu `ANDROID_SIGNING_BUNDLE` (base64 archivu s `key.properties`
  a `hinkredience-release.jks`), takže každé sestavení má stejný podpis
  a jde aktualizovat bez odinstalace. Starý klíč `hinkredience-sideload.jks`
  už se nepoužívá.
- Nasazení serveru pro ChatGPT používá secret `SUPABASE_ACCESS_TOKEN`
  (klíč jen pro serverové funkce projektu).
- Veřejný klíč Supabase (*anon*) tajný není; přístup k datům řídí RLS.

---

© Pavel Hink
