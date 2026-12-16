part of '../main.dart';

// ---------------------------------------------------------------------------
// Reminder editor: one full-screen form for creating or adjusting a treatment.
// ---------------------------------------------------------------------------

/// Pillbox profiles plus the household accounts that have no profile yet.
/// Choosing an account creates its profile on save.
class _PersonChoice {
  const _PersonChoice.member(FamilyMember this.member) : account = null;
  const _PersonChoice.account(HouseholdMember this.account) : member = null;

  final FamilyMember? member;
  final HouseholdMember? account;

  String get key =>
      member != null ? 'm:${member!.id}' : 'a:${account!.uid}';

  String get label => member?.name ?? '${account!.displayName} (compte)';
}

List<_PersonChoice> _personChoices(WidgetRef ref) {
  final members = ref.read(membersProvider).asData?.value ?? const [];
  final accounts =
      ref.read(householdMembersProvider).asData?.value ?? const [];
  final linked = {
    for (final member in members)
      if (member.accountUid != null) member.accountUid!,
  };
  return [
    for (final member in members) _PersonChoice.member(member),
    for (final account in accounts)
      if (!linked.contains(account.uid)) _PersonChoice.account(account),
  ];
}

/// Returns the pillbox member id for [choice], creating the profile of a
/// household account the first time it is used.
Future<int> _resolveMemberId(WidgetRef ref, _PersonChoice choice) async {
  final member = choice.member;
  if (member != null) return member.id;
  final account = choice.account!;
  return ref.read(pillboxRepositoryProvider).addMember(
        account.displayName.trim().isEmpty ? account.email : account.displayName,
        accountUid: account.uid,
      );
}

/// Opens the reminder editor. Pass [occurrence] to edit an existing reminder,
/// or [people] and [medicines] to create one.
Future<void> _openScheduleEditor(
  BuildContext context,
  WidgetRef ref, {
  DoseOccurrence? occurrence,
  List<_PersonChoice>? people,
  List<Medicine>? medicines,
}) async {
  final peopleChoices = List<_PersonChoice>.of(people ?? _personChoices(ref));
  final medicineChoices = List<Medicine>.of(
    medicines ?? ref.read(medicinesProvider).asData?.value ?? const [],
  );

  // Editing must always be able to show the current member and medicine, even
  // when one of the background streams is not loaded yet.
  if (occurrence != null) {
    if (!peopleChoices.any((choice) => choice.member?.id == occurrence.member.id)) {
      peopleChoices.insert(0, _PersonChoice.member(occurrence.member));
    }
    if (!medicineChoices.any((item) => item.id == occurrence.medicine.id)) {
      medicineChoices.insert(0, occurrence.medicine);
    }
  }

  if (peopleChoices.isEmpty || medicineChoices.isEmpty) {
    showDwaSnack(context, 'Ajoutez un membre et un médicament avant un rappel.');
    return;
  }

  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _ScheduleEditorPage(
        people: peopleChoices,
        medicines: medicineChoices,
        schedule: occurrence?.schedule,
      ),
    ),
  );
}

class _ScheduleEditorPage extends ConsumerStatefulWidget {
  const _ScheduleEditorPage({
    required this.people,
    required this.medicines,
    this.schedule,
  });

  final List<_PersonChoice> people;
  final List<Medicine> medicines;
  final IntakeSchedule? schedule;

  @override
  ConsumerState<_ScheduleEditorPage> createState() =>
      _ScheduleEditorPageState();
}

