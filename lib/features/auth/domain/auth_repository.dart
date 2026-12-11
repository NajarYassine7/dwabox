import 'auth_models.dart';

/// Authentication and household/role management contract.
abstract interface class AuthRepository {
  /// Emits the current profile, or null when signed out.
  Stream<UserProfile?> authStateChanges();

  Future<UserProfile> signIn({
    required String email,
    required String password,
  });

  /// Creates the account, then either bootstraps a new household (creator
  /// becomes administrator) or joins an existing one with [joinCode].
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
    String? joinCode,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);

  /// Re-reads the household and role from Firestore (used after a role change).
  Future<UserProfile?> refreshProfile();

  Future<void> joinHousehold(String joinCode);

  Stream<List<HouseholdMember>> watchMembers(String householdId);

  Future<void> updateMemberRole({
    required String householdId,
    required String memberUid,
    required UserRole role,
  });

  Future<void> leaveHousehold();
}
