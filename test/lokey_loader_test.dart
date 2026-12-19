import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lokey/src/lokey_loader.dart';

/// A bundle of the named files, each holding its own name under `file`.
class _Files extends CachingAssetBundle {
  _Files(this.names);

  final List<String> names;

  @override
  Future<ByteData> load(String key) async {
    final String name = key.split('/').last;
    if (!names.contains(name)) {
      throw FlutterError('Unable to load asset: "$key".');
    }
    final Uint8List bytes = utf8.encode(json.encode({'file': name}));
    return ByteData.sublistView(bytes);
  }
}

Future<Object?> _fileFor(Locale locale, List<String> files) async {
  final loader = LokeyLoaderJson(assetPath: 'assets/t', bundle: _Files(files));
  return (await loader.loadMapForLocale(locale))['file'];
}

void main() {
  test('a loader without state can be const', () {
    const LokeyLoader loader = LokeyLoaderJson(assetPath: 'assets/t');
    expect(loader, isA<LokeyLoader>());
  });

  test('the file names of a locale run from most to least specific', () {
    expect(
      LokeyLoaderJson.fileNamesFor(
        const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      ),
      ['zh_Hant_TW', 'zh_Hant', 'zh_TW', 'zh'],
    );
    expect(LokeyLoaderJson.fileNamesFor(const Locale('pt', 'BR')), [
      'pt_BR',
      'pt',
    ]);
    expect(LokeyLoaderJson.fileNamesFor(const Locale('de')), ['de']);
  });

  test('two locales on one language code each get their own file', () async {
    const files = ['pt.json', 'pt_BR.json', 'zh.json', 'zh_Hant.json'];
    expect(await _fileFor(const Locale('pt', 'BR'), files), 'pt_BR.json');
    expect(await _fileFor(const Locale('pt', 'PT'), files), 'pt.json');
    expect(
      await _fileFor(
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        files,
      ),
      'zh_Hant.json',
    );
    expect(await _fileFor(const Locale('zh', 'CN'), files), 'zh.json');
  });

  test('a locale with a country still finds the language file alone', () async {
    expect(await _fileFor(const Locale('en', 'US'), ['en.json']), 'en.json');
  });

  test('a locale with no file at all fails as it did', () {
    expect(
      () => _fileFor(const Locale('xx', 'YY'), ['en.json']),
      throwsA(isA<FlutterError>()),
    );
  });
}
