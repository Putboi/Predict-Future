class AppException implements Exception {
  const AppException(this.code, this.message);

  final String code;
  final String message;

  factory AppException.network() => const AppException(
    'NETWORK_ERROR',
    'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
  );

  factory AppException.timeout() => const AppException(
    'TIMEOUT',
    'Permintaan memakan waktu terlalu lama. Silakan coba lagi.',
  );

  factory AppException.unauthorized() => const AppException(
    'UNAUTHORIZED',
    'Sesi Anda telah berakhir. Silakan masuk kembali.',
  );

  factory AppException.server([String? message]) => AppException(
    'SERVER_ERROR',
    message ?? 'Terjadi kesalahan pada server. Coba beberapa saat lagi.',
  );

  factory AppException.notFound(String message) =>
      AppException('NOT_FOUND', message);

  factory AppException.invalidResponse() => const AppException(
    'INVALID_RESPONSE',
    'Respons dari server tidak dapat dibaca.',
  );

  @override
  String toString() => 'AppException($code): $message';
}

String friendlyErrorMessage(Object error) {
  if (error is AppException) return error.message;
  return 'Terjadi kesalahan tidak terduga. Silakan coba lagi.';
}
