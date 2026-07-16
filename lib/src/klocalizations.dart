import 'package:flutter/widgets.dart';
import 'package:klocalizations_flutter/klocalizations_flutter.dart';
import 'package:klocalizations_flutter/src/utils.dart';

/// This is the clase you will use to setup and consume localizations, refer to the [README]() for more detailed info.
class KLocalizations extends ChangeNotifier {
  /// Wraps [child] in a [KLocalizationsScope] exposing a [KLocalizations]
  /// instance, retrievable via [KLocalizations.of].
  ///
  /// The instance is created once and kept for the lifetime of this subtree
  /// (via an internal [StatefulWidget]) and disposed with it, so an ancestor
  /// rebuild does not silently reset the current locale or drop the loaded
  /// strings. Manage the instance yourself with [KLocalizationsScope] directly
  /// if you need to (e.g. hold it in a Riverpod provider).
  static Widget asChangeNotifier({
    required List<Locale> supportedLocales,
    required Locale locale,
    required Locale defaultLocale,
    String? localizationsAssetsPath,
    bool throwOnMissingTranslation = false,
    Widget? child,
    KLocalizationsLoader? loader,
  }) {
    return _KLocalizationsProvider(
      locale: locale,
      defaultLocale: defaultLocale,
      supportedLocales: supportedLocales,
      localizationsAssetsPath: localizationsAssetsPath ?? 'assets/translations',
      throwOnMissingTranslation: throwOnMissingTranslation,
      loader: loader,
      child: child ?? const SizedBox.shrink(),
    );
  }

  /// Obtains the nearest [KLocalizations] up its widget tree and returns its value.
  ///
  /// When [listen] is true (the default) the calling widget is registered as a
  /// dependent and rebuilds whenever the localization changes. When [listen] is
  /// false the value is looked up without creating a dependency, which is what
  /// you want in `initState`, constructors, or event callbacks where depending
  /// on an inherited widget is illegal or unwanted.
  static KLocalizations? of(BuildContext context, {bool listen = true}) {
    if (listen) {
      return context
          .dependOnInheritedWidgetOfExactType<KLocalizationsScope>()
          ?.notifier;
    }
    return context
        .getInheritedWidgetOfExactType<KLocalizationsScope>()
        ?.notifier;
  }

  KLocalizations({
    required Locale locale,
    required this.defaultLocale,
    required this.supportedLocales,
    this.localizationsAssetsPath = 'assets/translations',
    this.throwOnMissingTranslation = false,
    KLocalizationsLoader? loader,
  })  : _locale = locale,
        _loader = loader ?? KLocalizationsLoaderJson(assetPath: localizationsAssetsPath),
        assert(supportedLocales.isNotEmpty, 'At least a locale must be provided');

  /// Defines the default locale
  final Locale defaultLocale;

  /// The location of the translation files, by default 'assets/translations'
  final String localizationsAssetsPath;

  /// List of available locales, can be used by [localeResolutionCallback], to determine whether a locale is supported or not
  final List<Locale> supportedLocales;

  /// Tells [KLocalizations] whether to throw an exception if a translation is missing, `false` by default.
  final bool throwOnMissingTranslation;

  /// Defines the current locale that is being used in the App
  Locale _locale;

  KLocalizationsDelegate? _delegate;

  Map<String, dynamic> _localizedStrings = <String, dynamic>{};

  final KLocalizationsLoader _loader;

  Locale get locale => _locale;

  /// Returns the delegate for [KLocalizations]
  KLocalizationsDelegate get delegate {
    _delegate ??= KLocalizationsDelegate(this);
    return _delegate!;
  }

  /// Returns the supported locale names
  Iterable<String> get supportedLocaleNames => supportedLocales.map((locale) => locale.languageCode);

  /// The text direction explicitly declared via `_config.textDirection` in the
  /// loaded translations, or `null` when none is declared (or nothing is
  /// loaded yet).
  ///
  /// Read directly from the loaded strings rather than through [translate], so
  /// it is never subject to [throwOnMissingTranslation]. Prefer this over
  /// [textDirection] when an unspecified direction should fall through to the
  /// ambient [Directionality] instead of defaulting to LTR.
  TextDirection? get configuredTextDirection {
    switch (getValueFromPath('_config.textDirection', _localizedStrings)) {
      case 'rtl':
        return TextDirection.rtl;
      case 'ltr':
        return TextDirection.ltr;
      default:
        return null;
    }
  }

  /// Returns [TextDirection] for the current locale if specified via
  /// `_config.textDirection`, otherwise [TextDirection.ltr]. Never throws and
  /// is safe to call before the first [load].
  TextDirection get textDirection => configuredTextDirection ?? TextDirection.ltr;

  /// Searches for a given [languageCode] in the list of [supportedLocales], if there is a match the [Locale] is returned.
  /// Oherwise [orElse] is called if provided. If [orElse] is not provided, default value will be the first supported locale.
  Locale getLocaleByLanguageCode(String? languageCode, {Locale Function()? orElse}) {
    return supportedLocales.firstWhere(
      (lang) => lang.languageCode == languageCode,
      orElse: orElse ?? () => supportedLocales.first,
    );
  }

