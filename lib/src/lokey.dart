import 'package:flutter/widgets.dart';
// Hide intl's own TextDirection so it doesn't shadow dart:ui's (used by our
// textDirection getters and by Flutter widgets).
import 'package:intl/intl.dart' hide TextDirection;
import 'package:lokey/lokey.dart';
import 'package:lokey/src/utils.dart';

/// This is the clase you will use to setup and consume localizations, refer to the [README]() for more detailed info.
class Lokey extends ChangeNotifier {
  /// Wraps [child] in a [LokeyScope] exposing a [Lokey]
  /// instance, retrievable via [Lokey.of].
  ///
  /// The instance is created once and kept for the lifetime of this subtree
  /// (via an internal [StatefulWidget]) and disposed with it, so an ancestor
  /// rebuild does not silently reset the current locale or drop the loaded
  /// strings. Manage the instance yourself with [LokeyScope] directly
  /// if you need to (e.g. hold it in a Riverpod provider).
  static Widget asChangeNotifier({
    required List<Locale> supportedLocales,
    required Locale locale,
    required Locale defaultLocale,
    String? localizationsAssetsPath,
    bool throwOnMissingTranslation = false,
    bool fallbackToDefaultLocale = false,
    void Function(String key, Locale locale)? onMissingTranslation,
    Widget? child,
    LokeyLoader? loader,
  }) {
    return _LokeyProvider(
      locale: locale,
      defaultLocale: defaultLocale,
      supportedLocales: supportedLocales,
      localizationsAssetsPath: localizationsAssetsPath ?? 'assets/translations',
      throwOnMissingTranslation: throwOnMissingTranslation,
      fallbackToDefaultLocale: fallbackToDefaultLocale,
      onMissingTranslation: onMissingTranslation,
      loader: loader,
      child: child ?? const SizedBox.shrink(),
    );
  }

  /// Obtains the nearest [Lokey] up its widget tree and returns its value.
  ///
  /// When [listen] is true (the default) the calling widget is registered as a
  /// dependent and rebuilds whenever the localization changes. When [listen] is
  /// false the value is looked up without creating a dependency, which is what
  /// you want in `initState`, constructors, or event callbacks where depending
  /// on an inherited widget is illegal or unwanted.
  static Lokey? of(BuildContext context, {bool listen = true}) {
    if (listen) {
      return context.dependOnInheritedWidgetOfExactType<LokeyScope>()?.notifier;
    }
    return context.getInheritedWidgetOfExactType<LokeyScope>()?.notifier;
  }

  Lokey({
    required Locale locale,
    required this.defaultLocale,
    required this.supportedLocales,
    this.localizationsAssetsPath = 'assets/translations',
    this.throwOnMissingTranslation = false,
    this.fallbackToDefaultLocale = false,
    this.onMissingTranslation,
    LokeyLoader? loader,
  }) : _locale = locale,
       _loader = loader ?? LokeyLoaderJson(assetPath: localizationsAssetsPath),
       assert(
         supportedLocales.isNotEmpty,
         'At least a locale must be provided',
       );

  /// Defines the default locale
  final Locale defaultLocale;

  /// The location of the translation files, by default 'assets/translations'
  final String localizationsAssetsPath;

  /// List of available locales, can be used by [localeResolutionCallback], to determine whether a locale is supported or not
  final List<Locale> supportedLocales;

  /// Tells [Lokey] whether to throw an exception if a translation is missing, `false` by default.
  final bool throwOnMissingTranslation;

  /// When `true`, a key that is missing in the current locale is looked up in
  /// [defaultLocale]'s translations before falling back to the key itself.
  /// `false` by default, so behaviour is unchanged unless opted in. Independent
  /// of the whole-file fallback in [load] (which handles a locale that fails to
  /// load at all); this is per-key, for a locale that loaded but is only
  /// partially translated.
  final bool fallbackToDefaultLocale;

  /// Called whenever a key cannot be resolved (after any [fallbackToDefaultLocale]
  /// attempt), with the key and the current locale. Fires regardless of
  /// [throwOnMissingTranslation]; use it to log or collect untranslated keys.
  final void Function(String key, Locale locale)? onMissingTranslation;

  /// Defines the current locale that is being used in the App
  Locale _locale;

