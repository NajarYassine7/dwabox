import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/legal.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/auth_models.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/inventory/domain/expiry.dart';
import 'features/inventory/domain/inventory_models.dart';
import 'features/pillbox/domain/pillbox_models.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/sync/data/cloud_sync_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Desktop targets without FlutterFire configuration keep the local-only
    // experience instead of crashing at startup.
  }
  runApp(const ProviderScope(child: DwaBoxApp()));
}

class DwaBoxApp extends StatelessWidget {
  const DwaBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DwaBox',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('fr', 'MA'),
      supportedLocales: const [
        Locale('fr', 'MA'),
        Locale('fr', 'FR'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _AppGate(),
    );
  }
}

// ---------------------------------------------------------------------------
// Gate: onboarding -> authentication -> application shell
// ---------------------------------------------------------------------------

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final auth = ref.watch(authStateProvider);

    if (settings.isLoading) return const _StartupScreen();
    if (settings.hasError) {
      return _StartupError(error: settings.error!);
    }

    final value = settings.requireValue;
    if (!value.onboarded) {
      return const _WelcomeScreen();
    }

    if (!ref.watch(firebaseBootstrapProvider).available) {
      // Desktop target without FlutterFire configuration: keep the original
      // single-device experience instead of blocking on a login screen.
      return const DwaBoxShell();
    }

    if (auth.hasError) {
      return _AuthErrorScreen(error: auth.error!);
    }
    if (auth.isLoading && !auth.hasValue) {
      return const _StartupScreen();
    }

    final profile = auth.asData?.value;
    if (profile == null) {
      return const AuthScreen();
    }
    return const DwaBoxShell();
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.medical_services_outlined, size: 40),
            SizedBox(height: 16),
            CircularProgressIndicator(),
          ],
        ),
      ),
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

class _AuthErrorScreen extends ConsumerWidget {
  const _AuthErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 48,
                    color: AppColors.warning,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Connexion au foyer impossible',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$error',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(authStateProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () async {
                      await ref.read(authRepositoryProvider)?.signOut();
                      ref.invalidate(authStateProvider);
                    },
                    child: const Text('Se déconnecter'),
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

// ---------------------------------------------------------------------------
// Welcome / first run
// ---------------------------------------------------------------------------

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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE6F5F1), Color(0xFFF6F9F8), Color(0xFFEAF6F8)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.28),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.medical_services_outlined,
                          size: 42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'DwaBox',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'L’armoire à pharmacie de la famille, le pilulier et les '
                      'pharmacies de garde, réunis au même endroit.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const _WelcomeFeature(
                      icon: Icons.inventory_2_outlined,
                      title: 'Inventaire partagé',
                      text:
                          'Suivez les quantités et les dates de péremption de '
                          'chaque médicament.',
                    ),
                    const _WelcomeFeature(
                      icon: Icons.schedule_outlined,
                      title: 'Pilulier familial',
                      text:
                          'Organisez les prises de chaque membre et cochez-les '
                          'en un geste.',
                    ),
                    const _WelcomeFeature(
                      icon: Icons.local_pharmacy_outlined,
                      title: 'Pharmacies de garde',
                      text:
                          'Retrouvez les pharmacies enregistrées, même sans '
                          'connexion.',
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warningSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.warning_amber,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              medicalDisclaimer,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF7C4A03),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _starting ? null : _start,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: _starting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Commencer'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      localDataNotice,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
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
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

// ---------------------------------------------------------------------------
// Application shell
// ---------------------------------------------------------------------------

class DwaBoxShell extends ConsumerStatefulWidget {
  const DwaBoxShell({super.key});

  @override
  ConsumerState<DwaBoxShell> createState() => _DwaBoxShellState();
}

