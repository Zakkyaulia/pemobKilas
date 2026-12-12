/// Pembungkus hasil operasi asinkron/sinkron yang eksplisit (Arsitektur Skalabel).
///
/// Menggantikan pelemparan exception tak terduga dengan tipe tertutup (`sealed`)
/// agar pemanggil wajib menangani cabang sukses ([Ok]) dan gagal ([Error]).
sealed class Result<T> {
  const Result();

  const factory Result.ok(T value) = Ok<T>;
  const factory Result.error(Exception error) = Error<T>;
}

/// Hasil operasi yang berhasil membawa nilai bertipe [T].
final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;

  @override
  String toString() => 'Result<$T>.ok($value)';
}

/// Hasil operasi yang gagal membawa [Exception] penyebab kegagalan.
final class Error<T> extends Result<T> {
  const Error(this.error);

  final Exception error;

  @override
  String toString() => 'Result<$T>.error($error)';
}
