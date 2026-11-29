import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:task_app/api.dart';
import 'package:task_app/app_state.dart';
import 'package:task_app/screens/dashboard.dart';

void main() {
  testWidgets(
    'Dashboard counts only real active states and unread notifications',
    (tester) async {
      final requested = <Uri>[];
      final api = ApiClient(
        client: MockClient((request) async {
          requested.add(request.url);
          final payload = switch (request.url.path) {
            '/api/tasks' => [
              {
                'id': 1,
                'title': 'Mission ouverte',
                'status': 'open',
                'category': 'Cours',
                'location': 'Paris',
                'budget': 30,
              },
              {
                'id': 2,
                'title': 'Mission attribuée',
                'status': 'assigned',
                'category': 'Maison',
                'location': 'Lyon',
                'budget': 50,
              },
              {
                'id': 3,
                'title': 'Mission active',
                'status': 'in_progress',
                'category': 'Maison',
                'location': 'Lyon',
                'budget': 60,
              },
              {
                'id': 4,
                'title': 'Mission évaluée',
                'status': 'reviewed',
                'category': 'Maison',
                'location': 'Lyon',
                'budget': 60,
              },
            ],
            '/api/notifications' => [
              {
                'id': 1,
                'title': 'Nouvelle offre',
                'read_at': null,
                'body': 'Un message de test',
              },
              {
                'id': 2,
                'title': 'Déjà consultée',
                'read_at': '2026-01-01T12:00:00Z',
                'body': 'Un message de test',
              },
            ],
            _ => [],
          };
          return http.Response(
            jsonEncode({'data': payload}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final state = AppState(api: api)
        ..user = {'id': 1, 'name': 'Camille Exemple', 'is_worker': false};
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: MaterialApp(
            home: Scaffold(body: DashboardScreen(onNavigate: (_) {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard-stat-Missions en cours')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard-stat-Missions terminées')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard-stat-Notifications')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        requested
            .singleWhere((u) => u.path == '/api/tasks')
            .queryParameters['mine'],
        '1',
      );
      expect(find.text('Mission active'), findsOneWidget);
      expect(tester.takeException(), isNull);
      state.dispose();
    },
  );

  testWidgets(
    'An overview network failure offers retry instead of invented counters',
    (tester) async {
      final state = AppState(
        api: ApiClient(
          client: MockClient(
            (_) async =>
                http.Response('{"message":"Serveur indisponible"}', 503),
          ),
        ),
      )..user = {'id': 1, 'name': 'Camille Exemple'};
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: MaterialApp(
            home: Scaffold(body: DashboardScreen(onNavigate: (_) {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chargement impossible'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard-stat-Missions en cours')),
        findsNothing,
      );
      state.dispose();
    },
  );
}