class _DwaBoxShellState extends ConsumerState<DwaBoxShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = ref.watch(isAdminProvider);
    final sync = ref.watch(initialSyncProvider);

    final tabs = <Widget>[
      _DashboardView(
        onNavigate: (index) => setState(() => _currentIndex = index),
        onAddMedicine: isAdmin ? () => _openMedicineDialog(context) : null,
        onAddSchedule: isAdmin ? () => _openAddSchedule(context) : null,
      ),
      const _InventoryView(),
      const _PillboxView(),
      const _PharmaciesView(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('DwaBox'),
            if (profile != null)
              Text(
                profile.householdName,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          if (profile != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _RoleBadge(role: profile.role),
            ),
          if (sync.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (sync.hasError)
            IconButton(
              tooltip: 'Synchronisation indisponible',
              onPressed: _syncNow,
              icon: const Icon(Icons.cloud_off_outlined),
            ),
          IconButton(
            tooltip: 'Paramètres',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _SettingsPage()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: tabs),
      floatingActionButton: switch (_currentIndex) {
        1 when isAdmin => FloatingActionButton.extended(
            onPressed: () => _openMedicineDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Médicament'),
          ),
        2 when isAdmin => FloatingActionButton.extended(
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
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Accueil',
          ),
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

  Future<void> _syncNow() async {
    final cloud = ref.read(cloudSyncProvider);
    if (cloud == null) {
      _snack('Synchronisation indisponible hors connexion.');
      return;
    }
    try {
      await cloud.pullAll();
      if (cloud.canManage) await cloud.pushAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foyer synchronisé.')),
        );
      }
    } catch (error) {
      _snack(_messageFor(error));
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openMedicineDialog(
    BuildContext context, {
    Medicine? medicine,
  }) async {
    final nameController = TextEditingController(text: medicine?.name ?? '');
    final quantityController =
        TextEditingController(text: '${medicine?.quantity ?? 10}');
    final thresholdController =
        TextEditingController(text: '${medicine?.lowStockThreshold ?? 3}');
    var expiryDate = medicine?.expiryDate ??
        (medicine == null ? DateTime.now().add(const Duration(days: 60)) : null);
    var categoryId = medicine?.categoryId;

    final categories = ref.read(categoriesProvider).asData?.value ?? const [];
    if (categoryId == null && categories.isNotEmpty) {
      categoryId = categories.first.id;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              medicine == null ? 'Ajouter un médicament' : 'Modifier le médicament',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nom du médicament',
                      prefixIcon: Icon(Icons.medication_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: categoryId,
                    decoration: const InputDecoration(
                      labelText: 'Catégorie',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Sans catégorie'),
                      ),
                      for (final category in categories)
                        DropdownMenuItem<int?>(
                          value: category.id,
                          child: Text(category.name),
                        ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => categoryId = value),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: quantityController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Quantité',
                            prefixIcon: Icon(Icons.numbers),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: thresholdController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Seuil faible',
                            prefixIcon: Icon(Icons.speed_outlined),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_outlined, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            expiryDate == null
                                ? 'Sans date de péremption'
                                : 'Expiration : ${_fmtDate(expiryDate)}',
                          ),
                        ),
                        if (expiryDate != null)
                          IconButton(
                            tooltip: 'Retirer la date',
                            onPressed: () =>
                                setDialogState(() => expiryDate = null),
                            icon: const Icon(Icons.close, size: 18),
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
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Indiquez le nom du médicament.'),
                      ),
                    );
                    return;
                  }
                  final draft = MedicineDraft(
                    name: name,
                    categoryId: categoryId,
                    quantity: int.tryParse(quantityController.text.trim()) ?? 1,
                    expiryDate: expiryDate,
                    lowStockThreshold:
                        int.tryParse(thresholdController.text.trim()) ?? 3,
                  );
                  try {
                    if (medicine == null) {
                      await ref
                          .read(inventoryRepositoryProvider)
                          .addMedicine(draft);
                    } else {
                      await ref
                          .read(inventoryRepositoryProvider)
                          .updateMedicine(medicine.id, draft);
                    }
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(_messageFor(error))),
                    );
                  }
                },
                child: const Text('Enregistrer'),
              ),
            ],
          );
        });
      },
    );

    nameController.dispose();
    quantityController.dispose();
    thresholdController.dispose();
  }

  Future<void> _openAddSchedule(BuildContext context) async {
    var members = ref.read(membersProvider).asData?.value ?? const [];
    if (members.isEmpty) {
      await _openAddMember(context);
      members = ref.read(membersProvider).asData?.value ?? const [];
    }

    if (!context.mounted) return;
    final medicines = ref.read(medicinesProvider).asData?.value ?? const [];
    if (medicines.isEmpty || members.isEmpty) {
      _snack('Ajoutez un membre et un médicament avant un rappel.');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _AddScheduleDialog(
        members: members,
        medicines: medicines,
      ),
    );
  }

  Future<void> _openAddMember(BuildContext context) async {
    final nameController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ajouter un membre'),
        content: TextField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nom du membre de la famille',
            prefixIcon: Icon(Icons.person_outline),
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
              try {
                await ref.read(pillboxRepositoryProvider).addMember(name);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_messageFor(error))),
                );
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    nameController.dispose();
  }
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

class _DashboardView extends ConsumerWidget {
  const _DashboardView({
    required this.onNavigate,
    this.onAddMedicine,
    this.onAddSchedule,
  });

  final ValueChanged<int> onNavigate;
  final VoidCallback? onAddMedicine;
  final VoidCallback? onAddSchedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(currentProfileProvider);
    final stats = ref.watch(inventoryStatsProvider);
    final medicines = ref.watch(medicinesProvider).asData?.value ?? const [];
    final occurrences =
        ref.watch(todayOccurrencesProvider).asData?.value ?? const [];
    final calculator = ref.watch(expiryCalculatorProvider);
    final today = ref.watch(todayProvider);