  LokeyDelegate? _delegate;

  Map<String, dynamic> _localizedStrings = <String, dynamic>{};

  /// [defaultLocale]'s strings, kept resident for per-key [fallbackToDefaultLocale].
  /// Identical to [_localizedStrings] when the current locale is the default.
  Map<String, dynamic> _fallbackStrings = <String, dynamic>{};

  final Set<String> _missingKeys = <String>{};

  final LokeyLoader _loader;

  Locale get locale => _locale;

  /// The set of keys that have been requested but could not be resolved this
  /// run. Useful for auditing translation coverage. Unmodifiable.
  Set<String> get missingKeys => Set.unmodifiable(_missingKeys);

  /// Returns the delegate for [Lokey]
  LokeyDelegate get delegate {
    _delegate ??= LokeyDelegate(this);
    return _delegate!;
  }

  /// Returns the supported locale names
  Iterable<String> get supportedLocaleNames =>
      supportedLocales.map((locale) => locale.languageCode);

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
  TextDirection get textDirection =>
      configuredTextDirection ?? TextDirection.ltr;

  /// Searches for a given [languageCode] in the list of [supportedLocales], if there is a match the [Locale] is returned.
  /// Oherwise [orElse] is called if provided. If [orElse] is not provided, default value will be the first supported locale.
  Locale getLocaleByLanguageCode(
    String? languageCode, {
    Locale Function()? orElse,
  }) {
    return supportedLocales.firstWhere(
      (lang) => lang.languageCode == languageCode,
      orElse: orElse ?? () => supportedLocales.first,
    );
  }

