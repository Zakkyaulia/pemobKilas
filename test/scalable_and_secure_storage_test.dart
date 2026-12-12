import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pemob_kilas/screens/profile/view_models/qr_scan_view_model.dart';
import 'package:pemob_kilas/services/auth_session_service.dart';
import 'package:pemob_kilas/utils/command.dart';
import 'package:pemob_kilas/utils/result.dart';

class _InMemorySecureStore implements SecureTokenStore {
  final Map<String, String> data = {};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async {
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}

void main() {
  group('AuthSessionService - flutter_secure_storage (Local Storage)', () {
    late _InMemorySecureStore secureStore;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore = _InMemorySecureStore();
      AuthSessionService.setTokenStoreForTesting(secureStore);
    });

    tearDown(() {
      AuthSessionService.setTokenStoreForTesting(null);
    });

    test(
      'menyimpan JWT di secure storage, menjaga auto-login, dan tidak menyimpan plain text di SharedPreferences',
      () async {
        await AuthSessionService.saveSession(
          identifier: 'zakky@student.unand.ac.id',
          token: 'jwt-rahasia-123',
          userData: {'user_id': 'u-1', 'nama': 'Zakky'},
        );

        final prefs = await SharedPreferences.getInstance();
        expect(await AuthSessionService.isLoggedIn(), isTrue);
        expect(await AuthSessionService.getToken(), 'jwt-rahasia-123');
        expect(secureStore.data['kilas_auth_token'], 'jwt-rahasia-123');
        // Pastikan tidak tersisa di SharedPreferences (plain text).
        expect(prefs.getString('kilas_auth_token'), isNull);
      },
    );

    test(
      'otomatis memigrasikan token legacy dari SharedPreferences ke secure storage',
      () async {
        SharedPreferences.setMockInitialValues({
          'kilas_is_logged_in': true,
          'kilas_auth_token': 'jwt-lama-456',
        });

        final token = await AuthSessionService.getToken();
        final prefs = await SharedPreferences.getInstance();

        expect(token, 'jwt-lama-456');
        expect(secureStore.data['kilas_auth_token'], 'jwt-lama-456');
        expect(prefs.getString('kilas_auth_token'), isNull);
      },
    );

    test('clearSession menghapus token dari secure storage dan sesi lokal', () async {
      await AuthSessionService.saveSession(
        identifier: 'zakky@student.unand.ac.id',
        token: 'jwt-rahasia-789',
      );
      await AuthSessionService.clearSession();

      expect(await AuthSessionService.isLoggedIn(), isFalse);
      expect(await AuthSessionService.getToken(), isNull);
      expect(secureStore.data.containsKey('kilas_auth_token'), isFalse);
    });
  });

  group('Result<T> & Command (Arsitektur Skalabel)', () {
    test('Result<T> mendukung exhaustive switch untuk Ok dan Error', () {
      const Result<int> ok = Result.ok(42);
      final Result<int> err = Result.error(Exception('gagal'));

      final okMsg = switch (ok) {
        Ok(:final value) => 'ok:$value',
        Error(:final error) => 'err:$error',
      };
      final errMsg = switch (err) {
        Ok(:final value) => 'ok:$value',
        Error(:final error) => 'err:$error',
      };

      expect(okMsg, 'ok:42');
      expect(errMsg, contains('gagal'));
    });

    test('Command0 memblokir double-tap selama aksi masih running', () async {
      final completer = Completer<Result<String>>();
      var calls = 0;
      final cmd = Command0<String>(() {
        calls++;
        return completer.future;
      });
      addTearDown(cmd.dispose);

      final first = cmd.execute();
      final second = cmd.execute(); // harus diabaikan saat running

      expect(cmd.running, isTrue);
      expect(calls, 1);

      completer.complete(const Result.ok('selesai'));
      await Future.wait([first, second]);

      expect(cmd.running, isFalse);
      expect(cmd.completed, isTrue);
      expect(cmd.error, isFalse);
      expect((cmd.result as Ok<String>).value, 'selesai');

      cmd.clearResult();
      expect(cmd.result, isNull);
    });

    test('Command1 menangkap exception sebagai Result.error', () async {
      final cmd = Command1<String, String>((arg) async {
        throw Exception('input tidak valid: $arg');
      });
      addTearDown(cmd.dispose);

      await cmd.execute('abc');

      expect(cmd.running, isFalse);
      expect(cmd.error, isTrue);
      expect(cmd.completed, isFalse);
      expect(cmd.result, isA<Error<String>>());
    });

    test('QrScanViewModel.scanTextCommand memproses QR via Command1', () async {
      final vm = QrScanViewModel(readImage: (_) async => const []);
      addTearDown(vm.dispose);

      await vm.scanTextCommand.execute('https://google.com');

      expect(vm.scanTextCommand.error, isTrue);
      expect(vm.result?.status, QrScanStatus.notKilasQr);
    });
  });
}
