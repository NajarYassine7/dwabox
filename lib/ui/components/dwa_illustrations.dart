import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/dwa_tokens.dart';

/// Pharmaceutical illustration catalogue for the "Carnet clair — journal
/// pharmaceutique" direction. Every plate is drawn with [CustomPainter] so it
/// stays vector sharp at any size, follows the theme tokens and ships without
/// extra assets.
enum DwaIllustrationKind {
  /// Compact medication mark used as a watermark on the dashboard hero.
  medication,

  /// Shelf of medicine bottles, blister pack and tablets.
  medicineCabinet,

  /// Weekly pill organiser with capsules and scored tablets.
  pillbox,

  /// Location pin with a bold pharmacy cross.
  pharmacy,

  /// Bound calendar page with a small capsule detail.
  agenda,

  /// Prescription log sheet with a validated seal.
  history,

  /// Blister pack examined through a magnifier.
  searchEmpty,

  /// Welcome composition: bottle, blister pack, prescription sheet, capsules.
  welcome,
}

/// Lightweight pharmaceutical line drawing.
///
/// When [color] is supplied the plate switches to a monochrome ink rendering,
/// which is used for watermarks on deep pine surfaces.
class DwaIllustration extends StatelessWidget {
  const DwaIllustration({
    super.key,
    required this.kind,
    this.width = 220,
    this.height = 160,
    this.color,
  });

  final DwaIllustrationKind kind;
  final double width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _DwaIllustrationPainter(kind: kind, tint: color),
          isComplex: false,
          willChange: false,
        ),
      ),
    );
  }
}

/// Framed, captioned plate used in empty states, onboarding and editorial
/// inserts. The double rule and corner ticks echo a printed journal plate.
class DwaIllustrationPlate extends StatelessWidget {
  const DwaIllustrationPlate({
    super.key,
    required this.kind,
    this.caption,
    this.height = 112,
  });

  final DwaIllustrationKind kind;
  final String? caption;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 288),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: const _PlateFramePainter(),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 18, 10, 10),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Center(
                      child: DwaIllustration(
                        kind: kind,
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                      ),
                    ),
                  ),
                ),
              ),
              if (caption != null)
                Positioned(
                  top: 8,
                  left: 16,
                  right: 48,
                  child: Text(
                    caption!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: DwaColors.editorial,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                    ),
                  ),
                ),
              Positioned(
                top: 9,
                right: 14,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: DwaColors.clinical,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      width: 12,
                      height: 1,
                      color: DwaColors.borderStrong,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Close-up of the quiet paper treatment applied behind the app content.
/// Keep this behind scaffold content (never above text) and free of animation.
class DwaPaperCanvas extends StatelessWidget {
  const DwaPaperCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _PaperGrainPainter(), child: child);
  }
}

/// Circular "dose gauge" used on the dashboard hero and the pillbox summary.
/// It displays real progress only; [centerText] is provided by the caller.
class DwaDoseSeal extends StatelessWidget {
  const DwaDoseSeal({
    super.key,
    required this.progress,
    required this.centerText,
    this.caption,
    this.size = 74,
    this.onDark = false,
  });

  final double progress;
  final String centerText;
  final String? caption;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = onDark ? DwaColors.onPrimary : DwaColors.primary;
    final captionColor = onDark
        ? DwaColors.onPrimary.withValues(alpha: 0.72)
        : DwaColors.inkMuted;
    final duration = DwaMotion.resolve(context, DwaMotion.medium);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
      duration: duration,
      curve: DwaMotion.curve,
      builder: (context, animatedProgress, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DoseSealPainter(
              progress: animatedProgress,
              onDark: onDark,
            ),
            child: Center(
              child: SizedBox(
                width: size * 0.56,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        centerText,
                        maxLines: 1,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                          fontSize: size * 0.24,
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (caption != null) ...[
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          caption!.toUpperCase(),
                          maxLines: 1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: captionColor,
                            fontSize: 7.5,
                            letterSpacing: 0.7,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Small ink stamp used sparingly for folio marks or editorial seals.
class DwaEditorialStamp extends StatelessWidget {
  const DwaEditorialStamp({
    super.key,
    required this.label,
    this.color = DwaColors.editorial,
    this.angle = -0.045,
  });

  final String label;
  final Color color;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.72), width: 1),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(color: color.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom pharmaceutical glyph set used by navigation, slots, timeline
/// markers and editorial accents. Keeps the interface away from the stock
/// Material icon grid while remaining crisp at 20–24 logical pixels.
enum DwaGlyph {
  home,
  inventory,
  pillbox,
  pharmacy,
  agenda,
  search,
  check,
  history,
  tablet,
  prescription,
  dosage,
  morning,
  afternoon,
  evening,
  reminder,
  progress,
  household,
}

class DwaGlyphIcon extends StatelessWidget {
  const DwaGlyphIcon({
    super.key,
    required this.glyph,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  final DwaGlyph glyph;
  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? DwaColors.inkMuted;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DwaGlyphPainter(
          glyph: glyph,
          color: resolved,
          filled: filled,
        ),
      ),
    );
  }
}

/// Compact folio mark ("01", "02"…) used to number editorial sections.
class DwaFolioMark extends StatelessWidget {
  const DwaFolioMark({
    super.key,
    required this.number,
    this.color = DwaColors.editorial,
  });

  final String number;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 1.2, color: color),
        const SizedBox(width: 6),
        Text(
          number.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontSize: 10,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Thin editorial rule: a hairline interrupted by a small capsule motif.
class DwaPharmaRule extends StatelessWidget {
  const DwaPharmaRule({super.key, this.color = DwaColors.borderStrong});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: color)),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: DwaGlyphIcon(
            glyph: DwaGlyph.pillbox,
            size: 14,
            color: DwaColors.clinical,
          ),
        ),
        Expanded(child: Container(height: 1, color: color)),
      ],
    );
  }
}

/// Capsule-shaped progress bar with a scored shell and pill track.
///
/// It always renders the exact [progress] value supplied by the caller and is
/// shared by the dashboard hero and the pillbox summary so progress reads the
/// same way everywhere.
class DwaCapsuleProgress extends StatelessWidget {
  const DwaCapsuleProgress({
    super.key,
    required this.progress,
    this.height = 10,
    this.color = DwaColors.primary,
    this.trackColor = DwaColors.surfaceMuted,
    this.borderColor = DwaColors.borderStrong,
    this.onDark = false,
  });

  final double progress;
  final double height;
  final Color color;
  final Color trackColor;
  final Color borderColor;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final duration = DwaMotion.resolve(context, DwaMotion.medium);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
      duration: duration,
      curve: DwaMotion.curve,
      builder: (context, animatedProgress, _) {
        return SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _CapsuleProgressPainter(
              progress: animatedProgress,
              color: color,
              trackColor: trackColor,
              borderColor: borderColor,
              onDark: onDark,
            ),
          ),
        );
      },
    );
  }
}

/// Compact timeline node shared by the agenda, pillbox and history rails.
class DwaTimelineMarker extends StatelessWidget {
  const DwaTimelineMarker({
    super.key,
    required this.color,
    this.filled = false,
    this.icon,
    this.size = 14,
  });

