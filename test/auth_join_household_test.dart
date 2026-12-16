import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/auth/domain/auth_repository.dart';

/// Regression coverage for the "join an existing foyer" registration path.
///
/// The production bug was a pre-membership read of `households/{hid}` inside
/// `_joinHouseholdFor`: the security rules only let members read that document,
/// so every newcomer got `permission-denied`. The tests below lock down the
/// three things that made it possible:
///
/// 1. the join path must not read the household document,
/// 2. the rules must keep allowing a viewer self-join by code,
/// 3. the registration contract must keep producing the right roles.
///
/// A Firestore emulator test would be stronger, but this environment has no
/// Firebase CLI and no Java runtime, so the rules are asserted statically and
/// the end-to-end semantics are exercised through a rules-simulating fake.
const _repositoryPath = 'lib/features/auth/data/firebase_auth_repository.dart';
const _rulesPath = 'firestore.rules';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: '$path is missing');
  return file.readAsStringSync();
}

String _collapse(String source) => source.replaceAll(RegExp(r'\s+'), ' ');

/// Returns the brace-delimited block introduced by [header].
///
/// The header itself may contain braces (`match /households/{hid} {`), so the
/// block opening brace is taken from the end of the header line.
String _block(String source, String header) {
  final start = source.indexOf(header);
  expect(start, isNot(-1), reason: 'Missing block: $header');
  final lineEnd = source.indexOf('\n', start);
  final open = source.lastIndexOf('{', lineEnd == -1 ? source.length : lineEnd);
  expect(open, isNot(-1), reason: 'Missing opening brace for: $header');
  var depth = 0;
  final buffer = StringBuffer();
  for (var index = open; index < source.length; index++) {
    final char = source[index];
    if (char == '{') depth++;
    if (char == '}') depth--;
    buffer.write(char);
    if (depth == 0) break;
  }
  return _collapse(buffer.toString());
}

/// Extracts a method body, stopping at the next `@override` annotation.
String _methodBody(String source, String signature) {
  final start = source.indexOf(signature);
  expect(start, isNot(-1), reason: 'Missing method: $signature');
  final end = source.indexOf('\n  @override', start);
  final body = end == -1
      ? source.substring(start)
      : source.substring(start, end);
  return _collapse(body);
}

/// Minimal `AuthRepository` that mirrors what the Firestore rules allow:
/// a creator bootstraps an admin household, a newcomer joins by code as a
/// viewer, and an unknown code fails before anything is written.
class _RulesSimulatingAuthRepository implements AuthRepository {
  _RulesSimulatingAuthRepository() {
    _members['foyer-existant'] = {'admin-uid': UserRole.admin};
  }

  final Map<String, String> _codes = {'ABC123': 'foyer-existant'};
  final Map<String, Map<String, UserRole>> _members = {};
  final Map<String, String> _profileHousehold = {};
  final Map<String, String> _householdCodes = {'foyer-existant': 'ABC123'};

  @override
  Stream<UserProfile?> authStateChanges() => const Stream.empty();

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure('Connexion non prise en charge.');
  }

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
    String? joinCode,
  }) async {
    final uid = 'uid-${email.trim()}';
    final code = joinCode?.trim().toUpperCase();

    if (code != null && code.isNotEmpty) {
      final householdId = _codes[code];
      if (householdId == null) {
        throw const AuthFailure(
          'Code de foyer introuvable. VÃ©rifiez le code.',
        );
      }
      // The fix removes the pre-membership read; the rules only allow the
      // membership write, so no household document is fetched here.
      _members.putIfAbsent(householdId, () => {})[uid] = UserRole.viewer;
      _profileHousehold[uid] = householdId;
      return _profileFor(uid, displayName, householdId);
    }

    _members[uid] = {uid: UserRole.admin};
    _profileHousehold[uid] = uid;
    _householdCodes[uid] = 'CODE${uid.hashCode.abs() % 1000}';
    return _profileFor(uid, displayName, uid);
  }

  UserProfile _profileFor(String uid, String displayName, String householdId) {
    return UserProfile(
      uid: uid,
      email: uid.replaceFirst('uid-', ''),
      displayName: displayName,
      householdId: householdId,
      householdName: 'Foyer',
      joinCode: _householdCodes[householdId] ?? '',
      role: _members[householdId]![uid]!,
    );
  }

  UserRole? roleOf(String householdId, String uid) =>
      _members[householdId]?[uid];

  @override
  Future<void> signOut() async {}

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<UserProfile?> refreshProfile() async => null;

  @override
  Future<void> joinHousehold(String joinCode) async {}

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      const Stream.empty();

  @override
  Future<void> updateMemberRole({
    required String householdId,
    required String memberUid,
    required UserRole role,
  }) async {
    _members[householdId]?[memberUid] = role;
  }

  @override
  Future<void> leaveHousehold() async {}
}

