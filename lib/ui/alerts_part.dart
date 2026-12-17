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
  await showDwaDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Alertes du jour'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: alerts.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, index) =>
              _AlertTile(alert: alerts[index], dense: true),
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
    final theme = Theme.of(context);
    final visual = _alertVisual(alert.kind);
    // Expired and out-of-stock items are urgent; expiring-soon and low-stock
    // stay calm so the urgent rows read first.
    final urgent =
        alert.kind == StockAlertKind.expired ||
        alert.kind == StockAlertKind.outOfStock;
    return ListTile(
      dense: dense,
      tileColor: urgent && !dense
          ? AppColors.dangerSurface.withValues(alpha: 0.45)
          : null,
      contentPadding: dense ? EdgeInsets.zero : null,
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: visual.surface,
          borderRadius: BorderRadius.circular(DwaRadius.md),
          border: Border.all(
            color: visual.color.withValues(alpha: urgent ? 0.38 : 0.2),
          ),
        ),
        child: Icon(visual.icon, color: visual.color, size: 18),
      ),
      title: Text(
        alert.message,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: urgent ? FontWeight.w600 : FontWeight.w400,
          color: DwaColors.ink,
        ),
      ),
      trailing: onTap == null
          ? null
          : Icon(
              Icons.chevron_right,
              size: 20,
              color: urgent ? visual.color : DwaColors.inkFaint,
            ),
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