  final Color color;
  final bool filled;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final duration = DwaMotion.resolve(context, DwaMotion.fast);
    return AnimatedContainer(
      duration: duration,
      curve: DwaMotion.curve,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : DwaColors.surface,
        border: Border.all(color: color, width: 1.6),
      ),
      child: AnimatedSwitcher(
        duration: duration,
        child: icon == null
            ? const SizedBox.shrink()
            : Icon(
                icon,
                key: ValueKey(icon),
                size: size * 0.62,
                color: filled ? DwaColors.onPrimary : color,
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painters
// ---------------------------------------------------------------------------

class _Palette {
  const _Palette({
    required this.pen,
    required this.deep,
    required this.clinical,
    required this.clinicalWash,
    required this.warm,
    required this.warmWash,
    required this.wash,
    required this.paper,
  });

  final Color pen;
  final Color deep;
  final Color clinical;
  final Color clinicalWash;
  final Color warm;
  final Color warmWash;
  final Color wash;
  final Color paper;

  factory _Palette.standard() => _Palette(
    pen: DwaColors.ink,
    deep: DwaColors.primary,
    clinical: DwaColors.clinical,
    clinicalWash: DwaColors.clinicalSoft,
    warm: DwaColors.editorial,
    warmWash: DwaColors.editorialSoft,
    wash: DwaColors.primarySoft,
    paper: DwaColors.surface,
  );

  factory _Palette.mono(Color tint) => _Palette(
    pen: tint,
    deep: tint,
    clinical: tint,
    clinicalWash: tint.withValues(alpha: 0.12),
    warm: tint,
    warmWash: tint.withValues(alpha: 0.1),
    wash: tint.withValues(alpha: 0.08),
    paper: tint.withValues(alpha: 0.04),
  );
}

Paint _stroke(Color color, [double width = 1.6]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

class _DwaIllustrationPainter extends CustomPainter {
  const _DwaIllustrationPainter({required this.kind, this.tint});

  final DwaIllustrationKind kind;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const base = Size(220, 160);
    final scale = math.min(size.width / base.width, size.height / base.height);
    final dx = (size.width - base.width * scale) / 2;
    final dy = (size.height - base.height * scale) / 2;
    final palette = tint == null ? _Palette.standard() : _Palette.mono(tint!);

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    _halo(canvas, palette);
    switch (kind) {
      case DwaIllustrationKind.medication:
        _drawMedication(canvas, palette);
      case DwaIllustrationKind.medicineCabinet:
        _drawMedicineCabinet(canvas, palette);
      case DwaIllustrationKind.pillbox:
        _drawPillbox(canvas, palette);
      case DwaIllustrationKind.pharmacy:
        _drawPharmacy(canvas, palette);
      case DwaIllustrationKind.agenda:
        _drawAgenda(canvas, palette);
      case DwaIllustrationKind.history:
        _drawHistory(canvas, palette);
      case DwaIllustrationKind.searchEmpty:
        _drawSearchEmpty(canvas, palette);
      case DwaIllustrationKind.welcome:
        _drawWelcome(canvas, palette);
    }
    _ground(canvas, palette);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DwaIllustrationPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.tint != tint;

  void _halo(Canvas canvas, _Palette p) {
    canvas.drawCircle(
      const Offset(110, 82),
      58,
      _fill(p.wash.withValues(alpha: p.wash.a * 0.55)),
    );
    canvas.drawCircle(
      const Offset(110, 82),
      63,
      _stroke(p.clinical.withValues(alpha: 0.3), 0.8),
    );
  }

  void _ground(Canvas canvas, _Palette p) {
    final line = Path()
      ..moveTo(36, 143)
      ..lineTo(184, 143);
    canvas.drawPath(line, _stroke(p.pen.withValues(alpha: 0.18), 0.9));
    canvas.drawLine(
      const Offset(36, 139.5),
      const Offset(36, 143),
      _stroke(p.pen.withValues(alpha: 0.18), 0.9),
    );
    canvas.drawLine(
      const Offset(184, 139.5),
      const Offset(184, 143),
      _stroke(p.pen.withValues(alpha: 0.18), 0.9),
    );
  }
}

// ---------------------------------------------------------------------------
// Pharmaceutical drawing primitives
// ---------------------------------------------------------------------------

void _drawCross(Canvas canvas, Offset center, double size, Color color) {
  final thickness = size * 0.34;
  final radius = Radius.circular(thickness * 0.18);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size, height: thickness),
      radius,
    ),
    _fill(color),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: thickness, height: size),
      radius,
    ),
    _fill(color),
  );
}

void _drawCapsule(
  Canvas canvas,
  Offset center,
  double length,
  double thickness,
  double angle,
  _Palette p, {
  Color? body,
  Color? half,
  Color? outline,
  double strokeWidth = 1.4,
}) {
  final bodyColor = body ?? p.paper;
  final halfColor = half ?? p.clinicalWash;
  final lineColor = outline ?? p.deep;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle);
  final rect = Rect.fromCenter(
    center: Offset.zero,
    width: length,
    height: thickness,
  );
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(thickness / 2));
  canvas.drawRRect(rrect, _fill(bodyColor));
  canvas.save();
  canvas.clipRRect(rrect);
  canvas.drawRect(
    Rect.fromLTRB(
      -length / 2,
      -thickness / 2 - 1,
      0,
      thickness / 2 + 1,
    ),
    _fill(halfColor),
  );
  canvas.restore();
  canvas.drawLine(
    Offset(0, -thickness / 2),
    Offset(0, thickness / 2),
    _stroke(lineColor, strokeWidth),
  );
  canvas.drawRRect(rrect, _stroke(lineColor, strokeWidth));
  canvas.restore();
}

void _drawTablet(
  Canvas canvas,
  Offset center,
  double radius,
  _Palette p, {
  Color? body,
  Color? outline,
  bool scored = true,
  double strokeWidth = 1.2,
}) {
  final lineColor = outline ?? p.deep;
  canvas.drawCircle(center, radius, _fill(body ?? p.paper));
  canvas.drawCircle(center, radius, _stroke(lineColor, strokeWidth));
  if (scored && radius >= 4) {
    canvas.drawLine(
      center + Offset(-radius * 0.5, 0),
      center + Offset(radius * 0.5, 0),
      _stroke(lineColor.withValues(alpha: 0.55), strokeWidth * 0.8),
    );
  }
}

void _drawBlister(
  Canvas canvas,
  Rect rect,
  _Palette p, {
  int cols = 2,
  int rows = 3,
  double corner = 5,
  bool alternateCapsule = false,
}) {
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(corner));
  canvas.drawRRect(rrect, _fill(p.paper));
  canvas.drawRRect(rrect, _stroke(p.deep, 1.6));
  canvas.drawRRect(
    rrect.deflate(3.5),
    _stroke(p.pen.withValues(alpha: 0.18), 0.8),
  );

  final gridLeft = rect.left + 6;
  final gridTop = rect.top + 6;
  final gridWidth = rect.width - 12;
  final gridHeight = rect.height - 12;
  final cellW = gridWidth / cols;
  final cellH = gridHeight / rows;

  // Fine perforation lines between the blister cavities.
  for (var i = 1; i < cols; i++) {
    final x = gridLeft + cellW * i;
    canvas.drawLine(
      Offset(x, rect.top + 4),
      Offset(x, rect.bottom - 4),
      _stroke(p.pen.withValues(alpha: 0.14), 0.7),
    );
  }
  for (var i = 1; i < rows; i++) {
    final y = gridTop + cellH * i;
    canvas.drawLine(
      Offset(rect.left + 4, y),
      Offset(rect.right - 4, y),
      _stroke(p.pen.withValues(alpha: 0.14), 0.7),
    );
  }

  for (var row = 0; row < rows; row++) {
    for (var col = 0; col < cols; col++) {
      final center = Offset(
        gridLeft + cellW * (col + 0.5),
        gridTop + cellH * (row + 0.5),
      );
      final cavityR = math.min(cellW, cellH) * 0.34;
      final even = (row + col).isEven;
      canvas.drawCircle(
        center,
        cavityR + 2.6,
        _fill((even ? p.clinicalWash : p.wash).withValues(alpha: 0.55)),
      );
      canvas.drawCircle(
        center,
        cavityR + 2.6,
        _stroke(p.deep.withValues(alpha: 0.28), 0.7),
      );
      if (alternateCapsule && !even && cavityR > 2.5) {
        _drawCapsule(
          canvas,
          center,
          cavityR * 2.0,
          cavityR * 0.95,
          -0.6,
          p,
          body: p.paper,
          half: p.warmWash,
          outline: p.deep,
          strokeWidth: 1.0,
        );
      } else if ((row + col) % 4 == 3) {
        // One empty cavity keeps the sheet from feeling mechanical.
        canvas.drawCircle(center, 1.1, _fill(p.pen.withValues(alpha: 0.22)));
      } else {
        _drawTablet(
          canvas,
          center,
          cavityR * 0.72,
          p,
          body: p.paper,
          outline: even ? p.clinical : p.deep,
          scored: cavityR > 4,
          strokeWidth: 1.0,
        );
      }
    }
  }
}

