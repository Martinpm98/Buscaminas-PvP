import 'package:buscaminas_pvp/app/app_services.dart';
import 'package:buscaminas_pvp/core/models/game_mode.dart';
import 'package:buscaminas_pvp/main.dart';
import 'package:buscaminas_pvp/ui/screens/classic_game_screen.dart';
import 'package:buscaminas_pvp/ui/screens/flags_game_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('HomeScreen displays all 3 game modes and Achievements without scrolling',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final services = AppServices.create();
    await services.prefs.init();

    await tester.pumpWidget(BuscaminasPvpApp(services: services));
    await tester.pumpAndSettle();

    expect(find.text('Buscaminas PvP'), findsOneWidget);
    expect(find.text('PvP Flags'), findsOneWidget);
    expect(find.text('PvP Clásico'), findsOneWidget);
    expect(find.text('Solitario'), findsOneWidget);
    expect(find.text('Logros'), findsOneWidget);

    // Verificar que Logros sea visible directamente en pantalla sin hacer scroll
    final logrosRect = tester.getRect(find.text('Logros'));
    expect(logrosRect.bottom, lessThanOrEqualTo(740.0));

    // Entrar a Solitario debe abrir automáticamente el diálogo de reglas
    await tester.tap(find.text('Solitario'));
    await tester.pumpAndSettle();

    expect(find.text('Reglas · Solitario'), findsOneWidget);
    expect(find.text('No volver a mostrar'), findsOneWidget);
  });

  testWidgets('Solo and PvP Flags boards render with zero overflow on narrow phones',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      GameMode.solo.rulesKey: true,
      GameMode.pvpFlags.rulesKey: true,
    });
    final services = AppServices.create();
    await services.prefs.init();

    await tester.pumpWidget(
      MaterialApp(
        home: ClassicGameScreen(
          services: services,
          mode: GameMode.solo,
          boardSize: BoardSize.small,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: FlagsGameScreen(
          services: services,
          opponent: MatchOpponent.ai,
          aiDifficulty: AiDifficulty.medium,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
