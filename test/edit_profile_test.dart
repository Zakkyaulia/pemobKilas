import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pemob_kilas/screens/profile/data/user_profile_repository.dart';
import 'package:pemob_kilas/services/auth_session_service.dart';
import 'package:pemob_kilas/services/user_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore implements SecureTokenStore {
  final Map<String, String> _data = {};
  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
  @override
  Future<void> delete(String key) async => _data.remove(key);
}

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AuthSessionService.setTokenStoreForTesting(_MemoryStore());
    await AuthSessionService.saveSession(identifier: 'z@x.id', token: 'jwt');
  });
  tearDown(() => AuthSessionService.setTokenStoreForTesting(null));

  test('simpan profil: PATCH ke server lalu data server dipakai & disimpan', () async {
    late http.Request sent;
    final client = MockClient((request) async {
      sent = request;
      return _json({
        'success': true,
        'data': {
          'user_id': '',
          'email': 'z@x.id',
          'username': 'zakky_2',
          'nama': 'Zakky Baru',
          'bio': null,
          'foto_profil': 'https://res.cloudinary.com/demo/a.jpg',
        },
      }, 200);
    });
    final photo = File('${Directory.systemTemp.path}/kilas_avatar_test.png')
      ..writeAsBytesSync([1, 2, 3]);
    addTearDown(() => photo.deleteSync());

    final repository = UserProfileRepository.instance;
    await repository.updateProfile(
      nama: 'Zakky Baru',
      bio: '',
      photoPath: photo.path,
      client: client,
    );

    expect(sent.method, 'PATCH');
    expect(sent.url.path, '/api/users/me');
    expect(sent.headers['Authorization'], 'Bearer jwt');
    final body = latin1.decode(sent.bodyBytes);
    expect(body, contains('name="nama"'));
    expect(body, contains('name="bio"'));
    expect(body, isNot(contains('name="username"')));
    expect(body, contains('name="foto_profil"; filename="avatar.png"'));
    expect(body.toLowerCase(), contains('content-type: image/png'));

    expect(repository.profile.username, 'zakky_2');
    expect(repository.profile.fotoProfil, startsWith('https://'));
    expect((await AuthSessionService.getSavedUser())?['nama'], 'Zakky Baru');
  });

  test('gagal: pesan server diteruskan dan profil lama tetap', () async {
    final repository = UserProfileRepository.instance;
    final before = repository.profile.nama;
    final client = MockClient(
      (_) async => _json({
        'success': false,
        'error': {'message': 'Username sudah digunakan oleh pengguna lain'},
      }, 409),
    );

    await expectLater(
      repository.updateProfile(nama: 'X', username: 'dipakai', client: client),
      throwsA(
        isA<UserApiException>().having(
          (e) => e.message,
          'message',
          'Username sudah digunakan oleh pengguna lain',
        ),
      ),
    );
    expect(repository.profile.nama, before);
  });
}
