part of '../main.dart';

// ---------------------------------------------------------------------------
// Missed doses history and finished treatments
// ---------------------------------------------------------------------------

class _MissedDosesPage extends ConsumerWidget {
  const _MissedDosesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final missed = ref.watch(missedDosesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Prises oubliées')),
      body: missed.when(
        loading: () => const _HistorySkeleton(),
        error: (error, _) => DwaErrorState(
          title: 'Historique indisponible',
          message: 'Impossible de charger l’historique.',
          detail: _messageFor(error),
          onRetry: () => ref.invalidate(missedDosesProvider),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                DwaSpacing.screen,
                DwaSpacing.sm,
                DwaSpacing.screen,
                DwaSpacing.xxxl,
              ),
              children: [
                Text(
                  '14 derniers jours. Une prise est « oubliée » lorsqu’elle '
                  'n’a pas été cochée le jour prévu.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: DwaColors.inkMuted,
                  ),
                ),
                const SizedBox(height: DwaSpacing.lg),
                const _EmptyState(
                  icon: Icons.task_alt,
                  illustration: DwaIllustrationKind.history,
                  plateCaption: 'PL. VI · REGISTRE DES PRISES',
                  title: 'Aucune prise oubliée',
                  message:
                      'Toutes les prises des 14 derniers jours ont été '
                      'enregistrées.',
                ),
              ],
            );
          }
          final byDay = <DateTime, List<MissedDoseEntry>>{};
          for (final entry in entries) {
            byDay.putIfAbsent(entry.date, () => []).add(entry);
          }
          final totalMissed = entries.fold<int>(
            0,
            (sum, entry) => sum + entry.missed,
          );
          final partial = entries.where((entry) => entry.isPartial).length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              DwaSpacing.screen,
              DwaSpacing.sm,
              DwaSpacing.screen,
              DwaSpacing.xxxl,
            ),
            children: [
              _HistorySummaryCard(
                totalMissed: totalMissed,
                days: byDay.length,
                partial: partial,
              ),
              const SizedBox(height: DwaSpacing.sm),
              Text(
                '14 derniers jours. Une prise est « oubliée » lorsqu’elle n’a '
                'pas été cochée le jour prévu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: DwaColors.inkMuted,
                ),
              ),
              for (final day in byDay.keys) ...[
                const SizedBox(height: DwaSpacing.lg),
                _HistoryDayHeader(
                  day: day,
                  count: byDay[day]!.length,
                ),
                const SizedBox(height: DwaSpacing.xs),
                for (final (index, entry) in byDay[day]!.indexed)
                  _MissedTimelineEntry(
                    entry: entry,
                    isLast: index == byDay[day]!.length - 1,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HistoryDayHeader extends StatelessWidget {
  const _HistoryDayHeader({required this.day, required this.count});

  final DateTime day;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: DwaColors.surface,
            borderRadius: BorderRadius.circular(DwaRadius.md),
            border: Border.all(color: DwaColors.border),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '${day.day}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: DwaFonts.display,
                  color: DwaColors.primary,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _todayLabel(day),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: DwaSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
    );
  }
}

class _HistorySummaryCard extends StatelessWidget {
  const _HistorySummaryCard({
    required this.totalMissed,
    required this.days,
    required this.partial,
  });