  /// Searches for a given [countryCode] in the list of [supportedLocales], if there is a match the [Locale] is returned.
  /// Oherwise [orElse] is called if provided. If [orElse] is not provided, default value will be the first supported locale.
  Locale getLocaleByCountryCode(
    String? countryCode, {
    Locale Function()? orElse,
  }) {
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

  /// Resolves [key] against [map], honouring flat keys that contain dots
  /// (which take precedence) and otherwise dot-notation traversal.
  dynamic _lookup(String key, Map<String, dynamic> map) {
    if (key.contains('.')) {
      return map[key] ?? getValueFromPath(key, map);
    }
    return map[key];
  }

  /// Resolves [key] to a value of type [T], trying the current locale and then
  /// [defaultLocale] when [fallbackToDefaultLocale] is set. Returns `null` when
  /// unresolved and records the miss (adds to [missingKeys], invokes
  /// [onMissingTranslation]).
  T? _resolve<T>(String key) {
    var value = _lookup(key, _localizedStrings);
    if (value is! T &&
        fallbackToDefaultLocale &&
        !identical(_fallbackStrings, _localizedStrings)) {
      value = _lookup(key, _fallbackStrings) ?? value;
    }
    if (value is T) return value;
    _missingKeys.add(key);
    onMissingTranslation?.call(key, _locale);
    return null;
  }

  /// What to throw for [key] in strict mode after [_resolve] found no value
  /// of the kind [wanted]: the key is absent, or it holds the other kind.
  MissingTranslationException _unresolved(String key, TranslationKind wanted) {
    var value = _lookup(key, _localizedStrings);
    if (value == null &&
        fallbackToDefaultLocale &&
        !identical(_fallbackStrings, _localizedStrings)) {
      value = _lookup(key, _fallbackStrings);
    }
    return MissingTranslationException(
      key,
      locale: _locale,
      wanted: wanted,
      found: switch (value) {
        null => null,
        String() => TranslationKind.text,
        Map() => TranslationKind.branches,
        _ => TranslationKind.other,
      },
    );
  }

  /// Main method, given a [key] and a set of [params],
  /// return the translated for the current [_locale]
  String translate(String key, {Map<String, dynamic>? params}) {
    var translation = _resolve<String>(key);

    if (translation == null) {
      if (throwOnMissingTranslation) {
        throw _unresolved(key, TranslationKind.text);
      }
      translation = key;
    }

    if (params != null) {
      translation = interpolate(translation, params: params);
    }

    return translation;
  }

  /// Selects a plural branch for [count] and translates it.
  ///
  /// The value at [key] must be a map of CLDR plural categories, any subset of
  /// `zero`, `one`, `two`, `few`, `many`, `other` (`other` is required):
  ///
  /// ```json
  /// "items": { "one": "{{count}} item", "other": "{{count}} items" }
  /// ```
  ///
  /// The correct category for [count] in the current locale is chosen via CLDR
  /// rules. [count] is auto-bound as the `count` interpolation param (any
  /// explicit [params] win).
  String translatePlural(
    String key,
    num count, {
    Map<String, dynamic>? params,
  }) {
    final node = _resolve<Map>(key);
    final mergedParams = <String, dynamic>{'count': count, ...?params};
    if (node == null) {
      if (throwOnMissingTranslation) {
        throw _unresolved(key, TranslationKind.branches);
      }
      return interpolate(key, params: mergedParams);
    }
    final result = Intl.plural(
      count,
      zero: node['zero'] as String?,
      one: node['one'] as String?,
      two: node['two'] as String?,
      few: node['few'] as String?,
      many: node['many'] as String?,
      other: node['other'] as String? ?? key,
      locale: _locale.toString(),
    );
    return interpolate(result, params: mergedParams);
  }

  /// Selects a branch of [key] by [choice] (e.g. a gender: `male` / `female` /
  /// `other`) and translates it, ICU-`select`-style. The value at [key] must be
  /// a map; `other` is used when [choice] has no branch.
  ///
  /// ```json
  /// "invited": { "male": "He invited you", "female": "She invited you", "other": "They invited you" }
  /// ```
  String translateSelect(
    String key,
    String choice, {
    Map<String, dynamic>? params,
  }) {
    final node = _resolve<Map>(key);
    if (node == null) {
      if (throwOnMissingTranslation) {
        throw _unresolved(key, TranslationKind.branches);
      }
      return params != null ? interpolate(key, params: params) : key;
    }
    final value = (node[choice] ?? node['other']);
    final result = value is String ? value : key;
    return params != null ? interpolate(result, params: params) : result;
  }

  /// Formats [date] for the current locale. Pass an ICU [pattern] (e.g. `yMMMMd`)
  /// or a full skeleton; defaults to the locale's short date. Relies on the
  /// date-symbol data initialised by the app's localization delegates.
  String formatDate(DateTime date, {String? pattern}) {
    final format = pattern != null
        ? DateFormat(pattern, _locale.toString())
        : DateFormat.yMd(_locale.toString());
    return format.format(date);
  }

  /// Formats [number] for the current locale. Pass an ICU number [pattern], or
  /// omit for the locale's default decimal grouping.
  String formatNumber(num number, {String? pattern}) {
    final format = pattern != null
        ? NumberFormat(pattern, _locale.toString())
        : NumberFormat.decimalPattern(_locale.toString());
    return format.format(number);
  }

  /// Formats [amount] as a currency for the current locale. [symbol] overrides
  /// the currency glyph, [name] its ISO code; [decimalDigits] the fraction size.
  String formatCurrency(
    num amount, {
    String? symbol,
    String? name,
    int? decimalDigits,
  }) {
    return NumberFormat.currency(
      locale: _locale.toString(),
      symbol: symbol,
      name: name,
      decimalDigits: decimalDigits,
    ).format(amount);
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
    var loadedFromDefault = false;
    try {
      jsonMap = await _loader.loadMapForLocale(locale);
    } catch (_) {
      if (locale == defaultLocale) rethrow;
      jsonMap = await _loader.loadMapForLocale(defaultLocale);
      loadedFromDefault = true;
    }

    // Keep defaultLocale's strings resident for per-key fallback. Skip the
    // extra load when the current locale is (or fell back to) the default.
    Map<String, dynamic>? fallbackMap;
    if (fallbackToDefaultLocale &&
        locale != defaultLocale &&
        !loadedFromDefault) {
      try {
        fallbackMap = await _loader.loadMapForLocale(defaultLocale);
      } catch (_) {
        fallbackMap = null;
      }
    }

    if (generation != _loadGeneration) return false;
    _localizedStrings = jsonMap.map(_mapEntry);
    _fallbackStrings = fallbackMap != null
        ? fallbackMap.map(_mapEntry)
        : _localizedStrings;
    return true;
  }

  MapEntry<String, dynamic> _mapEntry(String key, value) =>
      MapEntry(key, value);
}

/// What a translation file holds at a key.
enum TranslationKind {
  /// A plain text, read with [Lokey.translate].
  text('a plain text', 'translate'),

