# Lokey

**Low-key localization for Flutter.**

[![Pub Version](https://img.shields.io/pub/v/lokey?style=flat-square)](https://pub.dev/packages/lokey)

A thin, dependency-free wrapper around `flutter_localizations` that adds the things every app ends up
re-implementing: **dot-notation nested keys**, **`{{param}}` interpolation**, **pluggable translation
loaders**, and **reactive locale switching** — with no `provider` (or any other) dependency.

> ### 🔀 This is a spin-off
>
> This package is a maintained fork of [`klocalizations_flutter` by nombrekeff](https://github.com/nombrekeff/klocalizations_flutter).
> The original is a great, small idea; it has been quiet on pub.dev at `0.0.8` (still on `provider`)
> for a while. This fork keeps the original's API and intent, drops the `provider` dependency, moves
> to current Flutter/Dart, and fixes a set of correctness bugs found while running it in production
> apps. See [What's different](#-whats-different-in-this-fork). Full credit to the original author for
> the design.

## ✨ Features

- **🪶 Zero runtime dependencies** — just `flutter` + `flutter_localizations` (SDK). No `provider`.
- **🔑 Dot-notation keys** — `translate('home.title')` walks nested JSON.
- **🧩 Parameter interpolation** — `{{name}}` placeholders, `translate('greeting', params: {'name': 'Alice'})`.
- **🔢 Pluralization & select** — `translatePlural`/`translateSelect`, CLDR-correct via `intl`, no codegen.
- **📅 Locale-aware formatting** — `formatDate` / `formatNumber` / `formatCurrency`.
- **🪃 Per-key fallback & missing-key hook** — fall back to the default locale; log or collect untranslated keys.
- **🌍 Change locale from anywhere** — `setLocaleAndReload(locale)` and every dependent refreshes.
- **🔌 Pluggable loaders** — ship JSON assets by default, or load from HTTP / a database / anywhere.
- **🅰️ `LocalizedText` widget** — a drop-in `Text` that translates its key, with the full `Text` API.
- **🔽 `LanguageSelector` widget** — a ready-made dropdown driven by `languages.{code}` keys.
- **↔️ RTL aware** — declares text direction per-locale via an optional `_config` block.

## 🔀 What's different in this fork

Relative to the original `0.0.8`:

| Change | Why it matters |
| --- | --- |
| **Removed the `provider` dependency** | `of()` and `asChangeNotifier()` now use Flutter's built-in `InheritedNotifier` via the exported `LokeyScope`. Works with Riverpod, Bloc, or nothing at all. |
| **`setLocaleAndReload()`** | The correct entry point for a language switch: it loads the new locale's strings *then* notifies, so dependents never render a stale frame in the old language. (`setLocale` alone changed the locale but left the old strings loaded.) |
| **`textDirection` never throws** | Previously, with `throwOnMissingTranslation: true` and no `_config` block, every `LocalizedText` threw. It now reads the config directly and falls back to LTR, safe even before the first load. |
| **Safe dot-notation resolution** | `translate('home.title')` against `{"home": "Welcome"}` no longer throws a `TypeError` — it falls back to the key per the `throwOnMissingTranslation: false` contract. |
| **Stable instance from `asChangeNotifier()`** | The instance is created once and disposed with its subtree, so an ancestor rebuild no longer resets the locale or drops loaded strings. |
| **`load()` fallback + race guard** | On load failure it falls back to `defaultLocale`; an out-of-order slow load can no longer overwrite a newer one. |
| **`LocalizedText` respects ambient `Directionality`** | When the translations declare no direction, it defers to the surrounding `Directionality` instead of forcing LTR. |
| **`LanguageSelector` tolerates country variants** | Passing `Locale('en', 'US')` against `[Locale('en')]` no longer trips a `DropdownButton` assertion. |
| **`listen: false` on `of()`** | Honoured, so non-reactive reads in `initState`/callbacks are legal. |
| **Flat keys containing dots** | Supported and take precedence over nested resolution. |

## 📦 Installation

```yaml
dependencies:
  lokey: ^1.7.0
```

Declare your translations directory as an asset (must match `localizationsAssetsPath`):

```yaml
flutter:
  assets:
    - assets/translations/
```

## 🚀 Quick Start

### 1. Create translation files

One JSON file per language, named `{languageCode}.json`, under `assets/translations` (by default). Two
locales that share a language code each get their own by adding the script or the country
(`zh_Hant.json`, `pt_BR.json`): the most specific file that exists is taken.

```json
// assets/translations/en.json
{
  "welcome": "Welcome to the Lokey demo!",
  "home": {
    "title": "Lokey demo",
    "counter": "You have clicked {{count}} times"
  },
  "languages": {
    "en": "English",
    "es": "Spanish"
  }
}
```

### 2. Set it up

Wrap your app and wire the delegate into `MaterialApp`:

```dart
import 'package:lokey/lokey.dart';

const supportedLocales = [Locale('en'), Locale('es')];

void main() {
  runApp(
    Lokey.asChangeNotifier(
      locale: supportedLocales.first,
      defaultLocale: supportedLocales.first,
      supportedLocales: supportedLocales,
      localizationsAssetsPath: 'assets/translations',
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localizations = Lokey.of(context)!;

    return MaterialApp(
      locale: localizations.locale,
      supportedLocales: localizations.supportedLocales,
      localizationsDelegates: [
        localizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const HomePage(),
    );
  }
}
```

### 3. Translate

Two ways — a method and a widget:

```dart
final localizations = Lokey.of(context)!;

Text(localizations.translate('welcome'));
Text(localizations.translate('home.title'));
Text(localizations.translate('home.counter', params: {'count': 12}));

// Or the drop-in widget:
LocalizedText('welcome');
LocalizedText('home.title', selectable: true);
LocalizedText.selectable('home.counter', params: {'count': 12});
```

### 4. Change locale

```dart
await Lokey.of(context)!.setLocaleAndReload(const Locale('es'));
```

This loads the target locale's strings and *then* rebuilds the tree, so every dependent refreshes
together against the new language. (The lower-level `setLocale(locale)` only swaps the current locale
without reloading — prefer `setLocaleAndReload` for a user-driven switch.)

## 📖 Usage

### `LocalizedText`

Behaves exactly like `Text`, but translates its key first and can interpolate params. It accepts the
full `Text` API plus `params`, `uppercase`, and `selectable`:

```dart
LocalizedText('home.title');
LocalizedText('home.title', uppercase: true, style: theme.textTheme.headlineSmall);
LocalizedText('home.counter', params: {'count': count}, maxLines: 1);
LocalizedText.selectable('legal.terms');
```

### `LanguageSelector`

A dropdown that renders one item per supported locale, labelled from the `languages.{code}` keys in
your translation files:

```dart
LanguageSelector(
  locale: localizations.locale,
  supportedLocales: localizations.supportedLocales,
  onChange: (locale) {
    if (locale != null) localizations.setLocaleAndReload(locale);
  },
);
```

### Non-reactive reads

By default `of(context)` registers the caller as a dependent so it rebuilds on locale change. In
`initState`, constructors, or event callbacks where that is illegal or unwanted, pass `listen: false`:

```dart
final localizations = Lokey.of(context, listen: false)!;
```

### Missing translations

By default a missing key returns the key itself (interpolation still applies). Pass
`throwOnMissingTranslation: true` to surface a `MissingTranslationException` instead — useful in
development to catch untranslated keys:

```dart
Lokey.asChangeNotifier(
  // ...
  throwOnMissingTranslation: true,
);
```

### Right-to-left

Declare direction per-locale with an optional `_config` block; `LocalizedText` and
`localizations.textDirection` pick it up. When no direction is declared, `LocalizedText` defers to the
ambient `Directionality`.

```json
// assets/translations/ar.json
{
  "_config": { "textDirection": "rtl" },
  "home": { "title": "..." }
}
```

### Pluralization

Store the CLDR plural branches as a nested object (`other` is required; add
`zero`/`one`/`two`/`few`/`many` as the language needs). The correct branch for
`count` in the current locale is chosen for you, and `count` is auto-bound:

```json
"items": { "one": "{{count}} item", "other": "{{count}} items" }
```

```dart
localizations.translatePlural('items', 1);  // "1 item"
localizations.translatePlural('items', 5);  // "5 items"
```

### Gender / select

```json
"invited": {
  "male": "He invited you",
  "female": "She invited you",
  "other": "They invited you"
}
```

```dart
localizations.translateSelect('invited', user.gender);  // falls back to "other"
```

### Locale-aware formatting

Thin `intl` wrappers seeded with the current locale (they rely on the symbol
data the standard localization delegates initialise):

```dart
localizations.formatDate(DateTime.now());                 // 7/16/2026 (en_US)
localizations.formatDate(DateTime.now(), pattern: 'yMMMMd');
localizations.formatNumber(1234.5);                       // 1,234.5
localizations.formatCurrency(1234.5, symbol: '\$');       // $1,234.50
```

### Fallback & missing keys

Opt in to per-key fallback so a partially-translated locale shows the default
language instead of the raw key, and pass a hook to observe (or collect)
whatever is still missing:

```dart
Lokey.asChangeNotifier(
  // ...
  fallbackToDefaultLocale: true,
  onMissingTranslation: (key, locale) => debugPrint('missing: $key ($locale)'),
);

// Anywhere later:
final untranslated = Lokey.of(context)!.missingKeys;
```

## 🔌 Custom loaders

The default `LokeyLoaderJson` reads the most specific of `{language}_{script}_{country}.json`,
`{language}_{script}.json`, `{language}_{country}.json` and `{language}.json` under `{assetsPath}`. Implement
`LokeyLoader` to load from anywhere — an HTTP endpoint, a database, an over-the-air bundle:

```dart
class HttpLoader extends LokeyLoader {
  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) async {
    final res = await http.get(Uri.parse('https://example.com/i18n/${locale.languageCode}.json'));
    return json.decode(res.body) as Map<String, dynamic>;
  }
}

Lokey.asChangeNotifier(
  // ...
  loader: HttpLoader(),
);
```

If a locale fails to load, the package falls back to `defaultLocale` so the UI still gets strings.

## 🧠 Bring your own state management

`asChangeNotifier()` is a convenience. If you already manage lifecycles (e.g. Riverpod), construct
`Lokey` yourself and expose it through `LokeyScope` — the same `InheritedNotifier`
that powers `of()`:

```dart
final lokey = Lokey(
  locale: supportedLocales.first,
  defaultLocale: supportedLocales.first,
  supportedLocales: supportedLocales,
);

LokeyScope(
  notifier: lokey,
  child: const MyApp(),
);
```

## 🗂️ Translation file format

JSON, one file per `languageCode`. Values may be nested (reached via dot notation) or flat. The
optional `_config.textDirection` key controls RTL/LTR:

```json
{
  "_config": { "textDirection": "ltr" },
  "home": { "title": "My App" },
  "languages": { "en": "English", "es": "Spanish" }
}
```

## 📋 API reference

| Symbol | Description |
| --- | --- |
| `Lokey.asChangeNotifier({...})` | Widget that owns a single `Lokey` for its subtree and exposes it via `LokeyScope`. |
| `Lokey.of(context, {listen = true})` | Nearest `Lokey`, or `null`. `listen: false` reads without creating a dependency. |
| `translate(key, {params})` | Resolves a dot-notation or flat key and interpolates `{{param}}` values. |
| `translatePlural(key, count, {params})` | Selects a CLDR plural branch for `count` and interpolates (auto-binds `count`). |
| `translateSelect(key, choice, {params})` | Selects a branch by `choice` (e.g. gender), `other` as fallback. |
| `formatDate` / `formatNumber` / `formatCurrency` | Locale-aware `intl` formatting for the current locale. |
| `fallbackToDefaultLocale` / `onMissingTranslation` / `missingKeys` | Per-key default-locale fallback; missing-key hook and accumulated set. |
| `setLocaleAndReload(locale, {silent})` | Sets the locale, loads its strings, then notifies. **Use for language switches.** |
| `setLocale(locale, {silent})` | Low-level: sets the locale without reloading. |
| `load()` | Loads the current locale's strings (with `defaultLocale` fallback). |
| `locale` / `supportedLocales` / `defaultLocale` | Current and configured locales. |
| `textDirection` / `configuredTextDirection` | Resolved direction (LTR fallback) / declared direction (nullable). |
| `getLocaleByLanguageCode` / `getLocaleByCountryCode` | Look up a supported locale by code. |
| `delegate` | `LocalizationsDelegate` to pass to `MaterialApp`. |
| `LocalizedText` / `LocalizedText.selectable` | Translating `Text` widget. |
| `LanguageSelector` | Dropdown of supported languages. |
| `LokeyLoader` / `LokeyLoaderJson` | Loader interface and the default JSON-asset implementation. |
| `LokeyScope` | `InheritedNotifier` for manual / Riverpod integration. |
| `MissingTranslationException` | Thrown when `throwOnMissingTranslation` is set and a key is missing or holds the wrong kind of value; `found` and `isWrongKind` tell the two apart. |

## 🧪 Example

A runnable example lives in [`example/`](example) — asset loading, a custom HTTP loader, language
switching, and RTL. Run it with:

```bash
cd example && flutter run
```

## 📄 License

See [LICENSE](LICENSE).

## 🙏 Acknowledgments

Built on the original [`klocalizations_flutter`](https://github.com/nombrekeff/klocalizations_flutter)
by [nombrekeff](https://github.com/nombrekeff). Thanks for the design and the head start.
