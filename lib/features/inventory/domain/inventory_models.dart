import 'expiry.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    this.sortOrder = 0,
  });

  final int id;
  final String name;
  final int sortOrder;

  @override
  bool operator ==(Object other) =>
      other is Category && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.quantity,
    required this.expiryDate,
    required this.lowStockThreshold,
    required this.createdAt,
    required this.updatedAt,
    this.photoPath,
  });

  final int id;
  final String name;
  final int? categoryId;
  final String? categoryName;
  final int quantity;
  final DateTime? expiryDate;
  final int lowStockThreshold;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Local photo of the box, if one was taken on this device.
  final String? photoPath;

  bool get isOutOfStock => quantity <= 0;

  bool get isLowStock => !isOutOfStock && quantity <= lowStockThreshold;

  ExpiryStatus expiryStatus(ExpiryCalculator calculator, DateTime today) =>
      calculator.statusFor(expiryDate, today: today);

  Medicine copyWith({
    int? id,
    String? name,
    int? categoryId,
    bool clearCategory = false,
    String? categoryName,
    int? quantity,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    int? lowStockThreshold,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      categoryName: clearCategory ? null : (categoryName ?? this.categoryName),
      quantity: quantity ?? this.quantity,
      expiryDate:
          clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      photoPath: photoPath,
    );
  }
}

/// Values accepted by the add/edit form.
class MedicineDraft {
  const MedicineDraft({
    required this.name,
    required this.categoryId,
    required this.quantity,
    required this.expiryDate,
    this.lowStockThreshold = 3,
    this.photoPath,
  });

  final String name;
  final int? categoryId;
  final int quantity;
  final DateTime? expiryDate;
  final int lowStockThreshold;
  final String? photoPath;
}
