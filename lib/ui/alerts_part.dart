part of '../main.dart';

// ---------------------------------------------------------------------------
// Expiry and quantity alerts
// ---------------------------------------------------------------------------

const _lastAlertDayKey = 'last_alert_day';

/// Shows the list of expiry / low-stock alerts once per day, naming every
/// medicine concerned.
Future<void> _showDailyAlertsIfNeeded(
  BuildContext context,
  WidgetRef ref,
) async {
  final db = ref.read(databaseProvider);
  final today = ref.read(todayProvider);
  final todayKey = isoDate(today);
  if (await db.readLocalValue(_lastAlertDayKey) == todayKey) return;

  final medicines = await ref.read(medicinesProvider.future);
  final alerts = buildStockAlerts(
    medicines,
    ref.read(expiryCalculatorProvider),
    today,
  );
  if (alerts.isEmpty || !context.mounted) return;

  await db.writeLocalValue(_lastAlertDayKey, todayKey);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Alertes du jour'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final alert in alerts) _AlertTile(alert: alert, dense: true),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

({Color color, Color surface, IconData icon}) _alertVisual(
  StockAlertKind kind,
) {
  return switch (kind) {
    StockAlertKind.expired => (
        color: AppColors.danger,
        surface: AppColors.dangerSurface,
        icon: Icons.event_busy_outlined,
      ),
    StockAlertKind.expiringSoon => (
        color: AppColors.warning,
        surface: AppColors.warningSurface,
        icon: Icons.event_outlined,
      ),
    StockAlertKind.outOfStock => (
        color: AppColors.danger,
        surface: AppColors.dangerSurface,
        icon: Icons.remove_shopping_cart_outlined,
      ),
    StockAlertKind.lowStock => (
        color: AppColors.neutral,
        surface: AppColors.neutralSurface,
        icon: Icons.inventory_outlined,
      ),
  };
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert, this.dense = false, this.onTap});

  final StockAlert alert;
  final bool dense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final visual = _alertVisual(alert.kind);
    return ListTile(
      dense: dense,
      contentPadding: dense ? EdgeInsets.zero : null,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: visual.surface,
        child: Icon(visual.icon, color: visual.color, size: 18),
      ),
      title: Text(alert.message),
      trailing: onTap == null
          ? null
          : const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }
}

/// Text appended after a dose when the stock falls under the threshold.
String? _lowStockNotice(Medicine before) {
  final after = before.quantity - 1;
  if (after <= 0) return 'Stock de ${before.name} épuisé.';
  if (after <= before.lowStockThreshold) {
    return 'Stock faible : plus que $after ${before.name}.';
  }
  return null;
}
