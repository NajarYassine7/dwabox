part of '../main.dart';

// ---------------------------------------------------------------------------
// Pillbox: the day's doses, grouped by moment of the day.
// ---------------------------------------------------------------------------

class _PillboxView extends ConsumerStatefulWidget {
  const _PillboxView({this.onAddSchedule});

  /// Opens the reminder editor; null for roles that cannot manage reminders.
  final VoidCallback? onAddSchedule;

  @override
  ConsumerState<_PillboxView> createState() => _PillboxViewState();
}

class _PillboxViewState extends ConsumerState<_PillboxView> {
  int? _memberId;
  int? _busyOccurrence;

  @override
  Widget build(BuildContext context) {
    final occurrences = ref.watch(todayOccurrencesProvider);
    final members = ref.watch(membersProvider);
    final profile = ref.watch(currentProfileProvider);
    final canLog = profile?.canLogDoses ?? false;
    final canManage = profile?.canManageHousehold ?? false;
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider).now();
    final nowMinutes = now.hour * 60 + now.minute;

    return occurrences.when(
      loading: () => const _PillboxSkeleton(),
      error: (error, _) => DwaErrorState(
        title: 'Pilulier indisponible',
        message: 'Impossible de charger les prises du jour.',
        detail: _messageFor(error),
        onRetry: () {
          ref.invalidate(todayOccurrencesProvider);
          ref.invalidate(pillboxRepositoryProvider);
        },
      ),
      data: (all) {
        final filtered = _memberId == null
            ? all
            : all.where((item) => item.member.id == _memberId).toList();
        final memberList = members.asData?.value ?? const <FamilyMember>[];
        final selectedMember = memberList
            .where((member) => member.id == _memberId)
            .firstOrNull;

        // Several doses of the same medicine on the same day are labelled
        // "prise 2/3" and, for a finite treatment, "jour 3/7".
        final perMedicine = <(int, int), List<DoseOccurrence>>{};
        for (final occurrence in all) {
          perMedicine
              .putIfAbsent((
                occurrence.member.id,
                occurrence.medicine.id,
              ), () => [])
              .add(occurrence);
        }
        String detailFor(DoseOccurrence occurrence) {
          final same =
              perMedicine[(occurrence.member.id, occurrence.medicine.id)]!;
          final parts = <String>[];
          if (same.length > 1) {
            parts.add('prise ${same.indexOf(occurrence) + 1}/${same.length}');
          }
          final progress = occurrence.schedule.treatmentProgress(
            ref.read(todayProvider),
          );
          if (progress != null) {
            parts.add('jour ${progress.day}/${progress.total}');
          }
          return parts.join(' • ');
        }

        final taken = filtered.where((item) => item.isTaken).length;
        final total = filtered.length;
        final pending = filtered.where((item) => !item.isTaken);
        final late = pending
            .where((item) => item.timeMinutes < nowMinutes)
            .length;
        final upcoming = pending.length - late;

        final groups = <IntakeSlot, List<DoseOccurrence>>{};
        for (final occurrence in filtered) {
          groups
              .putIfAbsent(occurrence.schedule.slot, () => [])
              .add(occurrence);
        }
        const orderedSlots = [
          IntakeSlot.matin,
          IntakeSlot.midi,
          IntakeSlot.soir,
          IntakeSlot.autre,
        ];

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.xs,
            DwaSpacing.screen,
            96,
          ),
          children: [
            DwaPageHeader(
              overline: 'Aujourd’hui · ${_todayLabel(today)}',
              title: 'Pilulier',
              subtitle: selectedMember == null
                  ? 'Toutes les prises du foyer, du matin au soir.'
                  : 'Prises de ${selectedMember.name} aujourd’hui.',
              trailing: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                runSpacing: 4,
                children: [
                  IconButton(
                    tooltip: 'Prises oubliées',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _MissedDosesPage(),
                      ),
                    ),
                    icon: const Icon(Icons.history),
                  ),
                  DwaStatus(
                    label: total == 0 ? 'Aucune prise' : '$taken/$total',
                    tone: DwaStatusTone.primary,
                    icon: Icons.check_circle_outline,
                  ),
                ],
              ),
            ),
            const SizedBox(height: DwaSpacing.sm),
            _PillboxProgressCard(
              taken: taken,
              total: total,
              late: late,
              upcoming: upcoming,
            ),
            if (memberList.isNotEmpty) ...[
              const SizedBox(height: DwaSpacing.sm),
              _PillboxMemberFilter(
                members: memberList,
                selectedId: _memberId,
                onSelected: (id) => setState(() => _memberId = id),
              ),
            ],
            if (!canLog) ...[
              const SizedBox(height: 6),
              const _ReadOnlyBanner(
                message:
                    'Votre rôle de lecteur ne permet pas d’enregistrer les '
                    'prises.',
              ),
            ],
            const SizedBox(height: 6),
            if (filtered.isEmpty)
              DwaEmptyState(
                illustration: DwaIllustrationKind.pillbox,
                plateCaption: 'Pl. III · Pilulier',
                title: 'Aucune prise prévue',
                message: all.isEmpty
                    ? (canManage
                          ? 'Programmez un premier rappel pour retrouver les '
                                'prises du jour ici.'
                          : 'Le responsable du foyer n’a pas encore programmé '
                                'de rappel.')
                    : 'Aucune prise pour ce membre aujourd’hui.',
                actionLabel: all.isEmpty && canManage
                    ? 'Programmer un rappel'
                    : null,
                onAction: all.isEmpty && canManage
                    ? widget.onAddSchedule
                    : null,
              )
            else
              for (final slot in orderedSlots)
                if (groups[slot]?.isNotEmpty ?? false) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: _PillboxSlotHeader(
                      slot: slot,
                      occurrences: groups[slot]!,
                    ),
                  ),
                  for (final (index, occurrence)
                      in groups[slot]!.indexed)
                    _PillboxTimelineEntry(
                      isLast: index == groups[slot]!.length - 1,
                      occurrence: occurrence,
                      detail: detailFor(occurrence),
                      nowMinutes: nowMinutes,
                      enabled: canLog && _busyOccurrence == null,
                      busy: _busyOccurrence == occurrence.schedule.id,
                      canLog: canLog,
                      canManage: canManage,
                      onToggle: () => _toggleDose(
                        occurrence,
                        perMedicine[(
                          occurrence.member.id,
                          occurrence.medicine.id,
                        )]!,
                      ),
                      onEdit: canManage
                          ? () => _openScheduleEditor(
                              context,
                              ref,
                              occurrence: occurrence,
                            )
                          : null,
                    ),
                ],
            if (canManage) const _FinishedTreatmentsCard(),
          ],
        );
      },
    );
  }

  Future<void> _toggleDose(
    DoseOccurrence occurrence,
    List<DoseOccurrence> sameMedicine,
  ) async {
    setState(() => _busyOccurrence = occurrence.schedule.id);
    final repository = ref.read(pillboxRepositoryProvider);
    try {
      if (occurrence.isTaken) {
        final logId = occurrence.log?.id;
        if (logId != null) await repository.undoDose(logId);
      } else {
        await repository.takeDose(
          scheduleId: occurrence.schedule.id,
          medicineId: occurrence.medicine.id,
          date: ref.read(todayProvider),
          takenAt: ref.read(clockProvider).now(),
        );
        final remaining = sameMedicine
            .where((item) => !item.isTaken && item != occurrence)
            .toList();
        final name = '${occurrence.medicine.name} (${occurrence.member.name})';
        final message = StringBuffer(
          remaining.isEmpty
              ? '$name : toutes les prises du jour sont faites.'
              : '$name : encore ${remaining.length} prise(s) aujourd’hui, '
                    'prochaine à ${remaining.first.timeLabel}.',
        );
        final stock = _lowStockNotice(occurrence.medicine);
        if (stock != null) message.write('\n$stock');
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message.toString())));
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_messageFor(error))));
      }
    } finally {
      if (mounted) setState(() => _busyOccurrence = null);
    }
  }
}

