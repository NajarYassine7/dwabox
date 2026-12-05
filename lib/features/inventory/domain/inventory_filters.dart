import 'expiry.dart';
import 'inventory_models.dart';

class InventoryFilter {
  const InventoryFilter({
    this.query = '',
    this.categoryId,
    this.status,
  });

  final String query;
  final int? categoryId;
  final ExpiryStatus? status;

  bool get isActive => query.trim().isNotEmpty || categoryId != null || status != null;

  InventoryFilter copyWith({
    String? query,
    int? categoryId,
    bool clearCategory = false,
    ExpiryStatus? status,
    bool clearStatus = false,
  }) {
    return InventoryFilter(
      query: query ?? this.query,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      status: clearStatus ? null : (status ?? this.status),
    );
  }
}

/// Lower-cases and strips common French diacritics so "perime" matches
/// "périmé" on a phone keyboard without an accent key.
String foldForSearch(String value) {
  const replacements = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', 'å': 'a',
    'ç': 'c',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
    'ñ': 'n',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    'ý': 'y', 'ÿ': 'y',
    'œ': 'oe', 'æ': 'ae',
  };
  final buffer = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(replacements[char] ?? char);
  }
  return buffer.toString();
}

List<Medicine> applyInventoryFilter({
  required List<Medicine> medicines,
  required InventoryFilter filter,
  required ExpiryCalculator calculator,
  required DateTime today,
}) {
  final query = foldForSearch(filter.query.trim());
  final result = medicines.where((medicine) {
    if (filter.categoryId != null && medicine.categoryId != filter.categoryId) {
      return false;
    }
    if (filter.status != null &&
        medicine.expiryStatus(calculator, today) != filter.status) {
      return false;
    }
    if (query.isNotEmpty &&
        !foldForSearch(medicine.name).contains(query) &&
        !foldForSearch(medicine.categoryName ?? '').contains(query)) {
      return false;
    }
    return true;
  }).toList();

  result.sort((a, b) {
    final aDate = a.expiryDate;
    final bDate = b.expiryDate;
    if (aDate == null && bDate == null) return a.name.compareTo(b.name);
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    final byDate = aDate.compareTo(bDate);
    return byDate != 0 ? byDate : a.name.compareTo(b.name);
  });
  return result;
}