void _drawBottle(
  Canvas canvas,
  Rect bodyRect,
  _Palette p, {
  Color? capFill,
  bool cross = true,
  double strokeWidth = 1.8,
}) {
  final cx = bodyRect.center.dx;
  final neckW = bodyRect.width * 0.34;
  final neckRect = Rect.fromLTWH(
    cx - neckW / 2,
    bodyRect.top - 14,
    neckW,
    16,
  );
  final neck = RRect.fromRectAndRadius(neckRect, const Radius.circular(2));
  canvas.drawRRect(neck, _fill(p.paper));
  canvas.drawRRect(neck, _stroke(p.deep, strokeWidth - 0.3));

  final capW = bodyRect.width * 0.54;
  final capRect = Rect.fromLTWH(cx - capW / 2, bodyRect.top - 26, capW, 13);
  final cap = RRect.fromRectAndRadius(capRect, const Radius.circular(3.2));
  canvas.drawRRect(cap, _fill(capFill ?? p.deep));
  canvas.drawRRect(cap, _stroke(p.deep, strokeWidth - 0.3));
  canvas.drawLine(
    Offset(capRect.left + 3, capRect.bottom - 3.2),
    Offset(capRect.right - 3, capRect.bottom - 3.2),
    _stroke(p.paper.withValues(alpha: 0.3), 0.9),
  );

  final body = RRect.fromRectAndRadius(
    bodyRect,
    Radius.circular(bodyRect.width * 0.17),
  );
  canvas.drawRRect(body, _fill(p.paper));
  canvas.drawRRect(body, _stroke(p.deep, strokeWidth));
  canvas.drawLine(
    Offset(bodyRect.left + bodyRect.width * 0.17, bodyRect.top + 11),
    Offset(bodyRect.left + bodyRect.width * 0.17, bodyRect.bottom - 11),
    _stroke(p.paper.withValues(alpha: 0.85), 2),
  );

  final labelW = bodyRect.width * 0.68;
  final labelH = bodyRect.height * 0.46;
  final labelRect = Rect.fromCenter(
    center: Offset(cx, bodyRect.top + bodyRect.height * 0.5),
    width: labelW,
    height: labelH,
  );
  final label = RRect.fromRectAndRadius(labelRect, const Radius.circular(3));
  canvas.drawRRect(label, _fill(p.wash.withValues(alpha: 0.55)));
  canvas.drawRRect(label, _stroke(p.pen.withValues(alpha: 0.4), 0.9));
  if (cross) {
    _drawCross(canvas, Offset(cx, labelRect.top + labelH * 0.35), labelH * 0.34, p.deep);
  }
  final lineY1 = labelRect.top + labelH * 0.65;
  final lineY2 = labelRect.top + labelH * 0.8;
  canvas.drawLine(
    Offset(labelRect.left + labelW * 0.2, lineY1),
    Offset(labelRect.right - labelW * 0.2, lineY1),
    _stroke(p.pen.withValues(alpha: 0.38), 0.9),
  );
  canvas.drawLine(
    Offset(labelRect.left + labelW * 0.28, lineY2),
    Offset(labelRect.right - labelW * 0.28, lineY2),
    _stroke(p.pen.withValues(alpha: 0.38), 0.9),
  );
}

void _drawSheet(Canvas canvas, Rect rect, _Palette p) {
  final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
  canvas.drawRRect(rrect, _fill(p.paper));
  canvas.drawRRect(rrect, _stroke(p.deep, 1.6));

  canvas.save();
  canvas.clipRRect(rrect);
  canvas.drawRect(
    Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * 0.2),
    _fill(p.wash.withValues(alpha: 0.55)),
  );
  canvas.restore();
  canvas.drawLine(
    Offset(rect.left + 1, rect.top + rect.height * 0.2),
    Offset(rect.right - 1, rect.top + rect.height * 0.2),
    _stroke(p.deep.withValues(alpha: 0.35), 1),
  );

  final boxSize = math.min(rect.width * 0.26, rect.height * 0.14);
  final boxRect = Rect.fromLTWH(
    rect.left + rect.width * 0.14,
    rect.top + rect.height * 0.055,
    boxSize,
    boxSize,
  );
  final box = RRect.fromRectAndRadius(boxRect, const Radius.circular(2));
  canvas.drawRRect(box, _fill(p.paper));
  canvas.drawRRect(box, _stroke(p.deep.withValues(alpha: 0.45), 0.8));
  _drawCross(canvas, boxRect.center, boxSize * 0.58, p.deep);

  final hx = boxRect.right + rect.width * 0.09;
  canvas.drawLine(
    Offset(hx, rect.top + rect.height * 0.11),
    Offset(rect.right - rect.width * 0.14, rect.top + rect.height * 0.11),
    _stroke(p.pen.withValues(alpha: 0.45), 1.1),
  );
  canvas.drawLine(
    Offset(hx, rect.top + rect.height * 0.155),
    Offset(rect.right - rect.width * 0.28, rect.top + rect.height * 0.155),
    _stroke(p.pen.withValues(alpha: 0.3), 0.9),
  );

  final startY = rect.top + rect.height * 0.37;
  const lineCount = 4;
  for (var i = 0; i < lineCount; i++) {
    final y = startY + i * rect.height * 0.115;
    if (y > rect.bottom - rect.height * 0.2) break;
    final widthFactor = i == 0
        ? 0.68
        : i == lineCount - 1
        ? 0.5
        : 0.58;
    canvas.drawLine(
      Offset(rect.left + rect.width * 0.16, y),
      Offset(rect.left + rect.width * (0.16 + widthFactor), y),
      _stroke(p.pen.withValues(alpha: 0.28), 0.9),
    );
  }

  final sigY = rect.bottom - rect.height * 0.11;
  canvas.drawLine(
    Offset(rect.left + rect.width * 0.5, sigY),
    Offset(rect.right - rect.width * 0.14, sigY),
    _stroke(p.pen.withValues(alpha: 0.28), 0.9),
  );
}

// ---------------------------------------------------------------------------
// Plates
// ---------------------------------------------------------------------------

