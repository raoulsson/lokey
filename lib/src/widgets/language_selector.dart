import 'package:flutter/material.dart';
import 'package:lokey/lokey.dart';

class LanguageSelector extends StatelessWidget {
  final Locale locale;
  final List<Locale> supportedLocales;
  final ValueChanged<Locale?>? onChange;

  const LanguageSelector({
    super.key,
    required this.locale,
    required this.supportedLocales,
    this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    // DropdownButton asserts that `value` equals exactly one item. A
    // platform-resolved locale like Locale('en', 'US') is not == Locale('en'),
    // so resolve to the supported entry sharing the languageCode to avoid the
    // framework assertion when a country-variant locale is passed in.
    final selected = supportedLocales.firstWhere(
      (l) => l == locale,
      orElse:
          () => supportedLocales.firstWhere(
            (l) => l.languageCode == locale.languageCode,
            orElse: () => supportedLocales.first,
          ),
    );
    return DropdownButton<Locale>(
      value: selected,
      icon: const Icon(Icons.arrow_downward),
      iconSize: 24,
      elevation: 16,
      onChanged: onChange,
      items:
          supportedLocales.map<DropdownMenuItem<Locale>>((Locale locale) {
            return DropdownMenuItem(
              value: locale,
              child: LocalizedText('languages.${locale.languageCode}'),
            );
          }).toList(),
    );
  }
}
