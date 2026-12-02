enum ExpiryStatus {
  valid,
  expiringSoon,
  expired,
}

class Medication {
  final String id;
  final String name;
  final String category;
  final int quantity;
  final DateTime expiryDate;

  const Medication({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.expiryDate,
  });

  ExpiryStatus expiryStatus({DateTime? now, int soonDays = 30}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);

    if (exp.isBefore(today)) {
      return ExpiryStatus.expired;
    }
    final limit = today.add(Duration(days: soonDays));
    if (!exp.isAfter(limit)) {
      return ExpiryStatus.expiringSoon;
    }
    return ExpiryStatus.valid;
  }

  Medication copyWith({
    String? id,
    String? name,
    String? category,
    int? quantity,
    DateTime? expiryDate,
  }) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      expiryDate: expiryDate ?? this.expiryDate,
    );
  }
}

class DoseSchedule {
  final String id;
  final String memberName;
  final String medicationName;
  final String moment; // Ex: Matin, Midi, Soir
  final String timeLabel; // Ex: 08:00
  final bool takenToday;

  const DoseSchedule({
    required this.id,
    required this.memberName,
    required this.medicationName,
    required this.moment,
    required this.timeLabel,
    this.takenToday = false,
  });

  DoseSchedule copyWith({
    String? id,
    String? memberName,
    String? medicationName,
    String? moment,
    String? timeLabel,
    bool? takenToday,
  }) {
    return DoseSchedule(
      id: id ?? this.id,
      memberName: memberName ?? this.memberName,
      medicationName: medicationName ?? this.medicationName,
      moment: moment ?? this.moment,
      timeLabel: timeLabel ?? this.timeLabel,
      takenToday: takenToday ?? this.takenToday,
    );
  }
}

class OnCallPharmacy {
  final String id;
  final String name;
  final String neighborhood;
  final String address;
  final String phone;

  const OnCallPharmacy({
    required this.id,
    required this.name,
    required this.neighborhood,
    required this.address,
    required this.phone,
  });
}