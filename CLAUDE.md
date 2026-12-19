# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A Flutter package that wraps `flutter_localizations` with convenience features: dot-notation nested key access, `{{param}}` interpolation, pluggable translation loaders, and reactive locale switching. State is exposed via Flutter's built-in `InheritedNotifier` (`LokeyScope`) — there is no `provider` (or any other non-SDK) dependency.

Package name `lokey` (v1.7.0), repo `github.com/raoulsson/lokey` (default branch `master`). This is a library, not an application. It was renamed from `klocalizations_flutter` at 1.6.0 and is itself a maintained spin-off of `nombrekeff/klocalizations_flutter` (keep that attribution in README/CHANGELOG; do not rename references to the original). Consumed by the sibling apps `gemma_http_app_2` and `lazy_language_dog` (each subclasses `Lokey` in a local `LokeyProxy`). Published on pub.dev as [`lokey`](https://pub.dev/packages/lokey) since 1.6.0 (2026-07-16); the two client apps still pin a git tag (`ref: 1.6.0`) rather than the pub.dev version. A release is: bump `pubspec.yaml` version + CHANGELOG, commit on `master`, `git tag <version>`, push both, then `flutter pub publish` — always `--dry-run` first, and let Raoul press publish, since a version number is burned permanently even if retracted. CHANGELOG is newest-first (matching `any_logger`); the Flutter constraint deliberately has no upper bound.

## Build & Test Commands

```bash
# Get dependencies
flutter pub get

# Run all tests
flutter test

# Run a single test file
flutter test test/lokey_test.dart

# Analyze code (lint)
flutter analyze

# Run the example app
cd example && flutter run
```

## Architecture

**Entry point**: `lib/lokey.dart` — public API facade that re-exports all public classes plus key Flutter localization globals (`GlobalMaterialLocalizations`, etc.).

**Core class**: `Lokey` (`lib/src/lokey.dart`)
- Extends `ChangeNotifier`; exposed to the tree via `LokeyScope` (an `InheritedNotifier<Lokey>`, defined in the same file). `Lokey.asChangeNotifier()` wraps the child in a private `_LokeyProvider` `StatefulWidget` that owns one instance for the subtree's lifetime and disposes it — do NOT construct the instance inline per build.
- Retrieved via `Lokey.of(context, {listen = true})`: `listen: true` uses `dependOnInheritedWidgetOfExactType` (registers a dependency); `listen: false` uses `getInheritedWidgetOfExactType` (no dependency — legal in `initState`/callbacks). Returns nullable.
- Holds `_localizedStrings` (loaded JSON, nested maps preserved), current `_locale`, and config.
- `translate(key, {params})` resolves flat-key-first then dot-notation via `_lookup`/`getValueFromPath`, applies optional `fallbackToDefaultLocale` + `onMissingTranslation`/`missingKeys` + `throwOnMissingTranslation`, then `{{param}}` interpolation.
- `translatePlural`/`translateSelect` read a nested branch map at the key (CLDR plural via `intl`'s `Intl.plural`; select is a keyed lookup with `other` fallback). `formatDate`/`formatNumber`/`formatCurrency` are locale-seeded `intl` wrappers. Note: `import 'package:intl/intl.dart'` is done with `hide TextDirection` so intl's `TextDirection` does not shadow `dart:ui`'s.
- Locale switching: **`setLocaleAndReload(locale)`** is the correct reactive entry point (sets locale → `load()` → notify once). `setLocale(locale)` is the low-level sync setter that does NOT reload — using it alone leaves stale strings loaded. The delegate goes through `setLocaleAndReload(silent: true)`.
- `load()` falls back to `defaultLocale` on failure and uses a `_loadGeneration` counter to ignore out-of-order completions.
- `textDirection` (LTR fallback) / `configuredTextDirection` (nullable) both read `_config.textDirection` directly (never through `translate`, so strict mode can't make them throw).

**Translation loading**: `LokeyLoader` (`lib/src/lokey_loader.dart`)
- Abstract interface: `loadMapForLocale(Locale) → Future<Map<String, dynamic>>`
- Default implementation `LokeyLoaderJson` loads the most specific existing asset of `{language}_{script}_{country}.json`, `{language}_{script}.json`, `{language}_{country}.json`, `{language}.json` under `{assetsPath}`
- Custom loaders (HTTP, DB, etc.) can be passed to `Lokey.asChangeNotifier(loader: ...)`

**Delegate**: `LokeyDelegate` (`lib/src/lokey_delegate.dart`) — standard `LocalizationsDelegate<Lokey>` that calls `load()` on the Lokey instance.

**Widgets**:
- `LocalizedText` (`lib/src/widgets/localized_text.dart`) — drop-in `Text` replacement that auto-translates its key. Supports params, uppercase, selectable mode, full Text API.
- `LanguageSelector` (`lib/src/widgets/language_selector.dart`) — dropdown using `languages.{code}` translation keys.

**Utilities** (`lib/src/utils.dart`): `getValueFromPath()` for dot-notation traversal, `interpolate()` for `{{key}}` replacement.

## Translation File Format

JSON files named `{languageCode}.json`. Special `_config.textDirection` key controls RTL/LTR:

```json
{
  "_config": { "textDirection": "ltr" },
  "home": { "title": "My App" },
  "languages": { "en": "English" }
}
```

## Dependencies

- `intl` (`^0.20.2`) for CLDR pluralization and date/number formatting (already transitive via `flutter_localizations`). State uses Flutter's built-in `InheritedNotifier` — no `provider`.
- `flutter_localizations` (SDK) for base localization support
- `material_ui` / `cupertino_ui` for the widgets and the re-exported Global*Localizations (`package:flutter/material.dart` is deprecated since Flutter 3.47)
- SDK constraints: Dart >=3.13.0, Flutter >=3.47.0
