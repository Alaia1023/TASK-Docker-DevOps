import 'package:material_ui/material_ui.dart';
import 'api.dart';

class AppState extends ChangeNotifier {
  final ApiClient api;
  Json? user;
  bool workerMode = false;
  bool dark = false;
  int revision = 0;
  AppState({ApiClient? api}) : api = api ?? ApiClient();
  bool get loggedIn => user != null;
  int get userId => number(user?['id']);
  bool get isWorker => user?['is_worker'] == true || user?['is_worker'] == 1;
  bool get isAdmin => user?['is_admin'] == true || user?['is_admin'] == 1;
  Future<void> login(String email, String password) async =>
      _authenticate('/auth/login', {'email': email, 'password': password});
  Future<void> register(Json payload) async =>
      _authenticate('/auth/register', payload);
  Future<void> _authenticate(String path, Json payload) async {
    final data = obj(await api.post(path, payload));
    api.token = data['token'] as String?;
    user = obj(data['user']);
    workerMode = false;
    dark = user?['theme'] == 'dark';
    notifyListeners();
  }

  Future<void> updateProfile(Json payload) async {
    user = obj(await api.patch('/me', payload));
    dark = user?['theme'] == 'dark';
    changed();
  }

  void setUser(Json value) {
    user = value;
    changed();
  }

  void toggleMode() {
    if (isWorker) {
      workerMode = !workerMode;
      notifyListeners();
    }
  }

  Future<void> toggleTheme() async {
    await updateProfile({'theme': dark ? 'light' : 'dark'});
  }

  void changed() {
    revision++;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } finally {
      api.token = null;
      user = null;
      workerMode = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }
}