/// Daily completion summary with the remaining, late and upcoming counts.
class _PillboxProgressCard extends StatelessWidget {
  const _PillboxProgressCard({
    required this.taken,
    required this.total,
    required this.late,
    required this.upcoming,
  });

  final int taken;
  final int total;
  final int late;
  final int upcoming;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = total == 0 ? 0.0 : taken / total;
    final complete = total > 0 && taken == total;
    final remaining = total - taken;
    final summary = total == 0
        ? 'Aucune prise n’est programmée pour aujourd’hui.'
        : complete
        ? 'Toutes les prises du jour sont enregistrées.'
        : remaining == 1
        ? 'Il reste 1 prise à enregistrer aujourd’hui.'
        : 'Il reste $remaining prises à enregistrer aujourd’hui.';
    return DwaCard(
      key: const Key('pillbox-progress'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: DwaGlyphIcon(
                            glyph: DwaGlyph.progress,
                            size: 18,
                            color: DwaColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Progression du jour',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DwaSpacing.sm),
              DwaDoseSeal(
                progress: progress,
                centerText: '${(progress * 100).round()} %',
                caption: 'du jour',
                size: 70,
              ),
            ],
          ),
          const SizedBox(height: 6),
          DwaCapsuleProgress(
            progress: progress,
            height: 8,
            color: complete ? AppColors.success : DwaColors.primary,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: DwaSpacing.xs,
            runSpacing: 6,
            children: [
              if (total == 0)
                const DwaStatus(
                  label: 'Aucune prise',
                  tone: DwaStatusTone.neutral,
                  icon: Icons.event_busy_outlined,
                )
              else
                DwaStatus(
                  label: '$taken/$total prises',
                  tone: complete
                      ? DwaStatusTone.success
                      : DwaStatusTone.primary,
                  icon: Icons.check_circle_outline,
                ),
              if (late > 0)
                DwaStatus(
                  label: '$late en retard',
                  tone: DwaStatusTone.warning,
                  icon: Icons.schedule,
                ),
              if (upcoming > 0)
                DwaStatus(
                  label: '$upcoming à venir',
                  tone: DwaStatusTone.info,
                  icon: Icons.upcoming_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Whole-household scope plus one chip per family member, horizontally
/// scrollable.
class _PillboxMemberFilter extends StatelessWidget {
  const _PillboxMemberFilter({
    required this.members,
    required this.selectedId,
    required this.onSelected,
  });

  final List<FamilyMember> members;
  final int? selectedId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Tout le foyer'),
            selected: selectedId == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(left: DwaSpacing.xs),
              child: ChoiceChip(
                avatar: DwaMemberAvatar(
                  name: member.name,
                  colorValue: member.colorValue,
                  size: 20,
                ),
                label: Text(member.name),
                selected: selectedId == member.id,
                onSelected: (_) => onSelected(member.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _PillboxSlotHeader extends StatelessWidget {
  const _PillboxSlotHeader({required this.slot, required this.occurrences});

  final IntakeSlot slot;
  final List<DoseOccurrence> occurrences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = occurrences.where((item) => item.isTaken).length;
    final progress = occurrences.isEmpty ? 0.0 : taken / occurrences.length;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: DwaColors.primarySoft,
            borderRadius: BorderRadius.circular(DwaRadius.sm),
            border: Border.all(
              color: DwaColors.primary.withValues(alpha: 0.18),
            ),
          ),
          child: DwaGlyphIcon(
            glyph: _slotGlyph(slot),
            size: 16,
            color: DwaColors.onPrimarySoft,
          ),
        ),
        const SizedBox(width: DwaSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _slotLabel(slot),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DwaCapsuleProgress(
                      progress: progress,
                      height: 4,
                      color:
                          taken == occurrences.length && occurrences.isNotEmpty
                          ? AppColors.success
                          : DwaColors.primary,
                      borderColor: DwaColors.border,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: DwaSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
          decoration: BoxDecoration(
            color: DwaColors.surface,
            borderRadius: BorderRadius.circular(DwaRadius.sm),
            border: Border.all(color: DwaColors.border),
          ),
          child: Text(
            '$taken/${occurrences.length}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: DwaColors.inkMuted,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

/// Timeline rail and status node for a single dose card.
class _PillboxTimelineEntry extends StatelessWidget {
  const _PillboxTimelineEntry({
    required this.occurrence,
    required this.detail,
    required this.nowMinutes,
    required this.enabled,
    required this.busy,
    required this.canLog,
    required this.canManage,
    required this.isLast,
    required this.onToggle,
    this.onEdit,
  });

  final DoseOccurrence occurrence;
  final String detail;
  final int nowMinutes;
  final bool enabled;
  final bool busy;
  final bool canLog;
  final bool canManage;
  final bool isLast;
  final VoidCallback onToggle;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final taken = occurrence.isTaken;
    final late = !taken && occurrence.timeMinutes < nowMinutes;
    final accent = taken
        ? AppColors.success
        : late
        ? AppColors.warning
        : DwaColors.primary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                const SizedBox(height: 22),
                DwaTimelineMarker(
                  color: accent,
                  filled: taken,
                  icon: taken
                      ? Icons.check
                      : late
                      ? Icons.schedule
                      : null,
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
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: _DoseCard(
                occurrence: occurrence,
                detail: detail,
                nowMinutes: nowMinutes,
                enabled: enabled,
                busy: busy,
                canLog: canLog,
                canManage: canManage,
                onToggle: onToggle,
                onEdit: onEdit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoseCard extends StatelessWidget {
  const _DoseCard({
    required this.occurrence,
    required this.detail,
    required this.nowMinutes,
    required this.enabled,
    required this.busy,
    required this.canLog,
    required this.canManage,
    required this.onToggle,
    this.onEdit,
  });

  final DoseOccurrence occurrence;
  final String detail;
  final int nowMinutes;
  final bool enabled;
  final bool busy;
  final bool canLog;
  final bool canManage;
  final VoidCallback onToggle;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = occurrence.isTaken;
    final late = !taken && occurrence.timeMinutes < nowMinutes;
    final accent = taken
        ? AppColors.success
        : late
        ? AppColors.warning
        : DwaColors.primary;
    final tone = taken
        ? DwaStatusTone.success
        : late
        ? DwaStatusTone.warning
        : DwaStatusTone.info;
    final statusLabel = taken
        ? 'Prise enregistrée'
        : late
        ? 'En retard'
        : 'À venir';
    final statusIcon = taken
        ? Icons.check_circle
        : late
        ? Icons.schedule
        : Icons.upcoming_outlined;
    final meta = [
      occurrence.member.name,
      if ((occurrence.medicine.categoryName ?? '').trim().isNotEmpty)
        occurrence.medicine.categoryName!,
      if (detail.isNotEmpty) detail,
    ].join(' • ');

    final motion = DwaMotion.resolve(context, DwaMotion.fast);
    final action = AnimatedSwitcher(
      duration: motion,
      switchInCurve: DwaMotion.curve,
      switchOutCurve: DwaMotion.curve,
      child: busy
          ? const SizedBox(
              key: ValueKey('dose-busy'),
              width: 44,
              height: 44,
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : taken
          ? TextButton.icon(
              key: const ValueKey('dose-taken'),
              onPressed: enabled ? onToggle : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: DwaSpacing.sm),
              ),
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Annuler'),
            )
          : FilledButton.icon(
              key: const ValueKey('dose-pending'),
              onPressed: enabled ? onToggle : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: DwaSpacing.sm),
              ),
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Pris'),
            ),
    );

    return DwaCard(
      padding: EdgeInsets.zero,
      onTap: canManage ? onEdit : null,
      child: AnimatedContainer(
        duration: motion,
        curve: DwaMotion.curve,
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: motion,
                    curve: DwaMotion.curve,
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: taken
                          ? AppColors.successSurface
                          : late
                          ? AppColors.warningSurface
                          : DwaColors.primarySoft,
                      borderRadius: BorderRadius.circular(DwaRadius.md),
                      border: Border.all(color: accent.withValues(alpha: 0.22)),
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            occurrence.timeLabel,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontFamily: DwaFonts.display,
                              color: taken
                                  ? AppColors.success
                                  : late
                                  ? AppColors.warning
                                  : DwaColors.onPrimarySoft,
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        DwaGlyphIcon(
                          glyph: _slotGlyph(occurrence.schedule.slot),
                          size: 14,
                          color: taken
                              ? AppColors.success
                              : late
                              ? AppColors.warning
                              : DwaColors.onPrimarySoft,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DwaSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          occurrence.medicine.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        if ((occurrence.schedule.doseLabel ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const DwaGlyphIcon(
                                glyph: DwaGlyph.dosage,
                                size: 13,
                                color: DwaColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  occurrence.schedule.doseLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: DwaColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          meta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: DwaColors.inkMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: DwaSpacing.xs),
                        AnimatedSwitcher(
                          duration: motion,
                          switchInCurve: DwaMotion.curve,
                          switchOutCurve: DwaMotion.curve,
                          child: DwaStatus(
                            key: ValueKey(statusLabel),
                            label: statusLabel,
                            tone: tone,
                            icon: statusIcon,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (canLog || canManage) ...[
                const SizedBox(height: DwaSpacing.xs),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    if (canManage)
                      IconButton(
                        tooltip: 'Modifier le rappel',
                        visualDensity: VisualDensity.compact,
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                    if (canLog) action,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PillboxSkeleton extends StatelessWidget {
  const _PillboxSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.screen,
        DwaSpacing.xs,
        DwaSpacing.screen,
        96,
      ),
      children: [
        const DwaSkeletonBlock(width: 170, height: 12),
        const SizedBox(height: DwaSpacing.xs),
        const DwaSkeletonBlock(width: 180, height: 30),
        const SizedBox(height: DwaSpacing.md),
        const DwaSkeletonBlock(height: 156, radius: DwaRadius.lg),
        const SizedBox(height: DwaSpacing.md),
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: DwaSpacing.xs),
            itemBuilder: (_, _) => const DwaSkeletonBlock(
              width: 92,
              height: 32,
              radius: DwaRadius.pill,
            ),
          ),
        ),
        const SizedBox(height: DwaSpacing.lg),
        for (var i = 0; i < 3; i++) ...[
          const DwaSkeletonBlock(height: 148, radius: DwaRadius.lg),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