  final int totalMissed;
  final int days;
  final int partial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doseLabel = totalMissed > 1
        ? 'prises non enregistrées'
        : 'prise non enregistrée';
    return DwaCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.warningSurface,
              borderRadius: BorderRadius.circular(DwaRadius.md),
            ),
            child: const DwaGlyphIcon(
              glyph: DwaGlyph.history,
              size: 22,
              color: AppColors.warning,
            ),
          ),
          const SizedBox(width: DwaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalMissed $doseLabel',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Sur les 14 derniers jours • $days '
                  '${days > 1 ? 'jours concernés' : 'jour concerné'}'
                  '${partial > 0 ? ' • $partial partielle(s)' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: DwaColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 6),
                const DwaStatus(
                  label: 'Tout le foyer',
                  tone: DwaStatusTone.neutral,
                  icon: Icons.group_outlined,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissedTimelineEntry extends StatelessWidget {
  const _MissedTimelineEntry({required this.entry, required this.isLast});

  final MissedDoseEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final accent = entry.isPartial ? AppColors.warning : AppColors.danger;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep LayoutBuilder outside IntrinsicHeight: the tile itself must not
        // contain a builder when its height is measured.
        final stacked =
            (constraints.maxWidth - 26) < 340 ||
            MediaQuery.textScalerOf(context).scale(14) > 19;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 18,
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    _HistoryDoseMarker(
                      planned: entry.planned,
                      taken: entry.taken,
                      accent: accent,
                    ),
                    if (!isLast) ...[
                      const SizedBox(height: 5),
                      Expanded(
                        child: Container(width: 1.5, color: DwaColors.border),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 14 : 10),
                  child: _MissedTile(entry: entry, stacked: stacked),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Circular dosage marker showing the actually recorded share of the dose.
class _HistoryDoseMarker extends StatelessWidget {
  const _HistoryDoseMarker({
    required this.planned,
    required this.taken,
    required this.accent,
  });

  final int planned;
  final int taken;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final fraction = planned <= 0
        ? 0.0
        : (taken / planned).clamp(0.0, 1.0).toDouble();
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.14),
        border: Border.all(color: accent, width: 1.6),
      ),
      child: ClipOval(
        child: fraction <= 0
            ? const SizedBox.expand()
            : Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  heightFactor: 1,
                  child: ColoredBox(color: accent),
                ),
              ),
      ),
    );
  }
}

/// Tiny capsules showing how many planned doses were actually recorded.
class _DoseComposition extends StatelessWidget {
  const _DoseComposition({
    required this.planned,
    required this.taken,
    required this.accent,
  });

  final int planned;
  final int taken;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (var i = 0; i < planned; i++)
            Container(
              width: 14,
              height: 6,
              decoration: BoxDecoration(
                color: i < taken ? AppColors.success : Colors.transparent,
                borderRadius: BorderRadius.circular(DwaRadius.pill),
                border: Border.all(
                  color: i < taken ? AppColors.success : accent,
                  width: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MissedTile extends StatelessWidget {
  const _MissedTile({required this.entry, required this.stacked});

  final MissedDoseEntry entry;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partial = entry.isPartial;
    final accent = partial ? AppColors.warning : AppColors.danger;
    final accentSurface = partial
        ? AppColors.warningSurface
        : AppColors.dangerSurface;
    final status = DwaStatus(
      label: partial
          ? 'Partielle ${entry.taken}/${entry.planned}'
          : 'Non prise (0/${entry.planned})',
      tone: partial ? DwaStatusTone.warning : DwaStatusTone.danger,
      icon: partial ? Icons.pie_chart_outline : Icons.cancel_outlined,
    );
    final summary = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accentSurface,
            borderRadius: BorderRadius.circular(DwaRadius.md),
            border: Border.all(color: accent.withValues(alpha: 0.2)),
          ),
          child: DwaGlyphIcon(
            glyph: DwaGlyph.pillbox,
            size: 20,
            color: accent,
          ),
        ),
        const SizedBox(width: DwaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.medicine.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: DwaMemberAvatar(
                      name: entry.member.name,
                      colorValue: entry.member.colorValue,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${entry.member.name} • ${entry.planned} '
                      '${entry.planned > 1 ? 'prises prévues' : 'prise prévue'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
              if (entry.planned <= 8) ...[
                const SizedBox(height: 7),
                _DoseComposition(
                  planned: entry.planned,
                  taken: entry.taken,
                  accent: accent,
                ),
              ],
            ],
          ),
        ),
      ],
    );
    return DwaCard(
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.md,
            DwaSpacing.sm,
          ),
          // A trailing status badge consumes the whole row on narrow phones
          // or with large text. Stack it under the summary instead.
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summary,
                    const SizedBox(height: DwaSpacing.xs),
                    Padding(
                      padding: const EdgeInsets.only(left: 50),
                      child: status,
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: DwaSpacing.sm),
                    status,
                  ],
                ),
        ),
      ),
    );
  }
}

