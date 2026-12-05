import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/legal.dart';
import 'core/providers.dart';
import 'features/inventory/domain/expiry.dart';
import 'features/inventory/domain/inventory_models.dart';
import 'features/pillbox/domain/pillbox_models.dart';
import 'features/settings/domain/app_settings.dart';

void main() {
  runApp(const ProviderScope(child: DwaBoxApp()));
}

class DwaBoxApp extends StatelessWidget {
  const DwaBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DwaBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF247A64)),
        useMaterial3: true,
      ),
      home: const _AppGate(),
    );
  }
}

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    return settings.when(
      loading: () => const _StartupScreen(),
      error: (error, _) => _StartupError(error: error),
      data: (value) =>
          value.onboarded ? const DwaBoxShell() : const _WelcomeScreen(),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

class _StartupError extends ConsumerWidget {
  const _StartupError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Impossible d’ouvrir les données locales.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(appSettingsProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeScreen extends ConsumerStatefulWidget {
  const _WelcomeScreen();

  @override
  ConsumerState<_WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<_WelcomeScreen> {
  var _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await ref.read(settingsRepositoryProvider).setOnboarded(true);
      if (mounted) setState(() => _starting = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d’enregistrer votre choix. Réessayez.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.medical_services_outlined,
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'DwaBox',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Votre armoire à pharmacie familiale et les pharmacies de '
                    'garde, même hors ligne.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  const _WelcomeFeature(
                    icon: Icons.inventory_2_outlined,
                    title: 'Inventaire',
                    text: 'Suivez les quantités et les dates de péremption.',
                  ),
                  const _WelcomeFeature(
                    icon: Icons.schedule_outlined,
                    title: 'Pilulier',
                    text: 'Organisez les prises de chaque membre de la famille.',
                  ),
                  const _WelcomeFeature(
                    icon: Icons.local_pharmacy_outlined,
                    title: 'Garde',
                    text: 'Retrouvez les pharmacies de garde enregistrées.',
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: theme.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              medicalDisclaimer,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    localDataNotice,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _starting ? null : _start,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _starting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Commencer'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeFeature extends StatelessWidget {
  const _WelcomeFeature({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(text),
    );
  }
}

class DwaBoxShell extends ConsumerStatefulWidget {
  const DwaBoxShell({super.key});

  @override
  ConsumerState<DwaBoxShell> createState() => _DwaBoxShellState();
}

class _DwaBoxShellState extends ConsumerState<DwaBoxShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      const _InventoryView(),
      const _PillboxView(),
      const _PharmaciesView(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('DwaBox — Pharmacie & Garde'),
        actions: [
          IconButton(
            tooltip: 'Paramètres',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _SettingsPage(),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: tabs),
      floatingActionButton: switch (_currentIndex) {
        0 => FloatingActionButton.extended(
            onPressed: () => _openAddMedicine(context),
            icon: const Icon(Icons.add),
            label: const Text('Médicament'),
          ),
        1 => FloatingActionButton.extended(
            onPressed: () => _openAddSchedule(context),
            icon: const Icon(Icons.alarm_add),
            label: const Text('Rappel'),
          ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Inventaire',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: 'Pilulier',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_pharmacy_outlined),
            selectedIcon: Icon(Icons.local_pharmacy),
            label: 'Garde',
          ),
        ],
      ),
    );
  }

  Future<void> _openAddMedicine(BuildContext context) async {
    final nameController = TextEditingController();
    final quantityController = TextEditingController(text: '10');
    DateTime? expiryDate = DateTime.now().add(const Duration(days: 60));
    int? categoryId;

    final categoriesAsync = ref.read(categoriesProvider);
    final category = categoriesAsync.asData?.value;
    categoryId = category?.isNotEmpty == true ? category!.first.id : null;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Ajouter un médicament'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Nom'),
                    textInputAction: TextInputAction.next,
                  ),
                  TextField(
                    controller: quantityController,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Quantité restante'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(expiryDate == null
                            ? 'Sans date de péremption'
                            : 'Expiration : ${expiryDate!.day.toString().padLeft(2, '0')}/${expiryDate!.month.toString().padLeft(2, '0')}/${expiryDate!.year}'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: expiryDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setDialogState(() => expiryDate = picked);
                          }
                        },
                        child: const Text('Choisir'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  if (name.isEmpty) return;
                  await ref.read(inventoryRepositoryProvider).addMedicine(
                        MedicineDraft(
                          name: name,
                          categoryId: categoryId,
                          quantity:
                              int.tryParse(quantityController.text.trim()) ?? 1,
                          expiryDate: expiryDate,
                        ),
                      );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                child: const Text('Enregistrer'),
              ),
            ],
          );
        });
      },
    );
  }

  Future<void> _openAddSchedule(BuildContext context) async {
    final members = ref.read(membersProvider).asData?.value ?? const [];
    if (members.isEmpty) {
      final nameController = TextEditingController();
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Créer un membre'),
          content: TextField(
            controller: nameController,
            decoration:
                const InputDecoration(labelText: 'Nom du membre de la famille'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                await ref.read(pillboxRepositoryProvider).addMember(name);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      );
    }

    if (!context.mounted) return;
    final medicines = ref.read(medicinesProvider).asData?.value ?? const [];
    final updatedMembers = ref.read(membersProvider).asData?.value ?? const [];
    if (medicines.isEmpty || updatedMembers.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ajoutez un membre et un médicament avant un rappel.'),
          ),
        );
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _AddScheduleDialog(
        members: updatedMembers,
        medicines: medicines,
      ),
    );
  }
}

