import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/dwa_tokens.dart';
import 'dwa_illustrations.dart';

/// Pine tile with the DwaBox monogram and a fine clinical cross stamp.
///
/// Used by the app bar, splash and welcome surfaces so the brand is
/// recognisable without shipping a bitmap asset.
class DwaBrandMark extends StatelessWidget {
  const DwaBrandMark({super.key, this.size = 28, this.radius});

  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final corner = radius ?? size * 0.3;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: DwaColors.primary,
              borderRadius: BorderRadius.circular(corner),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(corner),
            child: CustomPaint(painter: _BrandMarkPainter()),
          ),
          Center(
            child: Text(
              'D',
              style: TextStyle(
                color: DwaColors.onPrimary,
                fontFamily: DwaFonts.display,
                fontSize: size * 0.54,
                fontWeight: FontWeight.w700,
                height: 1,
                letterSpacing: -0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 18) return;
    final radius = size.shortestSide * 0.22;
    final inset = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(size.shortestSide * 0.08),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      inset,
      Paint()
        ..color = DwaColors.onPrimary.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    // Tiny apricot clinical cross in the upper-right corner.
    final crossPaint = Paint()
      ..color = DwaColors.apricot.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    final s = size.shortestSide;
    final center = Offset(size.width * 0.78, size.height * 0.22);
    final arm = s * 0.15;
    final thickness = arm * 0.38;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: arm, height: thickness),
        Radius.circular(thickness * 0.4),
      ),
      crossPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: thickness, height: arm),
        Radius.circular(thickness * 0.4),
      ),
      crossPaint..color = DwaColors.onPrimary.withValues(alpha: 0.62),
    );
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) => false;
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
          Row(
            children: [
              Container(width: 15, height: 1.4, color: DwaColors.editorial),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  overline!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: DwaColors.editorial,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.05,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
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
        final stacked =
            trailing != null && (constraints.maxWidth < 300 || scale > 1.3);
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
              Container(
                width: 3,
                height: 15,
                decoration: BoxDecoration(
                  color: DwaColors.editorial,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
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
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: DwaColors.surface,
                    borderRadius: BorderRadius.circular(DwaRadius.sm),
                    border: Border.all(color: DwaColors.border),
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

/// Editorial card header: accent rule (or folio number), Fraunces title and an
/// optional trailing action that stacks below the title on narrow / large-text
/// layouts instead of squeezing it.
class DwaCardHeader extends StatelessWidget {
  const DwaCardHeader({
    super.key,
    required this.title,
    this.trailing,
    this.folio,
  });

  final String title;
  final Widget? trailing;
  final String? folio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (folio != null) ...[
          DwaFolioMark(number: folio!),
          const SizedBox(width: 8),
        ] else ...[
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              color: DwaColors.editorial,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
        ),
      ],
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            trailing != null && (constraints.maxWidth < 200 || scale > 1.3);
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleRow,
              const SizedBox(height: DwaSpacing.xxs),
              Align(alignment: Alignment.centerRight, child: trailing!),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: titleRow),
            if (trailing != null) ...[
              const SizedBox(width: DwaSpacing.xs),
              trailing!,
            ],
          ],
        );
      },
    );
  }
}

/// Short, non-bouncing fade + upward settle used for empty states and other
/// surfaces that appear as the result of an action or navigation. Reduced
/// motion renders the child statically.
class DwaEntrance extends StatelessWidget {
  const DwaEntrance({super.key, required this.child, this.offset = 8});

  final Widget child;
  final double offset;

  @override
  Widget build(BuildContext context) {
    final duration = DwaMotion.resolve(context, DwaMotion.slow);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: DwaMotion.curve,
      child: child,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - value) * offset),
            child: child,
          ),
        );
      },
    );
  }
}

/// Flat, bordered surface used for the vast majority of DwaBox content.
///
/// Tappable cards receive a very slight press scale so touch feedback feels
/// tactile without moving the layout or adding shadow.
class DwaCard extends StatefulWidget {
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
  State<DwaCard> createState() => _DwaCardState();
}

class _DwaCardState extends State<DwaCard> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: widget.padding, child: widget.child);
    final card = Card(
      color: widget.color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.radius ?? DwaRadius.lg),
        side: BorderSide(color: widget.borderColor ?? DwaColors.border),
      ),
      child: widget.onTap == null
          ? content
          : InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) {
                if (value != _pressed) setState(() => _pressed = value);
              },
              child: content,
            ),
    );
    if (widget.onTap == null) return card;
    return AnimatedScale(
      scale: _pressed ? 0.992 : 1,
      duration: DwaMotion.resolve(context, DwaMotion.fast),
      curve: DwaMotion.curve,
      child: card,
    );
  }
}

/// Shared circular member identifier. Uses the member's stored colour when
/// present and a readable ink so the same person is recognisable across the
/// pillbox, agenda and account screens.
class DwaMemberAvatar extends StatelessWidget {
  const DwaMemberAvatar({
    super.key,
    required this.name,
    this.colorValue,
    this.size = 24,
  });

  final String name;
  final int? colorValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    final custom = colorValue == null ? null : Color(colorValue!);
    final background = custom ?? DwaColors.primarySoft;
    final foreground = custom == null
        ? DwaColors.onPrimarySoft
        : custom.computeLuminance() > 0.55
        ? DwaColors.ink
        : Colors.white;
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final label = parts.isEmpty
        ? 'D'
        : size >= 36 && parts.length > 1
        ? '${parts.first.characters.first}${parts[1].characters.first}'
              .toUpperCase()
        : parts.first.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: custom == null
            ? null
            : Border.all(color: DwaColors.surface, width: 1.5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(size * 0.18),
          child: Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: size * 0.42,
              fontWeight: FontWeight.w700,
              height: 1,
              fontFamily: DwaFonts.body,
            ),
          ),
        ),
      ),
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

/// Empty state with an optional illustrated plate and a single primary action.
///
/// Prefer [illustration] over [icon]: each empty state then gets its own
/// pharmaceutical plate while keeping the same calm card layout.
class DwaEmptyState extends StatelessWidget {
  const DwaEmptyState({
    super.key,
    this.icon,
    this.illustration,
    this.plateCaption,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData? icon;
  final DwaIllustrationKind? illustration;
  final String? plateCaption;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaEntrance(
      child: DwaCard(
        padding: const EdgeInsets.fromLTRB(
          DwaSpacing.lg,
          DwaSpacing.lg,
          DwaSpacing.lg,
          DwaSpacing.lg,
        ),
        child: Column(
          children: [
            if (illustration != null)
            DwaIllustrationPlate(
              kind: illustration!,
              caption: plateCaption,
              height: 104,
            )
          else
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: DwaColors.primarySoft,
                borderRadius: BorderRadius.circular(DwaRadius.lg),
                border: Border.all(
                  color: DwaColors.primary.withValues(alpha: 0.18),
                ),
              ),
              child: Icon(
                icon ?? Icons.medication_outlined,
                size: 26,
                color: DwaColors.onPrimarySoft,
              ),
            ),
            const SizedBox(height: DwaSpacing.md),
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
                height: 1.5,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: DwaSpacing.lg),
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

/// Shared dialog presentation: short native fade/scale, collapsed to zero
/// when the platform asks for reduced motion.
Future<T?> showDwaDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    animationStyle: AnimationStyle(
      duration: DwaMotion.resolve(context, DwaMotion.medium),
      reverseDuration: DwaMotion.resolve(context, DwaMotion.fast),
    ),
    builder: builder,
  );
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
  final confirmed = await showDwaDialog<bool>(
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
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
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
