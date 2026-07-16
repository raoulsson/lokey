import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klocalizations_flutter/src/klocalizations.dart';
import 'package:klocalizations_flutter/src/klocalizations_loader.dart';

/// A test loader that returns a fixed map instead of loading from assets.
class TestLoader extends KLocalizationsLoader {
  final Map<String, dynamic> data;
  TestLoader(this.data);

  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) async => data;
}

void main() {
  group('translate', () {
    late KLocalizations kl;

    setUp(() async {
      kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        loader: TestLoader({
          'simple': 'Hello',
          'with.dot': 'Value with dot key',
          'with,comma': 'Value with comma key',
          'nested': {
            'key': 'Nested value',
          },
          'greeting': 'Hello, {{name}}. Welcome!',
          'price': 'Total: \$1,000.00',
        }),
      );
      await kl.load();
    });

    test('translates a simple key', () {
      expect(kl.translate('simple'), 'Hello');
    });

    test('translates a flat key containing a dot', () {
      expect(kl.translate('with.dot'), 'Value with dot key');
    });

    test('translates a flat key containing a comma', () {
      expect(kl.translate('with,comma'), 'Value with comma key');
    });

    test('translates a nested key via dot notation', () {
      expect(kl.translate('nested.key'), 'Nested value');
    });

    test('interpolates params in value containing comma and dot', () {
      expect(
        kl.translate('greeting', params: {'name': 'Alice'}),
        'Hello, Alice. Welcome!',
      );
    });

    test('returns value containing commas and dots as-is', () {
      expect(kl.translate('price'), 'Total: \$1,000.00');
    });

    test('returns key when translation is missing', () {
      expect(kl.translate('missing.key'), 'missing.key');
    });

    test('returns key (no throw) when an intermediate segment is a leaf', () {
      // 'simple' resolves to the String 'Hello'; descending into 'simple.foo'
      // must not attempt "Hello"["foo"] and throw a TypeError.
      expect(kl.translate('simple.foo'), 'simple.foo');
    });
  });

  group('textDirection', () {
    test('falls back to ltr without _config, even in strict mode', () async {
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        throwOnMissingTranslation: true,
        loader: TestLoader({'simple': 'Hello'}),
      );
      await kl.load();
      expect(kl.textDirection, TextDirection.ltr);
    });

    test('reads rtl from _config', () async {
      final kl = KLocalizations(
        locale: const Locale('ar'),
        defaultLocale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        loader: TestLoader({
          '_config': {'textDirection': 'rtl'},
        }),
      );
      await kl.load();
      expect(kl.textDirection, TextDirection.rtl);
    });
  });

  group('setLocaleAndReload', () {
    test('loads new strings before notifying, and notifies once', () async {
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('es')],
        loader: _PerLocaleLoader({
          const Locale('en'): {'greeting': 'Hello'},
          const Locale('es'): {'greeting': 'Hola'},
        }),
      );
      await kl.load();
      expect(kl.translate('greeting'), 'Hello');

      var notifications = 0;
      String? stringsAtNotify;
      kl.addListener(() {
        notifications++;
        stringsAtNotify = kl.translate('greeting');
      });

      await kl.setLocaleAndReload(const Locale('es'));

      expect(kl.locale, const Locale('es'));
      expect(kl.translate('greeting'), 'Hola');
      expect(notifications, 1);
      // The listener must observe the already-loaded new strings, not the old.
      expect(stringsAtNotify, 'Hola');
    });
  });

  group('translatePlural', () {
    late KLocalizations kl;
    setUp(() async {
      kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        loader: TestLoader({
          'items': {'one': '{{count}} item', 'other': '{{count}} items'},
        }),
      );
      await kl.load();
    });

    test('picks one vs other and auto-binds count', () {
      expect(kl.translatePlural('items', 1), '1 item');
      expect(kl.translatePlural('items', 5), '5 items');
      expect(kl.translatePlural('items', 0), '0 items');
    });

    test('falls back to key on a missing plural node', () {
      expect(kl.translatePlural('missing', 2), 'missing');
    });
  });

  group('translateSelect', () {
    test('selects by choice with other fallback', () async {
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        loader: TestLoader({
          'invited': {'male': 'He invited you', 'female': 'She invited you', 'other': 'They invited you'},
        }),
      );
      await kl.load();
      expect(kl.translateSelect('invited', 'female'), 'She invited you');
      expect(kl.translateSelect('invited', 'nonbinary'), 'They invited you');
    });
  });

  group('fallbackToDefaultLocale', () {
    test('per-key fallback to default when current locale lacks the key', () async {
      final kl = KLocalizations(
        locale: const Locale('es'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('es')],
        fallbackToDefaultLocale: true,
        loader: _PerLocaleLoader({
          const Locale('en'): {'a': 'A-en', 'b': 'B-en'},
          const Locale('es'): {'a': 'A-es'}, // 'b' only in default
        }),
      );
      await kl.load();
      expect(kl.translate('a'), 'A-es');
      expect(kl.translate('b'), 'B-en'); // fell back to default
    });

    test('off by default: missing key returns the key', () async {
      final kl = KLocalizations(
        locale: const Locale('es'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('es')],
        loader: _PerLocaleLoader({
          const Locale('en'): {'b': 'B-en'},
          const Locale('es'): {'a': 'A-es'},
        }),
      );
      await kl.load();
      expect(kl.translate('b'), 'b');
    });
  });

  group('missing-key hook', () {
    test('records missingKeys and invokes onMissingTranslation', () async {
      final seen = <String>[];
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        onMissingTranslation: (key, locale) => seen.add(key),
        loader: TestLoader({'a': 'A'}),
      );
      await kl.load();
      kl.translate('a');
      kl.translate('nope');
      expect(seen, ['nope']);
      expect(kl.missingKeys, contains('nope'));
      expect(kl.missingKeys, isNot(contains('a')));
    });
  });

  group('formatting', () {
    test('formatNumber/formatCurrency use the current locale', () async {
      final kl = KLocalizations(
        locale: const Locale('en', 'US'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        loader: TestLoader({}),
      );
      await kl.load();
      expect(kl.formatNumber(1234.5), '1,234.5');
      expect(kl.formatCurrency(1234.5, symbol: '\$'), '\$1,234.50');
    });
  });

  group('configuredTextDirection', () {
    test('is null when _config is absent, ltr fallback via textDirection', () async {
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        loader: TestLoader({'simple': 'Hello'}),
      );
      await kl.load();
      expect(kl.configuredTextDirection, isNull);
      expect(kl.textDirection, TextDirection.ltr);
    });
  });

  group('load', () {
    test('falls back to defaultLocale when the current locale fails', () async {
      final kl = KLocalizations(
        locale: const Locale('xx'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('xx')],
        loader: _PerLocaleLoader({
          const Locale('en'): {'greeting': 'Hello'},
          // 'xx' intentionally absent -> loader throws for it.
        }),
      );
      await kl.load();
      expect(kl.translate('greeting'), 'Hello');
    });

    test('a superseded slow load does not overwrite a newer one', () async {
      final loader = _ControllableLoader();
      final kl = KLocalizations(
        locale: const Locale('en'),
        defaultLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('es')],
        loader: loader,
      );

      // Start a slow load for en, then a fast load for es that completes first.
      kl.setLocale(const Locale('en'), silent: true);
      final slow = kl.load();
      kl.setLocale(const Locale('es'), silent: true);
      final fast = kl.load();

      loader.complete(const Locale('es'), {'greeting': 'Hola'});
      expect(await fast, isTrue);
      loader.complete(const Locale('en'), {'greeting': 'Hello'});
      expect(await slow, isFalse); // superseded

      expect(kl.translate('greeting'), 'Hola');
    });
  });
}

class _PerLocaleLoader extends KLocalizationsLoader {
  final Map<Locale, Map<String, dynamic>> byLocale;
  _PerLocaleLoader(this.byLocale);

  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) async {
    final data = byLocale[locale];
    if (data == null) throw StateError('no data for $locale');
    return data;
  }
}

/// A loader whose per-locale futures complete only when [complete] is called,
/// so a test can force out-of-order completion.
class _ControllableLoader extends KLocalizationsLoader {
  final Map<Locale, Completer<Map<String, dynamic>>> _pending = {};

  @override
  Future<Map<String, dynamic>> loadMapForLocale(Locale locale) {
    final completer = Completer<Map<String, dynamic>>();
    _pending[locale] = completer;
    return completer.future;
  }

  void complete(Locale locale, Map<String, dynamic> data) {
    _pending.remove(locale)!.complete(data);
  }
}
