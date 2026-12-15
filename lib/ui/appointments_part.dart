part of '../main.dart';

// ---------------------------------------------------------------------------
// Appointments per household member
// ---------------------------------------------------------------------------

String _fmtDateTime(DateTime value) {
  final h = value.hour.toString().padLeft(2, '0');
  final m = value.minute.toString().padLeft(2, '0');
  return '${_fmtDate(value)} à $h:$m';
}

class _AppointmentsView extends ConsumerStatefulWidget {
  const _AppointmentsView();

  @override
  ConsumerState<_AppointmentsView> createState() => _AppointmentsViewState();
}

class _AppointmentsViewState extends ConsumerState<_AppointmentsView> {
  int? _memberId;
  var _showPast = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appointments = ref.watch(appointmentsProvider);
    final members = ref.watch(membersProvider).asData?.value ?? const [];
    final isAdmin = ref.watch(isAdminProvider);
    final now = ref.watch(clockProvider).now();

    return appointments.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorState(
        message: 'Impossible de charger les rendez-vous.',
        detail: _messageFor(error),
      ),
      data: (all) {
        final forMember = _memberId == null
            ? all
            : all.where((item) => item.memberId == _memberId).toList();
        final visible = forMember
            .where((item) => _showPast
                ? item.scheduledAt.isBefore(now)
                : !item.scheduledAt.isBefore(now))
            .toList();
        if (_showPast) {
          visible.sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Text('Rendez-vous', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('À venir')),
                ButtonSegment(value: true, label: Text('Passés')),
              ],
              selected: {_showPast},
              onSelectionChanged: (value) =>
                  setState(() => _showPast = value.first),
            ),
            if (members.isNotEmpty) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Tous'),
                      selected: _memberId == null,
                      onSelected: (_) => setState(() => _memberId = null),
                    ),
                    for (final member in members)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(member.name),
                          selected: _memberId == member.id,
                          onSelected: (_) =>
                              setState(() => _memberId = member.id),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (visible.isEmpty)
              _EmptyState(
                icon: Icons.event_note_outlined,
                title: _showPast
                    ? 'Aucun rendez-vous passé'
                    : 'Aucun rendez-vous prévu',
                message: isAdmin
                    ? 'Ajoutez un rendez-vous avec le bouton « Rendez-vous ».'
                    : 'L’administrateur du foyer peut en ajouter.',
              )
            else
              for (final appointment in visible)
                _AppointmentCard(
                  appointment: appointment,
                  memberName: members
                          .where((m) => m.id == appointment.memberId)
                          .firstOrNull
                          ?.name ??
                      '',
                  canDelete: isAdmin,
                ),
          ],
        );
      },
    );
  }
}

class _AppointmentCard extends ConsumerWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.memberName,
    required this.canDelete,
  });

  final Appointment appointment;
  final String memberName;
  final bool canDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lines = [
      '$memberName • ${_fmtDateTime(appointment.scheduledAt)}',
      if (appointment.location != null) appointment.location!,
      if (appointment.notes != null) appointment.notes!,
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(
          Icons.event_outlined,
          color: theme.colorScheme.primary,
        ),
        title: Text(appointment.title),
        subtitle: Text(lines.join('\n')),
        isThreeLine: lines.length > 1,
        trailing: canDelete
            ? IconButton(
                tooltip: 'Supprimer le rendez-vous',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref),
              )
            : null,
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer ce rendez-vous ?'),
        content: Text(
          '${appointment.title} — ${_fmtDateTime(appointment.scheduledAt)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(pillboxRepositoryProvider).deleteAppointment(appointment.id);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    }
  }
}

class _AddAppointmentDialog extends ConsumerStatefulWidget {
  const _AddAppointmentDialog({required this.people});

  final List<_PersonChoice> people;

  @override
  ConsumerState<_AddAppointmentDialog> createState() =>
      _AddAppointmentDialogState();
}

class _AddAppointmentDialogState extends ConsumerState<_AddAppointmentDialog> {
  late String personKey;
  final titleController = TextEditingController();
  final locationController = TextEditingController();
  final notesController = TextEditingController();
  late DateTime when;
  var saving = false;

  @override
  void initState() {
    super.initState();
    personKey = widget.people.first.key;
    final now = ref.read(clockProvider).now();
    when = DateTime(now.year, now.month, now.day + 1, 10);
  }

  @override
  void dispose() {
    titleController.dispose();
    locationController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau rendez-vous'),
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
            TextField(
              controller: titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Objet (ex. Cardiologue)',
                prefixIcon: Icon(Icons.medical_services_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: locationController,
              decoration: const InputDecoration(
                labelText: 'Lieu (facultatif)',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDateTime,
              icon: const Icon(Icons.event_outlined),
              label: Text(_fmtDateTime(when)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (facultatif)',
                prefixIcon: Icon(Icons.notes_outlined),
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
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: when,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(when),
    );
    if (time == null) return;
    setState(() {
      when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _save() async {
    final title = titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indiquez l’objet du rendez-vous.')),
      );
      return;
    }
    setState(() => saving = true);
    try {
      final person =
          widget.people.firstWhere((choice) => choice.key == personKey);
      final memberId = await _resolveMemberId(ref, person);
      await ref.read(pillboxRepositoryProvider).addAppointment(
            memberId: memberId,
            title: title,
            scheduledAt: when,
            location: locationController.text,
            notes: notesController.text,
          );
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

/// Dashboard card with the next appointment, if any.
class _NextAppointmentCard extends ConsumerWidget {
  const _NextAppointmentCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).now();
    final all = ref.watch(appointmentsProvider).asData?.value ?? const [];
    final next = all.where((item) => !item.scheduledAt.isBefore(now)).firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final members = ref.watch(membersProvider).asData?.value ?? const [];
    final member =
        members.where((m) => m.id == next.memberId).firstOrNull?.name ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.event_outlined),
          title: Text('Prochain rendez-vous : ${next.title}'),
          subtitle: Text('$member • ${_fmtDateTime(next.scheduledAt)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: onOpen,
        ),
      ),
    );
  }
}
