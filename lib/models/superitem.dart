import 'package:flutter/widgets.dart';
import '../l10n/app_localizations.dart';

class SubitemDef {
  final String fieldKey;
  final String name;
  final String fieldType;
  final String unit;

  SubitemDef({
    required this.fieldKey,
    required this.name,
    required this.fieldType,
    this.unit = '',
  });

  factory SubitemDef.fromJson(Map<String, dynamic> json) {
    return SubitemDef(
      fieldKey: json['field_key']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      fieldType: json['field_type']?.toString() ?? 'text',
      unit: json['unit']?.toString() ?? '',
    );
  }

  bool get isSelect => fieldType == 'select';
  bool get isBoolean => fieldType == 'boolean';
  bool get isYear => fieldType == 'year' || fieldType == 'year_month';
  bool get isYearMonth => fieldType == 'year_month';
  bool get isDate => fieldType == 'date';
  bool get isNumber => fieldType == 'number';
  bool get isUrl => fieldType == 'url';

  String localizedName(BuildContext context) {
    if (fieldKey.isEmpty) return name;
    final trKey = 'subitem.$fieldKey';
    if (AppLocalizations.rawKeysEnabled) return trKey;
    final trVal = context.tr(trKey);
    return (trVal != trKey && trVal.isNotEmpty) ? trVal : name;
  }

  List<String> get unitsList {
    if (unit.isEmpty) return const [];
    if (unit.contains(',')) {
      return unit.split(',').map((u) => u.trim()).where((u) => u.isNotEmpty).toList();
    }
    return [unit.trim()];
  }

  List<String> get optionsList {
    if (unit.isEmpty) return const [];
    return unit.split(',').map((u) => u.trim()).where((u) => u.isNotEmpty).toList();
  }

  String localizedOption(BuildContext context, String option) {
    if (option.isEmpty) return '';
    final trKey = 'subitem.$fieldKey.option.$option';
    if (AppLocalizations.rawKeysEnabled) return trKey;
    final trVal = context.tr(trKey);
    if (trVal != trKey && trVal.isNotEmpty) return trVal;
    if (option.length == 1) return option.toUpperCase();
    return option[0].toUpperCase() + option.substring(1);
  }
}

class Superitem {
  final int id;
  final String slug;
  final String name;
  final String icon;
  final int itemCount;
  final Map<String, String> translations;
  final List<SubitemDef> subitems;

  Superitem({
    required this.id,
    required this.slug,
    required this.name,
    required this.icon,
    this.itemCount = 0,
    this.translations = const {},
    this.subitems = const [],
  });

  factory Superitem.fromJson(Map<String, dynamic> json) {
    var rawSubs = json['subitems'];
    List<SubitemDef> subList = [];
    if (rawSubs is List) {
      subList = rawSubs.map((s) => SubitemDef.fromJson(s as Map<String, dynamic>)).toList();
    }

    Map<String, String> trMap = {};
    if (json['translations'] is Map) {
      (json['translations'] as Map).forEach((k, v) {
        if (v != null) trMap[k.toString()] = v.toString();
      });
    }

    final cnt = json['item_count'] is int
        ? json['item_count'] as int
        : 0;

    return Superitem(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      slug: json['slug'] ?? '',
      name: json['name'] ?? '',
      icon: json['icon'] ?? '📁',
      itemCount: cnt,
      translations: trMap,
      subitems: subList,
    );
  }

  String localizedName(BuildContext context) {
    if (slug.isEmpty || slug == 'all') {
      if (AppLocalizations.rawKeysEnabled) return 'upload.all_my';
      final allTr = context.tr('upload.all_my');
      return (allTr != 'upload.all_my' && allTr.isNotEmpty) ? allTr : 'All';
    }
    // 1. Try AppLocalizations with 'superitem.<slug>'
    final sKey = 'superitem.$slug';
    if (AppLocalizations.rawKeysEnabled) return sKey;
    final sVal = context.tr(sKey);
    if (sVal != sKey && sVal.isNotEmpty) {
      return sVal;
    }
    // 2. Try translations map from backend for active locale
    try {
      final lang = Localizations.localeOf(context).languageCode;
      if (translations.containsKey(lang) && translations[lang]!.isNotEmpty) {
        return translations[lang]!;
      }
    } catch (_) {}
    // 4. Fallback to API / raw name
    return name;
  }
}
