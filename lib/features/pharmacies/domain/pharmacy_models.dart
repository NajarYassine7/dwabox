class Pharmacy {
  const Pharmacy({
    required this.id,
    required this.name,
    required this.neighborhood,
    required this.phone,
    required this.address,
    required this.guardPeriod,
    required this.updatedAt,
    required this.isSample,
  });

  final int id;
  final String name;
  final String neighborhood;
  final String phone;
  final String address;
  final String guardPeriod;
  final DateTime updatedAt;
  final bool isSample;
}

class PharmacyDraft {
  const PharmacyDraft({
    required this.name,
    required this.neighborhood,
    required this.phone,
    required this.address,
    required this.guardPeriod,
    this.isSample = false,
  });

  final String name;
  final String neighborhood;
  final String phone;
  final String address;
  final String guardPeriod;
  final bool isSample;
}

class PharmacyImportException implements Exception {
  const PharmacyImportException(this.message);

  final String message;

  @override
  String toString() => message;
}