class _InventoryView extends ConsumerWidget {
  const _InventoryView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medicines = ref.watch(filteredMedicinesProvider);
    final filter = ref.watch(inventoryFilterProvider);
    final calculator = ref.watch(expiryCalculatorProvider);
    final today = ref.watch(todayProvider);

    return medicines.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Erreur inventaire: $error')),
      data: (list) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('inventory-search'),
              onChanged:
                  (value) => ref.read(inventoryFilterProvider.notifier).setQuery(value),
              decoration: const InputDecoration(
                labelText: 'Rechercher',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                FilterChip(
                  label: const Text('Tous'),
                  selected: filter.status == null,
                  onSelected: (_) => ref
                      .read(inventoryFilterProvider.notifier)
                      .setStatus(null),
                ),
                const SizedBox(width: 8),
                for (final status in const [
                  ExpiryStatus.valid,
                  ExpiryStatus.expiringSoon,
                  ExpiryStatus.expired,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(switch (status) {
                        ExpiryStatus.valid => 'Valide',
                        ExpiryStatus.expiringSoon => 'Expire bientôt',
                        ExpiryStatus.expired => 'Périmé',
                        ExpiryStatus.noExpiry => 'Sans date',
                      }),
                      selected: filter.status == status,
                      onSelected: (_) => ref
                          .read(inventoryFilterProvider.notifier)
                          .setStatus(status),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const Center(
                      child: Text('Aucun médicament dans cet inventaire.'),
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final medicine = list[index];
                        final status =
                            medicine.expiryStatus(calculator, today);
                        final visual = switch (status) {
                          ExpiryStatus.valid => (
                              'Valide',
                              Colors.green,
                              Icons.check_circle
                            ),
                          ExpiryStatus.expiringSoon => (
                              'Expire bientôt',
                              Colors.orange,
                              Icons.warning_amber
                            ),
                          ExpiryStatus.expired => (
                              'Périmé',
                              Colors.red,
                              Icons.error
                            ),
                          ExpiryStatus.noExpiry => (
                              'Sans date',
                              Colors.grey,
                              Icons.calendar_today
                            ),
                        };
                        final expiry = medicine.expiryDate == null
                            ? 'Sans date'
                            : '${medicine.expiryDate!.day.toString().padLeft(2, '0')}/${medicine.expiryDate!.month.toString().padLeft(2, '0')}/${medicine.expiryDate!.year}';
                        return Dismissible(
                          key: ValueKey(medicine.id),
                          direction: DismissDirection.endToStart,
                          confirmDismiss: (_) async => await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Supprimer ?'),
                                  content: Text(
                                      'Supprimer « ${medicine.name} » de l’inventaire ?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Annuler'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, true),
                                      child: const Text('Supprimer'),
                                    ),
                                  ],
                                ),
                              ) ??
                              false,
                          onDismissed: (_) async {
                            await ref
                                .read(inventoryRepositoryProvider)
                                .deleteMedicine(medicine.id);
                          },
                          background: const ColoredBox(
                            color: Colors.red,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: EdgeInsets.only(right: 16),
                                child: Icon(Icons.delete, color: Colors.white),
                              ),
                            ),
                          ),
                          child: Card(
                            child: ListTile(
                              leading: Icon(visual.$3, color: visual.$2),
                              title: Text(medicine.name),
                              subtitle: Text(
                                '${medicine.categoryName ?? 'Général'} • Exp. $expiry • Qté: ${medicine.quantity}${medicine.isLowStock ? ' • Stock faible' : ''}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Retirer une unité',
                                    onPressed: () => ref
                                        .read(inventoryRepositoryProvider)
                                        .adjustQuantity(medicine.id, -1),
                                    icon:
                                        const Icon(Icons.remove_circle_outline),
                                  ),
                                  IconButton(
                                    tooltip: 'Ajouter une unité',
                                    onPressed: () => ref
                                        .read(inventoryRepositoryProvider)
                                        .adjustQuantity(medicine.id, 1),
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillboxView extends ConsumerWidget {
  const _PillboxView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occurrences = ref.watch(todayOccurrencesProvider);
    final members = ref.watch(membersProvider);

    return occurrences.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Erreur pilulier: $error')),
      data: (list) => list.isEmpty
          ? const Center(
              child: Text('Aucune prise programmée pour aujourd’hui.'),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: members.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (memberList) {
                      final taken = list.where((item) => item.isTaken).length;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$taken/${list.length} prises faites'),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: list.isEmpty ? 0 : taken / list.length,
                          ),
                          Text('${memberList.length} membre(s)'),
                        ],
                      );
                    },
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final occurrence = list[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: CheckboxListTile(
                          value: occurrence.isTaken,
                          onChanged: (_) async {
                            final repository =
                                ref.read(pillboxRepositoryProvider);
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
                            }
                          },
                          title: Text(occurrence.medicine.name),
                          subtitle: Text(
                            '${occurrence.member.name} • ${occurrence.slotLabel} • ${occurrence.timeLabel}',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _PharmaciesView extends ConsumerWidget {
  const _PharmaciesView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pharmacies = ref.watch(filteredPharmaciesProvider);
    final filter = ref.watch(pharmacyFilterProvider);
    final neighborhoods = ref.watch(neighborhoodsProvider);

    return pharmacies.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Erreur pharmacies: $error')),
      data: (list) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              onChanged: (value) => ref
                  .read(pharmacyFilterProvider.notifier)
                  .setQuery(value),
              decoration: const InputDecoration(
                labelText: 'Rechercher une pharmacie',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('pharmacy-neighborhood'),
              initialValue: filter.neighborhood,
              decoration: const InputDecoration(
                labelText: 'Quartier',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Tous les quartiers'),
                ),
                for (final neighborhood in neighborhoods)
                  DropdownMenuItem(
                    value: neighborhood,
                    child: Text(neighborhood),
                  ),
              ],
              onChanged: (value) => ref
                  .read(pharmacyFilterProvider.notifier)
                  .setNeighborhood(value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Aucune pharmacie trouvée.'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final pharmacy = list[index];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.local_pharmacy),
                            title: Text(pharmacy.name),
                            subtitle: Text(
                              '${pharmacy.neighborhood} — ${pharmacy.address}\n${pharmacy.phone}${pharmacy.guardPeriod.isNotEmpty ? ' • ${pharmacy.guardPeriod}' : ''}${pharmacy.isSample ? ' • EXEMPLE' : ''}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(Icons.phone),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddScheduleDialog extends ConsumerStatefulWidget {
  const _AddScheduleDialog({required this.members, required this.medicines});

  final List<FamilyMember> members;
  final List<Medicine> medicines;

  @override
  ConsumerState<_AddScheduleDialog> createState() =>
      _AddScheduleDialogState();
}

class _AddScheduleDialogState extends ConsumerState<_AddScheduleDialog> {
  late int memberId;
  late int medicineId;
  var slot = 'matin';
  var time = const TimeOfDay(hour: 8, minute: 0);

  @override
  void initState() {
    super.initState();
    memberId = widget.members.first.id;
    medicineId = widget.medicines.first.id;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Programmer une prise'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: memberId,
            decoration: const InputDecoration(labelText: 'Membre'),
            items: widget.members
                .map((member) => DropdownMenuItem<int>(
                      value: member.id,
                      child: Text(member.name),
                    ))
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => memberId = value);
            },
          ),
          DropdownButtonFormField<int>(
            initialValue: medicineId,
            decoration: const InputDecoration(labelText: 'Médicament'),
            items: widget.medicines
                .map((medicine) => DropdownMenuItem<int>(
                      value: medicine.id,
                      child: Text(medicine.name),
                    ))
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => medicineId = value);
            },
          ),
          DropdownButtonFormField<String>(
            initialValue: slot,
            decoration: const InputDecoration(labelText: 'Moment'),
            items: const [
              DropdownMenuItem(value: 'matin', child: Text('Matin')),
              DropdownMenuItem(value: 'midi', child: Text('Midi')),
              DropdownMenuItem(value: 'soir', child: Text('Soir')),
              DropdownMenuItem(value: 'autre', child: Text('Personnalisé')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => slot = value);
            },
          ),
          TextButton(
            onPressed: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
              );
              if (picked != null) setState(() => time = picked);
            },
            child: Text('Heure : ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () async {
            await ref.read(pillboxRepositoryProvider).addSchedule(
                  memberId: memberId,
                  medicineId: medicineId,
                  slot: switch (slot) {
                    'midi' => IntakeSlot.midi,
                    'soir' => IntakeSlot.soir,
                    'autre' => IntakeSlot.autre,
                    _ => IntakeSlot.matin,
                  },
                  timeMinutes: time.hour * 60 + time.minute,
                  daysOfWeek: 127,
                );
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Ajouter'),
        ),
      ],
    );
  }
}

