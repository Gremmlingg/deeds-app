import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deeds_app/models/item.dart';
import 'package:deeds_app/widgets/item_card.dart';
import 'package:deeds_app/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload('en');
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ItemCard renders Mini Cooper on My Items with 3 lines description and 3 lines subitems', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2.0;

    final subitems = [
      ItemSubitem(fieldKey: 'brand', name: 'Brand', fieldType: 'text', value: 'Mini', unit: ''),
      ItemSubitem(fieldKey: 'model', name: 'Model', fieldType: 'text', value: 'Cooper', unit: ''),
      ItemSubitem(fieldKey: 'cylinder', name: 'Cylinder', fieldType: 'number', value: '4', unit: 'Cylinder'),
      ItemSubitem(fieldKey: 'displacement', name: 'Displacement', fieldType: 'number', value: '1400', unit: 'ccm'),
      ItemSubitem(fieldKey: 'power', name: 'Power', fieldType: 'number', value: '150', unit: 'kW'),
      ItemSubitem(fieldKey: 'powertrain', name: 'Powertrain', fieldType: 'select', value: 'cardan', unit: 'chain'),
      ItemSubitem(fieldKey: 'transmission', name: 'Transmission', fieldType: 'number', value: '6', unit: 'Gear'),
      ItemSubitem(fieldKey: 'mileage', name: 'Mileage', fieldType: 'number', value: '78000', unit: 'km'),
      ItemSubitem(fieldKey: 'buildyear', name: 'Build Year', fieldType: 'year_month', value: '2020', unit: ''),
      ItemSubitem(fieldKey: 'color', name: 'Color', fieldType: 'select', value: 'black', unit: 'black'),
    ];

    final miniCooper = Item(
      id: 11153,
      userId: 3,
      authorNickname: 'Lenker',
      authorAvatarUrl: '',
      title: 'Mini Cooper',
      description: 'Dieser Mini Cooper ist ein Garagenauto. Er wurde nur bei Schönwetter gefahren und hat keine Dellen oder Kratzer. Die Innenausstattung ist wie neu.',
      superitem: 'motorbike',
      superitemLabel: 'Motorbike',
      superitemIcon: '🏍️',
      subitems: subitems,
      isPublished: true,
      coverImageUrl: '',
      thumbnailUrl: '',
      imageCount: 1,
      canEdit: false,
      inWatchlist: false,
      createdAt: '2026-11-04 00:46:38',
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: SizedBox(
            width: 178,
            height: 283,
            child: ItemCard(
              item: miniCooper,
              mine: true,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mini Cooper'), findsOneWidget);
    expect(find.text('Mini'), findsOneWidget);
    expect(find.text('Cooper'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('…'), findsOneWidget);
  });

  testWidgets('ItemCard renders Mini Cooper on Home with author Lenker and 3 lines subitems', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2.0;

    final subitems = [
      ItemSubitem(fieldKey: 'brand', name: 'Brand', fieldType: 'text', value: 'Mini', unit: ''),
      ItemSubitem(fieldKey: 'model', name: 'Model', fieldType: 'text', value: 'Cooper', unit: ''),
      ItemSubitem(fieldKey: 'cylinder', name: 'Cylinder', fieldType: 'number', value: '4', unit: 'Cylinder'),
      ItemSubitem(fieldKey: 'displacement', name: 'Displacement', fieldType: 'number', value: '1400', unit: 'ccm'),
      ItemSubitem(fieldKey: 'power', name: 'Power', fieldType: 'number', value: '150', unit: 'kW'),
      ItemSubitem(fieldKey: 'powertrain', name: 'Powertrain', fieldType: 'select', value: 'cardan', unit: 'chain'),
      ItemSubitem(fieldKey: 'transmission', name: 'Transmission', fieldType: 'number', value: '6', unit: 'Gear'),
      ItemSubitem(fieldKey: 'mileage', name: 'Mileage', fieldType: 'number', value: '78000', unit: 'km'),
      ItemSubitem(fieldKey: 'buildyear', name: 'Build Year', fieldType: 'year_month', value: '2020', unit: ''),
      ItemSubitem(fieldKey: 'color', name: 'Color', fieldType: 'select', value: 'black', unit: 'black'),
    ];

    final miniCooper = Item(
      id: 11153,
      userId: 3,
      authorNickname: 'Lenker',
      authorAvatarUrl: '',
      title: 'Mini Cooper',
      description: 'Dieser Mini Cooper ist ein Garagenauto. Er wurde nur bei Schönwetter gefahren und hat keine Dellen oder Kratzer. Die Innenausstattung ist wie neu.',
      superitem: 'motorbike',
      superitemLabel: 'Motorbike',
      superitemIcon: '🏍️',
      subitems: subitems,
      isPublished: true,
      coverImageUrl: '',
      thumbnailUrl: '',
      imageCount: 1,
      canEdit: false,
      inWatchlist: false,
      createdAt: '2026-11-04 00:46:38',
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: SizedBox(
            width: 178,
            height: 283,
            child: ItemCard(
              item: miniCooper,
              mine: null, // Home screen does not pass mine
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mini Cooper'), findsOneWidget);
    expect(find.text('Lenker'), findsOneWidget);
    expect(find.text('Mini'), findsOneWidget);
    expect(find.text('Cooper'), findsOneWidget);
    expect(find.text('…'), findsOneWidget);
  });
}
