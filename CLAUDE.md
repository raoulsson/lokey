# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A Flutter package that wraps `flutter_localizations` with convenience features: dot-notation nested key access, `{{param}}` interpolation, pluggable translation loaders, and reactive locale switching. State is exposed via Flutter's built-in `InheritedNotifier` (`KLocalizationsScope`) — there is no `provider` (or any other non-SDK) dependency.

Published on pub.dev as `klocalizations_flutter` (v1.5.0). This is a library, not an application. It is a maintained spin-off of `nombrekeff/klocalizations_flutter`; consumed by the sibling apps `gemma_http_app_2` and `lazy_language_dog` (each subclasses `KLocalizations` in a local `KLocalizationsProxy`). Client apps pin a git tag (e.g. `ref: 1.5.0`), so a release is: bump `pubspec.yaml` version + CHANGELOG, commit on `main`, `git tag <version>`, push both.

## Build & Test Commands

```bash
# Get dependencies
flutter pub get

# Run all tests
flutter test

# Run a single test file
flutter test test/klocalizations_flutter_test.dart

# Analyze code (lint)
flutter analyze

# Run the example app
cd example && flutter run
```

## Architecture

**Entry point**: `lib/klocalizations_flutter.dart` — public API facade that re-exports all public classes plus key Flutter localization globals (`GlobalMaterialLocalizations`, etc.).

**Core class**: `KLocalizations` (`lib/src/klocalizations.dart`)
- Extends `ChangeNotifier`; exposed to the tree via `KLocalizationsScope` (an `InheritedNotifier<KLocalizations>`, defined in the same file). `KLocalizations.asChangeNotifier()` wraps the child in a private `_KLocalizationsProvider` `StatefulWidget` that owns one instance for the subtree's lifetime and disposes it — do NOT construct the instance inline per build.
- Retrieved via `KLocalizations.of(context, {listen = true})`: `listen: true` uses `dependOnInheritedWidgetOfExactType` (registers a dependency); `listen: false` uses `getInheritedWidgetOfExactType` (no dependency — legal in `initState`/callbacks). Returns nullable.
- Holds `_localizedStrings` (loaded JSON, nested maps preserved), current `_locale`, and config.
- `translate(key, {params})` resolves flat-key-first then dot-notation via `getValueFromPath`, applies `throwOnMissingTranslation` / key-fallback, then `{{param}}` interpolation.
- Locale switching: **`setLocaleAndReload(locale)`** is the correct reactive entry point (sets locale → `load()` → notify once). `setLocale(locale)` is the low-level sync setter that does NOT reload — using it alone leaves stale strings loaded. The delegate goes through `setLocaleAndReload(silent: true)`.
- `load()` falls back to `defaultLocale` on failure and uses a `_loadGeneration` counter to ignore out-of-order completions.
- `textDirection` (LTR fallback) / `configuredTextDirection` (nullable) both read `_config.textDirection` directly (never through `translate`, so strict mode can't make them throw).

**Translation loading**: `KLocalizationsLoader` (`lib/src/klocalizations_loader.dart`)
- Abstract interface: `loadMapForLocale(Locale) → Future<Map<String, dynamic>>`
- Default implementation `KLocalizationsLoaderJson` loads from asset JSON files at `{assetsPath}/{languageCode}.json`
- Custom loaders (HTTP, DB, etc.) can be passed to `KLocalizations.asChangeNotifier(loader: ...)`

**Delegate**: `KLocalizationsDelegate` (`lib/src/klocalizations_delegate.dart`) — standard `LocalizationsDelegate<KLocalizations>` that calls `load()` on the KLocalizations instance.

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

- No non-SDK runtime dependencies (state via built-in `InheritedNotifier`).
- `flutter_localizations` (SDK) for base localization support
- SDK constraints: Dart >=3.7.0, Flutter >=3.29.0
