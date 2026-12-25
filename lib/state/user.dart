import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Loaded once in main(), so no screen ever sees a half-loaded user.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override in main()'));

class User {
  /// Secret. The server treats whoever holds it as this person.
  final String id;
  final String name, avatar;
  const User({required this.id, required this.name, required this.avatar});
  bool get isNew => name.isEmpty;
}

class UserNotifier extends Notifier<User> {
  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  User build() {
    var id = _prefs.getString('userId') ?? '';
    if (id.isEmpty) {
      id = const Uuid().v4();
      _prefs.setString('userId', id);
    }
    return User(id: id, name: _prefs.getString('username') ?? '', avatar: _prefs.getString('userAvatar') ?? '🎧');
  }

  void save({required String name, required String avatar}) {
    _prefs.setString('username', name);
    _prefs.setString('userAvatar', avatar);
    state = User(id: state.id, name: name, avatar: avatar);
  }
}

final userProvider = NotifierProvider<UserNotifier, User>(UserNotifier.new);