class _SettingsPage extends ConsumerWidget {
  const _SettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Impossible de charger les paramètres : $error'),
          ),
        ),
        data: (value) {
          final days = {7, 14, 30, 60, 90, value.expirySoonDays}.toList()
            ..sort();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Avertissement médical',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber),
                      const SizedBox(width: 12),
                      Expanded(child: Text(medicalDisclaimer)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Péremption',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DropdownButtonFormField<int>(
                    initialValue: value.expirySoonDays,
                    decoration: const InputDecoration(
                      labelText: 'Alerte avant expiration',
                      helperText: 'Les médicaments concernés passent en orange.',
                    ),
                    items: [
                      for (final option in days)
                        DropdownMenuItem<int>(
                          value: option,
                          child: Text(_expiryLabel(option)),
                        ),
                    ],
                    onChanged: (option) {
                      if (option == null) return;
                      _save(
                        context,
                        ref,
                        value.copyWith(expirySoonDays: option),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Données',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    const ListTile(
                      leading: Icon(Icons.lock_outline),
                      title: Text('Données locales'),
                      subtitle: Text(localDataNotice),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      leading: Icon(Icons.local_pharmacy_outlined),
                      title: Text('Pharmacies de garde'),
                      subtitle: Text(
                        'Les entrées fournies sont fictives et marquées EXEMPLE.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'À propos',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('DwaBox'),
                  subtitle: Text(
                    'Armoire à pharmacie familiale et garde — application hors ligne.',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _expiryLabel(int days) {
    return switch (days) {
      0 => 'Le jour même',
      1 => '1 jour avant',
      _ => '$days jours avant',
    };
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    AppSettings updated,
  ) async {
    try {
      await ref.read(settingsRepositoryProvider).save(updated);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d’enregistrer ce paramètre.'),
        ),
      );
    }
  }
}
