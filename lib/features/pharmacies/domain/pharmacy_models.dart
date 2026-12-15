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
    this.latitude,
    this.longitude,
  });

  final int id;
  final String name;
  final String neighborhood;
  final String phone;
  final String address;
  final String guardPeriod;
  final DateTime updatedAt;
  final bool isSample;
  final double? latitude;
  final double? longitude;

  bool get hasPosition => latitude != null && longitude != null;
}

class PharmacyDraft {
  const PharmacyDraft({
    required this.name,
    required this.neighborhood,
    required this.phone,
    required this.address,
    required this.guardPeriod,
    this.isSample = false,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String neighborhood;
  final String phone;
  final String address;
  final String guardPeriod;
  final bool isSample;
  final double? latitude;
  final double? longitude;
}

class PharmacyImportException implements Exception {
  const PharmacyImportException(this.message);

  final String message;

  @override
  String toString() => message;
}
