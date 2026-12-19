import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Interface for creating a [LokeyLoader]
abstract class LokeyLoader {
  /// Const, so a loader without state of its own can be const too.
  const LokeyLoader();

  /// Loads the translations map for a given [Locale]
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale);
}

/// This loader loads translations from json files.
///
/// The file of a locale is the most specific one that exists, so two
/// locales that share a language code can each have their own:
///
/// | Locale       | Tried, in this order                                         |
/// |--------------|--------------------------------------------------------------|
/// | `zh_Hant_TW` | `zh_Hant_TW.json`, `zh_Hant.json`, `zh_TW.json`, `zh.json`   |
/// | `pt_BR`      | `pt_BR.json`, `pt.json`                                      |
/// | `de`         | `de.json`                                                    |
class LokeyLoaderJson extends LokeyLoader {
  /// The path where the translation assets are located
  final String assetPath;

  /// The bundle the files are read from; the app's own when null.
  final AssetBundle? bundle;

  const LokeyLoaderJson({required this.assetPath, this.bundle});

  AssetBundle get _bundle => bundle ?? rootBundle;

  /// The file names (without path and ending) tried for [locale], most
  /// specific first.
  static List<String> fileNamesFor(Locale locale) {
    final String language = locale.languageCode;
    final String? script = locale.scriptCode;
    final String? country = locale.countryCode;
    return [
      if (script != null && country != null) '${language}_${script}_$country',
      if (script != null) '${language}_$script',
      if (country != null) '${language}_$country',
      language,
    ];
  }

  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) async {
    final List<String> names = fileNamesFor(locale);
    for (final String name in names.take(names.length - 1)) {
      final String? found = await _read(name);
      if (found != null) return json.decode(found);
    }
    // The last one is the file every earlier version looked for: its
    // absence is the caller's error to hear, as before.
    return json.decode(await _bundle.loadString(_path(names.last)));
  }

  String _path(String name) => '$assetPath/$name.json';

  /// The file's text, or null when the bundle has no such file.
  Future<String?> _read(String name) async {
    try {
      return await _bundle.loadString(_path(name));
    } on FlutterError {
      return null;
    }
  }
}
