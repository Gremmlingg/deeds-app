import 'package:flutter/widgets.dart';

class CountryOption {
  final String code;
  final String name;
  final String? nameDe;
  final String flag;

  const CountryOption({
    required this.code,
    required this.name,
    this.nameDe,
    required this.flag,
  });

  factory CountryOption.fromJson(Map<String, dynamic> json) {
    return CountryOption(
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      nameDe: json['name_de'] as String?,
      flag: json['flag'] as String? ?? '',
    );
  }

  String localizedName(BuildContext context) {
    final locale = Localizations.localeOf(context);
    if (locale.languageCode == 'de' && nameDe != null && nameDe!.isNotEmpty) {
      return nameDe!;
    }
    return name;
  }

  // Master catalog with Austria (deeds.at primary) at the top
  static const List<CountryOption> all = [
    CountryOption(code: 'AT', name: 'Austria', nameDe: 'Österreich', flag: '🇦🇹'),
    CountryOption(code: 'DE', name: 'Germany', nameDe: 'Deutschland', flag: '🇩🇪'),
    CountryOption(code: 'CH', name: 'Switzerland', nameDe: 'Schweiz', flag: '🇨🇭'),
    CountryOption(code: 'IT', name: 'Italy', nameDe: 'Italien', flag: '🇮🇹'),
    CountryOption(code: 'SI', name: 'Slovenia', nameDe: 'Slowenien', flag: '🇸🇮'),
    CountryOption(code: 'HU', name: 'Hungary', nameDe: 'Ungarn', flag: '🇭🇺'),
    CountryOption(code: 'CZ', name: 'Czech Republic', nameDe: 'Tschechien', flag: '🇨🇿'),
    CountryOption(code: 'SK', name: 'Slovakia', nameDe: 'Slowakei', flag: '🇸🇰'),
    CountryOption(code: 'LI', name: 'Liechtenstein', nameDe: 'Liechtenstein', flag: '🇱🇮'),
    CountryOption(code: 'HR', name: 'Croatia', nameDe: 'Kroatien', flag: '🇭🇷'),
    CountryOption(code: 'BA', name: 'Bosnia and Herzegovina', nameDe: 'Bosnien und Herzegowina', flag: '🇧🇦'),
    CountryOption(code: 'PL', name: 'Poland', nameDe: 'Polen', flag: '🇵🇱'),
    CountryOption(code: 'FR', name: 'France', nameDe: 'Frankreich', flag: '🇫🇷'),
    CountryOption(code: 'ES', name: 'Spain', nameDe: 'Spanien', flag: '🇪🇸'),
    CountryOption(code: 'PT', name: 'Portugal', nameDe: 'Portugal', flag: '🇵🇹'),
    CountryOption(code: 'NL', name: 'Netherlands', nameDe: 'Niederlande', flag: '🇳🇱'),
    CountryOption(code: 'BE', name: 'Belgium', nameDe: 'Belgien', flag: '🇧🇪'),
    CountryOption(code: 'GB', name: 'United Kingdom', nameDe: 'Großbritannien', flag: '🇬🇧'),
    CountryOption(code: 'IE', name: 'Ireland', nameDe: 'Irland', flag: '🇮🇪'),
    CountryOption(code: 'US', name: 'United States', nameDe: 'Vereinigte Staaten', flag: '🇺🇸'),
    CountryOption(code: 'SE', name: 'Sweden', nameDe: 'Schweden', flag: '🇸🇪'),
    CountryOption(code: 'NO', name: 'Norway', nameDe: 'Norwegen', flag: '🇳🇴'),
    CountryOption(code: 'FI', name: 'Finland', nameDe: 'Finnland', flag: '🇫🇮'),
    CountryOption(code: 'DK', name: 'Denmark', nameDe: 'Dänemark', flag: '🇩🇰'),
    CountryOption(code: 'RO', name: 'Romania', nameDe: 'Rumänien', flag: '🇷🇴'),
    CountryOption(code: 'BG', name: 'Bulgaria', nameDe: 'Bulgarien', flag: '🇧🇬'),
    CountryOption(code: 'GR', name: 'Greece', nameDe: 'Griechenland', flag: '🇬🇷'),
    CountryOption(code: 'TR', name: 'Turkey', nameDe: 'Türkei', flag: '🇹🇷'),
    CountryOption(code: 'UA', name: 'Ukraine', nameDe: 'Ukraine', flag: '🇺🇦'),
    CountryOption(code: 'JP', name: 'Japan', nameDe: 'Japan', flag: '🇯🇵'),
    CountryOption(code: 'CN', name: 'China', nameDe: 'China', flag: '🇨🇳'),
    CountryOption(code: 'CA', name: 'Canada', nameDe: 'Kanada', flag: '🇨🇦'),
    CountryOption(code: 'AU', name: 'Australia', nameDe: 'Australien', flag: '🇦🇺'),
  ];

  static CountryOption? find(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final clean = input.trim();
    for (final c in all) {
      if (c.code.toUpperCase() == clean.toUpperCase() ||
          c.name.toLowerCase() == clean.toLowerCase() ||
          (c.nameDe != null && c.nameDe!.toLowerCase() == clean.toLowerCase())) {
        return c;
      }
    }
    return null;
  }
}
