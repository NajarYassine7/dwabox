import 'package:flutter/material.dart';
import 'controllers/dwabox_controller.dart';
import 'models/dwabox_models.dart';

void main() {
  runApp(const DwaBoxApp());
}

class DwaBoxApp extends StatelessWidget {
  const DwaBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DwaBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const DwaBoxShell(),
    );
  }
}

class DwaBoxShell extends StatefulWidget {
  const DwaBoxShell({super.key});

  @override
  State<DwaBoxShell> createState() => _DwaBoxShellState();
}

class _DwaBoxShellState extends State<DwaBoxShell> {
  final DwaboxController _controller = DwaboxController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  (String, Color) _expiryVisual(ExpiryStatus status) {
    switch (status) {
      case ExpiryStatus.valid:
        return ('Valide', Colors.green);
      case ExpiryStatus.expiringSoon:
        return ('Expire bientôt', Colors.orange);
      case ExpiryStatus.expired:
        return ('Périmé', Colors.red);
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  void _openAddMedicationDialog() {
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Général');
    final qtyCtrl = TextEditingController(text: '10');
    DateTime pickedDate = DateTime.now().add(const Duration(days: 60));

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: const Text('Ajouter un médicament'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nom'),
                    ),
                    TextField(
                      controller: catCtrl,
                      decoration: const InputDecoration(labelText: 'Catégorie'),
                    ),
                    TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Quantité restante'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Expiration : ${_formatDate(pickedDate)}'),
                        TextButton(
                          onPressed: () async {
                            final selected = await showDatePicker(
                              context: context,
                              initialDate: pickedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (selected != null) {
                              setModalState(() => pickedDate = selected);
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
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 1;
                    _controller.addMedication(
                      name: nameCtrl.text,
                      category: catCtrl.text,
                      quantity: qty,
                      expiryDate: pickedDate,
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openAddDoseDialog() {
    final memberCtrl = TextEditingController(text: 'Famille');
    final medCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '08:00');
    String moment = 'Matin';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: const Text('Programmer une prise'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: memberCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Membre de la famille'),
                  ),
                  TextField(
                    controller: medCtrl,
                    decoration: const InputDecoration(labelText: 'Médicament'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: moment,
                    decoration: const InputDecoration(labelText: 'Moment'),
                    items: const [
                      DropdownMenuItem(value: 'Matin', child: Text('Matin')),
                      DropdownMenuItem(value: 'Midi', child: Text('Midi')),
                      DropdownMenuItem(value: 'Soir', child: Text('Soir')),
                    ],
                    onChanged: (val) {
                      if (val != null) setModalState(() => moment = val);
                    },
                  ),
                  TextField(
                    controller: timeCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Heure (ex: 08:00)'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    if (medCtrl.text.trim().isEmpty) return;
                    _controller.addSchedule(
                      memberName: memberCtrl.text,
                      medicationName: medCtrl.text,
                      moment: moment,
                      timeLabel: timeCtrl.text,
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Ajouter'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildInventoryTab() {
    final meds = _controller.filteredMedications;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_controller.expiredCount > 0 || _controller.expiringSoonCount > 0)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Alertes : ${_controller.expiredCount} périmé(s) • ${_controller.expiringSoonCount} expire(nt) bientôt',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Tous'),
                  selected: _controller.expiryFilter == null,
                  onSelected: (_) => _controller.setExpiryFilter(null),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Valide'),
                  selected: _controller.expiryFilter == ExpiryStatus.valid,
                  onSelected: (_) =>
                      _controller.setExpiryFilter(ExpiryStatus.valid),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Expire bientôt'),
                  selected: _controller.expiryFilter == ExpiryStatus.expiringSoon,
                  onSelected: (_) =>
                      _controller.setExpiryFilter(ExpiryStatus.expiringSoon),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Périmé'),
                  selected: _controller.expiryFilter == ExpiryStatus.expired,
                  onSelected: (_) =>
                      _controller.setExpiryFilter(ExpiryStatus.expired),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: meds.length,
              itemBuilder: (context, index) {
                final med = meds[index];
                final (label, color) = _expiryVisual(med.expiryStatus());

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.16),
                      child: Icon(Icons.medication, color: color),
                    ),
                    title: Text(med.name),
                    subtitle: Text(
                      '${med.category} • Exp. ${_formatDate(med.expiryDate)} • Qté: ${med.quantity}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () =>
                              _controller.updateQuantity(med.id, -1),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () =>
                              _controller.updateQuantity(med.id, 1),
                        ),
                      ],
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

  Widget _buildPillboxTab() {
    final doses = _controller.schedules;

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: doses.length,
      itemBuilder: (context, index) {
        final dose = doses[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: CheckboxListTile(
            value: dose.takenToday,
            onChanged: (_) => _controller.toggleDoseTaken(dose.id),
            title: Text('${dose.medicationName} (${dose.memberName})'),
            subtitle: Text('${dose.moment} • ${dose.timeLabel}'),
          ),
        );
      },
    );
  }

  Widget _buildPharmaciesTab() {
    final pharmacies = _controller.filteredPharmacies;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _controller.selectedNeighborhood,
            decoration: const InputDecoration(
              labelText: 'Filtrer par quartier (hors-ligne)',
              border: OutlineInputBorder(),
            ),
            items: _controller.neighborhoods
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (val) {
              if (val != null) _controller.setNeighborhood(val);
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: pharmacies.length,
              itemBuilder: (context, index) {
                final ph = pharmacies[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.local_pharmacy),
                    title: Text(ph.name),
                    subtitle: Text('${ph.neighborhood} — ${ph.address}\n${ph.phone}'),
                    isThreeLine: true,
                    trailing: IconButton.filledTonal(
                      icon: const Icon(Icons.call),
                      tooltip: 'Appel rapide',
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Appel rapide vers ${ph.name} (${ph.phone})'),
                          ),
                        );
                      },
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final tabs = [
          _buildInventoryTab(),
          _buildPillboxTab(),
          _buildPharmaciesTab(),
        ];

        final fab = switch (_currentIndex) {
          0 => FloatingActionButton.extended(
              onPressed: _openAddMedicationDialog,
              icon: const Icon(Icons.add),
              label: const Text('Médicament'),
            ),
          1 => FloatingActionButton.extended(
              onPressed: _openAddDoseDialog,
              icon: const Icon(Icons.alarm_add),
              label: const Text('Rappel'),
            ),
          _ => null,
        };

        return Scaffold(
          appBar: AppBar(
            title: const Text('DwaBox — Pharmacie & Garde'),
          ),
          body: tabs[_currentIndex],
          floatingActionButton: fab,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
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
      },
    );
  }
}