    final taken = occurrences.where((item) => item.isTaken).length;
    final progress = occurrences.isEmpty ? 0.0 : taken / occurrences.length;
    final watchlist = medicines
        .where((medicine) {
          final status = medicine.expiryStatus(calculator, today);
          return status == ExpiryStatus.expired ||
              status == ExpiryStatus.expiringSoon ||
              medicine.isLowStock ||
              medicine.isOutOfStock;
        })
        .take(4)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    _initials(profile?.displayName ?? 'DwaBox'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bonjour ${profile?.displayName ?? ''}'.trim(),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _todayLabel(today),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _RoleBadge(role: profile?.role ?? UserRole.viewer),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: [
            _StatCard(
              label: 'Médicaments',
              value: '${stats.total}',
              icon: Icons.inventory_2_outlined,
              color: theme.colorScheme.primary,
              surface: theme.colorScheme.primaryContainer,
              onTap: () => onNavigate(1),
            ),
            _StatCard(
              label: 'Expire bientôt',
              value: '${stats.expiringSoon}',
              icon: Icons.warning_amber,
              color: AppColors.warning,
              surface: AppColors.warningSurface,
              onTap: () => onNavigate(1),
            ),
            _StatCard(
              label: 'Périmés',
              value: '${stats.expired}',
              icon: Icons.error_outline,
              color: AppColors.danger,
              surface: AppColors.dangerSurface,
              onTap: () => onNavigate(1),
            ),
            _StatCard(
              label: 'Stock faible',
              value: '${stats.lowStock + stats.outOfStock}',
              icon: Icons.speed_outlined,
              color: AppColors.neutral,
              surface: AppColors.neutralSurface,
              onTap: () => onNavigate(1),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Prises du jour',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '$taken/${occurrences.length}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(value: progress),
                ),
                const SizedBox(height: 10),
                Text(
                  occurrences.isEmpty
                      ? 'Aucune prise programmée pour aujourd’hui.'
                      : progress >= 1
                          ? 'Toutes les prises du jour sont enregistrées. Bravo !'
                          : 'Il reste ${occurrences.length - taken} prise(s) à '
                              'enregistrer aujourd’hui.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => onNavigate(2),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('Ouvrir le pilulier'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text('À surveiller', style: theme.textTheme.titleMedium),
            ),
            if (watchlist.isNotEmpty)
              TextButton(
                onPressed: () => onNavigate(1),
                child: const Text('Tout voir'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (watchlist.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const Icon(Icons.verified_outlined, color: AppColors.success),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Aucune alerte : stock et péremptions sont sous contrôle.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < watchlist.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _WatchlistTile(medicine: watchlist[i]),
                ],
              ],
            ),
          ),
        if (profile?.canManageHousehold ?? false) ...[
          const SizedBox(height: 20),
          Text('Actions rapides', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddMedicine,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Médicament'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddSchedule,
                  icon: const Icon(Icons.alarm_add),
                  label: const Text('Rappel'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.surface,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color surface;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WatchlistTile extends ConsumerWidget {
  const _WatchlistTile({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calculator = ref.watch(expiryCalculatorProvider);
    final today = ref.watch(todayProvider);
    final visual = _visualFor(medicine.expiryStatus(calculator, today));
    return ListTile(
      leading: Icon(visual.icon, color: visual.color),
      title: Text(medicine.name),
      subtitle: Text(
        medicine.isOutOfStock
            ? 'Rupture de stock'
            : medicine.isLowStock
                ? 'Stock faible : ${medicine.quantity}'
                : 'Expiration : ${_fmtDate(medicine.expiryDate)}',
      ),
      trailing: StatusPill(
        label: visual.label,
        foreground: visual.color,
        background: visual.surface,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inventory
// ---------------------------------------------------------------------------

class _InventoryView extends ConsumerStatefulWidget {
  const _InventoryView();

  @override
  ConsumerState<_InventoryView> createState() => _InventoryViewState();
}

class _InventoryViewState extends ConsumerState<_InventoryView> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final medicines = ref.watch(filteredMedicinesProvider);
    final filter = ref.watch(inventoryFilterProvider);
    final profile = ref.watch(currentProfileProvider);
    final canManage = profile?.canManageHousehold ?? false;
    final stats = ref.watch(inventoryStatsProvider);

    return medicines.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorState(
        message: 'Impossible de charger l’inventaire.',
        detail: _messageFor(error),
      ),
      data: (list) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Inventaire',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              StatusPill(
                label: '${stats.total} produit${stats.total > 1 ? 's' : ''}',
                foreground: theme.colorScheme.onPrimaryContainer,
                background: theme.colorScheme.primaryContainer,
                icon: Icons.inventory_2_outlined,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Suivez les quantités, les seuils et les dates de péremption.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('inventory-search'),
            controller: _searchController,
            onChanged: (value) =>
                ref.read(inventoryFilterProvider.notifier).setQuery(value),
            decoration: InputDecoration(
              hintText: 'Rechercher un médicament',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: filter.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer la recherche',
                      onPressed: () {
                        _searchController.clear();
                        ref.read(inventoryFilterProvider.notifier).setQuery('');
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'Tous',
                  selected: filter.status == null,
                  onTap: () =>
                      ref.read(inventoryFilterProvider.notifier).setStatus(null),
                ),
                for (final status in const [
                  ExpiryStatus.valid,
                  ExpiryStatus.expiringSoon,
                  ExpiryStatus.expired,
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterPill(
                      label: switch (status) {
                        ExpiryStatus.valid => 'Valides',
                        ExpiryStatus.expiringSoon => 'Expire bientôt',
                        ExpiryStatus.expired => 'Périmés',
                        ExpiryStatus.noExpiry => 'Sans date',
                      },
                      selected: filter.status == status,
                      onTap: () => ref
                          .read(inventoryFilterProvider.notifier)
                          .setStatus(status),
                    ),
                  ),
              ],
            ),
          ),
          if (!canManage) ...[
            const SizedBox(height: 12),
            const _ReadOnlyBanner(
              message:
                  'Votre rôle vous permet de consulter l’inventaire, sans le '
                  'modifier.',
            ),
          ],
          const SizedBox(height: 16),
          if (list.isEmpty)
            _EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Aucun médicament',
              message: filter.query.isNotEmpty || filter.status != null
                  ? 'Aucun résultat pour ce filtre. Essayez une autre recherche.'
                  : canManage
                      ? 'Ajoutez votre premier médicament avec le bouton '
                          '« Médicament ».'
                      : 'Le responsable du foyer n’a pas encore ajouté de '
                          'médicament.',
            )
          else
            for (final medicine in list) ...[
              _MedicineCard(
                medicine: medicine,
                canManage: canManage,
                onEdit: canManage
                    ? () {
                        final shell = context
                            .findAncestorStateOfType<_DwaBoxShellState>();
                        shell?._openMedicineDialog(
                          context,
                          medicine: medicine,
                        );
                      }
                    : null,
                onDeleted: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('« ${medicine.name} » supprimé.'),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _MedicineCard extends ConsumerWidget {
  const _MedicineCard({
    required this.medicine,
    required this.canManage,
    this.onEdit,
    this.onDeleted,
  });

  final Medicine medicine;
  final bool canManage;
  final VoidCallback? onEdit;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final calculator = ref.watch(expiryCalculatorProvider);
    final today = ref.watch(todayProvider);
    final visual = _visualFor(medicine.expiryStatus(calculator, today));
    final stockColor = medicine.isOutOfStock
        ? AppColors.danger
        : medicine.isLowStock
            ? AppColors.warning
            : AppColors.success;

    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: visual.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.medication_outlined,
                      color: visual.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicine.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${medicine.categoryName ?? 'Général'} • '
                          'Exp. ${_fmtDate(medicine.expiryDate)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: visual.label,
                    foreground: visual.color,
                    background: visual.surface,
                    icon: visual.icon,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  StatusPill(
                    label: medicine.isOutOfStock
                        ? 'Rupture'
                        : medicine.isLowStock
                            ? 'Stock faible'
                            : 'En stock',
                    foreground: stockColor,
                    background: medicine.isOutOfStock
                        ? AppColors.dangerSurface
                        : medicine.isLowStock
                            ? AppColors.warningSurface
                            : AppColors.successSurface,
                  ),
                  const Spacer(),
                  if (canManage)
                    _QuantityStepper(
                      quantity: medicine.quantity,
                      onChanged: (delta) async {
                        try {
                          await ref
                              .read(inventoryRepositoryProvider)
                              .adjustQuantity(medicine.id, delta);
                        } catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(_messageFor(error))),
                          );
                        }
                      },
                    )
                  else
                    Text(
                      'Qté ${medicine.quantity}',
                      style: theme.textTheme.titleSmall,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (!canManage) return card;

    return Dismissible(
      key: ValueKey(medicine.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async =>
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Supprimer ce médicament ?'),
              content: Text(
                '« ${medicine.name} » sera retiré du foyer, ainsi que ses '
                'rappels associés.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                  ),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Supprimer'),
                ),
              ],
            ),
          ) ??
          false,
      onDismissed: (_) async {
        try {
          await ref
              .read(inventoryRepositoryProvider)
              .deleteMedicine(medicine.id);
          onDeleted?.call();
        } catch (error) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_messageFor(error))),
          );
        }
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: card,
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Retirer une unité',
            onPressed: quantity > 0 ? () => onChanged(-1) : null,
            icon: const Icon(Icons.remove, size: 18),
          ),
          Text(
            '$quantity',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Ajouter une unité',
            onPressed: quantity < 9999 ? () => onChanged(1) : null,
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: theme.textTheme.labelMedium?.copyWith(
        color: selected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pillbox
// ---------------------------------------------------------------------------

class _PillboxView extends ConsumerStatefulWidget {
  const _PillboxView();

  @override
  ConsumerState<_PillboxView> createState() => _PillboxViewState();
}

class _PillboxViewState extends ConsumerState<_PillboxView> {
  int? _memberId;
  int? _busyOccurrence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final occurrences = ref.watch(todayOccurrencesProvider);
    final members = ref.watch(membersProvider);
    final profile = ref.watch(currentProfileProvider);
    final canLog = profile?.canLogDoses ?? false;

    return occurrences.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorState(
        message: 'Impossible de charger le pilulier.',
        detail: _messageFor(error),
      ),
      data: (all) {
        final filtered = _memberId == null
            ? all
            : all.where((item) => item.member.id == _memberId).toList();
        final taken = all.where((item) => item.isTaken).length;
        final memberList = members.asData?.value ?? const <FamilyMember>[];
        final groups = <IntakeSlot, List<DoseOccurrence>>{};
        for (final occurrence in filtered) {
          groups.putIfAbsent(occurrence.schedule.slot, () => []).add(occurrence);
        }
        final orderedSlots = [
          IntakeSlot.matin,
          IntakeSlot.midi,
          IntakeSlot.soir,
          IntakeSlot.autre,
        ];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Pilulier', style: theme.textTheme.headlineSmall),
                ),
                StatusPill(
                  label: all.isEmpty ? 'Aucune prise' : '$taken/${all.length}',
                  foreground: theme.colorScheme.onPrimaryContainer,
                  background: theme.colorScheme.primaryContainer,
                  icon: Icons.check_circle_outline,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Cochez les prises au fur et à mesure de la journée.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Progression du jour',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${all.isEmpty ? 0 : (taken / all.length * 100).round()} %',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: all.isEmpty ? 0 : taken / all.length,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (memberList.isNotEmpty) ...[
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Tous'),
                      selected: _memberId == null,
                      onSelected: (_) => setState(() => _memberId = null),
                    ),
                    for (final member in memberList)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          avatar: CircleAvatar(
                            radius: 9,
                            backgroundColor: member.colorValue == null
                                ? theme.colorScheme.primary
                                : Color(member.colorValue!),
                            child: Text(
                              member.name.characters.first.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.white,
                              ),
                            ),
                          ),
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
            if (!canLog) ...[
              const SizedBox(height: 12),
              const _ReadOnlyBanner(
                message:
                    'Votre rôle de lecteur ne permet pas d’enregistrer les '
                    'prises.',
              ),
            ],
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              _EmptyState(
                icon: Icons.event_available_outlined,
                title: 'Aucune prise prévue',
                message: all.isEmpty
                    ? 'Programmez un rappel depuis l’inventaire ou le bouton '
                        '« Rappel ».'
                    : 'Aucune prise pour ce membre aujourd’hui.',
              )
            else
              for (final slot in orderedSlots)
                if (groups[slot]?.isNotEmpty ?? false) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Row(
                      children: [
                        Icon(_slotIcon(slot), size: 18),
                        const SizedBox(width: 8),
                        Text(
                          _slotLabel(slot),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Divider(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final occurrence in groups[slot]!)
                    _DoseCard(
                      occurrence: occurrence,
                      enabled: canLog && _busyOccurrence == null,
                      busy: _busyOccurrence == occurrence.schedule.id,
                      onToggle: () => _toggleDose(occurrence),
                    ),
                ],
          ],
        );
      },
    );
  }

  Future<void> _toggleDose(DoseOccurrence occurrence) async {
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
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_messageFor(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyOccurrence = null);
    }
  }
}