  /// A map of branches (plural forms, or the choices of a select), read with
  /// [Lokey.translatePlural] or [Lokey.translateSelect].
  branches('a map of branches', 'translatePlural or translateSelect'),

  /// Neither: a number, a list, a boolean.
  other('neither a text nor a map', null);

  const TranslationKind(this.words, this.readWith);

  /// The kind in the words of an error message.
  final String words;

  /// The method that reads this kind, null where none does.
  final String? readWith;
}

/// Thrown in strict mode (`throwOnMissingTranslation`) when a key cannot be
/// read: it is absent, or it holds another kind of value than the call
/// reads. [found] tells the two apart.
class MissingTranslationException implements Exception {
  final String key;

  /// The locale the key was looked up in, null when not recorded.
  final Locale? locale;

  /// What the call needed, null when not recorded.
  final TranslationKind? wanted;

  /// What the file holds at [key]; null when the key is absent.
  final TranslationKind? found;

  const MissingTranslationException(
    this.key, {
    this.locale,
    this.wanted,
    this.found,
  });

  /// True when the key exists and holds the wrong kind of value: the call,
  /// not the translation file, is what needs to change (or the other way).
  bool get isWrongKind => found != null;

  @override
  String toString() {
    final String where = locale == null ? '' : ' in locale "$locale"';
    final TranslationKind? found = this.found;
    final TranslationKind? wanted = this.wanted;
    if (found == null) {
      return 'Key "$key" is missing$where'
          '${wanted == null ? '' : ': the call needs ${wanted.words}'}.';
    }
    final String? readWith = found.readWith;
    return 'Key "$key"$where holds ${found.words}'
        '${wanted == null ? '' : ' where the call needs ${wanted.words}'}'
        '${readWith == null ? '' : ': read it with $readWith'}.';
  }
}

/// Inherited widget that exposes a [Lokey] instance to its descendants
/// and rebuilds them whenever the localization changes. Replaces the previous
/// `provider`-based mechanism with Flutter's built-in [InheritedNotifier].
class LokeyScope extends InheritedNotifier<Lokey> {
  const LokeyScope({
    super.key,
    required Lokey super.notifier,
    required super.child,
  });
}

/// Owns a single [Lokey] instance for the lifetime of its subtree and
/// exposes it via [LokeyScope]. Backs [Lokey.asChangeNotifier]
/// so that an ancestor rebuild does not construct a fresh instance (which would
/// discard the current locale and loaded strings). The instance is disposed
/// with the widget.
class _LokeyProvider extends StatefulWidget {
  final List<Locale> supportedLocales;
  final Locale locale;
  final Locale defaultLocale;
  final String localizationsAssetsPath;
  final bool throwOnMissingTranslation;
  final bool fallbackToDefaultLocale;
  final void Function(String key, Locale locale)? onMissingTranslation;
  final LokeyLoader? loader;
  final Widget child;

  const _LokeyProvider({
    required this.supportedLocales,
    required this.locale,
    required this.defaultLocale,
    required this.localizationsAssetsPath,
    required this.throwOnMissingTranslation,
    required this.fallbackToDefaultLocale,
    required this.onMissingTranslation,
    required this.loader,
    required this.child,
  });

  @override
  State<_LokeyProvider> createState() => _LokeyProviderState();
}

class _LokeyProviderState extends State<_LokeyProvider> {
  late final Lokey _localizations = Lokey(
    locale: widget.locale,
    defaultLocale: widget.defaultLocale,
    supportedLocales: widget.supportedLocales,
    localizationsAssetsPath: widget.localizationsAssetsPath,
    throwOnMissingTranslation: widget.throwOnMissingTranslation,
    fallbackToDefaultLocale: widget.fallbackToDefaultLocale,
    onMissingTranslation: widget.onMissingTranslation,
    loader: widget.loader,
  );

  @override
  void dispose() {
    _localizations.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LokeyScope(notifier: _localizations, child: widget.child);
  }
}