  /// Searches for a given [countryCode] in the list of [supportedLocales], if there is a match the [Locale] is returned.
  /// Oherwise [orElse] is called if provided. If [orElse] is not provided, default value will be the first supported locale.
  Locale getLocaleByCountryCode(String? countryCode, {Locale Function()? orElse}) {
    return supportedLocales.firstWhere(
      (lang) => lang.countryCode == countryCode,
      orElse: orElse ?? () => supportedLocales.first,
    );
  }

  /// Sets [_locale] without reloading translations, and notifies listeners
  /// unless [silent].
  ///
  /// This is the low-level primitive. Prefer [setLocaleAndReload] for a
  /// user-driven language switch: calling this alone changes [locale] but
  /// leaves [_localizedStrings] pointing at the previous locale, so
  /// [translate] returns the old language until something else reloads.
  void setLocale(Locale locale, {bool silent = false}) {
    _locale = locale;
    if (!silent) notifyListeners();
  }

  /// Switches to [locale], reloads its translations, and only then notifies
  /// listeners (unless [silent]).
  ///
  /// This is the correct entry point for a reactive language switch. The
  /// previous [setLocale] + async [load] split meant listeners rebuilt against
  /// the old strings and never heard about the freshly loaded ones; doing the
  /// load first and notifying once means every dependent refreshes together
  /// against the new language.
  Future<void> setLocaleAndReload(Locale locale, {bool silent = false}) async {
    _locale = locale;
    await load();
    if (!silent) notifyListeners();
  }

  /// Main method, given a [key] and a set of [params],
  /// return the translated for the current [_locale]
  String translate(String key, {Map<String, dynamic>? params}) {
    dynamic translation;

    if (key.contains('.')) {
      translation = _localizedStrings[key] ?? getValueFromPath(key, _localizedStrings);
    } else {
      translation = _localizedStrings[key];
    }

    if (translation is! String && throwOnMissingTranslation) {
      throw MissingTranslationException(key);
    }

    if (translation is! String && !throwOnMissingTranslation) {
      translation = key;
    }

    if (params != null) {
      translation = interpolate(translation, params: params);
    }

    return translation ?? key;
  }

  /// Monotonically increasing token identifying the most recent [load] call, so
  /// a slow load that finishes after a newer one cannot overwrite the newer
  /// result.
  int _loadGeneration = 0;

  /// Loads translations for the current locale.
  ///
  /// If the current locale fails to load (missing asset file, a network error
  /// in a custom loader, or malformed JSON) it falls back to [defaultLocale] so
  /// the subtree still receives strings — unless it is [defaultLocale] itself
  /// that failed, in which case the error propagates. Returns `false` (without
  /// touching the strings) if a newer [load] superseded this one while awaiting.
  Future<bool> load() async {
    final generation = ++_loadGeneration;
    Map<String, dynamic> jsonMap;
    try {
      jsonMap = await _loader.loadMapForLocale(locale);
    } catch (_) {
      if (locale == defaultLocale) rethrow;
      jsonMap = await _loader.loadMapForLocale(defaultLocale);
    }
    if (generation != _loadGeneration) return false;
    _localizedStrings = jsonMap.map(_mapEntry);
    return true;
  }

  MapEntry<String, dynamic> _mapEntry(String key, value) => MapEntry(key, value);
}

class MissingTranslationException implements Exception {
  final String key;
  const MissingTranslationException(this.key);

  @override
  String toString() =>
      'Key "$key" is not a string or is missing, make sure keys point to a string.';
}

/// Inherited widget that exposes a [KLocalizations] instance to its descendants
/// and rebuilds them whenever the localization changes. Replaces the previous
/// `provider`-based mechanism with Flutter's built-in [InheritedNotifier].
class KLocalizationsScope extends InheritedNotifier<KLocalizations> {
  const KLocalizationsScope({
    super.key,
    required KLocalizations super.notifier,
    required super.child,
  });
}

/// Owns a single [KLocalizations] instance for the lifetime of its subtree and
/// exposes it via [KLocalizationsScope]. Backs [KLocalizations.asChangeNotifier]
/// so that an ancestor rebuild does not construct a fresh instance (which would
/// discard the current locale and loaded strings). The instance is disposed
/// with the widget.
class _KLocalizationsProvider extends StatefulWidget {
  final List<Locale> supportedLocales;
  final Locale locale;
  final Locale defaultLocale;
  final String localizationsAssetsPath;
  final bool throwOnMissingTranslation;
  final KLocalizationsLoader? loader;
  final Widget child;

  const _KLocalizationsProvider({
    required this.supportedLocales,
    required this.locale,
    required this.defaultLocale,
    required this.localizationsAssetsPath,
    required this.throwOnMissingTranslation,
    required this.loader,
    required this.child,
  });

  @override
  State<_KLocalizationsProvider> createState() => _KLocalizationsProviderState();
}

class _KLocalizationsProviderState extends State<_KLocalizationsProvider> {
  late final KLocalizations _localizations = KLocalizations(
    locale: widget.locale,
    defaultLocale: widget.defaultLocale,
    supportedLocales: widget.supportedLocales,
    localizationsAssetsPath: widget.localizationsAssetsPath,
    throwOnMissingTranslation: widget.throwOnMissingTranslation,
    loader: widget.loader,
  );

  @override
  void dispose() {
    _localizations.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KLocalizationsScope(
      notifier: _localizations,
      child: widget.child,
    );
  }
}
