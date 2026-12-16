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
                  title: 'Aucune prise oubliée',
                  message: 'Toutes les prises des 14 derniers jours ont été '
                      'enregistrées.',
                ),
              ],
            );
          }
          final byDay = <DateTime, List<MissedDoseEntry>>{};
          for (final entry in entries) {
            byDay.putIfAbsent(entry.date, () => []).add(entry);
          }
          final totalMissed =
              entries.fold<int>(0, (sum, entry) => sum + entry.missed);
          final partial =
              entries.where((entry) => entry.isPartial).length;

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
                DwaSectionHeader(
                  title: _todayLabel(day),
                  count: byDay[day]!.length,
                ),
                const SizedBox(height: DwaSpacing.xs),
                DwaCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < byDay[day]!.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _MissedTile(entry: byDay[day]![i]),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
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
    final doseLabel =
        totalMissed > 1 ? 'prises non enregistrées' : 'prise non enregistrée';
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
            child: const Icon(
              Icons.warning_amber,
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissedTile extends StatelessWidget {
  const _MissedTile({required this.entry});

  final MissedDoseEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partial = entry.isPartial;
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
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.medication_outlined,
            color: partial ? AppColors.warning : AppColors.danger,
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
              Text(
                '${entry.member.name} • ${entry.planned} '
                '${entry.planned > 1 ? 'prises prévues' : 'prise prévue'}',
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
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DwaSpacing.md,
        vertical: DwaSpacing.sm,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // A trailing ListTile badge consumes the whole row on narrow
          // phones or with large text. Stack it under the summary instead.
          final stacked = constraints.maxWidth < 320 ||
              MediaQuery.textScalerOf(context).scale(14) > 19;
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                summary,
                const SizedBox(height: DwaSpacing.xs),
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: status,
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: summary),
              const SizedBox(width: DwaSpacing.sm),
              status,
            ],
          );
        },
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
            Row(
              children: [
                const Icon(
                  Icons.task_alt,
                  size: 18,
                  color: AppColors.success,
                ),
                const SizedBox(width: DwaSpacing.xs),
                Expanded(
                  child: Text(
                    'Traitements terminés',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            for (final entry in finished.entries)
              Builder(builder: (context) {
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
                      final stacked = constraints.maxWidth < 320 ||
                          MediaQuery.textScalerOf(context).scale(14) > 19;
                      final summary = Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.medication_outlined,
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
                        onPressed: () => _cleanUp(
                          context,
                          ref,
                          medicine,
                          entry.value,
                        ),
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
              }),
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
    final choice = await showDialog<String>(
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    }
  }
}
