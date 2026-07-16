import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';

/// Interface for creating a [LokeyLoader]
abstract class LokeyLoader {
  /// Loads the translations map for a given [Locale]
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale);
}

/// This loader loads translations from json files
class LokeyLoaderJson extends LokeyLoader {
  /// The path where the translation assets are located
  final String assetPath;

  LokeyLoaderJson({
    required this.assetPath,
  });

  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) async {
    var jsonString = await _loadStringForCurrentLocale(locale);
    return json.decode(jsonString);
  }

  Future<String> _loadStringForCurrentLocale(Locale locale) {
    return rootBundle.loadString('$assetPath/${locale.languageCode}.json');
  }
}