void main() {
  group('join by code does not pre-read the household document', () {
    test('_joinHouseholdFor resolves the code then writes the membership', () {
      final body = _methodBody(
        _read(_repositoryPath),
        'Future<void> _joinHouseholdFor(',
      );

      expect(body, contains("collection('householdCodes')"));
      expect(body, contains("collection('members')"));
      expect(body, contains("'role': UserRole.viewer.storageKey"));
      expect(body, contains("'householdId': householdId"));
    });

    test('_joinHouseholdFor never reads households/{hid}', () {
      final body = _methodBody(
        _read(_repositoryPath),
        'Future<void> _joinHouseholdFor(',
      );

      // This is the read that triggered `permission-denied`; the pattern
      // tolerates any line wrapping around the `.doc(...)` / `.get()` calls.
      expect(
        body,
        isNot(
          matches(
            RegExp(r'_households\s*\.\s*doc\(\s*householdId\s*\)\s*\.\s*get\('),
          ),
        ),
      );
      expect(body, isNot(contains('householdDoc')));
      expect(body, isNot(contains('Ce foyer n')));
    });

    test('register still delegates the join and signs out on failure', () {
      final body = _methodBody(
        _read(_repositoryPath),
        'Future<UserProfile> register(',
      );

      expect(body, contains('_joinHouseholdFor(refreshed, joinCode.trim())'));
      expect(body, contains('await _auth.signOut();'));
    });
  });

  group('Firestore rules keep the code-based self-join open', () {
    late String rules;

    setUp(() => rules = _read(_rulesPath));

    test('households/{hid} stays member-only', () {
      final block = _block(rules, 'match /households/{hid} {');
      expect(block, contains('allow read: if isMember(hid);'));
      expect(block, contains('allow delete: if false;'));
    });

    test('a newcomer may create their own viewer membership', () {
      final block = _block(rules, 'match /members/{memberId} {');
      expect(block, contains('memberId == uid()'));
      expect(block, contains("request.resource.data.role == 'viewer'"));
      expect(
        block,
        contains('request.resource.data.email == request.auth.token.email'),
      );
    });

    test('the creator keeps the admin role on a fresh household', () {
      final block = _block(rules, 'match /members/{memberId} {');
      expect(block, contains("request.resource.data.role == 'admin'"));
      expect(block, contains('.data.createdBy == uid()'));
    });

    test('household codes are readable one by one by signed-in users', () {
      final block = _block(rules, 'match /householdCodes/{code} {');
      expect(block, contains('allow get: if signedIn();'));
      expect(block, contains('allow list: if false;'));
    });
  });

  group('registration contract', () {
    late _RulesSimulatingAuthRepository auth;

    setUp(() => auth = _RulesSimulatingAuthRepository());

    test('joining an existing foyer creates a viewer in that foyer', () async {
      final profile = await auth.register(
        email: 'nadia@dwabox.test',
        password: 'secret123',
        displayName: 'Nadia',
        joinCode: 'abc123',
      );

      expect(profile.role, UserRole.viewer);
      expect(profile.householdId, 'foyer-existant');
      expect(
        auth.roleOf('foyer-existant', 'uid-nadia@dwabox.test'),
        UserRole.viewer,
      );
    });

    test('the existing administrator keeps the admin role', () async {
      await auth.register(
        email: 'nadia@dwabox.test',
        password: 'secret123',
        displayName: 'Nadia',
        joinCode: 'ABC123',
      );

      expect(auth.roleOf('foyer-existant', 'admin-uid'), UserRole.admin);
    });

    test('an invalid code fails without creating a membership', () async {
      await expectLater(
        auth.register(
          email: 'nadia@dwabox.test',
          password: 'secret123',
          displayName: 'Nadia',
          joinCode: 'ZZZZZZ',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (error) => error.message,
            'message',
            'Code de foyer introuvable. VÃ©rifiez le code.',
          ),
        ),
      );

      expect(auth.roleOf('foyer-existant', 'uid-nadia@dwabox.test'), isNull);
    });

    test(
      'registering without a code still bootstraps an admin foyer',
      () async {
        final profile = await auth.register(
          email: 'yassine@dwabox.test',
          password: 'secret123',
          displayName: 'Yassine',
        );

        expect(profile.role, UserRole.admin);
        expect(profile.householdId, profile.uid);
        expect(auth.roleOf(profile.householdId, profile.uid), UserRole.admin);
      },
    );
  });
}
