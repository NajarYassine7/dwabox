import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/db/app_database.dart';
import '../../../core/ids.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Firebase implementation of [AuthRepository].
///
/// Firestore is the source of truth for identities, households and roles.
/// A lightweight snapshot is cached in the local Drift database so a known
/// user can still open the app when the network is unavailable.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(
    this._auth,
    this._firestore,
    this._local,
  );

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final AppDatabase _local;

  static const _kProfileUid = 'profile_uid';
  static const _kProfileEmail = 'profile_email';
  static const _kProfileName = 'profile_name';
  static const _kProfileHouseholdId = 'profile_household_id';
  static const _kProfileHouseholdName = 'profile_household_name';
  static const _kProfileRole = 'profile_role';
  static const _kProfileJoinCode = 'profile_join_code';

  /// Deduplicates concurrent profile loads triggered by the auth stream and
  /// by [signIn] / [register].
  final Map<String, Future<UserProfile>> _pendingProfiles = {};

  /// Set while a registration is in flight so the auth-state listener waits
  /// instead of bootstrapping a household before the join code is applied.
  Completer<void>? _registering;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _households =>
      _firestore.collection('households');

  @override
  Stream<UserProfile?> authStateChanges() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      return _loadProfile(user);
    });
  }

  Future<UserProfile> _loadProfile(User user) {
    final pending = _pendingProfiles[user.uid];
    if (pending != null) return pending;
    final future = _loadProfileInternal(user);
    _pendingProfiles[user.uid] = future;
    unawaited(future.whenComplete(() => _pendingProfiles.remove(user.uid)));
    return future;
  }

  Future<UserProfile> _loadProfileInternal(User user) async {
    final registering = _registering;
    if (registering != null) await registering.future;
    try {
      final userDoc = await _users.doc(user.uid).get();
      final householdId = userDoc.data()?['householdId'] as String?;
      if (householdId == null || householdId.isEmpty) {
        return await _bootstrapHousehold(user);
      }

      final householdRef = _households.doc(householdId);
      final householdDoc = await householdRef.get();
      if (!householdDoc.exists) {
        return await _bootstrapHousehold(user);
      }
      final household = householdDoc.data() ?? const <String, dynamic>{};

      final memberRef = householdRef.collection('members').doc(user.uid);
      var memberDoc = await memberRef.get();
      if (!memberDoc.exists) {
        // Self-heal a missing membership document as a read-only member.
        await memberRef.set({
          'displayName': _displayNameOf(user),
          'email': user.email ?? '',
          'role': UserRole.viewer.storageKey,
          'joinedAt': FieldValue.serverTimestamp(),
        });
        memberDoc = await memberRef.get();
      }
      final member = memberDoc.data() ?? const <String, dynamic>{};

      final profile = UserProfile(
        uid: user.uid,
        email: (member['email'] as String?) ?? user.email ?? '',
        displayName: (member['displayName'] as String?) ??
            (user.displayName?.trim().isNotEmpty ?? false
                ? user.displayName!.trim()
                : 'Utilisateur'),
        householdId: householdId,
        householdName: (household['name'] as String?) ?? 'Mon foyer',
        joinCode: (household['joinCode'] as String?) ?? '',
        role: UserRole.fromStorage(member['role']),
      );
      await _cacheProfile(profile);
      return profile;
    } on FirebaseException catch (error) {
      final cached = await _readCachedProfile(user.uid);
      if (cached != null) return cached;
      if (error.code == 'permission-denied') {
        throw const AuthFailure(
          'Vous n’avez pas les droits nécessaires pour accéder à ce foyer.',
        );
      }
      throw AuthFailure(_messageForError(error));
    } on AuthFailure {
      rethrow;
    } catch (_) {
      final cached = await _readCachedProfile(user.uid);
      if (cached != null) return cached;
      throw const AuthFailure(
        'Impossible de charger votre profil. Vérifiez votre connexion.',
      );
    }
  }

  Future<UserProfile> _bootstrapHousehold(User user) async {
    final householdId = user.uid;
    final displayName = _displayNameOf(user);
    final now = FieldValue.serverTimestamp();
    var joinCode = newJoinCode();

    final householdRef = _households.doc(householdId);
    await householdRef.set({
      'name': 'Foyer de $displayName',
      'joinCode': joinCode,
      'createdBy': user.uid,
      'createdAt': now,
      'updatedAt': now,
    });

    await householdRef.collection('members').doc(user.uid).set({
      'displayName': displayName,
      'email': user.email ?? '',
      'role': UserRole.admin.storageKey,
      'joinedAt': now,
    });

    // The code document lets a new member resolve a code to a household
    // without being able to list every household.
    final codeRef = _firestore.collection('householdCodes').doc(joinCode);
    final codeDoc = await codeRef.get();
    if (codeDoc.exists) {
      joinCode = newJoinCode();
      await householdRef.update({
        'joinCode': joinCode,
        'updatedAt': now,
      });
    }
    await _firestore.collection('householdCodes').doc(joinCode).set({
      'householdId': householdId,
      'createdAt': now,
    });

    await _users.doc(user.uid).set({
      'displayName': displayName,
      'email': user.email ?? '',
      'householdId': householdId,
      'updatedAt': now,
    }, SetOptions(merge: true));

    final profile = UserProfile(
      uid: user.uid,
      email: user.email ?? '',
      displayName: displayName,
      householdId: householdId,
      householdName: 'Foyer de $displayName',
      joinCode: joinCode,
      role: UserRole.admin,
    );
    await _cacheProfile(profile);
    return profile;
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Connexion impossible. Réessayez.');
      }
      return await _loadProfile(user);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForError(error));
    }
  }

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
    String? joinCode,
  }) async {
    final gate = Completer<void>();
    _registering = gate;
    User? refreshed;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Inscription impossible. Réessayez.');
      }
      final trimmedName = displayName.trim();
      if (trimmedName.isNotEmpty) {
        await user.updateDisplayName(trimmedName);
        await user.reload();
      }
      refreshed = _auth.currentUser ?? user;

      if (joinCode != null && joinCode.trim().isNotEmpty) {
        // The auth-state listener is waiting on [gate] so it cannot bootstrap
        // a brand-new household before the join code is applied.
        try {
          await _joinHouseholdFor(refreshed, joinCode.trim());
        } catch (_) {
          // Do not leave the visitor signed in to a half-created account when
          // the household code is wrong or the rules reject the join.
          await _auth.signOut();
          rethrow;
        }
      }
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForError(error));
    } finally {
      if (!gate.isCompleted) gate.complete();
      if (identical(_registering, gate)) _registering = null;
    }
    return _loadProfile(refreshed);
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForError(error));
    }
  }

  @override
  Future<UserProfile?> refreshProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    _pendingProfiles.remove(user.uid);
    return _loadProfile(user);
  }

  @override
  Future<void> joinHousehold(String joinCode) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Connectez-vous avant de rejoindre un foyer.');
    }
    await _joinHouseholdFor(user, joinCode);
    await refreshProfile();
  }

  Future<void> _joinHouseholdFor(User user, String joinCode) async {
    final normalized = joinCode.trim().toUpperCase();
    try {
      final codeDoc = await _firestore
          .collection('householdCodes')
          .doc(normalized)
          .get();
      final householdId = codeDoc.data()?['householdId'] as String?;
      if (!codeDoc.exists || householdId == null) {
        throw const AuthFailure('Code de foyer introuvable. Vérifiez le code.');
      }
      // The code document is the authoritative code -> household mapping, and
      // `households/{hid}` is only readable by existing members, so a newcomer
      // cannot (and must not) read it before the membership below exists.
      await _households
          .doc(householdId)
          .collection('members')
          .doc(user.uid)
          .set({
        'displayName': _displayNameOf(user),
        'email': user.email ?? '',
        'role': UserRole.viewer.storageKey,
        'joinedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _users.doc(user.uid).set({
        'displayName': _displayNameOf(user),
        'email': user.email ?? '',
        'householdId': householdId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const AuthFailure(
          'Impossible de rejoindre ce foyer. Demandez au responsable de vous '
          'ajouter.',
        );
      }
      throw AuthFailure(_messageForError(error));
    }
  }

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) {
    return _households
        .doc(householdId)
        .collection('members')
        .snapshots()
        .map((snapshot) {
      final members = snapshot.docs.map((doc) {
        final data = doc.data();
        return HouseholdMember(
          uid: doc.id,
          displayName: (data['displayName'] as String?) ?? 'Membre',
          email: (data['email'] as String?) ?? '',
          role: UserRole.fromStorage(data['role']),
          joinedAt: (data['joinedAt'] as Timestamp?)?.toDate(),
        );
      }).toList()
        ..sort((a, b) {
          if (a.role != b.role) {
            return a.role.index.compareTo(b.role.index);
          }
          return a.displayName.toLowerCase().compareTo(
                b.displayName.toLowerCase(),
              );
        });
      return members;
    });
  }

  @override
  Future<void> updateMemberRole({
    required String householdId,
    required String memberUid,
    required UserRole role,
  }) async {
    try {
      await _households
          .doc(householdId)
          .collection('members')
          .doc(memberUid)
          .update({'role': role.storageKey});
      if (_auth.currentUser?.uid == memberUid) {
        await refreshProfile();
      }
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const AuthFailure(
          'Seul un administrateur peut modifier les droits.',
        );
      }
      throw AuthFailure(_messageForError(error));
    }
  }

  @override
  Future<void> leaveHousehold() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final profile = await _readCachedProfile(user.uid);
    if (profile == null) return;
    await _households
        .doc(profile.householdId)
        .collection('members')
        .doc(user.uid)
        .delete();
    await _users.doc(user.uid).update({
      'householdId': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _clearCachedProfile();
  }

  String _displayNameOf(User user) {
    final name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user.email ?? '';
    final prefix = email.split('@').first;
    return prefix.isEmpty ? 'Utilisateur' : prefix;
  }

  // -------------------------------------------------------------------------
  // Local profile cache
  // -------------------------------------------------------------------------

  Future<void> _cacheProfile(UserProfile profile) async {
    await _local.transaction(() async {
      await _put(_kProfileUid, profile.uid);
      await _put(_kProfileEmail, profile.email);
      await _put(_kProfileName, profile.displayName);
      await _put(_kProfileHouseholdId, profile.householdId);
      await _put(_kProfileHouseholdName, profile.householdName);
      await _put(_kProfileRole, profile.role.storageKey);
      await _put(_kProfileJoinCode, profile.joinCode);
    });
  }

  Future<UserProfile?> _readCachedProfile(String uid) async {
    final rows = await _local.select(_local.appSettingsTable).get();
    final map = {for (final row in rows) row.key: row.value};
    if (map[_kProfileUid] != uid) return null;
    final householdId = map[_kProfileHouseholdId];
    if (householdId == null || householdId.isEmpty) return null;
    return UserProfile(
      uid: uid,
      email: map[_kProfileEmail] ?? '',
      displayName: map[_kProfileName] ?? 'Utilisateur',
      householdId: householdId,
      householdName: map[_kProfileHouseholdName] ?? 'Mon foyer',
      joinCode: map[_kProfileJoinCode] ?? '',
      role: UserRole.fromStorage(map[_kProfileRole]),
    );
  }

  Future<void> _clearCachedProfile() async {
    const keys = [
      _kProfileUid,
      _kProfileEmail,
      _kProfileName,
      _kProfileHouseholdId,
      _kProfileHouseholdName,
      _kProfileRole,
      _kProfileJoinCode,
    ];
    await _local.transaction(() async {
      for (final key in keys) {
        await (_local.delete(_local.appSettingsTable)
              ..where((row) => row.key.equals(key)))
            .go();
      }
    });
  }

  Future<void> _put(String key, String value) {
    return _local.into(_local.appSettingsTable).insertOnConflictUpdate(
          AppSettingsTableCompanion.insert(key: key, value: value),
        );
  }

  String _messageForError(FirebaseException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Adresse e-mail invalide.';
      case 'user-disabled':
        return 'Ce compte a été désactivé.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-mail ou mot de passe incorrect.';
      case 'email-already-in-use':
        return 'Un compte existe déjà avec cette adresse e-mail.';
      case 'weak-password':
        return 'Le mot de passe doit contenir au moins 6 caractères.';
      case 'operation-not-allowed':
        return 'La connexion par e-mail n’est pas activée dans Firebase.';
      case 'too-many-requests':
        return 'Trop de tentatives. Réessayez dans quelques minutes.';
      case 'network-request-failed':
        return 'Connexion au réseau impossible. Vérifiez votre connexion.';
      case 'requires-recent-login':
        return 'Reconnectez-vous pour effectuer cette action.';
      case 'permission-denied':
        return 'Accès refusé par les règles de sécurité.';
      default:
        return 'Une erreur est survenue (${error.code}). Réessayez.';
    }
  }
}
