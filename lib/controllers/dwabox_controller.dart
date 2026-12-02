import 'package:flutter/foundation.dart';
import '../models/dwabox_models.dart';

class DwaboxController extends ChangeNotifier {
  final List<Medication> _medications = [
    Medication(
      id: 'MED-1',
      name: 'Paracétamol 500mg',
      category: 'Antalgique',
      quantity: 18,
      expiryDate: DateTime.now().add(const Duration(days: 140)),
    ),
    Medication(
      id: 'MED-2',
      name: 'Amoxicilline 1g',
      category: 'Antibiotique',
      quantity: 6,
      expiryDate: DateTime.now().add(const Duration(days: 14)),
    ),
    Medication(
      id: 'MED-3',
      name: 'Sirop Toux Sèche',
      category: 'ORL',
      quantity: 1,
      expiryDate: DateTime.now().subtract(const Duration(days: 5)),
    ),
  ];

  final List<DoseSchedule> _schedules = [
    const DoseSchedule(
      id: 'DOS-1',
      memberName: 'Maman',
      medicationName: 'Paracétamol 500mg',
      moment: 'Matin',
      timeLabel: '08:30',
      takenToday: true,
    ),
    const DoseSchedule(
      id: 'DOS-2',
      memberName: 'Papa',
      medicationName: 'Vitamine D',
      moment: 'Midi',
      timeLabel: '12:30',
      takenToday: false,
    ),
    const DoseSchedule(
      id: 'DOS-3',
      memberName: 'Famille',
      medicationName: 'Amoxicilline 1g',
      moment: 'Soir',
      timeLabel: '20:00',
      takenToday: false,
    ),
  ];

  final List<OnCallPharmacy> _pharmacies = const [
    OnCallPharmacy(
      id: 'PH-1',
      name: 'Pharmacie Al Amal',
      neighborhood: 'Centre-Ville',
      address: '14 Avenue Mohammed V',
      phone: '+212535000001',
    ),
    OnCallPharmacy(
      id: 'PH-2',
      name: 'Pharmacie Ennasr',
      neighborhood: 'Hamria',
      address: '8 Boulevard Allal El Fassi',
      phone: '+212535000002',
    ),
    OnCallPharmacy(
      id: 'PH-3',
      name: 'Pharmacie Ibn Sina',
      neighborhood: 'Marjane',
      address: '22 Rue de la Mosquée',
      phone: '+212535000003',
    ),
  ];

  ExpiryStatus? _expiryFilter;
  String _selectedNeighborhood = 'Tous';

  ExpiryStatus? get expiryFilter => _expiryFilter;
  String get selectedNeighborhood => _selectedNeighborhood;

  List<Medication> get filteredMedications {
    if (_expiryFilter == null) return List.unmodifiable(_medications);
    return _medications
        .where((m) => m.expiryStatus() == _expiryFilter)
        .toList();
  }

  int get expiringSoonCount => _medications
      .where((m) => m.expiryStatus() == ExpiryStatus.expiringSoon)
      .length;

  int get expiredCount =>
      _medications.where((m) => m.expiryStatus() == ExpiryStatus.expired).length;

  List<DoseSchedule> get schedules => List.unmodifiable(_schedules);

  List<String> get neighborhoods {
    final set = <String>{'Tous'};
    for (final p in _pharmacies) {
      set.add(p.neighborhood);
    }
    return set.toList();
  }

  List<OnCallPharmacy> get filteredPharmacies {
    if (_selectedNeighborhood == 'Tous') {
      return List.unmodifiable(_pharmacies);
    }
    return _pharmacies
        .where((p) => p.neighborhood == _selectedNeighborhood)
        .toList();
  }

  void setExpiryFilter(ExpiryStatus? status) {
    _expiryFilter = status;
    notifyListeners();
  }

  void setNeighborhood(String neighborhood) {
    _selectedNeighborhood = neighborhood;
    notifyListeners();
  }

  void addMedication({
    required String name,
    required String category,
    required int quantity,
    required DateTime expiryDate,
  }) {
    _medications.insert(
      0,
      Medication(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.trim(),
        category: category.trim().isEmpty ? 'Général' : category.trim(),
        quantity: quantity < 0 ? 0 : quantity,
        expiryDate: expiryDate,
      ),
    );
    notifyListeners();
  }

  void updateQuantity(String id, int delta) {
    final index = _medications.indexWhere((m) => m.id == id);
    if (index == -1) return;
    final nextQty = (_medications[index].quantity + delta).clamp(0, 9999);
    _medications[index] = _medications[index].copyWith(quantity: nextQty);
    notifyListeners();
  }

  void addSchedule({
    required String memberName,
    required String medicationName,
    required String moment,
    required String timeLabel,
  }) {
    _schedules.add(
      DoseSchedule(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        memberName: memberName.trim().isEmpty ? 'Famille' : memberName.trim(),
        medicationName: medicationName.trim(),
        moment: moment,
        timeLabel: timeLabel.trim(),
        takenToday: false,
      ),
    );
    notifyListeners();
  }

  void toggleDoseTaken(String id) {
    final index = _schedules.indexWhere((d) => d.id == id);
    if (index == -1) return;
    _schedules[index] = _schedules[index].copyWith(
      takenToday: !_schedules[index].takenToday,
    );
    notifyListeners();
  }
}