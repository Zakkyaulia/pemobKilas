import 'package:flutter/foundation.dart';

import 'result.dart';

typedef CommandAction0<T> = Future<Result<T>> Function();
typedef CommandAction1<T, A> = Future<Result<T>> Function(A);

abstract class Command<T> extends ChangeNotifier {
  bool _running = false;
  bool _disposed = false;
  Result<T>? _result;

  bool get running => _running;

  bool get error => _result is Error<T>;

  bool get completed => _result is Ok<T>;

  Result<T>? get result => _result;

  void clearResult() {
    _result = null;
    _safeNotify();
  }

  Future<void> _execute(CommandAction0<T> action) async {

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

final class Command0<T> extends Command<T> {
  Command0(this._action);

  final CommandAction0<T> _action;

  Future<void> execute() => _execute(_action);
}

final class Command1<T, A> extends Command<T> {
  Command1(this._action);

  final CommandAction1<T, A> _action;

  Future<void> execute(A argument) => _execute(() => _action(argument));
}
