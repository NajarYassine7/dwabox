import 'dart:math';

final Random _random = Random.secure();

const String _alphabet = '0123456789abcdefghijklmnopqrstuvwxyz';

/// Generates a collision-resistant identifier used as the Cloud Firestore
/// document id of a locally created entity.
///
/// The local SQLite rows keep their integer primary keys; [remoteId] is the
/// stable bridge between the offline cache and the cloud document.
String newRemoteId() {
  final buffer = StringBuffer();
  for (var i = 0; i < 20; i++) {
    buffer.write(_alphabet[_random.nextInt(_alphabet.length)]);
  }
  return buffer.toString();
}

/// Six-character code a household administrator can share to let another
/// person join the family group.
String newJoinCode() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final buffer = StringBuffer();
  for (var i = 0; i < 6; i++) {
    buffer.write(alphabet[_random.nextInt(alphabet.length)]);
  }
  return buffer.toString();
}
