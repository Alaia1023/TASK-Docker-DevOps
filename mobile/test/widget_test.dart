import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:task_app/api.dart';
import 'package:task_app/app_state.dart';
import 'package:task_app/main.dart';

void main() {
  for (final width in [360.0, 800.0, 1440.0]) {
    testWidgets('Login and registration stay usable at width $width', (
      tester,
    ) async {
      final state = AppState(
        api: ApiClient(
          client: MockClient(
            (_) async => throw StateError('No network expected'),
          ),
        ),
      );
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(value: state, child: const TaskApp()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final register = find.text('Nouveau ici ? Créer un compte');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Créer mon compte'), findsWidgets);
      state.dispose();
    });
  }
  testWidgets('Welcome validates malformed email before any API request', (
    tester,
  ) async {
    var calls = 0;
    final state = AppState(
      api: ApiClient(
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      ),
    );
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const TaskApp()),
    );
    expect(find.text('TASK.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Saisir une adresse e-mail valide.'), findsOneWidget);
    expect(calls, 0);
    state.dispose();
  });
  testWidgets('Login does not expose demonstration accounts or credentials', (
    tester,
  ) async {
    final state = AppState(
      api: ApiClient(
        client: MockClient(
          (_) async => throw StateError('No network expected'),
        ),
      ),
    );
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const TaskApp()),
    );
    expect(
      find.textContaining(
        RegExp(
          r'd\u00e9monstration|TaskDemo2026|@task\.test',
          caseSensitive: false,
        ),
      ),
      findsNothing,
    );
    expect(find.text('Client'), findsNothing);
    expect(find.text('Travailleur'), findsNothing);
    expect(find.text('Mod\u00e9ration'), findsNothing);
    for (final field in tester.widgetList<TextFormField>(
      find.byType(TextFormField),
    )) {
      expect(field.controller!.text, isEmpty);
    }
    expect(state.loggedIn, isFalse);
    state.dispose();
  });
}