void _drawMedication(Canvas canvas, _Palette p) {
  _drawCapsule(
    canvas,
    const Offset(108, 80),
    84,
    36,
    -0.55,
    p,
    body: p.paper,
    half: p.clinicalWash,
    outline: p.deep,
    strokeWidth: 1.9,
  );
  _drawTablet(
    canvas,
    const Offset(62, 110),
    20,
    p,
    body: p.warmWash,
    outline: p.warm,
    scored: true,
    strokeWidth: 1.7,
  );
  _drawTablet(
    canvas,
    const Offset(160, 44),
    9.5,
    p,
    body: p.paper,
    outline: p.deep,
    scored: true,
    strokeWidth: 1.4,
  );
  const crossCenter = Offset(46, 46);
  canvas.drawCircle(
    crossCenter,
    14,
    _fill(p.wash.withValues(alpha: 0.75)),
  );
  canvas.drawCircle(
    crossCenter,
    14,
    _stroke(p.deep.withValues(alpha: 0.55), 1.1),
  );
  _drawCross(canvas, crossCenter, 13, p.deep);
  for (var i = 0; i < 3; i++) {
    final x = 134.0 + i * 12;
    canvas.drawLine(
      Offset(x, 118),
      Offset(x + 7, 118),
      _stroke(p.pen.withValues(alpha: 0.25), 0.9),
    );
  }
  canvas.drawCircle(const Offset(176, 122), 2.4, _fill(p.warm.withValues(alpha: 0.65)));
}

void _drawMedicineCabinet(Canvas canvas, _Palette p) {
  // Shelf slab and brackets.
  canvas.drawLine(
    const Offset(22, 137),
    const Offset(198, 137),
    _stroke(p.deep.withValues(alpha: 0.82), 2),
  );
  canvas.drawLine(
    const Offset(34, 137),
    const Offset(34, 146),
    _stroke(p.deep.withValues(alpha: 0.45), 1.2),
  );
  canvas.drawLine(
    const Offset(186, 137),
    const Offset(186, 146),
    _stroke(p.deep.withValues(alpha: 0.45), 1.2),
  );

  _drawBottle(canvas, const Rect.fromLTWH(38, 66, 36, 66), p);
  _drawBottle(canvas, const Rect.fromLTWH(88, 76, 44, 56), p);
  _drawBlister(
    canvas,
    const Rect.fromLTWH(150, 64, 38, 68),
    p,
    cols: 2,
    rows: 3,
    corner: 5,
    alternateCapsule: true,
  );

  // Loose dose details resting on the shelf in front.
  _drawTablet(
    canvas,
    const Offset(81, 132),
    4.2,
    p,
    body: p.clinicalWash,
    outline: p.clinical,
    scored: false,
    strokeWidth: 1.1,
  );
  _drawCapsule(
    canvas,
    const Offset(143, 131),
    18,
    7,
    0.4,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.warm,
    strokeWidth: 1.1,
  );
}

void _drawPillbox(Canvas canvas, _Palette p) {
  // Daylight arc behind the organiser.
  canvas.drawArc(
    const Rect.fromLTRB(64, 46, 156, 138),
    math.pi,
    math.pi,
    false,
    _stroke(p.clinical.withValues(alpha: 0.4), 1),
  );
  for (final angle in [-2.55, -2.0, -1.57, -1.14, -0.59]) {
    final direction = Offset(math.cos(angle), math.sin(angle));
    final inner = const Offset(110, 92) + direction * 47;
    final outer = const Offset(110, 92) + direction * 54;
    canvas.drawLine(
      inner,
      outer,
      _stroke(p.clinical.withValues(alpha: 0.45), 1.1),
    );
  }

  // Case body.
  final body = RRect.fromRectAndRadius(
    const Rect.fromLTWH(34, 76, 152, 52),
    const Radius.circular(11),
  );
  canvas.drawRRect(body, _fill(p.paper));
  canvas.drawRRect(body, _stroke(p.deep, 1.8));
  canvas.drawLine(
    const Offset(39, 116),
    const Offset(181, 116),
    _stroke(p.deep.withValues(alpha: 0.22), 1),
  );

  const compartmentWidth = 31.0;
  for (var i = 0; i < 4; i++) {
    final x = 39 + i * 36.5;
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, 62, compartmentWidth, 13),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      lid,
      _fill(i.isEven ? p.wash.withValues(alpha: 0.85) : p.paper),
    );
    canvas.drawRRect(lid, _stroke(p.deep, 1.4));
    canvas.drawLine(
      Offset(x + compartmentWidth / 2 - 3, 66),
      Offset(x + compartmentWidth / 2 + 3, 66),
      _stroke(p.deep.withValues(alpha: 0.4), 1.1),
    );

    final compartment = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, 80, compartmentWidth, 34),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      compartment,
      _fill(p.clinicalWash.withValues(alpha: i.isEven ? 0.45 : 0.22)),
    );
    canvas.drawRRect(
      compartment,
      _stroke(p.deep.withValues(alpha: 0.55), 1.1),
    );
  }

  // Compartment 1: two-tone capsule.
  _drawCapsule(
    canvas,
    const Offset(54.5, 97),
    24,
    10,
    -0.6,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.deep,
    strokeWidth: 1.4,
  );

  // Compartment 2: scored tablets.
  for (final center in const [Offset(84, 94), Offset(98, 101)]) {
    _drawTablet(
      canvas,
      center,
      5.2,
      p,
      body: p.paper,
      outline: p.clinical,
      scored: true,
      strokeWidth: 1.2,
    );
  }

  // Compartment 3: single round tablet.
  _drawTablet(
    canvas,
    const Offset(129.5, 97),
    7,
    p,
    body: p.warmWash,
    outline: p.warm,
    scored: true,
    strokeWidth: 1.3,
  );

  // Compartment 4 intentionally empty; a small dotted target hints at use.
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4;
    canvas.drawCircle(
      Offset(166 + math.cos(angle) * 7, 97 + math.sin(angle) * 7),
      0.9,
      _fill(p.pen.withValues(alpha: 0.22)),
    );
  }

  // Capsule resting above the box.
  _drawCapsule(
    canvas,
    const Offset(176, 46),
    22,
    9,
    0.55,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.warm,
    strokeWidth: 1.3,
  );
  canvas.drawCircle(
    const Offset(158, 38),
    1.5,
    _fill(p.warm.withValues(alpha: 0.55)),
  );
}

void _drawPharmacy(Canvas canvas, _Palette p) {
  // Location pin sheltering a bold pharmacy cross.
  final pin = Path()
    ..moveTo(110, 141)
    ..cubicTo(97, 123, 70, 104, 70, 76)
    ..cubicTo(70, 53, 88, 36, 110, 36)
    ..cubicTo(132, 36, 150, 53, 150, 76)
    ..cubicTo(150, 103, 123, 123, 110, 141)
    ..close();
  canvas.drawPath(pin, _fill(p.paper));
  canvas.drawPath(pin, _stroke(p.deep, 2));
  canvas.drawCircle(
    const Offset(110, 76),
    28,
    _fill(p.clinicalWash.withValues(alpha: 0.55)),
  );
  canvas.drawCircle(
    const Offset(110, 76),
    28,
    _stroke(p.deep.withValues(alpha: 0.55), 1.1),
  );
  _drawCross(canvas, const Offset(110, 76), 34, p.deep);

  // Small medication details resting on either side of the pin.
  _drawCapsule(
    canvas,
    const Offset(54, 134),
    22,
    9,
    -0.3,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.warm,
    strokeWidth: 1.2,
  );
  _drawTablet(
    canvas,
    const Offset(166, 135),
    5.5,
    p,
    body: p.paper,
    outline: p.clinical,
    scored: false,
    strokeWidth: 1.1,
  );
  canvas.drawCircle(
    const Offset(110, 27),
    1.8,
    _fill(p.warm.withValues(alpha: 0.7)),
  );
}

