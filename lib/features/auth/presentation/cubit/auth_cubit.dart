import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';

enum AuthStatus { loading, signedOut, submitting, signedIn }

class AuthState {
  const AuthState({required this.status, this.profile, this.errorMessage});

  const AuthState.loading() : this(status: AuthStatus.loading);

  final AuthStatus status;
  final UserProfile? profile;
  final String? errorMessage;
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository) : super(const AuthState.loading());

  final AuthRepository _repository;

  Future<void> restoreSession() async {
    try {
      final profile = await _repository.restoreSession();
      emit(
        AuthState(
          status: profile == null ? AuthStatus.signedOut : AuthStatus.signedIn,
          profile: profile,
        ),
      );
    } catch (_) {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          errorMessage: 'Não foi possível recuperar seu perfil.',
        ),
      );
    }
  }

  Future<void> signIn(String name) async {
    final trimmed = name.trim();
    if (trimmed.length < 2) {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          errorMessage: 'Digite um nome com pelo menos 2 letras.',
        ),
      );
      return;
    }

    emit(const AuthState(status: AuthStatus.submitting));
    try {
      final profile = await _repository.signIn(trimmed);
      emit(AuthState(status: AuthStatus.signedIn, profile: profile));
    } catch (_) {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          errorMessage: 'Não foi possível salvar seu perfil. Tente novamente.',
        ),
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _repository.signOut();
    } finally {
      emit(const AuthState(status: AuthStatus.signedOut));
    }
  }
}
