import '../entities/user_profile.dart';

abstract interface class AuthRepository {
  Future<UserProfile?> restoreSession();

  Future<UserProfile> signIn(String name);

  Future<void> signOut();
}
