part of '../main.dart';

// ---------------------------------------------------------------------------
// Appointments: the household agenda, grouped by day.
// ---------------------------------------------------------------------------

String _fmtDateTime(DateTime value) {
  final h = value.hour.toString().padLeft(2, '0');
  final m = value.minute.toString().padLeft(2, '0');
  return '${_fmtDate(value)} à $h:$m';
}

String _timeLabel(DateTime value) {
  final h = value.hour.toString().padLeft(2, '0');
  final m = value.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

const _agendaWeekdays = ['lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'];
const _agendaMonths = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String _agendaMonthLabel(DateTime date) {
  return '${_agendaMonths[date.month - 1]} ${date.year}';
}

String _agendaDayTitle(DateTime date, DateTime today) {
  if (isSameDay(date, today)) return 'Aujourd’hui';
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  if (isSameDay(date, tomorrow)) return 'Demain';
  return _todayLabel(date);
}

class _AppointmentsView extends ConsumerStatefulWidget {
  const _AppointmentsView();

  @override
  ConsumerState<_AppointmentsView> createState() => _AppointmentsViewState();
}

class _AppointmentsViewState extends ConsumerState<_AppointmentsView> {
  int? _memberId;
  var _showPast = false;
  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final appointments = ref.watch(appointmentsProvider);
    final members = ref.watch(membersProvider).asData?.value ?? const [];
    final isAdmin = ref.watch(isAdminProvider);
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider).now();

    return appointments.when(
      loading: () => const _AppointmentsSkeleton(),
      error: (error, _) => DwaErrorState(
        title: 'Rendez-vous indisponibles',
        message: 'Impossible de charger les rendez-vous du foyer.',
        detail: _messageFor(error),
        onRetry: () => ref.invalidate(appointmentsProvider),
      ),
      data: (all) {
        final forMember = _memberId == null
            ? all
            : all.where((item) => item.memberId == _memberId).toList();
        final upcoming =
            forMember.where((item) => !item.scheduledAt.isBefore(now)).toList()
              ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
        final past =
            forMember.where((item) => item.scheduledAt.isBefore(now)).toList()
              ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
        final base = _showPast ? past : upcoming;
        final selectedMember = members
            .where((member) => member.id == _memberId)
            .firstOrNull;

        final days = [
          for (var offset = 0; offset < 7; offset++)
            DateTime(today.year, today.month, today.day + offset),
        ];
        final countByDay = <String, int>{};
        for (final appointment in upcoming) {
          final key = isoDate(appointment.scheduledAt);
          countByDay[key] = (countByDay[key] ?? 0) + 1;
        }

        final selectedDay = _selectedDay;
        final visible = _showPast || selectedDay == null
            ? base
            : base
                  .where((item) => isSameDay(item.scheduledAt, selectedDay))
                  .toList();

        final groups = <DateTime, List<Appointment>>{};
        for (final appointment in visible) {
          groups
              .putIfAbsent(dateOnly(appointment.scheduledAt), () => [])
              .add(appointment);
        }
        final groupDays = groups.keys.toList()
          ..sort((a, b) => _showPast ? b.compareTo(a) : a.compareTo(b));

        return LayoutBuilder(
          builder: (context, constraints) {
            final gutter = constraints.maxWidth > 900
                ? (constraints.maxWidth - 760) / 2
                : DwaSpacing.screen;
            return ListView(
              key: const Key('agenda-list'),
              padding: EdgeInsets.fromLTRB(gutter, DwaSpacing.xs, gutter, 96),
              children: [
                DwaPageHeader(
                  overline: 'Agenda du foyer · ${_todayLabel(today)}',
                  title: 'Rendez-vous',
                  subtitle: selectedMember == null
                      ? 'Les rendez-vous de la famille, à venir et passés.'
                      : 'Rendez-vous de ${selectedMember.name}, à venir et passés.',
                ),
                const SizedBox(height: DwaSpacing.md),
                _AgendaCalendarCard(
                  today: today,
                  showPast: _showPast,
                  upcomingCount: upcoming.length,
                  pastCount: past.length,
                  days: days,
                  selectedDay: _selectedDay,
                  countFor: (day) => countByDay[isoDate(day)] ?? 0,
                  onShowPastChanged: (value) => setState(() {
                    _showPast = value;
                    _selectedDay = null;
                  }),
                  onDaySelected: (day) => setState(() => _selectedDay = day),
                ),
                if (members.isNotEmpty) ...[
                  const SizedBox(height: DwaSpacing.sm),
                  _AgendaMemberFilter(
                    members: members,
                    selectedId: _memberId,
                    onSelected: (id) => setState(() => _memberId = id),
                  ),
                ],
                const SizedBox(height: DwaSpacing.md),
                if (visible.isEmpty)
                  DwaEmptyState(
                    illustration: DwaIllustrationKind.agenda,
                    plateCaption: _showPast
                        ? 'Pl. V · Archives'
                        : selectedDay != null
                        ? 'Pl. V · Journée'
                        : 'Pl. V · Agenda',
                    title: _showPast
                        ? 'Aucun rendez-vous passé'
                        : selectedDay != null
                        ? 'Aucun rendez-vous ce jour-là'
                        : 'Aucun rendez-vous prévu',
                    message: isAdmin
                        ? 'Ajoutez un rendez-vous avec le bouton '
                              '« Rendez-vous ».'
                        : 'L’administrateur du foyer peut en ajouter.',
                  )
                else ...[
                  Wrap(
                    spacing: DwaSpacing.xs,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DwaStatus(
                        label: _showPast
                            ? '${visible.length} passé(s)'
                            : '${visible.length} à venir',
                        tone: DwaStatusTone.neutral,
                        icon: _showPast
                            ? Icons.history
                            : Icons.event_available_outlined,
                      ),
                      if (selectedDay != null)
                        DwaStatus(
                          label: _agendaDayTitle(selectedDay, today),
                          tone: DwaStatusTone.primary,
                          icon: Icons.today_outlined,
                        ),
                    ],
                  ),
                  const SizedBox(height: DwaSpacing.sm),
                  for (final day in groupDays) ...[
                    _AgendaDayHeader(
                      date: day,
                      count: groups[day]!.length,
                      today: today,
                    ),
                    const SizedBox(height: 8),
                    for (final (index, appointment)
                        in groups[day]!.indexed)
                      _AgendaTimelineEntry(
                        appointment: appointment,
                        now: now,
                        isLast: index == groups[day]!.length - 1,
                        child: _AppointmentCard(
                          appointment: appointment,
                          memberName:
                              members
                                  .where((m) => m.id == appointment.memberId)
                                  .firstOrNull
                                  ?.name ??
                              '',
                          canManage: isAdmin,
                          now: now,
                        ),
                      ),
                  ],
                ],
              ],
            );
          },
        );
      },
    );
  }
}

