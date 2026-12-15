part of '../main.dart';

// ---------------------------------------------------------------------------
// Reminder creation: several doses per day, optional treatment length and
// household accounts listed next to pillbox profiles.
// ---------------------------------------------------------------------------

/// Pillbox profiles plus the household accounts that have no profile yet.
/// Choosing an account creates its profile on save.
class _PersonChoice {
  const _PersonChoice.member(FamilyMember this.member)
      : account = null;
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

class _AddScheduleDialog extends ConsumerStatefulWidget {
  const _AddScheduleDialog({required this.people, required this.medicines});

  final List<_PersonChoice> people;
  final List<Medicine> medicines;

  @override
  ConsumerState<_AddScheduleDialog> createState() =>
      _AddScheduleDialogState();
}

class _AddScheduleDialogState extends ConsumerState<_AddScheduleDialog> {
  late String personKey;
  late int medicineId;
  var dosesPerDay = 1;
  var times = defaultDoseTimes(1);
  final durationController = TextEditingController();
  var saving = false;

  @override
  void initState() {
    super.initState();
    personKey = widget.people.first.key;
    medicineId = widget.medicines.first.id;
  }

  @override
  void dispose() {
    durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Programmer un traitement'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: personKey,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Pour',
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
                if (value != null) setState(() => personKey = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: medicineId,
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
                if (value != null) setState(() => medicineId = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: dosesPerDay,
              decoration: const InputDecoration(
                labelText: 'Nombre de prises par jour',
                prefixIcon: Icon(Icons.repeat),
              ),
              items: [
                for (var n = 1; n <= 6; n++)
                  DropdownMenuItem<int>(
                    value: n,
                    child: Text(n == 1 ? '1 fois par jour' : '$n fois par jour'),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  dosesPerDay = value;
                  times = defaultDoseTimes(value);
                });
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < times.length; i++)
                  OutlinedButton.icon(
                    onPressed: () => _pickTime(i),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: Text(formatMinutes(times[i])),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Durée du traitement (jours)',
                helperText: 'Laisser vide pour un traitement sans fin.',
                prefixIcon: Icon(Icons.date_range_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: const Text('Ajouter'),
        ),
      ],
    );
  }

  Future<void> _pickTime(int index) async {
    final current = times[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() {
      times = [...times]..[index] = picked.hour * 60 + picked.minute;
    });
  }

  Future<void> _save() async {
    final durationText = durationController.text.trim();
    final duration = durationText.isEmpty ? null : int.tryParse(durationText);
    if (durationText.isNotEmpty && (duration == null || duration <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indiquez une durée en jours (ex. 7).')),
      );
      return;
    }
    final today = ref.read(todayProvider);
    final endDate = duration == null
        ? null
        : DateTime(today.year, today.month, today.day + duration - 1);

    setState(() => saving = true);
    try {
      final person =
          widget.people.firstWhere((choice) => choice.key == personKey);
      final memberId = await _resolveMemberId(ref, person);
      final repository = ref.read(pillboxRepositoryProvider);
      for (final minutes in ({...times}.toList()..sort())) {
        await repository.addSchedule(
          memberId: memberId,
          medicineId: medicineId,
          slot: slotForMinutes(minutes),
          timeMinutes: minutes,
          daysOfWeek: Weekdays.everyDay,
          endDate: endDate,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    }
  }
}