void _drawAgenda(Canvas canvas, _Palette p) {
  final page = RRect.fromRectAndRadius(
    const Rect.fromLTWH(54, 46, 114, 96),
    const Radius.circular(9),
  );

  // Ribbon bookmark tucked under the page.
  final ribbon = Path()
    ..moveTo(142, 128)
    ..lineTo(151, 128)
    ..lineTo(151, 153)
    ..lineTo(146.5, 148.5)
    ..lineTo(142, 153)
    ..close();
  canvas.drawPath(ribbon, _fill(p.warmWash));
  canvas.drawPath(ribbon, _stroke(p.warm, 1.3));

  // Page surface.
  canvas.drawRRect(page, _fill(p.paper));
  canvas.drawRRect(page, _stroke(p.deep, 1.8));

  // Binding band clipped to the page.
  canvas.save();
  canvas.clipRRect(page);
  canvas.drawRect(
    const Rect.fromLTWH(54, 46, 114, 20),
    _fill(p.warmWash.withValues(alpha: 0.55)),
  );
  canvas.restore();
  canvas.drawLine(
    const Offset(55, 66),
    const Offset(167, 66),
    _stroke(p.deep.withValues(alpha: 0.5), 1.2),
  );

  // Binding rings.
  for (var i = 0; i < 6; i++) {
    final x = 65 + i * 16.0;
    final ring = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, 42, 5, 12),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(ring, _fill(p.paper));
    canvas.drawRRect(ring, _stroke(p.pen, 1.3));
  }

  // Date grid (decorative cells, no invented numbers).
  for (var row = 0; row < 4; row++) {
    for (var col = 0; col < 5; col++) {
      final cell = Rect.fromLTWH(65 + col * 18.2, 76 + row * 12.6, 13, 8.5);
      final rrect = RRect.fromRectAndRadius(cell, const Radius.circular(2));
      final highlighted = row == 1 && col == 2;
      final today = row == 0 && col == 1;
      canvas.drawRRect(
        rrect,
        _fill(
          highlighted
              ? p.warmWash.withValues(alpha: 0.95)
              : today
              ? p.deep.withValues(alpha: 0.86)
              : p.wash.withValues(alpha: 0.62),
        ),
      );
      if (highlighted) {
        canvas.drawCircle(cell.center, 1.8, _fill(p.warm));
      }
      if (today) {
        canvas.drawCircle(cell.center, 1.7, _fill(p.paper));
      }
    }
  }

  // Small capsule resting against the lower right corner.
  _drawCapsule(
    canvas,
    const Offset(173, 132),
    26,
    10,
    -0.5,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.warm,
    strokeWidth: 1.2,
  );
}

void _drawHistory(Canvas canvas, _Palette p) {
  final page = RRect.fromRectAndRadius(
    const Rect.fromLTWH(58, 34, 96, 110),
    const Radius.circular(8),
  );
  canvas.drawRRect(page, _fill(p.paper));
  canvas.drawRRect(page, _stroke(p.deep, 1.8));

  // Clipboard clip.
  final clip = RRect.fromRectAndRadius(
    const Rect.fromLTWH(88, 27, 36, 13),
    const Radius.circular(4),
  );
  canvas.drawRRect(clip, _fill(p.wash.withValues(alpha: 0.9)));
  canvas.drawRRect(clip, _stroke(p.deep, 1.5));
  canvas.drawCircle(const Offset(106, 33.5), 2.3, _fill(p.paper));
  canvas.drawCircle(const Offset(106, 33.5), 2.3, _stroke(p.deep, 1.1));

  // Prescription header: cross box and ruled lines.
  final box = RRect.fromRectAndRadius(
    const Rect.fromLTWH(69, 48, 15, 15),
    const Radius.circular(2.5),
  );
  canvas.drawRRect(box, _fill(p.clinicalWash.withValues(alpha: 0.8)));
  canvas.drawRRect(box, _stroke(p.deep.withValues(alpha: 0.5), 0.9));
  _drawCross(canvas, box.center, 9, p.deep);
  canvas.drawLine(
    const Offset(91, 53),
    const Offset(143, 53),
    _stroke(p.deep.withValues(alpha: 0.55), 1.5),
  );
  canvas.drawLine(
    const Offset(91, 59),
    const Offset(128, 59),
    _stroke(p.pen.withValues(alpha: 0.32), 1.0),
  );
  canvas.drawLine(
    const Offset(69, 71),
    const Offset(143, 71),
    _stroke(p.pen.withValues(alpha: 0.22), 1.0),
  );

  // Editorial timeline rail with three real-looking states: recorded,
  // partial and missed.
  canvas.drawLine(
    const Offset(78, 85),
    const Offset(78, 119),
    _stroke(p.deep.withValues(alpha: 0.26), 1.2),
  );

  // Row 1 — recorded.
  const recorded = Offset(78, 85);
  canvas.drawCircle(recorded, 6, _fill(p.deep));
  final check = Path()
    ..moveTo(75.4, 85.2)
    ..lineTo(77.5, 87.3)
    ..lineTo(81, 83.3);
  canvas.drawPath(check, _stroke(p.paper, 1.4));
  canvas.drawLine(
    const Offset(91, 82.5),
    const Offset(132, 82.5),
    _stroke(p.deep.withValues(alpha: 0.45), 1.2),
  );
  canvas.drawLine(
    const Offset(91, 88.5),
    const Offset(124, 88.5),
    _stroke(p.pen.withValues(alpha: 0.28), 0.9),
  );
  _drawCapsule(
    canvas,
    const Offset(141, 85),
    15,
    6,
    -0.6,
    p,
    body: p.paper,
    half: p.clinicalWash,
    outline: p.clinical,
    strokeWidth: 1.0,
  );

  // Row 2 — partial (half-filled marker).
  const partialCenter = Offset(78, 102);
  canvas.drawCircle(partialCenter, 6, _fill(p.warmWash));
  canvas.save();
  canvas.clipPath(
    Path()..addOval(Rect.fromCircle(center: partialCenter, radius: 6)),
  );
  canvas.drawRect(
    const Rect.fromLTWH(72, 96, 6, 12),
    _fill(p.warm.withValues(alpha: 0.55)),
  );
  canvas.restore();
  canvas.drawCircle(partialCenter, 6, _stroke(p.warm, 1.3));
  canvas.drawLine(
    const Offset(91, 99.5),
    const Offset(129, 99.5),
    _stroke(p.deep.withValues(alpha: 0.4), 1.2),
  );
  canvas.drawLine(
    const Offset(91, 105.5),
    const Offset(120, 105.5),
    _stroke(p.pen.withValues(alpha: 0.28), 0.9),
  );
  _drawTablet(
    canvas,
    const Offset(141, 102),
    4.4,
    p,
    body: p.warmWash,
    outline: p.warm,
    scored: false,
    strokeWidth: 1.0,
  );

  // Row 3 — missed (hollow marker with a dash).
  const missedCenter = Offset(78, 119);
  canvas.drawCircle(missedCenter, 6, _fill(p.paper));
  canvas.drawCircle(
    missedCenter,
    6,
    _stroke(p.pen.withValues(alpha: 0.45), 1.2),
  );
  canvas.drawLine(
    const Offset(75.5, 119),
    const Offset(80.5, 119),
    _stroke(p.pen.withValues(alpha: 0.55), 1.2),
  );
  canvas.drawLine(
    const Offset(91, 116.5),
    const Offset(126, 116.5),
    _stroke(p.deep.withValues(alpha: 0.32), 1.2),
  );
  canvas.drawLine(
    const Offset(91, 122.5),
    const Offset(116, 122.5),
    _stroke(p.pen.withValues(alpha: 0.24), 0.9),
  );
  _drawTablet(
    canvas,
    const Offset(141, 119),
    4.4,
    p,
    body: p.paper,
    outline: p.pen.withValues(alpha: 0.5),
    scored: false,
    strokeWidth: 1.0,
  );

  // Validation seal overlapping the lower right of the sheet.
  const seal = Offset(164, 124);
  canvas.drawCircle(seal, 19, _fill(p.warmWash.withValues(alpha: 0.95)));
  canvas.drawCircle(seal, 19, _stroke(p.warm, 1.6));
  canvas.drawCircle(seal, 14.5, _stroke(p.warm.withValues(alpha: 0.55), 0.9));
  final sealCheck = Path()
    ..moveTo(156, 124)
    ..lineTo(162.5, 130.5)
    ..lineTo(173.5, 118);
  canvas.drawPath(sealCheck, _stroke(p.warm, 2.3));
}

