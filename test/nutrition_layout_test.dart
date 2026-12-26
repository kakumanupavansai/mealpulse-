import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mealpulse/core/services/notification_service.dart';
import 'package:mealpulse/core/services/storage_service.dart';
import 'package:mealpulse/core/utils/date_utils.dart';
import 'package:mealpulse/models/models.dart';
import 'package:mealpulse/providers/service_providers.dart';
import 'package:mealpulse/screens/home/home_screen.dart';

class _Storage implements StorageService {
  final String today = MealDateUtils.toIso(MealDateUtils.today);
  UserSettings settings = UserSettings.defaults();

  DailyMenu get _menu => DailyMenu(date: today, meals: [
        for (final type in MealType.values)
          Meal.create(type: type, date: today, items: const [
            FoodItem(id: 'a', name: 'Pav Bhaji'),
            FoodItem(id: 'b', name: 'White Rice'),
            FoodItem(id: 'c', name: 'Chicken Curry', category: 'Non-Veg'),
          ]),
      ]);

  @override
  Future<DailyMenu?> getDailyMenu(String date) async =>
      date == today ? _menu : null;
  @override
  Future<List<DailyMenu>> getAllDailyMenus() async => [_menu];
  @override
  Future<UserSettings> getSettings() async => settings;
  @override
  Future<void> saveSettings(UserSettings value) async => settings = value;
  @override
  Future<DateTime?> getLastImportDate() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications implements NotificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  // The default test font draws every letter as a wide square, which makes
  // everything overflow. Roboto is close to what a phone shows.
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final fonts = '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    final bytes = File('$fonts/Roboto-Medium.ttf').readAsBytesSync();
    for (final family in [
      'Roboto',
      'Poppins',
      for (final weight in ['regular', '500', '600', '700', '800'])
        'Poppins_$weight',
    ]) {
      await (FontLoader(family)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
  });

  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('nutrition fits at $width wide, text x$scale', (tester) async {
        tester.view.physicalSize = Size(width, 5000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(_Storage()),
            notificationServiceProvider.overrideWithValue(_Notifications()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const HomeScreen(),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        expect(find.text('Calories'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
