import 'package:flutter/widgets.dart';
import 'package:lokey/src/lokey.dart';

class LokeyDelegate extends LocalizationsDelegate<Lokey> {
  Lokey localizations;
  LokeyDelegate(this.localizations);

  @override
  Future<Lokey> load(Locale locale) async {
    // Silent: this runs inside Flutter's Localizations resolution (during
    // build), so notifying listeners here would be a notify-during-build.
    await localizations.setLocaleAndReload(locale, silent: true);
    return localizations;
  }

  @override
  bool isSupported(Locale locale) {
    return localizations.supportedLocaleNames.contains(locale.languageCode);
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<Lokey> old) =>
      false;
}