/// Editorial calendar header with the month band, upcoming/past toggle and
/// horizontal day selector.
class _AgendaCalendarCard extends StatelessWidget {
  const _AgendaCalendarCard({
    required this.today,
    required this.showPast,
    required this.upcomingCount,
    required this.pastCount,
    required this.days,
    required this.selectedDay,
    required this.countFor,
    required this.onShowPastChanged,
    required this.onDaySelected,
  });

  final DateTime today;
  final bool showPast;
  final int upcomingCount;
  final int pastCount;
  final List<DateTime> days;
  final DateTime? selectedDay;
  final int Function(DateTime day) countFor;
  final ValueChanged<bool> onShowPastChanged;
  final ValueChanged<DateTime?> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const cream = DwaColors.onPrimary;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final subtitle = showPast
        ? pastCount <= 1
              ? '$pastCount rendez-vous passé'
              : '$pastCount rendez-vous passés'
        : '$upcomingCount rendez-vous à venir';
    final toggle = SegmentedButton<bool>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: WidgetStatePropertyAll(Size(0, 36)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
      ),
      segments: const [
        ButtonSegment(value: false, label: Text('À venir')),
        ButtonSegment(value: true, label: Text('Passés')),
      ],
      selected: {showPast},
      onSelectionChanged: (value) => onShowPastChanged(value.first),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the month band compact on phones and large text: the mode
        // toggle then sits under the header instead of squeezing it.
        final inlineToggle = constraints.maxWidth >= 480 && scale <= 1.3;
        return DwaCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: DwaColors.primary,
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cream.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(DwaRadius.sm),
                        border: Border.all(
                          color: cream.withValues(alpha: 0.2),
                        ),
                      ),
                      child: const DwaGlyphIcon(
                        glyph: DwaGlyph.agenda,
                        size: 18,
                        color: DwaColors.apricot,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _agendaMonthLabel(today).toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: DwaColors.apricot,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cream.withValues(alpha: 0.88),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inlineToggle) ...[
                      const SizedBox(width: 10),
                      toggle,
                    ],
                  ],
                ),
              ),
              if (!inlineToggle)
                Padding(
                  padding: EdgeInsets.fromLTRB(10, 8, 10, showPast ? 8 : 0),
                  child: toggle,
                ),
              if (!showPast)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                  child: _AgendaDateStrip(
                    today: today,
                    days: days,
                    selectedDay: selectedDay,
                    countFor: countFor,
                    onSelected: onDaySelected,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// "Toutes" plus one day chip per visible date.
class _AgendaDateStrip extends StatelessWidget {
  const _AgendaDateStrip({
    required this.today,
    required this.days,
    required this.selectedDay,
    required this.countFor,
    required this.onSelected,
  });

  final DateTime today;
  final List<DateTime> days;
  final DateTime? selectedDay;
  final int Function(DateTime day) countFor;
  final ValueChanged<DateTime?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ChoiceChip(
              key: const Key('agenda-day-all'),
              label: const Text('Toutes les dates'),
              selected: selectedDay == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final day in days)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _AgendaDayChip(
                day: day,
                today: today,
                selected: selectedDay != null && isSameDay(selectedDay!, day),
                count: countFor(day),
                onTap: () => onSelected(day),
              ),
            ),
        ],
      ),
    );
  }
}

