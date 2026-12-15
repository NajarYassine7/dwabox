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
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorState(
          message: 'Impossible de charger l’historique.',
          detail: _messageFor(error),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return const _EmptyState(
              icon: Icons.task_alt,
              title: 'Aucune prise oubliée',
              message: 'Toutes les prises des 14 derniers jours ont été '
                  'enregistrées.',
            );
          }
          final byDay = <DateTime, List<MissedDoseEntry>>{};
          for (final entry in entries) {
            byDay.putIfAbsent(entry.date, () => []).add(entry);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                '14 derniers jours. Une prise est « oubliée » lorsqu’elle n’a '
                'pas été cochée le jour prévu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              for (final day in byDay.keys) ...[
                const SizedBox(height: 16),
                Text(
                  _todayLabel(day),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Card(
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

class _MissedTile extends StatelessWidget {
  const _MissedTile({required this.entry});

  final MissedDoseEntry entry;

  @override
  Widget build(BuildContext context) {
    final partial = entry.isPartial;
    return ListTile(
      title: Text(entry.medicine.name),
      subtitle: Text(entry.member.name),
      trailing: StatusPill(
        label: partial
            ? 'Partielle ${entry.taken}/${entry.planned}'
            : 'Non prise (0/${entry.planned})',
        foreground: partial ? AppColors.warning : AppColors.danger,
        background: partial ? AppColors.warningSurface : AppColors.dangerSurface,
      ),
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
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Traitements terminés', style: theme.textTheme.titleSmall),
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
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(medicine.name),
                    subtitle: Text(
                      '${member?.name ?? ''} • terminé le ${_fmtDate(end)}',
                    ),
                    trailing: TextButton(
                      onPressed: () => _cleanUp(
                        context,
                        ref,
                        medicine,
                        entry.value,
                      ),
                      child: const Text('Supprimer'),
                    ),
                  );
                }),
            ],
          ),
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
