import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_app/api.dart';
import 'package:task_app/app_state.dart';

void main() {
  test(
    'Authenticated requests encode JSON and keep token out of URL',
    () async {
      final api = ApiClient(
        baseUrl: 'http://localhost/api/',
        client: MockClient((request) async {
          expect(request.url.toString(), 'http://localhost/api/tasks');
          expect(request.headers['Authorization'], 'Bearer memory-token');
          expect(jsonDecode(request.body), {'title': 'Mission test'});
          return http.Response('{"data":{"id":42}}', 201);
        }),
      )..token = 'memory-token';
      expect(await api.post('/tasks', {'title': 'Mission test'}), {'id': 42});
      api.dispose();
    },
  );
  test('Validation details are exposed as readable errors', () async {
    final api = ApiClient(
      client: MockClient(
        (_) async => http.Response(
          '{"message":"Invalid","errors":{"email":["Adresse déjà utilisée."]}}',
          422,
        ),
      ),
    );
    await expectLater(
      api.post('/auth/register', {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', 'Adresse déjà utilisée.')
            .having((e) => e.status, 'status', 422),
      ),
    );
    api.dispose();
  });
  test('A non-JSON server error never becomes successful demo data', () async {
    final api = ApiClient(
      client: MockClient(
        (_) async => http.Response('<html>Unavailable</html>', 503),
      ),
    );
    await expectLater(api.get('/tasks'), throwsA(isA<ApiException>()));
    api.dispose();
  });
  test(
    'Logout clears local authentication even if network revocation fails',
    () async {
      final api = ApiClient(
        client: MockClient(
          (_) async => http.Response('{"message":"Unavailable"}', 503),
        ),
      )..token = 'session';
      final state = AppState(api: api)..user = {'id': 7, 'is_worker': true};
      await expectLater(state.logout(), throwsA(isA<ApiException>()));
      expect(state.user, isNull);
      expect(api.token, isNull);
      expect(state.workerMode, isFalse);
      state.dispose();
    },
  );
  test(
    'Worker mode can only activate after a server-confirmed worker profile',
    () {
      final state = AppState(
        api: ApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
        ),
      )..user = {'id': 8, 'is_worker': false};
      state.toggleMode();
      expect(state.workerMode, isFalse);
      state.setUser({'id': 8, 'is_worker': true});
      state.toggleMode();
      expect(state.workerMode, isTrue);
      state.dispose();
    },
  );
}