void _drawSearchEmpty(Canvas canvas, _Palette p) {
  _drawBlister(
    canvas,
    const Rect.fromLTWH(34, 56, 70, 78),
    p,
    cols: 2,
    rows: 3,
    corner: 6,
    alternateCapsule: true,
  );

  const lens = Offset(146, 80);
  canvas.drawCircle(lens, 25, _fill(p.paper.withValues(alpha: 0.82)));
  canvas.drawCircle(lens, 25, _stroke(p.deep, 2.4));
  canvas.drawCircle(lens, 20.5, _stroke(p.deep.withValues(alpha: 0.26), 0.9));
  _drawTablet(
    canvas,
    lens,
    8,
    p,
    body: p.warmWash,
    outline: p.warm,
    scored: true,
    strokeWidth: 1.4,
  );
  canvas.drawArc(
    Rect.fromCircle(center: lens, radius: 17.5),
    -2.55,
    0.95,
    false,
    _stroke(p.deep.withValues(alpha: 0.45), 1.5),
  );
  canvas.drawLine(
    const Offset(164, 99),
    const Offset(186, 123),
    _stroke(p.deep, 5),
  );
  canvas.drawLine(
    const Offset(164, 99),
    const Offset(186, 123),
    _stroke(p.paper.withValues(alpha: 0.45), 1.1),
  );
}

void _drawWelcome(Canvas canvas, _Palette p) {
  // Prescription sheet at the back left.
  _drawSheet(canvas, const Rect.fromLTWH(40, 34, 52, 66), p);

  // Blister pack in front of the sheet.
  _drawBlister(
    canvas,
    const Rect.fromLTWH(30, 94, 66, 44),
    p,
    cols: 2,
    rows: 2,
    alternateCapsule: true,
  );

  // Medicine bottle, the tallest anchor of the composition.
  _drawBottle(canvas, const Rect.fromLTWH(126, 68, 54, 68), p);

  // Loose capsules in the foreground.
  _drawCapsule(
    canvas,
    const Offset(96, 136),
    44,
    16,
    -0.16,
    p,
    body: p.paper,
    half: p.warmWash,
    outline: p.deep,
    strokeWidth: 1.5,
  );
  _drawCapsule(
    canvas,
    const Offset(102, 50),
    30,
    12,
    0.55,
    p,
    body: p.paper,
    half: p.clinicalWash,
    outline: p.deep,
    strokeWidth: 1.3,
  );

  // Subtle medical cross seal in the upper right.
  const seal = Offset(188, 54);
  canvas.drawCircle(seal, 13, _fill(p.wash.withValues(alpha: 0.8)));
  canvas.drawCircle(seal, 13, _stroke(p.deep.withValues(alpha: 0.45), 1));
  _drawCross(canvas, seal, 12, p.deep);

  _drawTablet(
    canvas,
    const Offset(70, 30),
    5,
    p,
    body: p.warmWash,
    outline: p.warm,
    scored: false,
    strokeWidth: 1.1,
  );
  canvas.drawCircle(
    const Offset(186, 108),
    2.2,
    _fill(p.warm.withValues(alpha: 0.6)),
  );
}

// ---------------------------------------------------------------------------
// Frames, paper and gauges
// ---------------------------------------------------------------------------

class _CapsuleProgressPainter extends CustomPainter {
  const _CapsuleProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.borderColor,
    required this.onDark,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final Color borderColor;
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final radius = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(track, _fill(trackColor));
    if (progress > 0) {
      canvas.save();
      canvas.clipRRect(track);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width * progress, size.height),
        _fill(color),
      );
      canvas.restore();
    }
    // Fine score lines echo the dividing line on a two-tone capsule.
    final score = _stroke(
      borderColor.withValues(alpha: onDark ? 0.28 : 0.42),
      0.9,
    );
    for (final fraction in const [0.25, 0.5, 0.75]) {
      final x = size.width * fraction;
      canvas.drawLine(
        Offset(x, size.height * 0.24),
        Offset(x, size.height * 0.76),
        score,
      );
    }
    canvas.drawRRect(
      track.deflate(0.5),
      _stroke(borderColor.withValues(alpha: onDark ? 0.34 : 0.7), 1),
    );
  }

  @override
  bool shouldRepaint(covariant _CapsuleProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.onDark != onDark;
}

class _PlateFramePainter extends CustomPainter {
  const _PlateFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(DwaRadius.md),
    );
    canvas.drawRRect(
      outer,
      _fill(DwaColors.surfaceMuted.withValues(alpha: 0.38)),
    );
    canvas.drawRRect(outer, _stroke(DwaColors.border, 1));

    final inset = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(4.5),
      const Radius.circular(DwaRadius.sm),
    );
    canvas.drawRRect(
      inset,
      _stroke(DwaColors.borderStrong.withValues(alpha: 0.45), 0.8),
    );

    // Small corner crop marks like a printed pharmaceutical journal plate.
    final tick = _stroke(DwaColors.borderStrong.withValues(alpha: 0.75), 1);
    const a = 11.0;
    const b = 17.0;
    for (final (x, y, dx, dy) in [
      (a, b, 1.0, 0.0),
      (a, b, 0.0, 1.0),
      (size.width - a, b, -1.0, 0.0),
      (size.width - a, b, 0.0, 1.0),
      (a, size.height - b, 1.0, 0.0),
      (a, size.height - b, 0.0, -1.0),
      (size.width - a, size.height - b, -1.0, 0.0),
      (size.width - a, size.height - b, 0.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * 5, y + dy * 5), tick);
    }
  }

  @override
  bool shouldRepaint(covariant _PlateFramePainter oldDelegate) => false;
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, _fill(DwaColors.canvas));
    // A sparse, deterministic scattering of paper fibres and specks. It is
    // intentionally very low contrast so text contrast is unaffected.
    final speckA = _fill(DwaColors.ink.withValues(alpha: 0.028));
    final speckB = _fill(DwaColors.editorial.withValues(alpha: 0.022));
    final fibre = _stroke(DwaColors.ink.withValues(alpha: 0.026), 0.7);
    for (var i = 0; i < 64; i++) {
      final fx = ((i * 73 + 19) % 101) / 101;
      final fy = ((i * 37 + 11) % 97) / 97;
      final x = fx * size.width;
      final y = fy * size.height;
      final radius = 0.55 + ((i * 13) % 5) * 0.16;
      canvas.drawCircle(Offset(x, y), radius, i % 5 == 0 ? speckB : speckA);
    }
    for (var i = 0; i < 10; i++) {
      final x = ((i * 97 + 31) % 103) / 103 * size.width;
      final y = ((i * 53 + 7) % 89) / 89 * size.height;
      final length = 7.0 + (i % 4) * 3.5;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + length, y + ((i % 3) - 1) * 1.4),
        fibre,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) => false;
}

