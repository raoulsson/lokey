# Changelog

> **Renamed to `lokey`.** This package began as `klocalizations_flutter` (itself a spin-off of
> [nombrekeff/klocalizations_flutter](https://github.com/nombrekeff/klocalizations_flutter)) and was
> renamed to `lokey` at 1.6.0. The `KLocalizations*` types are now `Lokey*` (e.g. `KLocalizations` →
> `Lokey`, `KLocalizationsScope` → `LokeyScope`); `LocalizedText` and `LanguageSelector` are
> unchanged. Older entries below describe releases under the previous name.

## 1.7.0

Found while putting an app into 54 languages. No call needs to change; the Flutter floor rises.

* **Flutter 3.47 or newer is required** (Dart 3.13). `package:flutter/material.dart` is deprecated since Flutter 3.47, and `LocalizedText`, `LanguageSelector` and the re-exported `GlobalMaterialLocalizations` / `GlobalCupertinoLocalizations` came from it. They now come from `material_ui` and `cupertino_ui`, which are new dependencies. An app on an older Flutter keeps resolving 1.6.1.
* **`LokeyLoaderJson` tells apart two locales that share a language code.** It read `{languageCode}.json` and nothing else, so `zh_Hans` and `zh_Hant`, or `pt_PT` and `pt_BR`, could not each have a file. It now takes the most specific file that exists: `{language}_{script}_{country}.json`, then `{language}_{script}.json`, then `{language}_{country}.json`, then `{language}.json`. An app with only `{languageCode}.json` files gets the same file as before. `LokeyLoaderJson.fileNamesFor(locale)` returns the names in the order tried, and an optional `bundle` replaces the app's own (for tests).
* **`MissingTranslationException` says what is wrong.** It reported "is not a string or is missing" for both. It now carries `locale`, `wanted` and `found` (a `TranslationKind`: `text`, `branches` or `other`), and `isWrongKind` is true when the key exists but holds the other kind. A `translatePlural` on a plain text reads: `Key "x" in locale "de" holds a plain text where the call needs a map of branches: read it with translate.` The one-argument constructor still works.
* **A call that reads the wrong kind is caught in strict mode with that message**: `translate` on a map of plural forms, `translatePlural` or `translateSelect` on a plain text.
* **`LokeyLoader` has a const constructor**, so a loader without state can be const, and `LokeyLoaderJson` is.
* Per-key fallback: a key that holds the wrong kind in the current locale and is absent from the default locale is no longer reported as absent.
* Example: moved to `material_ui`; the counter smoke test left from the project template, which tested a counter the example never had, is removed.

## 1.6.1

* Code formatted with `dart format`. No API change.

## 1.6.0

* **Renamed** the package from `klocalizations_flutter` to `lokey` and the `KLocalizations*` types to `Lokey*`. See the note above.
* **Pluralization**: `translatePlural(key, count, {params})` selects a CLDR plural branch (`zero`/`one`/`two`/`few`/`many`/`other`) for the current locale via `intl`'s `Intl.plural`, and auto-binds `count` as an interpolation param.
* **Gender / select**: `translateSelect(key, choice, {params})` selects a branch by an arbitrary key (e.g. `male`/`female`/`other`), ICU-`select`-style, with `other` as fallback.
* **Locale-aware formatting**: `formatDate`, `formatNumber`, `formatCurrency` — thin `intl` wrappers seeded with the current locale (rely on the date/number symbol data initialised by the app's localization delegates).
* **Per-key fallback to `defaultLocale`**: opt in with `fallbackToDefaultLocale: true` so a key missing from a partially-translated locale falls back to the default locale's text instead of the raw key. Off by default (behaviour unchanged unless opted in); independent of the whole-file fallback already in `load()`.
* **Missing-key observability**: `onMissingTranslation(key, locale)` callback and a `missingKeys` set, both populated whenever a key can't be resolved (regardless of `throwOnMissingTranslation`). `asChangeNotifier()` gained `fallbackToDefaultLocale` and `onMissingTranslation` arguments.
* Adds `intl` as a direct dependency (it was already transitively present via `flutter_localizations`).

## 1.5.0

* `asChangeNotifier()` now creates the `KLocalizations` instance once for the lifetime of its subtree (via an internal `StatefulWidget`) and disposes it with the tree. Previously it constructed a fresh instance on every rebuild of the calling widget, so an ancestor rebuild silently reset the locale and dropped the loaded strings. Also added an optional `throwOnMissingTranslation` argument to `asChangeNotifier()`.
* Added `TextDirection? get configuredTextDirection` — the direction explicitly declared via `_config.textDirection`, or `null` when none is declared. `LocalizedText` now uses it so that, when the translations declare no direction, it defers to the ambient `Directionality` instead of forcing LTR (previously it overrode an RTL context). `textDirection` is unchanged (still LTR fallback).
* `load()` now falls back to `defaultLocale` when the current locale fails to load (missing asset, network error in a custom loader, malformed JSON) instead of leaving the subtree with no strings, and guards against out-of-order completion so a slow load can no longer overwrite a newer one. (`defaultLocale`, previously stored but unused, is now used.)
* `LanguageSelector` no longer trips a `DropdownButton` assertion when passed a country-variant locale (e.g. `Locale('en', 'US')` against `[Locale('en')]`); it resolves to the supported entry sharing the language code.
* Documentation: README rewritten as a spin-off with the full API and examples; added return-type annotations and metadata; removed a redundant import.

## 1.4.0

* Added `Future<void> setLocaleAndReload(Locale, {bool silent})` — the correct entry point for a reactive language switch. It sets the locale, reloads that locale's translations, and only then notifies listeners, so every dependent refreshes together against the new language. Use this instead of `setLocale` when the user changes language: `setLocale` alone changes `locale` but leaves the previously loaded strings in place (listeners rebuilt against the old language and never heard about the freshly loaded ones), which showed stale text until an unrelated rebuild. `KLocalizationsDelegate.load` now goes through the same path (silently).
* `textDirection` no longer throws under `throwOnMissingTranslation: true` when a translation file omits the optional `_config` block. It now reads `_config.textDirection` directly from the loaded strings and falls back to `TextDirection.ltr`, and is safe to call before the first `load()`. Previously, strict mode made every `LocalizedText` throw `MissingTranslationException("_config.textDirection")`.
* `getValueFromPath` (dot-notation resolution) no longer throws when an intermediate path segment resolves to a non-map leaf. `translate('home.title')` against `{"home": "Welcome"}` now falls back to the key instead of throwing a `TypeError`, honouring the `throwOnMissingTranslation: false` contract.

## 1.3.1

* `KLocalizations.of(context, listen: false)` now honours the `listen` flag: it looks the scope up via `getInheritedWidgetOfExactType` instead of `dependOnInheritedWidgetOfExactType`, so it no longer registers a dependency. This makes non-reactive reads legal in `initState`, constructors, and event callbacks (previously the flag was ignored and every `of()` call created a dependency, throwing when called from `initState`). `listen: true` (the default) is unchanged.

## 1.3.0

* Removed the `provider` dependency. `KLocalizations.of(context)` and `asChangeNotifier()` now use Flutter's built-in `InheritedNotifier` via the new exported `KLocalizationsScope` widget. Public API is source-compatible for `of()`; `asChangeNotifier()` now returns a `Widget` (was a `ChangeNotifierProvider`). Consumers using Riverpod (or any other state management) can wrap their app in `KLocalizationsScope(notifier: ..., child: ...)` directly.

## 1.0.2

* `translate` now interpolates `params` even when the resolved translation equals the key (e.g. when the key itself is the English source string, or on missing-translation fallback). Previously interpolation was skipped in that case, leaving `{{placeholder}}` tokens unreplaced. `interpolate` is a no-op when the string contains no placeholders, so keys without params are unaffected.

## 0.0.9

* Updated dependencies

## 0.0.8

* KLocalizationsLoader does not require params, it's up to each implementation to ask for specific params

## 0.0.6

* Added `selectable` property to `LocalizedText`. If true, it will make the resulting localized text selectable.
* Added `LocalizedText.selectable()` constructor. Makes the LocalizedText selectable

## 0.0.5

* Added `uppercase` property to `LocalizedText`. If true, it will make the resulting localized text uppercase.

## 0.0.4

* removed provider version contraint

## 0.0.3

* Improved docs
* Added missing argument [loader] to `asChangeNotifier`

## 0.0.1

* Adds all basic functionality
