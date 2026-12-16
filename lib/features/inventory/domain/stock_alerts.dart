import 'expiry.dart';
import 'inventory_models.dart';

enum StockAlertKind { expired, expiringSoon, outOfStock, lowStock }

/// One alert line that always names the medicine concerned.
class StockAlert {
  const StockAlert({
    required this.medicine,
    required this.kind,
    required this.message,
  });

  final Medicine medicine;
  final StockAlertKind kind;
  final String message;

  bool get isExpiry =>
      kind == StockAlertKind.expired || kind == StockAlertKind.expiringSoon;
}

String _date(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

/// Expiry and quantity alerts, most urgent first. A medicine can produce
/// one expiry alert and one quantity alert.
List<StockAlert> buildStockAlerts(
  List<Medicine> medicines,
  ExpiryCalculator calculator,
  DateTime today,
) {
  final alerts = <StockAlert>[];
  for (final medicine in medicines) {
    final status = medicine.expiryStatus(calculator, today);
    final expiry = medicine.expiryDate;
    if (status == ExpiryStatus.expired && expiry != null) {
      alerts.add(StockAlert(
        medicine: medicine,
        kind: StockAlertKind.expired,
        message: '${medicine.name} est périmé depuis le ${_date(expiry)}.',
      ));
    } else if (status == ExpiryStatus.expiringSoon && expiry != null) {
      final days = calculator.daysUntilExpiry(expiry, today: today);
      final when = switch (days) {
        0 => 'aujourd’hui',
        1 => 'demain',
        _ => 'dans $days jours',
      };
      alerts.add(StockAlert(
        medicine: medicine,
        kind: StockAlertKind.expiringSoon,
        message: '${medicine.name} expire $when (${_date(expiry)}).',
      ));
    }

    if (medicine.isOutOfStock) {
      alerts.add(StockAlert(
        medicine: medicine,
        kind: StockAlertKind.outOfStock,
        message: '${medicine.name} : stock épuisé.',
      ));
    } else if (medicine.isLowStock) {
      alerts.add(StockAlert(
        medicine: medicine,
        kind: StockAlertKind.lowStock,
        message: '${medicine.name} : plus que ${medicine.quantity} '
            'unité(s) (seuil ${medicine.lowStockThreshold}).',
      ));
    }
  }
  alerts.sort((a, b) => a.kind.index.compareTo(b.kind.index));
  return alerts;
}
