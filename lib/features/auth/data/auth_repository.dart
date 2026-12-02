import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/app_exception.dart';
import '../domain/user.dart';

class AuthSession {
  const AuthSession({
    required this.user,
    required this.token,
    this.isGuest = false,
  });

  final User user;
  final String token;
  final bool isGuest;
}

abstract class AuthRepository {
  Future<AuthSession?> restore();

  Future<AuthSession> login(String email, String password);

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  });

  Future<AuthSession> continueAsGuest();

  Future<void> logout();

  Future<User> updateProfile(User user, {required String name});

  Future<String> requestOtp(String email, {required String purpose});

  Future<bool> verifyOtp(String email, String code);

  Future<void> resetPassword({required String email, required String password});
}

class MockAuthRepository implements AuthRepository {
  MockAuthRepository({
    required SharedPreferences prefs,
    FlutterSecureStorage? storage,
  }) : _prefs = prefs,
       _storage = storage ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _storage;

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';
  static const String _guestKey = 'guest_mode';
  static const String demoOtp = '123456';

  @override
  Future<AuthSession?> restore() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token != null && token.isNotEmpty) {
        final raw = _prefs.getString(_userKey);
        if (raw != null) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            return AuthSession(user: User.fromJson(decoded), token: token);
          }
        }
      }
    } catch (_) {
      // Secure storage may be unavailable on some platforms (e.g. desktop).
    }
    if (_prefs.getBool(_guestKey) ?? false) {
      return const AuthSession(
        user: User(id: 'guest', name: 'Tamu', email: '-', role: 'guest'),
        token: '',
        isGuest: true,
      );
    }
    return null;
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (password.length < 8) {
      throw const AppException(
        'INVALID_CREDENTIALS',
        'Password minimal 8 karakter.',
      );
    }
    final role = email.toLowerCase() == 'admin@cuacaku.id' ? 'admin' : 'user';
    final name = email
        .split('@')
        .first
        .replaceAll('.', ' ')
        .split(' ')
        .map((e) => e.isEmpty ? e : '${e[0].toUpperCase()}${e.substring(1)}')
        .join(' ');
    final user = User(
      id: 'USR-${email.hashCode.abs()}',
      name: name.isEmpty ? 'Pengguna' : name,
      email: email,
      role: role,
    );
    return _persist(user);
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final user = User(
      id: 'USR-${email.hashCode.abs()}',
      name: name,
      email: email,
    );
    return _persist(user);
  }

  Future<AuthSession> _persist(User user) async {
    final token = 'mock-token-${DateTime.now().millisecondsSinceEpoch}';
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Ignore secure storage errors in demo mode.
    }
    await _prefs.setString(_userKey, jsonEncode(user.toJson()));
    await _prefs.setBool(_guestKey, false);
    return AuthSession(user: user, token: token);
  }

  @override
  Future<AuthSession> continueAsGuest() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await _prefs.setBool(_guestKey, true);
    return const AuthSession(
      user: User(id: 'guest', name: 'Tamu', email: '-', role: 'guest'),
      token: '',
      isGuest: true,
    );
  }

  @override
  Future<void> logout() async {
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {
      // Ignore.
    }
    await _prefs.remove(_userKey);
    await _prefs.setBool(_guestKey, false);
  }

  @override
  Future<User> updateProfile(User user, {required String name}) async {
    final updated = user.copyWith(name: name);
    await _prefs.setString(_userKey, jsonEncode(updated.toJson()));
    return updated;
  }

  @override
  Future<String> requestOtp(String email, {required String purpose}) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return demoOtp;
  }

  @override
  Future<bool> verifyOtp(String email, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return code.trim() == demoOtp;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (password.length < 8) {
      throw const AppException(
        'WEAK_PASSWORD',
        'Password baru minimal 8 karakter.',
      );
    }
  }
}
