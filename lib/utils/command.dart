import 'package:flutter/foundation.dart';

import 'result.dart';

typedef CommandAction0<T> = Future<Result<T>> Function();
typedef CommandAction1<T, A> = Future<Result<T>> Function(A);

/// Pola Command (Arsitektur Skalabel Flutter) untuk membungkus aksi asinkron
/// pada ViewModel.
///
/// Manfaat utama:
/// - Melacak status [running], [completed], dan [error] secara terstandar.
/// - Mencegah eksekusi ganda (anti-double-tap) selama aksi masih berjalan.
/// - Menyimpan [result] terakhir dalam bentuk [Result] (`Ok` / `Error`).
abstract class Command<T> extends ChangeNotifier {
  bool _running = false;
  bool _disposed = false;
  Result<T>? _result;

  /// `true` saat aksi sedang berjalan.
  bool get running => _running;

  /// `true` jika eksekusi terakhir berakhir dengan [Error].
  bool get error => _result is Error<T>;

  /// `true` jika eksekusi terakhir berakhir dengan [Ok].
  bool get completed => _result is Ok<T>;

  /// Hasil eksekusi terakhir (`null` sebelum dijalankan atau setelah dibersihkan).
  Result<T>? get result => _result;

  /// Menghapus hasil eksekusi terakhir.
  void clearResult() {
    _result = null;
    _safeNotify();
  }

  Future<void> _execute(CommandAction0<T> action) async {
    // Anti-double-tap: abaikan pemicuan baru selama aksi masih berjalan.
    if (_running) return;

    _running = true;
    _result = null;
    _safeNotify();

    try {
      _result = await action();
    } on Exception catch (e) {
      _result = Result.error(e);
    } finally {
      _running = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Command tanpa argumen (misalnya `refresh`, `locate`, `logout`).
final class Command0<T> extends Command<T> {
  Command0(this._action);

  final CommandAction0<T> _action;

  Future<void> execute() => _execute(_action);
}

/// Command dengan 1 argumen bertipe [A] (misalnya `scanText(raw)`).
final class Command1<T, A> extends Command<T> {
  Command1(this._action);

  final CommandAction1<T, A> _action;

  Future<void> execute(A argument) => _execute(() => _action(argument));
}