class _ScheduleEditorPageState extends ConsumerState<_ScheduleEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _durationController;
  late String _personKey;
  late int _medicineId;
  late int _dosesPerDay;
  late List<int> _times;
  late int _daysMask;
  late DateTime _startDate;
  var _saving = false;
  var _daysError = false;

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();
    final schedule = widget.schedule;
    _startDate = schedule == null
        ? ref.read(todayProvider)
        : dateOnly(schedule.createdAt);
    _personKey = schedule == null
        ? widget.people.first.key
        : 'm:${schedule.memberId}';
    if (!widget.people.any((choice) => choice.key == _personKey)) {
      _personKey = widget.people.first.key;
    }
    _medicineId = schedule?.medicineId ?? widget.medicines.first.id;
    if (!widget.medicines.any((item) => item.id == _medicineId)) {
      _medicineId = widget.medicines.first.id;
    }
    _dosesPerDay = 1;
    _times = schedule == null ? defaultDoseTimes(1) : [schedule.timeMinutes];
    _daysMask = schedule?.daysOfWeek ?? Weekdays.everyDay;
    final end = schedule?.endDate;
    final duration = end == null
        ? null
        : dateOnly(end).difference(_startDate).inDays + 1;
    _durationController = TextEditingController(
      text: duration == null ? '' : '${duration < 1 ? 1 : duration}',
    );
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  DateTime? get _endPreview {
    final text = _durationController.text.trim();
    if (text.isEmpty) return null;
    final days = int.tryParse(text);
    if (days == null || days <= 0) return null;
    return DateTime(_startDate.year, _startDate.month, _startDate.day + days - 1);
  }

  String? _validateDuration(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final days = int.tryParse(text);
    if (days == null) return 'Entrez un nombre de jours.';
    if (days <= 0) return 'Indiquez au moins 1 jour.';
    return null;
  }

  Future<void> _pickTime(int index) async {
    final current = _times[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() {
      _times = [..._times]..[index] = picked.hour * 60 + picked.minute;
    });
  }

  void _setDosesPerDay(int value) {
    setState(() {
      _dosesPerDay = value;
      _times = defaultDoseTimes(value);
    });
  }

  void _toggleDay(int weekday) {
    setState(() {
      _daysMask = Weekdays.toggle(_daysMask, weekday);
      if (_daysMask != 0) _daysError = false;
    });
  }

  Future<void> _save() async {
    if (_daysMask == 0) {
      setState(() => _daysError = true);
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final durationText = _durationController.text.trim();
    final duration = durationText.isEmpty ? null : int.parse(durationText);
    final endDate = duration == null
        ? null
        : DateTime(
            _startDate.year,
            _startDate.month,
            _startDate.day + duration - 1,
          );

    setState(() => _saving = true);
    try {
      final person =
          widget.people.firstWhere((choice) => choice.key == _personKey);
      final memberId = await _resolveMemberId(ref, person);
      final repository = ref.read(pillboxRepositoryProvider);
      final schedule = widget.schedule;
      if (schedule == null) {
        for (final minutes in ({..._times}.toList()..sort())) {
          await repository.addSchedule(
            memberId: memberId,
            medicineId: _medicineId,
            slot: slotForMinutes(minutes),
            timeMinutes: minutes,
            daysOfWeek: _daysMask,
            endDate: endDate,
          );
        }
      } else {
        final time = _times.first;
        await repository.updateSchedule(
          schedule.copyWith(
            memberId: memberId,
            medicineId: _medicineId,
            slot: slotForMinutes(time),
            timeMinutes: time,
            daysOfWeek: _daysMask,
            endDate: endDate,
            clearEndDate: endDate == null,
          ),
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
    final endPreview = _endPreview;
    final recurrence = _recurrenceLabel(_daysMask);
    final doseCount = _isEditing ? 1 : _dosesPerDay;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Annuler',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(
          _isEditing ? 'Modifier le rappel' : 'Programmer un traitement',
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.md,
            DwaSpacing.screen,
            DwaSpacing.xxl,
          ),
          children: [
            Text(
              _isEditing
                  ? 'Ajustez l’horaire, les jours ou la durée de ce rappel.'
                  : 'Choisissez qui doit prendre quel médicament, et à quels '
                      'horaires.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: DwaSpacing.lg),
            const DwaSectionHeader(title: 'Traitement'),
            const SizedBox(height: DwaSpacing.xs),
            DropdownButtonFormField<String>(
              key: const Key('schedule-person'),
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
            DropdownButtonFormField<int>(
              key: const Key('schedule-medicine'),
              initialValue: _medicineId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Médicament',
                prefixIcon: Icon(Icons.medication_outlined),
              ),
              items: [
                for (final medicine in widget.medicines)
                  DropdownMenuItem<int>(
                    value: medicine.id,
                    child: Text(medicine.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _medicineId = value);
              },
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Horaires'),
            const SizedBox(height: DwaSpacing.xs),
            if (!_isEditing) ...[
              DropdownButtonFormField<int>(
                key: const Key('schedule-doses'),
                initialValue: _dosesPerDay,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Prises par jour',
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: [
                  for (var n = 1; n <= 6; n++)
                    DropdownMenuItem<int>(
                      value: n,
                      child: Text(
                        n == 1 ? '1 fois par jour' : '$n fois par jour',
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) _setDosesPerDay(value);
                },
              ),
              const SizedBox(height: DwaSpacing.sm),
            ],
            Text(
              _isEditing ? 'Heure de la prise' : 'Heures des prises',
              style: theme.textTheme.labelMedium?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.xs),
            Wrap(
              spacing: DwaSpacing.xs,
              runSpacing: DwaSpacing.xs,
              children: [
                for (var i = 0; i < _times.length; i++)
                  OutlinedButton.icon(
                    key: Key('schedule-time-$i'),
                    onPressed: () => _pickTime(i),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: Text(formatMinutes(_times[i])),
                  ),
              ],
            ),
            const SizedBox(height: DwaSpacing.xs),
            Text(
              'Touchez une heure pour la modifier.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Répétition'),
            const SizedBox(height: DwaSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var weekday = DateTime.monday;
                    weekday <= DateTime.sunday;
                    weekday++)
                  Tooltip(
                    message: _weekdayName(weekday),
                    child: FilterChip(
                      key: Key('schedule-day-$weekday'),
                      label: Text(Weekdays.shortLabelsFr[weekday]!),
                      selected: (_daysMask & (1 << (weekday - 1))) != 0,
                      onSelected: (_) => _toggleDay(weekday),
                    ),
                  ),
              ],
            ),
            if (_daysError) ...[
              const SizedBox(height: DwaSpacing.xs),
              Text(
                'Choisissez au moins un jour de prise.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: DwaColors.danger,
                ),
              ),
            ],
            const SizedBox(height: DwaSpacing.xs),
            Text(
              recurrence,
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Durée'),
            const SizedBox(height: DwaSpacing.xs),
            TextFormField(
              key: const Key('schedule-duration'),
              controller: _durationController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              validator: _validateDuration,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Durée du traitement (jours)',
                hintText: 'Ex. 7',
                prefixIcon: const Icon(Icons.date_range_outlined),
                helperText: _isEditing
                    ? 'Depuis le début (${_fmtDate(_startDate)}). Laissez vide '
                        'pour un traitement sans fin.'
                    : 'Laissez vide pour un traitement sans fin.',
              ),
            ),
            const SizedBox(height: DwaSpacing.sm),
            _SchedulePreviewCard(
              start: _startDate,
              end: endPreview,
              doseCount: doseCount,
              recurrence: recurrence,
            ),
            const SizedBox(height: DwaSpacing.lg),
            _ScheduleHint(
              message: 'Les prises non cochées restent visibles dans le '
                  'pilulier et alimentent l’historique des prises oubliées.',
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
                  onPressed:
                      _saving ? null : () => Navigator.of(context).pop(),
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
                  key: const Key('schedule-save'),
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

class _SchedulePreviewCard extends StatelessWidget {
  const _SchedulePreviewCard({
    required this.start,
    required this.end,
    required this.doseCount,
    required this.recurrence,
  });

  final DateTime start;
  final DateTime? end;
  final int doseCount;
  final String recurrence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doseLabel = doseCount == 1 ? '1 prise par jour' : '$doseCount prises par jour';
    final period = end == null
        ? 'À partir du ${_fmtDate(start)}, sans date de fin'
        : 'Du ${_fmtDate(start)} au ${_fmtDate(end)}';
    return DwaCard(
      color: DwaColors.surfaceMuted,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.event_repeat_outlined,
            size: 20,
            color: DwaColors.inkMuted,
          ),
          const SizedBox(width: DwaSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aperçu du rappel',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: DwaColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(period, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  '$doseLabel • $recurrence',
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

class _ScheduleHint extends StatelessWidget {
  const _ScheduleHint({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DwaSpacing.sm),
      decoration: BoxDecoration(
        color: DwaColors.infoSoft,
        borderRadius: BorderRadius.circular(DwaRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.info),
          const SizedBox(width: DwaSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.info,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _recurrenceLabel(int mask) {
  if (Weekdays.isEveryDay(mask)) return 'Tous les jours';
  final days = [
    for (var weekday = DateTime.monday;
        weekday <= DateTime.sunday;
        weekday++)
      if ((mask & (1 << (weekday - 1))) != 0) _weekdayName(weekday),
  ];
  if (days.isEmpty) return 'Aucun jour sélectionné';
  return 'Chaque ${days.join(', ')}';
}

String _weekdayName(int weekday) {
  return switch (weekday) {
    DateTime.monday => 'lundi',
    DateTime.tuesday => 'mardi',
    DateTime.wednesday => 'mercredi',
    DateTime.thursday => 'jeudi',
    DateTime.friday => 'vendredi',
    DateTime.saturday => 'samedi',
    _ => 'dimanche',
  };
}
