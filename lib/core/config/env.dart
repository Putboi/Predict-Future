class Env {
  const Env._();

  /// Set true (`--dart-define=USE_MOCK=true`) untuk memakai data mock lokal.
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: false,
  );

  /// Default true: baca data sensor langsung dari Firebase Realtime Database.
  static const bool useFirebase = bool.fromEnvironment(
    'USE_FIREBASE',
    defaultValue: true,
  );

  static const String firebaseDbUrl = String.fromEnvironment(
    'FIREBASE_DB_URL',
    defaultValue:
        'https://esiot2026-bfdd2-default-rtdb.asia-southeast1.firebasedatabase.app',
  );

  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://example.com/api/v1',
  );
}
