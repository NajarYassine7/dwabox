import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/dwa_tokens.dart';

/// Rounded pine tile with the DwaBox monogram.
///
/// Used by the app bar, splash and empty/loading surfaces so the brand is
/// recognisable without shipping a bitmap asset yet.
class DwaBrandMark extends StatelessWidget {
  const DwaBrandMark({super.key, this.size = 28, this.radius});

  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DwaColors.primary,
        borderRadius: BorderRadius.circular(radius ?? size * 0.3),
      ),
      child: Text(
        'D',
        style: TextStyle(
          color: DwaColors.onPrimary,
          fontSize: size * 0.52,
          fontWeight: FontWeight.w700,
          height: 1,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

/// Standard page header: optional overline, title, subtitle and trailing action.
class DwaPageHeader extends StatelessWidget {
  const DwaPageHeader({
    super.key,
    required this.title,
    this.overline,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? overline;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (overline != null) ...[
          Text(
            overline!.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: DwaColors.inkFaint,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: DwaColors.inkMuted,
            ),
          ),
        ],
      ],
    );

    // A wide trailing badge (role chip at large text scale) must never squeeze
    // the greeting out of the screen: stack it below the title instead.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = trailing != null &&
            (constraints.maxWidth < 300 || scale > 1.3);
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: DwaSpacing.sm),
              trailing!,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: titleBlock),
            if (trailing != null) ...[
              const SizedBox(width: DwaSpacing.sm),
              trailing!,
            ],
          ],
        );
      },
    );
  }
}

/// Section title with an optional count badge and trailing action.
class DwaSectionHeader extends StatelessWidget {
  const DwaSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: DwaSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: DwaColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(DwaRadius.pill),
                  ),
                  child: Text(
                    '$count',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onAction != null && actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

/// Flat, bordered surface used for the vast majority of DwaBox content.
class DwaCard extends StatelessWidget {
  const DwaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(DwaSpacing.md),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius ?? DwaRadius.lg),
        side: BorderSide(color: borderColor ?? DwaColors.border),
      ),
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Semantic tone for [DwaStatus].
enum DwaStatusTone { primary, success, warning, danger, info, neutral }

/// Semantic status chip: text + icon + colour, never colour alone.
class DwaStatus extends StatelessWidget {
  const DwaStatus({
    super.key,
    required this.label,
    this.tone = DwaStatusTone.neutral,
    this.icon,
  });

  final String label;
  final DwaStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (foreground, background) = switch (tone) {
      DwaStatusTone.primary => (DwaColors.onPrimarySoft, DwaColors.primarySoft),
      DwaStatusTone.success => (AppColors.success, AppColors.successSurface),
      DwaStatusTone.warning => (AppColors.warning, AppColors.warningSurface),
      DwaStatusTone.danger => (AppColors.danger, AppColors.dangerSurface),
      DwaStatusTone.info => (AppColors.info, AppColors.infoSurface),
      DwaStatusTone.neutral => (AppColors.neutral, AppColors.neutralSurface),
    };
    return StatusPill(
      label: label,
      foreground: foreground,
      background: background,
      icon: icon,
    );
  }
}

/// Empty state with an optional single primary action.
class DwaEmptyState extends StatelessWidget {
  const DwaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: DwaColors.primarySoft,
                borderRadius: BorderRadius.circular(DwaRadius.lg),
              ),
              child: Icon(icon, size: 26, color: DwaColors.onPrimarySoft),
            ),
            const SizedBox(height: DwaSpacing.sm),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: DwaSpacing.md),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Friendly error state with an optional retry action.
///
/// Technical [detail] stays available but is visually secondary, so families
/// are not confronted with raw exception text.
class DwaErrorState extends StatelessWidget {
  const DwaErrorState({
    super.key,
    required this.title,
    required this.message,
    this.detail,
    this.onRetry,
    this.retryLabel = 'Réessayer',
  });

  final String title;
  final String message;
  final String? detail;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DwaSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: DwaColors.dangerSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline,
                  size: 26,
                  color: DwaColors.danger,
                ),
              ),
              const SizedBox(height: DwaSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: DwaSpacing.xs),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: DwaColors.inkMuted,
                ),
              ),
              if (detail != null && detail!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: DwaColors.inkFaint,
                  ),
                ),
              ],
              if (onRetry != null) ...[
                const SizedBox(height: DwaSpacing.lg),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(retryLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Static placeholder block used to build layout-matched loading skeletons.
class DwaSkeletonBlock extends StatelessWidget {
  const DwaSkeletonBlock({
    super.key,
    this.width,
    required this.height,
    this.radius = DwaRadius.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: DwaColors.surfaceMuted,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// Destructive or neutral confirmation dialog with consistent styling.
Future<bool> showDwaConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirmer',
  String cancelLabel = 'Annuler',
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: DwaColors.danger,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Validated single-field text prompt used for adding household members,
/// categories, and other short names.
class DwaTextInputDialog extends StatefulWidget {
  const DwaTextInputDialog({
    super.key,
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.validator,
    this.prefixIcon,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String? Function(String value) validator;
  final IconData? prefixIcon;
  final TextCapitalization textCapitalization;

  @override
  State<DwaTextInputDialog> createState() => _DwaTextInputDialogState();
}

class _DwaTextInputDialogState extends State<DwaTextInputDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: widget.textCapitalization,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          validator: (value) => widget.validator(value ?? ''),
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon:
                widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Consistent snackbar with an optional undo-like action.
void showDwaSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(label: actionLabel, onPressed: onAction)
          : null,
    ),
  );
}