class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.screen,
        DwaSpacing.sm,
        DwaSpacing.screen,
        DwaSpacing.xxxl,
      ),
      children: const [
        DwaSkeletonBlock(height: 84, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.lg),
        DwaSkeletonBlock(width: 140, height: 14),
        SizedBox(height: DwaSpacing.xs),
        DwaSkeletonBlock(height: 150, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.lg),
        DwaSkeletonBlock(width: 110, height: 14),
        SizedBox(height: DwaSpacing.xs),
        DwaSkeletonBlock(height: 110, radius: DwaRadius.lg),
      ],
    );
  }
}

/// Treatments whose end date is past, with a shortcut to clean them up.
class _FinishedTreatmentsCard extends ConsumerWidget {
  const _FinishedTreatmentsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final schedules = ref.watch(schedulesProvider).asData?.value ?? const [];
    final medicines = ref.watch(medicinesProvider).asData?.value ?? const [];
    final members = ref.watch(membersProvider).asData?.value ?? const [];
    final finished = <(int, int), List<IntakeSchedule>>{};
    for (final schedule in schedules) {
      if (schedule.isFinishedOn(today)) {
        finished
            .putIfAbsent((schedule.memberId, schedule.medicineId), () => [])
            .add(schedule);
      }
    }
    if (finished.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: DwaSpacing.md),
      child: DwaCard(
        padding: const EdgeInsets.fromLTRB(
          DwaSpacing.md,
          DwaSpacing.sm,
          DwaSpacing.xs,
          DwaSpacing.xxs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const DwaCardHeader(title: 'Traitements terminés'),
            for (final entry in finished.entries)
              Builder(
                builder: (context) {
                  final medicine = medicines
                      .where((item) => item.id == entry.key.$2)
                      .firstOrNull;
                  final member = members
                      .where((item) => item.id == entry.key.$1)
                      .firstOrNull;
                  if (medicine == null) return const SizedBox.shrink();
                  final end = entry.value.first.endDate;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: DwaSpacing.xs,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stacked =
                            constraints.maxWidth < 320 ||
                            MediaQuery.textScalerOf(context).scale(14) > 19;
                        final summary = Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: DwaGlyphIcon(
                                glyph: DwaGlyph.pillbox,
                                size: 20,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(width: DwaSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    medicine.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${member?.name ?? ''} • terminé le '
                                    '${_fmtDate(end)}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: DwaColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                        final action = TextButton(
                          onPressed: () =>
                              _cleanUp(context, ref, medicine, entry.value),
                          child: const Text('Supprimer'),
                        );
                        if (stacked) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              summary,
                              const SizedBox(height: DwaSpacing.xs),
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: action,
                              ),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: summary),
                            const SizedBox(width: DwaSpacing.sm),
                            action,
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _cleanUp(
    BuildContext context,
    WidgetRef ref,
    Medicine medicine,
    List<IntakeSchedule> schedules,
  ) async {
    final choice = await showDwaDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Traitement terminé : ${medicine.name}'),
        content: const Text(
          'Supprimer seulement le rappel, ou retirer aussi le médicament de '
          'l’armoire ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'schedule'),
            child: const Text('Le rappel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(dialogContext, 'medicine'),
            child: const Text('Le médicament'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'medicine') {
        await ref.read(inventoryRepositoryProvider).deleteMedicine(medicine.id);
      } else {
        for (final schedule in schedules) {
          await ref.read(pillboxRepositoryProvider).deleteSchedule(schedule.id);
        }
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_messageFor(error))));
    }
  }
}
