/// Roles supported inside a DwaBox household.
enum UserRole {
  admin('admin', 'Administrateur', 'Gère le foyer, les médicaments et les droits'),
  member('member', 'Membre', 'Consulte le foyer et enregistre ses prises'),
  viewer('viewer', 'Lecteur', 'Consulte le foyer sans rien modifier');

  const UserRole(this.storageKey, this.labelFr, this.descriptionFr);

  final String storageKey;
  final String labelFr;
  final String descriptionFr;

  bool get isAdmin => this == UserRole.admin;

  /// Inventory, schedules, family members and settings are admin-only.
  bool get canManageHousehold => this == UserRole.admin;

  /// Admins and members may record or undo a dose.
  bool get canLogDoses => this != UserRole.viewer;

  static UserRole fromStorage(Object? value) {
    return UserRole.values.firstWhere(
      (role) => role.storageKey == value,
      orElse: () => UserRole.viewer,
    );
  }
}

/// The signed-in person and the household they belong to.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.householdId,
    required this.householdName,
    required this.joinCode,
    required this.role,
  });

  final String uid;
  final String email;
  final String displayName;
  final String householdId;
  final String householdName;
  final String joinCode;
  final UserRole role;

  bool get canManageHousehold => role.canManageHousehold;
  bool get canLogDoses => role.canLogDoses;

  UserProfile copyWith({
    String? displayName,
    String? householdName,
    String? joinCode,
    UserRole? role,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      householdId: householdId,
      householdName: householdName ?? this.householdName,
      joinCode: joinCode ?? this.joinCode,
      role: role ?? this.role,
    );
  }
}

/// A row of the household member management screen.
class HouseholdMember {
  const HouseholdMember({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.role,
    this.joinedAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final UserRole role;
  final DateTime? joinedAt;
}

/// A user-facing authentication failure with a French message.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