class _AgendaDayChip extends StatelessWidget {
  const _AgendaDayChip({
    required this.day,
    required this.today,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final DateTime day;
  final DateTime today;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = isSameDay(day, today);
    final foreground = selected ? DwaColors.onPrimary : DwaColors.ink;
    final muted = selected
        ? DwaColors.apricot
        : isToday
        ? DwaColors.primary
        : DwaColors.inkMuted;
    final countColor = selected
        ? DwaColors.apricot
        : count > 0
        ? DwaColors.primary
        : Colors.transparent;
    final motion = DwaMotion.resolve(context, DwaMotion.fast);
    return Semantics(
      button: true,
      selected: selected,
      label: '${_todayLabel(day)}, $count rendez-vous',
      excludeSemantics: true,
      child: InkWell(
        key: Key('agenda-day-${isoDate(day)}'),
        borderRadius: BorderRadius.circular(DwaRadius.md),
        onTap: onTap,
        child: AnimatedContainer(
          duration: motion,
          curve: DwaMotion.curve,
          constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? DwaColors.primary
                : isToday
                ? DwaColors.primarySoft.withValues(alpha: 0.6)
                : DwaColors.surface,
            borderRadius: BorderRadius.circular(DwaRadius.md),
            border: Border.all(
              color: selected
                  ? DwaColors.primary
                  : isToday
                  ? DwaColors.primary.withValues(alpha: 0.42)
                  : DwaColors.border,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _agendaWeekdays[day.weekday - 1].toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${day.day}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: DwaFonts.display,
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: motion,
                curve: DwaMotion.curve,
                width: 12,
                height: 3,
                decoration: BoxDecoration(
                  color: countColor,
                  borderRadius: BorderRadius.circular(DwaRadius.pill),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgendaDayHeader extends StatelessWidget {
  const _AgendaDayHeader({
    required this.date,
    required this.count,
    required this.today,
  });

  final DateTime date;
  final int count;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = _agendaDayTitle(date, today);
    final todayText = _todayLabel(date);
    final secondary = title == todayText ? null : todayText;
    final isToday = isSameDay(date, today);
    final isPast = date.isBefore(dateOnly(today));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isToday
                ? DwaColors.primary
                : isPast
                ? DwaColors.surfaceMuted
                : DwaColors.surface,
            borderRadius: BorderRadius.circular(DwaRadius.md),
            border: Border.all(
              color: isToday
                  ? DwaColors.primary
                  : isPast
                  ? DwaColors.border
                  : DwaColors.primary.withValues(alpha: 0.35),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '${date.day}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: DwaFonts.display,
                  color: isToday
                      ? DwaColors.onPrimary
                      : isPast
                      ? DwaColors.inkMuted
                      : DwaColors.primary,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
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
              ),
              if (secondary != null) ...[
                const SizedBox(height: 2),
                Text(
                  secondary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: DwaColors.inkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Vertical rail node linking the appointments of a single day.
class _AgendaTimelineEntry extends StatelessWidget {
  const _AgendaTimelineEntry({
    required this.appointment,
    required this.now,
    required this.isLast,
    required this.child,
  });

  final Appointment appointment;
  final DateTime now;
  final bool isLast;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isPast = appointment.scheduledAt.isBefore(now);
    final isToday = isSameDay(appointment.scheduledAt, now);
    final color = isPast
        ? DwaColors.inkFaint
        : isToday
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
                  color: color,
                  filled: isToday,
                  icon: isToday ? Icons.today_outlined : null,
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
              padding: EdgeInsets.only(bottom: isLast ? 16 : 10),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Whole-household scope plus one chip per family member, horizontally
/// scrollable.
class _AgendaMemberFilter extends StatelessWidget {
  const _AgendaMemberFilter({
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
            key: const Key('agenda-member-all'),
            label: const Text('Tout le foyer'),
            selected: selectedId == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(left: DwaSpacing.xs),
              child: ChoiceChip(
                key: Key('agenda-member-${member.id}'),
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

class _AppointmentCard extends ConsumerWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.memberName,
    required this.canManage,
    required this.now,
  });

  final Appointment appointment;
  final String memberName;
  final bool canManage;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isPast = appointment.scheduledAt.isBefore(now);
    final isToday = isSameDay(appointment.scheduledAt, now);
    final status = isPast
        ? 'Passé'
        : isToday
        ? 'Aujourd’hui'
        : 'À venir';
    final tone = isPast
        ? DwaStatusTone.neutral
        : isToday
        ? DwaStatusTone.warning
        : DwaStatusTone.primary;
    final accent = isPast
        ? DwaColors.inkFaint
        : isToday
        ? AppColors.warning
        : DwaColors.primary;
    final location = appointment.location?.trim() ?? '';
    final notes = appointment.notes?.trim() ?? '';

    return DwaCard(
      key: ValueKey('appointment-card-${appointment.id}'),
      padding: EdgeInsets.zero,
      color: isPast ? DwaColors.surfaceMuted : null,
      onTap: canManage ? () => _edit(context, ref) : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.sm,
            canManage ? DwaSpacing.xxs : DwaSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: isPast
                          ? DwaColors.surfaceStrong
                          : isToday
                          ? AppColors.warningSurface
                          : DwaColors.primarySoft,
                      borderRadius: BorderRadius.circular(DwaRadius.md),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _timeLabel(appointment.scheduledAt),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontFamily: DwaFonts.display,
                              color: accent,
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        DwaGlyphIcon(
                          glyph: isPast
                              ? DwaGlyph.history
                              : DwaGlyph.agenda,
                          size: 14,
                          color: accent,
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
                          appointment.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (memberName.trim().isNotEmpty)
                              DwaStatus(
                                label: memberName,
                                tone: DwaStatusTone.neutral,
                                icon: Icons.person_outline,
                              ),
                            DwaStatus(
                              label: status,
                              tone: tone,
                              icon: isPast
                                  ? Icons.history
                                  : isToday
                                  ? Icons.today_outlined
                                  : Icons.upcoming_outlined,
                            ),
                          ],
                        ),
                        if (location.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          _AppointmentMeta(
                            icon: Icons.place_outlined,
                            text: location,
                          ),
                        ],
                        if (notes.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          _AppointmentMeta(
                            icon: Icons.notes_outlined,
                            text: notes,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (canManage) ...[
                const SizedBox(height: DwaSpacing.xxs),
                Divider(
                  height: 1,
                  color: DwaColors.border.withValues(alpha: 0.7),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Modifier le rendez-vous',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _edit(context, ref),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Supprimer le rendez-vous',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _delete(context, ref),
                      icon: const Icon(Icons.delete_outline, size: 20),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) {
    return _openAppointmentEditor(context, ref, appointment: appointment);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDwaConfirmDialog(
      context,
      title: 'Supprimer ce rendez-vous ?',
      message:
          '${appointment.title} — '
          '${_fmtDateTime(appointment.scheduledAt)}',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(pillboxRepositoryProvider)
          .deleteAppointment(appointment.id);
      if (context.mounted) {
        showDwaSnack(context, 'Rendez-vous supprimé.');
      }
    } catch (error) {
      if (!context.mounted) return;
      showDwaSnack(context, _messageFor(error));
    }
  }
}

class _AppointmentMeta extends StatelessWidget {
  const _AppointmentMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 14, color: DwaColors.inkMuted),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: DwaColors.inkMuted,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens the full-screen appointment editor for a new or existing appointment.
Future<void> _openAppointmentEditor(
  BuildContext context,
  WidgetRef ref, {
  Appointment? appointment,
  List<_PersonChoice>? people,
}) async {
  final choices = List<_PersonChoice>.of(people ?? _personChoices(ref));
  if (appointment != null &&
      !choices.any((choice) => choice.member?.id == appointment.memberId)) {
    final member = ref
        .read(membersProvider)
        .asData
        ?.value
        .where((member) => member.id == appointment.memberId)
        .firstOrNull;
    if (member != null) {
      choices.insert(0, _PersonChoice.member(member));
    }
  }
  if (choices.isEmpty) {
    showDwaSnack(context, 'Ajoutez un membre avant un rendez-vous.');
    return;
  }
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          _AppointmentEditorPage(people: choices, appointment: appointment),
    ),
  );
}

class _AppointmentEditorPage extends ConsumerStatefulWidget {
  const _AppointmentEditorPage({required this.people, this.appointment});

  final List<_PersonChoice> people;
  final Appointment? appointment;

  @override
  ConsumerState<_AppointmentEditorPage> createState() =>
      _AppointmentEditorPageState();
}

class _AppointmentEditorPageState
    extends ConsumerState<_AppointmentEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;
  late String _personKey;
  late DateTime _when;
  var _saving = false;

  bool get _isEditing => widget.appointment != null;

  @override
  void initState() {
    super.initState();
    final appointment = widget.appointment;
    _personKey = appointment == null
        ? widget.people.first.key
        : 'm:${appointment.memberId}';
    if (!widget.people.any((choice) => choice.key == _personKey)) {
      _personKey = widget.people.first.key;
    }
    _titleController = TextEditingController(text: appointment?.title ?? '');
    _locationController = TextEditingController(
      text: appointment?.location ?? '',
    );
    _notesController = TextEditingController(text: appointment?.notes ?? '');
    final now = ref.read(clockProvider).now();
    _when =
        appointment?.scheduledAt ??
        DateTime(now.year, now.month, now.day + 1, 10);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Indiquez l’objet du rendez-vous.';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _when = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _when.hour,
        _when.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _when = DateTime(
        _when.year,
        _when.month,
        _when.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final person = widget.people.firstWhere(
        (choice) => choice.key == _personKey,
      );
      final memberId = await _resolveMemberId(ref, person);
      final repository = ref.read(pillboxRepositoryProvider);
      final appointment = widget.appointment;
      if (appointment == null) {
        await repository.addAppointment(
          memberId: memberId,
          title: _titleController.text,
          scheduledAt: _when,
          location: _locationController.text,
          notes: _notesController.text,
        );
      } else {
        await repository.updateAppointment(
          id: appointment.id,
          memberId: memberId,
          title: _titleController.text,
          scheduledAt: _when,
          location: _locationController.text,
          notes: _notesController.text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showDwaSnack(context, _messageFor(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final isToday = isSameDay(_when, today);
    final isPast = _when.isBefore(DateTime(today.year, today.month, today.day));
    final whenHint = isToday
        ? 'Rendez-vous aujourd’hui.'
        : isPast
        ? 'Ce rendez-vous est déjà passé : il restera consultable dans '
              'l’onglet « Passés ».'
        : 'Rendez-vous prévu le ${_fmtDate(_when)}.';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Annuler',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(
          _isEditing ? 'Modifier le rendez-vous' : 'Nouveau rendez-vous',
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          key: const Key('appointment-editor-list'),
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.md,
            DwaSpacing.screen,
            DwaSpacing.xxl,
          ),
          children: [
            Text(
              _isEditing
                  ? 'Ajustez l’objet, la date ou les informations de ce '
                        'rendez-vous.'
                  : 'Planifiez un rendez-vous pour un membre du foyer.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: DwaSpacing.lg),
            const DwaSectionHeader(title: 'Rendez-vous'),
            const SizedBox(height: DwaSpacing.xs),
            DropdownButtonFormField<String>(
              key: const Key('appointment-person'),
              initialValue: _personKey,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Pour qui ?',
                prefixIcon: Icon(Icons.person_outline),
              ),
              items: [
                for (final person in widget.people)
                  DropdownMenuItem<String>(
                    value: person.key,
                    child: Text(person.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _personKey = value);
              },
            ),
            const SizedBox(height: DwaSpacing.sm),
            TextFormField(
              key: const Key('appointment-title'),
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: _validateTitle,
              decoration: const InputDecoration(
                labelText: 'Objet (ex. Cardiologue)',
                prefixIcon: Icon(Icons.medical_services_outlined),
              ),
            ),
            const SizedBox(height: DwaSpacing.sm),
            TextFormField(
              key: const Key('appointment-location'),
              controller: _locationController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Lieu (facultatif)',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Date et heure'),
            const SizedBox(height: DwaSpacing.xs),
            Wrap(
              spacing: DwaSpacing.xs,
              runSpacing: DwaSpacing.xs,
              children: [
                OutlinedButton.icon(
                  key: const Key('appointment-date'),
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(_fmtDate(_when)),
                ),
                OutlinedButton.icon(
                  key: const Key('appointment-time'),
                  onPressed: _saving ? null : _pickTime,
                  icon: const Icon(Icons.schedule_outlined, size: 18),
                  label: Text(_timeLabel(_when)),
                ),
              ],
            ),
            const SizedBox(height: DwaSpacing.xs),
            Text(
              whenHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isPast ? AppColors.warning : DwaColors.inkMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Notes'),
            const SizedBox(height: DwaSpacing.xs),
            TextFormField(
              key: const Key('appointment-notes'),
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notes (facultatif)',
                hintText: 'Questions à poser, documents à apporter…',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: DwaSpacing.lg),
            Container(
              padding: const EdgeInsets.all(DwaSpacing.sm),
              decoration: BoxDecoration(
                color: DwaColors.infoSoft,
                borderRadius: BorderRadius.circular(DwaRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: DwaSpacing.xs),
                  Expanded(
                    child: Text(
                      'Le rendez-vous apparaît dans l’agenda du foyer et le '
                      'prochain rendez-vous est rappelé sur l’accueil.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.info,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: DwaColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.sm,
            DwaSpacing.screen,
            DwaSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text(
                    'Annuler',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: DwaSpacing.sm),
              Expanded(
                child: FilledButton(
                  key: const Key('appointment-save'),
                  onPressed: _saving ? null : _save,
                  child: Text(
                    _saving ? 'Enregistrement…' : 'Enregistrer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentsSkeleton extends StatelessWidget {
  const _AppointmentsSkeleton();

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
        const DwaSkeletonBlock(width: 190, height: 30),
        const SizedBox(height: DwaSpacing.md),
        const DwaSkeletonBlock(height: 44, radius: DwaRadius.md),
        const SizedBox(height: DwaSpacing.sm),
        const DwaSkeletonBlock(height: 34, radius: DwaRadius.pill),
        const SizedBox(height: DwaSpacing.md),
        const DwaSkeletonBlock(height: 64, radius: DwaRadius.md),
        const SizedBox(height: DwaSpacing.md),
        for (var i = 0; i < 3; i++) ...[
          const DwaSkeletonBlock(height: 148, radius: DwaRadius.lg),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Dashboard card with the next appointment, if any.
class _NextAppointmentCard extends ConsumerWidget {
  const _NextAppointmentCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider).now();
    final all = ref.watch(appointmentsProvider).asData?.value ?? const [];
    final next = all
        .where((item) => !item.scheduledAt.isBefore(now))
        .firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final members = ref.watch(membersProvider).asData?.value ?? const [];
    final member =
        members.where((m) => m.id == next.memberId).firstOrNull?.name ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: DwaCard(
        onTap: onOpen,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: DwaColors.primarySoft,
                borderRadius: BorderRadius.circular(DwaRadius.md),
                border: Border.all(
                  color: DwaColors.primary.withValues(alpha: 0.18),
                ),
              ),
              child: const DwaGlyphIcon(
                glyph: DwaGlyph.agenda,
                size: 22,
                color: DwaColors.onPrimarySoft,
              ),
            ),
            const SizedBox(width: DwaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prochain rendez-vous',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: DwaColors.editorial,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    next.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    member.trim().isEmpty
                        ? _fmtDateTime(next.scheduledAt)
                        : '$member • ${_fmtDateTime(next.scheduledAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DwaSpacing.xs),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Icon(
                Icons.chevron_right,
                size: 20,
                color: DwaColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
