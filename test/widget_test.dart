import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:predict/app/providers.dart';
import 'package:predict/features/dashboard/presentation/dashboard_screen.dart';
import 'package:predict/shared/data/mock_weather_repository.dart';

void main() {
  testWidgets('Dashboard renders sensor sections in mock mode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherRepositoryProvider.overrideWithValue(
            MockWeatherRepository(prefs: prefs),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Data Sensor'), findsOneWidget);
    expect(find.text('Insight Cuaca'), findsOneWidget);
    expect(find.text('3 Hari ke Depan'), findsOneWidget);
    expect(find.text('Prakiraan per Jam'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