class _DoseCard extends StatelessWidget {
  const _DoseCard({
    required this.occurrence,
    required this.enabled,
    required this.busy,
    required this.onToggle,
  });

  final DoseOccurrence occurrence;
  final bool enabled;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = occurrence.isTaken;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: taken ? const Color(0xFFF2FBF5) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: taken ? AppColors.successSurface : theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                taken ? Icons.check_rounded : Icons.medication_outlined,
                color: taken ? AppColors.success : theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    occurrence.medicine.name,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${occurrence.member.name} • ${occurrence.timeLabel}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            busy
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : taken
                    ? TextButton(
                        onPressed: enabled ? onToggle : null,
                        child: const Text('Annuler'),
                      )
                    : FilledButton(
                        onPressed: enabled ? onToggle : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(82, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text('Pris'),
                      ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pharmacies
// ---------------------------------------------------------------------------

class _PharmaciesView extends ConsumerWidget {
  const _PharmaciesView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pharmacies = ref.watch(filteredPharmaciesProvider);
    final filter = ref.watch(pharmacyFilterProvider);
    final neighborhoods = ref.watch(neighborhoodsProvider);

    return pharmacies.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorState(
        message: 'Impossible de charger les pharmacies.',
        detail: _messageFor(error),
      ),
      data: (list) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pharmacies de garde',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Importer un fichier JSON',
                onPressed: () => _importJson(context, ref),
                icon: const Icon(Icons.upload_file_outlined),
              ),
              IconButton(
                tooltip: 'Exporter en JSON',
                onPressed: () => _exportJson(context, ref),
                icon: const Icon(Icons.download_outlined),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Annuaire local fictif : les entrées marquées EXEMPLE ne sont pas '
            'réelles.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: (value) =>
                ref.read(pharmacyFilterProvider.notifier).setQuery(value),
            decoration: const InputDecoration(
              hintText: 'Rechercher une pharmacie ou un quartier',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: const Key('pharmacy-neighborhood'),
            initialValue: filter.neighborhood,
            decoration: const InputDecoration(
              labelText: 'Quartier',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Tous les quartiers'),
              ),
              for (final neighborhood in neighborhoods)
                DropdownMenuItem<String?>(
                  value: neighborhood,
                  child: Text(neighborhood),
                ),
            ],
            onChanged: (value) => ref
                .read(pharmacyFilterProvider.notifier)
                .setNeighborhood(value),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            const _EmptyState(
              icon: Icons.local_pharmacy_outlined,
              title: 'Aucune pharmacie trouvée',
              message: 'Modifiez la recherche ou choisissez un autre quartier.',
            )
          else
            for (final pharmacy in list) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.local_pharmacy_outlined,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pharmacy.name,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${pharmacy.neighborhood} • ${pharmacy.address}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          StatusPill(
                            label: pharmacy.phone,
                            foreground: theme.colorScheme.onSurface,
                            background: theme.colorScheme.surfaceContainerHighest,
                            icon: Icons.phone_outlined,
                          ),
                          if (pharmacy.guardPeriod.isNotEmpty)
                            StatusPill(
                              label: pharmacy.guardPeriod,
                              foreground: AppColors.warning,
                              background: AppColors.warningSurface,
                              icon: Icons.nightlight_outlined,
                            ),
                          if (pharmacy.isSample)
                            const StatusPill(
                              label: 'EXEMPLE',
                              foreground: AppColors.neutral,
                              background: AppColors.neutralSurface,
                              icon: Icons.info_outline,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Future<void> _importJson(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Importer des pharmacies'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Collez un JSON au format DwaBox. Les entrées importées '
              'remplacent l’annuaire actuel. N’utilisez jamais de données '
              'réelles non vérifiées.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 8,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                hintText: '{"pharmacies": [...]}',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Importer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      controller.dispose();
      return;
    }
    try {
      final count = await ref
          .read(pharmacyRepositoryProvider)
          .importFromJson(controller.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$count pharmacie(s) importée(s).')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import impossible : $error')),
        );
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _exportJson(BuildContext context, WidgetRef ref) async {
    final json = await ref.read(pharmacyRepositoryProvider).exportJson();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Export JSON'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class _SettingsPage extends ConsumerStatefulWidget {
  const _SettingsPage();

  @override
  ConsumerState<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<_SettingsPage> {
  var _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final profile = ref.watch(currentProfileProvider);
    final firebaseAvailable = ref.watch(firebaseBootstrapProvider).available;
    final isAdmin = profile?.canManageHousehold ?? false;
    final members = ref.watch(householdMembersProvider).asData?.value ??
        const <HouseholdMember>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorState(
          message: 'Impossible de charger les paramètres.',
          detail: _messageFor(error),
        ),
        data: (value) {
          final days = {7, 14, 30, 60, 90, value.expirySoonDays}.toList()
            ..sort();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (profile != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Text(
                            _initials(profile.displayName),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.displayName,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                profile.email,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _RoleBadge(role: profile.role),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (profile != null && isAdmin && firebaseAvailable) ...[
                const SizedBox(height: 16),
                _SectionTitle('Foyer'),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.home_outlined),
                        title: Text(profile.householdName),
                        subtitle: const Text('Nom du foyer partagé'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.vpn_key_outlined),
                        title: Text(
                          profile.joinCode.isEmpty
                              ? '—'
                              : profile.joinCode,
                          style: theme.textTheme.titleMedium?.copyWith(
                            letterSpacing: 3,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: const Text(
                          'Code à partager pour rejoindre le foyer (rôle '
                          'Lecteur par défaut).',
                        ),
                        trailing: IconButton(
                          tooltip: 'Copier le code',
                          onPressed: () => _copyJoinCode(profile.joinCode),
                          icon: const Icon(Icons.copy_all_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle('Membres et droits'),
                const SizedBox(height: 8),
                Card(
                  child: members.isEmpty
                      ? const ListTile(
                          leading: Icon(Icons.group_outlined),
                          title: Text('Aucun membre synchronisé'),
                          subtitle: Text(
                            'Les membres apparaissent après leur connexion au '
                            'foyer.',
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < members.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              _MemberTile(
                                member: members[i],
                                isSelf: members[i].uid == profile.uid,
                                enabled: !_busy,
                                onRoleChanged: (role) =>
                                    _changeRole(members[i], role),
                              ),
                            ],
                          ],
                        ),
                ),
              ],
              const SizedBox(height: 20),
              _SectionTitle('Péremption'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DropdownButtonFormField<int>(
                    initialValue: value.expirySoonDays,
                    decoration: InputDecoration(
                      labelText: 'Alerte avant expiration',
                      helperText: isAdmin
                          ? 'Les médicaments concernés passent en orange.'
                          : 'Seul l’administrateur peut modifier ce réglage.',
                      prefixIcon: const Icon(Icons.event_busy_outlined),
                    ),
                    items: [
                      for (final option in days)
                        DropdownMenuItem<int>(
                          value: option,
                          child: Text(_expiryLabel(option)),
                        ),
                    ],
                    onChanged: isAdmin
                        ? (option) {
                            if (option == null) return;
                            _save(
                              value.copyWith(expirySoonDays: option),
                            );
                          }
                        : null,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle('Synchronisation'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        !firebaseAvailable
                            ? Icons.cloud_off_outlined
                            : Icons.cloud_done_outlined,
                        color: !firebaseAvailable
                            ? AppColors.neutral
                            : AppColors.success,
                      ),
                      title: Text(
                        !firebaseAvailable
                            ? 'Mode local'
                            : 'Foyer synchronisé',
                      ),
                      subtitle: Text(
                        !firebaseAvailable
                            ? localDataNotice
                            : 'Vos données sont miroir dans Cloud Firestore '
                                'pour le foyer « ${profile?.householdName ?? ''} ». '
                                'Elles restent disponibles hors ligne.',
                      ),
                    ),
                    if (firebaseAvailable) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Dernière synchronisation manuelle',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _busy ? null : _syncNow,
                              icon: const Icon(Icons.sync, size: 18),
                              label: const Text('Synchroniser'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle('Avertissement médical'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.warningSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber, color: AppColors.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        medicalDisclaimer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF7C4A03),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: const ListTile(
                  leading: Icon(Icons.local_pharmacy_outlined),
                  title: Text('Pharmacies de garde'),
                  subtitle: Text(
                    'Les entrées fournies sont fictives et marquées EXEMPLE.',
                  ),
                ),
              ),
              if (firebaseAvailable) ...[
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Se déconnecter'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'DwaBox 1.0 • Données locales et synchronisation Firestore',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save(AppSettings updated) async {
    setState(() => _busy = true);
    try {
      await ref.read(settingsRepositoryProvider).save(updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(HouseholdMember member, UserRole role) async {
    final profile = ref.read(currentProfileProvider);
    if (profile == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider)?.updateMemberRole(
            householdId: profile.householdId,
            memberUid: member.uid,
            role: role,
          );
      ref.invalidate(authStateProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${member.displayName} est maintenant ${role.labelFr}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      final cloud = ref.read(cloudSyncProvider);
      if (cloud == null) {
        throw const SyncFailure('Synchronisation indisponible hors connexion.');
      }
      await cloud.pullAll();
      if (cloud.canManage) await cloud.pushAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foyer synchronisé.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _copyJoinCode(String code) {
    if (code.isEmpty) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code du foyer copié.')),
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text(
          'Vos données locales restent sur cet appareil. Vous pourrez vous '
          'reconnecter à tout moment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider)?.signOut();
      ref.invalidate(authStateProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.isSelf,
    required this.enabled,
    required this.onRoleChanged,
  });

  final HouseholdMember member;
  final bool isSelf;
  final bool enabled;
  final ValueChanged<UserRole> onRoleChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.primaryContainer,
        child: Text(
          _initials(member.displayName),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
      ),
      title: Text(
        isSelf ? '${member.displayName} (vous)' : member.displayName,
      ),
      subtitle: Text(
        member.email.isEmpty ? member.role.labelFr : member.email,
      ),
      trailing: PopupMenuButton<UserRole>(
        enabled: enabled,
        tooltip: 'Modifier les droits',
        initialValue: member.role,
        onSelected: onRoleChanged,
        itemBuilder: (context) => [
          for (final role in UserRole.values)
            PopupMenuItem<UserRole>(
              value: role,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(role.labelFr),
                  Text(
                    role.descriptionFr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: StatusPill(
          label: member.role.labelFr,
          foreground: theme.colorScheme.onPrimaryContainer,
          background: theme.colorScheme.primaryContainer,
          icon: Icons.verified_user_outlined,
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final (foreground, background) = switch (role) {
      UserRole.admin => (AppColors.success, AppColors.successSurface),
      UserRole.member => (const Color(0xFF0E7490), const Color(0xFFCFFAFE)),
      UserRole.viewer => (AppColors.neutral, AppColors.neutralSurface),
    };
    return StatusPill(
      label: role.labelFr,
      foreground: foreground,
      background: background,
      icon: Icons.verified_user_outlined,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutralSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline, size: 18, color: AppColors.neutral),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.neutral,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 30,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.detail});

  final String message;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.danger),
            const SizedBox(height: 12),
            Text(message, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add schedule dialog
// ---------------------------------------------------------------------------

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
  var slot = IntakeSlot.matin;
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
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: memberId,
              decoration: const InputDecoration(
                labelText: 'Membre',
                prefixIcon: Icon(Icons.person_outline),
              ),
              items: widget.members
                  .map(
                    (member) => DropdownMenuItem<int>(
                      value: member.id,
                      child: Text(member.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => memberId = value);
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
              items: widget.medicines
                  .map(
                    (medicine) => DropdownMenuItem<int>(
                      value: medicine.id,
                      child: Text(
                        medicine.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => medicineId = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<IntakeSlot>(
              initialValue: slot,
              decoration: const InputDecoration(
                labelText: 'Moment de la journée',
                prefixIcon: Icon(Icons.wb_sunny_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: IntakeSlot.matin,
                  child: Text('Matin'),
                ),
                DropdownMenuItem(value: IntakeSlot.midi, child: Text('Midi')),
                DropdownMenuItem(value: IntakeSlot.soir, child: Text('Soir')),
                DropdownMenuItem(
                  value: IntakeSlot.autre,
                  child: Text('Personnalisé'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => slot = value);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                );
                if (picked != null) setState(() => time = picked);
              },
              icon: const Icon(Icons.schedule_outlined),
              label: Text(
                'Heure : ${time.hour.toString().padLeft(2, '0')}:'
                '${time.minute.toString().padLeft(2, '0')}',
              ),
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
          onPressed: () async {
            try {
              await ref.read(pillboxRepositoryProvider).addSchedule(
                    memberId: memberId,
                    medicineId: medicineId,
                    slot: slot,
                    timeMinutes: time.hour * 60 + time.minute,
                    daysOfWeek: Weekdays.everyDay,
                  );
              if (context.mounted) Navigator.pop(context);
            } catch (error) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(_messageFor(error))),
              );
            }
          },
          child: const Text('Ajouter'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

({String label, Color color, Color surface, IconData icon}) _visualFor(
  ExpiryStatus status,
) {
  return switch (status) {
    ExpiryStatus.valid => (
        label: 'Valide',
        color: AppColors.success,
        surface: AppColors.successSurface,
        icon: Icons.check_circle_outline,
      ),
    ExpiryStatus.expiringSoon => (
        label: 'Bientôt',
        color: AppColors.warning,
        surface: AppColors.warningSurface,
        icon: Icons.warning_amber,
      ),
    ExpiryStatus.expired => (
        label: 'Périmé',
        color: AppColors.danger,
        surface: AppColors.dangerSurface,
        icon: Icons.error_outline,
      ),
    ExpiryStatus.noExpiry => (
        label: 'Sans date',
        color: AppColors.neutral,
        surface: AppColors.neutralSurface,
        icon: Icons.calendar_today_outlined,
      ),
  };
}

String _fmtDate(DateTime? date) {
  if (date == null) return 'Sans date';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

String _todayLabel(DateTime date) {
  const days = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  const months = [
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
  return '${days[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'D';
  if (parts.length == 1) {
    return parts.first.characters.first.toUpperCase();
  }
  return '${parts.first.characters.first}${parts[1].characters.first}'
      .toUpperCase();
}

String _expiryLabel(int days) {
  return switch (days) {
    0 => 'Le jour même',
    1 => '1 jour avant',
    _ => '$days jours avant',
  };
}

String _slotLabel(IntakeSlot slot) {
  return switch (slot) {
    IntakeSlot.matin => 'Matin',
    IntakeSlot.midi => 'Midi',
    IntakeSlot.soir => 'Soir',
    IntakeSlot.autre => 'Autre',
  };
}

IconData _slotIcon(IntakeSlot slot) {
  return switch (slot) {
    IntakeSlot.matin => Icons.wb_twilight,
    IntakeSlot.midi => Icons.light_mode_outlined,
    IntakeSlot.soir => Icons.nights_stay_outlined,
    IntakeSlot.autre => Icons.schedule,
  };
}

String _messageFor(Object error) {
  if (error is SyncFailure) return error.message;
  if (error is AuthFailure) return error.message;
  final text = error.toString();
  if (text.contains('permission-denied')) {
    return 'Action refusée par les règles de sécurité du foyer.';
  }
  if (text.contains('network')) {
    return 'Réseau indisponible. Vos modifications seront synchronisées plus '
        'tard.';
  }
  return 'Une erreur est survenue : $text';
}