class _DoseSealPainter extends CustomPainter {
  const _DoseSealPainter({required this.progress, required this.onDark});

  final double progress;
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final tickColor = onDark
        ? DwaColors.onPrimary.withValues(alpha: 0.34)
        : DwaColors.ink.withValues(alpha: 0.24);
    final trackColor = onDark
        ? DwaColors.onPrimary.withValues(alpha: 0.18)
        : DwaColors.surfaceMuted;
    final progressColor = onDark ? DwaColors.onPrimary : DwaColors.primary;

    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi / 12;
      final outer =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 1);
      final inner =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 4.2);
      canvas.drawLine(
        inner,
        outer,
        _stroke(tickColor, i % 6 == 0 ? 1.5 : 0.9),
      );
    }

    final ringRadius = radius - 10;
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);
    canvas.drawCircle(center, ringRadius, _stroke(trackColor, 2.4));
    if (progress > 0) {
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        _stroke(progressColor, 5.4),
      );
    }
    canvas.drawCircle(
      center,
      ringRadius,
      _stroke(
        onDark
            ? DwaColors.onPrimary.withValues(alpha: 0.28)
            : DwaColors.primary.withValues(alpha: 0.16),
        0.8,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _DoseSealPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.onDark != onDark;
}

class _DwaGlyphPainter extends CustomPainter {
  const _DwaGlyphPainter({
    required this.glyph,
    required this.color,
    required this.filled,
  });

  final DwaGlyph glyph;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    // Glyphs are drawn on a 24x24 grid and scaled to the requested size.
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.translate(
      (size.width - 24 * scale) / 2,
      (size.height - 24 * scale) / 2,
    );
    canvas.scale(scale);
    final stroke = _stroke(color, filled ? 2 : 1.75);
    final wash = filled ? _fill(color.withValues(alpha: 0.13)) : null;

    switch (glyph) {
      case DwaGlyph.home:
        final house = Path()
          ..moveTo(4, 11.2)
          ..lineTo(12, 4.6)
          ..lineTo(20, 11.2)
          ..lineTo(20, 19.4)
          ..quadraticBezierTo(20, 20.4, 19, 20.4)
          ..lineTo(5, 20.4)
          ..quadraticBezierTo(4, 20.4, 4, 19.4)
          ..close();
        if (wash != null) canvas.drawPath(house, wash);
        canvas.drawPath(house, stroke);
        // A small medical cross inside reminds that this is the household
        // health cabinet, not a generic home.
        _drawCross(canvas, const Offset(12, 15.4), 5.6, color);
      case DwaGlyph.inventory:
        final bottle = RRect.fromRectAndRadius(
          const Rect.fromLTWH(6.4, 8.4, 11.2, 11.8),
          const Radius.circular(3),
        );
        if (wash != null) canvas.drawRRect(bottle, wash);
        canvas.drawRRect(bottle, stroke);
        final cap = RRect.fromRectAndRadius(
          const Rect.fromLTWH(8.4, 4.4, 7.2, 4),
          const Radius.circular(1.4),
        );
        if (wash != null) canvas.drawRRect(cap, wash);
        canvas.drawRRect(cap, stroke);
        canvas.drawLine(
          const Offset(9.6, 13.2),
          const Offset(14.4, 13.2),
          _stroke(color, 1.4),
        );
        canvas.drawLine(
          const Offset(12, 10.8),
          const Offset(12, 15.6),
          _stroke(color, 1.4),
        );
        canvas.drawLine(
          const Offset(9.6, 17),
          const Offset(14.4, 17),
          _stroke(color, 1.2),
        );
      case DwaGlyph.pillbox:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-0.65);
        final capsule = RRect.fromRectAndRadius(
          const Rect.fromLTRB(-8.4, -4.2, 8.4, 4.2),
          const Radius.circular(4.2),
        );
        if (wash != null) canvas.drawRRect(capsule, wash);
        canvas.save();
        canvas.clipRRect(capsule);
        if (filled) {
          canvas.drawRect(
            const Rect.fromLTRB(-9, -5, 0, 5),
            _fill(color.withValues(alpha: 0.28)),
          );
        }
        canvas.restore();
        canvas.drawRRect(capsule, stroke);
        canvas.drawLine(
          const Offset(0, -4),
          const Offset(0, 4),
          _stroke(color, 1.5),
        );
        canvas.restore();
      case DwaGlyph.pharmacy:
        // Recognisable pharmacy cross inside a softly squared sign.
        final tile = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.6, 3.6, 16.8, 16.8),
          const Radius.circular(4.8),
        );
        if (wash != null) canvas.drawRRect(tile, wash);
        canvas.drawRRect(tile, stroke);
        _drawCross(canvas, const Offset(12, 12), 9.6, color);
      case DwaGlyph.agenda:
        final page = RRect.fromRectAndRadius(
          const Rect.fromLTWH(4.4, 5.8, 15.2, 14.4),
          const Radius.circular(2.6),
        );
        if (wash != null) canvas.drawRRect(page, wash);
        canvas.drawRRect(page, stroke);
        canvas.drawLine(
          const Offset(5, 9.8),
          const Offset(19, 9.8),
          _stroke(color, 1.5),
        );
        canvas.drawLine(
          const Offset(8.2, 3.8),
          const Offset(8.2, 7.2),
          _stroke(color, 1.8),
        );
        canvas.drawLine(
          const Offset(15.8, 3.8),
          const Offset(15.8, 7.2),
          _stroke(color, 1.8),
        );
        canvas.drawCircle(const Offset(9, 13.6), 1.25, _fill(color));
        canvas.drawCircle(
          const Offset(12.6, 16.2),
          1.05,
          _fill(color.withValues(alpha: 0.65)),
        );
      case DwaGlyph.search:
        final lens = Rect.fromCircle(
          center: const Offset(10.4, 10.4),
          radius: 6.4,
        );
        if (filled) canvas.drawOval(lens, _fill(color.withValues(alpha: 0.12)));
        canvas.drawOval(lens, stroke);
        canvas.drawLine(
          const Offset(15.4, 15.4),
          const Offset(20, 20),
          _stroke(color, 2.2),
        );
      case DwaGlyph.check:
        if (filled) {
          canvas.drawCircle(
            const Offset(12, 12),
            8.8,
            _fill(color.withValues(alpha: 0.14)),
          );
        }
        canvas.drawCircle(const Offset(12, 12), 8.8, stroke);
        final check = Path()
          ..moveTo(7.8, 12.2)
          ..lineTo(10.8, 15.2)
          ..lineTo(16.4, 9);
        canvas.drawPath(check, _stroke(color, 2));
      case DwaGlyph.history:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12), radius: 7.8),
          -math.pi * 0.82,
          math.pi * 1.45,
          false,
          stroke,
        );
        final arrow = Path()
          ..moveTo(3.4, 7.4)
          ..lineTo(3.6, 11.6)
          ..lineTo(7.7, 10.6);
        canvas.drawPath(arrow, _stroke(color, 1.8));
        canvas.drawLine(
          const Offset(12, 8.2),
          const Offset(12, 12.2),
          _stroke(color, 1.7),
        );
        canvas.drawLine(
          const Offset(12, 12.2),
          const Offset(15, 14),
          _stroke(color, 1.7),
        );
      case DwaGlyph.tablet:
        final pill = Rect.fromCircle(center: const Offset(12, 12), radius: 7.2);
        if (wash != null) canvas.drawOval(pill, wash);
        canvas.drawOval(pill, stroke);
        canvas.drawLine(
          const Offset(7.4, 12),
          const Offset(16.6, 12),
          _stroke(color, 1.4),
        );
      case DwaGlyph.prescription:
        final sheet = RRect.fromRectAndRadius(
          const Rect.fromLTWH(5.4, 3.8, 13.2, 16.4),
          const Radius.circular(2.4),
        );
        if (wash != null) canvas.drawRRect(sheet, wash);
        canvas.drawRRect(sheet, stroke);
        _drawCross(canvas, const Offset(9.2, 8.4), 4.4, color);
        canvas.drawLine(
          const Offset(12.2, 7.4),
          const Offset(16, 7.4),
          _stroke(color, 1.3),
        );
        canvas.drawLine(
          const Offset(8.4, 12.6),
          const Offset(16, 12.6),
          _stroke(color, 1.3),
        );
        canvas.drawLine(
          const Offset(8.4, 15.8),
          const Offset(13.6, 15.8),
          _stroke(color, 1.3),
        );
      case DwaGlyph.dosage:
        // Measuring spoon with a subtle graduation line.
        final bowl = Path()
          ..moveTo(4.6, 14.6)
          ..cubicTo(4.6, 11.8, 6.8, 10.4, 9.4, 10.4)
          ..cubicTo(12, 10.4, 13.8, 12, 13.8, 14.6)
          ..cubicTo(13.8, 17.4, 11.8, 19.2, 9.2, 19.2)
          ..cubicTo(6.6, 19.2, 4.6, 17.4, 4.6, 14.6)
          ..close();
        if (wash != null) canvas.drawPath(bowl, wash);
        canvas.drawPath(bowl, stroke);
        canvas.drawLine(
          const Offset(13.2, 13.2),
          const Offset(19.6, 6.6),
          _stroke(color, 2.1),
        );
        canvas.drawLine(
          const Offset(6.4, 14.6),
          const Offset(12, 14.6),
          _stroke(color, 1.3),
        );
      case DwaGlyph.morning:
        // Sunrise over a horizon line.
        final arc = Rect.fromCircle(center: const Offset(12, 17.5), radius: 5.2);
        if (wash != null) canvas.drawArc(arc, math.pi, math.pi, true, wash);
        canvas.drawArc(arc, math.pi, math.pi, false, stroke);
        canvas.drawLine(
          const Offset(3.6, 18),
          const Offset(20.4, 18),
          _stroke(color, 1.7),
        );
        canvas.drawLine(
          const Offset(12, 5.4),
          const Offset(12, 8.4),
          _stroke(color, 1.5),
        );
        canvas.drawLine(
          const Offset(5.6, 9.2),
          const Offset(7.6, 11),
          _stroke(color, 1.5),
        );
        canvas.drawLine(
          const Offset(18.4, 9.2),
          const Offset(16.4, 11),
          _stroke(color, 1.5),
        );
      case DwaGlyph.afternoon:
        final sun = Rect.fromCircle(center: const Offset(12, 12), radius: 4.1);
        if (wash != null) canvas.drawOval(sun, wash);
        canvas.drawOval(sun, stroke);
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          final direction = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(
            const Offset(12, 12) + direction * 6.6,
            const Offset(12, 12) + direction * 9.2,
            _stroke(color, 1.5),
          );
        }
      case DwaGlyph.evening:
        final moon = Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.4))
          ..addOval(
            Rect.fromCircle(center: const Offset(15.8, 9.2), radius: 6.2),
          )
          ..fillType = PathFillType.evenOdd;
        if (wash != null) canvas.drawPath(moon, wash);
        final crescent = Path.combine(
          PathOperation.difference,
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.4)),
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(15.8, 9.2), radius: 6.2)),
        );
        canvas.drawPath(crescent, stroke);
        canvas.drawLine(
          const Offset(17.4, 16),
          const Offset(17.4, 18.6),
          _stroke(color, 1.2),
        );
        canvas.drawLine(
          const Offset(16.1, 17.3),
          const Offset(18.7, 17.3),
          _stroke(color, 1.2),
        );
      case DwaGlyph.reminder:
        final dial = Rect.fromCircle(center: const Offset(12, 13), radius: 6.2);
        if (wash != null) canvas.drawOval(dial, wash);
        canvas.drawOval(dial, stroke);
        canvas.drawLine(
          const Offset(12, 9.6),
          const Offset(12, 13),
          _stroke(color, 1.7),
        );
        canvas.drawLine(
          const Offset(12, 13),
          const Offset(14.6, 14.6),
          _stroke(color, 1.7),
        );
        canvas.drawLine(
          const Offset(5.2, 6),
          const Offset(7.4, 7.8),
          _stroke(color, 1.8),
        );
        canvas.drawLine(
          const Offset(18.8, 6),
          const Offset(16.6, 7.8),
          _stroke(color, 1.8),
        );
        canvas.drawLine(
          const Offset(8, 20.4),
          const Offset(9.4, 18.8),
          _stroke(color, 1.6),
        );
        canvas.drawLine(
          const Offset(16, 20.4),
          const Offset(14.6, 18.8),
          _stroke(color, 1.6),
        );
      case DwaGlyph.progress:
        // Capsule-shaped progress gauge, half-filled when highlighted.
        final capsule = RRect.fromRectAndRadius(
          const Rect.fromLTRB(8.2, 3.6, 15.8, 20.4),
          const Radius.circular(3.8),
        );
        canvas.drawRRect(capsule, stroke);
        canvas.save();
        canvas.clipRRect(capsule);
        canvas.drawRect(
          const Rect.fromLTWH(8, 12, 8, 9),
          _fill(color.withValues(alpha: filled ? 0.42 : 0.2)),
        );
        canvas.restore();
        canvas.drawLine(
          const Offset(8.8, 12),
          const Offset(15.2, 12),
          _stroke(color, 1.3),
        );
      case DwaGlyph.household:
        final firstHead = Rect.fromCircle(
          center: const Offset(9, 9),
          radius: 2.6,
        );
        if (wash != null) {
          canvas.drawCircle(const Offset(9, 9), 2.6, wash);
        }
        canvas.drawOval(firstHead, stroke);
        final shoulders = Path()
          ..moveTo(4.2, 19)
          ..cubicTo(4.2, 15.2, 6.4, 13.6, 9, 13.6)
          ..cubicTo(11.6, 13.6, 13.8, 15.2, 13.8, 19);
        canvas.drawPath(shoulders, stroke);
        canvas.drawCircle(const Offset(16.2, 10), 2.2, _stroke(color, 1.5));
        final second = Path()
          ..moveTo(15.2, 13.8)
          ..cubicTo(17.8, 13.8, 19.6, 15.4, 19.6, 18.4);
        canvas.drawPath(second, _stroke(color, 1.5));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DwaGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}
