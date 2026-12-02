import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/auth_repository.dart';
import '../domain/user.dart';

enum AuthStatus { unknown, unauthenticated, authenticated, guest }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isGuest = false,
  });

  final AuthStatus status;
  final User? user;
  final bool isGuest;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated || status == AuthStatus.guest;

  bool get isAdmin => user?.isAdmin ?? false;

  AuthState copyWith({AuthStatus? status, User? user, bool? isGuest}) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isGuest: isGuest ?? this.isGuest,
    );
  }
}

final authRepositoryProviderOverride = authRepositoryProvider;

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(ref.watch(authRepositoryProvider));
  },
);

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repository) : super(const AuthState());

  final AuthRepository _repository;

  Future<void> restore() async {
    final session = await _repository.restore();
    if (session == null) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }
    if (session.isGuest) {
      state = AuthState(
        status: AuthStatus.guest,
        user: session.user,
        isGuest: true,
      );
      return;
    }
    state = AuthState(
      status: AuthStatus.authenticated,
      user: session.user,
      isGuest: false,
    );
  }

  Future<void> login(String email, String password) async {
    final session = await _repository.login(email.trim(), password);
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final session = await _repository.register(
      name: name.trim(),
      email: email.trim(),
      password: password,
    );
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  Future<void> continueAsGuest() async {
    final session = await _repository.continueAsGuest();
    state = AuthState(
      status: AuthStatus.guest,
      user: session.user,
      isGuest: true,
    );
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> updateName(String name) async {
    final user = state.user;
    if (user == null) return;
    final updated = await _repository.updateProfile(user, name: name.trim());
    state = state.copyWith(user: updated);
  }

  Future<String> requestOtp(String email, {required String purpose}) {
    return _repository.requestOtp(email.trim(), purpose: purpose);
  }

  Future<bool> verifyOtp(String email, String code) {
    return _repository.verifyOtp(email.trim(), code);
  }

  Future<void> resetPassword({
    required String email,
    required String password,
  }) {
    return _repository.resetPassword(email: email.trim(), password: password);
  }
}
