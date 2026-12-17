import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/clock/clock.dart';
import 'core/legal.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/dwa_tokens.dart';
import 'features/auth/domain/auth_models.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/inventory/domain/expiry.dart';
import 'features/inventory/domain/inventory_models.dart';
import 'features/inventory/domain/stock_alerts.dart';
import 'features/pharmacies/domain/guard_marks.dart';
import 'features/pharmacies/domain/pharmacy_models.dart';
import 'features/pillbox/domain/pillbox_models.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/sync/data/cloud_sync_service.dart';
import 'firebase_options.dart';
import 'ui/components/dwa_components.dart';
import 'ui/components/dwa_illustrations.dart';

part 'ui/alerts_part.dart';
part 'ui/appointments_part.dart';
part 'ui/history_part.dart';
part 'ui/inventory_part.dart';
part 'ui/media_part.dart';
part 'ui/pillbox_part.dart';
part 'ui/pharmacies_part.dart';
part 'ui/schedule_part.dart';
part 'ui/settings_part.dart';
part 'ui/users_part.dart';

/// Horizontal page margin: phone gutters below 1024 px, then a centred
/// 1040 px content column on tablet and desktop widths.
double _pageGutter(double width) {
  if (width >= 1120) return (width - 1040) / 2;
  return DwaSpacing.screen;
}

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
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DwaBrandMark(size: 56),
            const SizedBox(height: DwaSpacing.md),
            Text('DwaBox', style: theme.textTheme.headlineSmall),
            const SizedBox(height: DwaSpacing.xxs),
            Text(
              'Votre pharmacie familiale',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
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
      body: DwaErrorState(
        title: 'Données locales inaccessibles',
        message: 'Impossible d’ouvrir les données locales de DwaBox.',
        detail: '$error',
        onRetry: () => ref.invalidate(appSettingsProvider),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(DwaSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: DwaBrandMark(size: 48, radius: 16)),
                  const SizedBox(height: DwaSpacing.lg),
                  DwaCard(
                    padding: const EdgeInsets.all(DwaSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.warningSurface,
                                borderRadius: BorderRadius.circular(
                                  DwaRadius.md,
                                ),
                              ),
                              child: const Icon(
                                Icons.cloud_off_outlined,
                                size: 20,
                                color: AppColors.warning,
                              ),
                            ),
                            const SizedBox(width: DwaSpacing.sm),
                            Expanded(
                              child: Text(
                                'Connexion au foyer impossible',
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: DwaSpacing.sm),
                        Text('$error', style: theme.textTheme.bodyMedium),
                        const SizedBox(height: DwaSpacing.xs),
                        Text(
                          'Votre armoire locale reste disponible sur cet '
                          'appareil. Vérifiez votre connexion, puis réessayez.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: DwaColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: DwaSpacing.lg),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => ref.invalidate(authStateProvider),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Réessayer'),
                          ),
                        ),
                        const SizedBox(height: DwaSpacing.xxs),
                        TextButton.icon(
                          onPressed: () async {
                            await ref.read(authRepositoryProvider)?.signOut();
                            ref.invalidate(authStateProvider);
                          },
                          icon: const Icon(Icons.logout, size: 18),
                          label: const Text('Se déconnecter'),
                        ),
                      ],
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
      body: DwaPaperCanvas(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: const DwaIllustrationPlate(
                          kind: DwaIllustrationKind.welcome,
                          caption: 'PL. I · PHARMACIE FAMILIALE',
                          height: 148,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Center(
                      child: DwaEditorialStamp(label: 'Journal pharmaceutique'),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'DwaBox',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: 38,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'L’armoire à pharmacie de la famille, le pilulier et les '
                      'pharmacies de garde, réunis au même endroit.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: DwaColors.inkMuted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const _WelcomeFeature(
                      index: '01',
                      glyph: DwaGlyph.inventory,
                      title: 'Inventaire partagé',
                      text:
                          'Suivez les quantités et les dates de péremption de '
                          'chaque médicament.',
                    ),
                    const _WelcomeFeature(
                      index: '02',
                      glyph: DwaGlyph.pillbox,
                      title: 'Pilulier familial',
                      text:
                          'Organisez les prises de chaque membre et cochez-les '
                          'en un geste.',
                    ),
                    const _WelcomeFeature(
                      index: '03',
                      glyph: DwaGlyph.pharmacy,
                      title: 'Pharmacies de garde',
                      text:
                          'Retrouvez les pharmacies enregistrées, même sans '
                          'connexion.',
                    ),
                    const SizedBox(height: 6),
                    const DwaPharmaRule(),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warningSurface,
                        borderRadius: BorderRadius.circular(DwaRadius.lg),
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
                            size: 21,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              medicalDisclaimer,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF7C4A03),
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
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
                        color: DwaColors.inkMuted,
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
    required this.index,
    required this.glyph,
    required this.title,
    required this.text,
  });

  final String index;
  final DwaGlyph glyph;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: DwaColors.surface,
              borderRadius: BorderRadius.circular(DwaRadius.md),
              border: Border.all(color: DwaColors.border),
            ),
            alignment: Alignment.center,
            child: DwaGlyphIcon(
              glyph: glyph,
              size: 22,
              color: DwaColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DwaFolioMark(number: index),
                const SizedBox(height: 5),
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: DwaColors.inkMuted,
                    height: 1.45,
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

class _DwaBoxShellState extends ConsumerState<DwaBoxShell>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late final AnimationController _tabController;
  late final CurvedAnimation _tabCurve;
  late final Animation<Offset> _tabSlide;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: DwaMotion.medium,
      value: 1,
    );
    _tabCurve = CurvedAnimation(
      parent: _tabController,
      curve: DwaMotion.curve,
    );
    _tabSlide = Tween<Offset>(
      begin: const Offset(0, 0.012),
      end: Offset.zero,
    ).animate(_tabCurve);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showDailyAlertsIfNeeded(context, ref);
    });
  }

  @override
  void dispose() {
    _tabCurve.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    if (DwaMotion.resolve(context, DwaMotion.medium) == Duration.zero) {
      _tabController.value = 1;
    } else {
      _tabController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = ref.watch(isAdminProvider);
    final sync = ref.watch(initialSyncProvider);
    final cloud = ref.watch(cloudSyncProvider);
    // Keep household accounts loaded so they can be picked in reminders.
    ref.watch(householdMembersProvider);

    final tabs = <Widget>[
      _DashboardView(
        onNavigate: _selectTab,
        onAddMedicine: isAdmin ? () => _openMedicineDialog(context) : null,
        onAddSchedule: isAdmin ? () => _openAddSchedule(context) : null,
      ),
      const _InventoryView(),
      _PillboxView(
        onAddSchedule: isAdmin ? () => _openAddSchedule(context) : null,
      ),
      const _PharmaciesView(),
      const _AppointmentsView(),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: DwaSpacing.screen,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DwaBrandMark(size: 28),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'DwaBox',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: DwaFonts.display,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                      height: 1.1,
                    ),
                  ),
                  if (profile != null)
                    Text(
                      profile.householdName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _SyncStatusButton(
            sync: sync,
            enabled: cloud != null,
            onPressed: _syncNow,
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
      body: DwaPaperCanvas(
        child: FadeTransition(
          opacity: _tabCurve,
          child: SlideTransition(
            position: _tabSlide,
            child: IndexedStack(index: _currentIndex, children: tabs),
          ),
        ),
      ),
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
        4 when isAdmin => FloatingActionButton.extended(
          onPressed: () => _openAddAppointment(context),
          icon: const Icon(Icons.event_outlined),
          label: const Text('Rendez-vous'),
        ),
        _ => null,
      },
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: DwaColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: DwaGlyphIcon(glyph: DwaGlyph.home),
              selectedIcon: DwaGlyphIcon(glyph: DwaGlyph.home, filled: true),
              label: 'Accueil',
            ),
            NavigationDestination(
              icon: DwaGlyphIcon(glyph: DwaGlyph.inventory),
              selectedIcon: DwaGlyphIcon(
                glyph: DwaGlyph.inventory,
                filled: true,
              ),
              label: 'Inventaire',
            ),
            NavigationDestination(
              icon: DwaGlyphIcon(glyph: DwaGlyph.pillbox),
              selectedIcon: DwaGlyphIcon(glyph: DwaGlyph.pillbox, filled: true),
              label: 'Pilulier',
            ),
            NavigationDestination(
              icon: DwaGlyphIcon(glyph: DwaGlyph.pharmacy),
              selectedIcon: DwaGlyphIcon(
                glyph: DwaGlyph.pharmacy,
                filled: true,
              ),
              label: 'Pharmacies',
            ),
            NavigationDestination(
              icon: DwaGlyphIcon(glyph: DwaGlyph.agenda),
              selectedIcon: DwaGlyphIcon(glyph: DwaGlyph.agenda, filled: true),
              label: 'Agenda',
            ),
          ],
        ),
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
        showDwaSnack(context, 'Foyer synchronisé.');
        ref.invalidate(initialSyncProvider);
      }
    } catch (error) {
      _snack(_messageFor(error));
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    showDwaSnack(context, message);
  }

  Future<void> _openMedicineDialog(BuildContext context, {Medicine? medicine}) {
    return _openMedicineEditor(context, medicine: medicine);
  }

  Future<List<_PersonChoice>> _peopleOrAsk(BuildContext context) async {
    var people = _personChoices(ref);
    if (people.isEmpty) {
      await _openAddMember(context);
      people = _personChoices(ref);
    }
    return people;
  }

  Future<void> _openAddSchedule(BuildContext context) async {
    final people = await _peopleOrAsk(context);
    if (!context.mounted) return;
    final medicines = ref.read(medicinesProvider).asData?.value ?? const [];
    if (medicines.isEmpty || people.isEmpty) {
      _snack('Ajoutez un membre et un médicament avant un rappel.');
      return;
    }

    await _openScheduleEditor(
      context,
      ref,
      people: people,
      medicines: medicines,
    );
  }

  Future<void> _openAddAppointment(BuildContext context) async {
    final people = await _peopleOrAsk(context);
    if (!context.mounted) return;
    if (people.isEmpty) {
      _snack('Ajoutez un membre avant un rendez-vous.');
      return;
    }
    await _openAppointmentEditor(context, ref, people: people);
  }

  Future<void> _openAddMember(BuildContext context) async {
    final name = await showDwaDialog<String>(
      context: context,
      builder: (_) => DwaTextInputDialog(
        title: 'Ajouter un membre',
        label: 'Nom du membre de la famille',
        confirmLabel: 'Ajouter',
        prefixIcon: Icons.person_outline,
        textCapitalization: TextCapitalization.words,
        validator: (value) =>
            value.trim().isEmpty ? 'Indiquez le nom du membre.' : null,
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await ref.read(pillboxRepositoryProvider).addMember(name);
    } catch (error) {
      if (!context.mounted) return;
      showDwaSnack(context, _messageFor(error));
    }
  }
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

/// Compact sync indicator. It only claims success once an initial sync has
/// actually completed for a signed-in household.
class _SyncStatusButton extends StatelessWidget {
  const _SyncStatusButton({
    required this.sync,
    required this.enabled,
    required this.onPressed,
  });

  final AsyncValue<void> sync;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return const SizedBox.shrink();
    if (sync.isLoading) {
      return const Tooltip(
        message: 'Synchronisation en cours',
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (sync.hasError) {
      return IconButton(
        tooltip: 'Synchronisation incomplète — réessayer',
        onPressed: onPressed,
        icon: const Icon(Icons.cloud_off_outlined, color: AppColors.warning),
      );
    }
    if (sync.hasValue) {
      return IconButton(
        tooltip: 'Foyer synchronisé — synchroniser à nouveau',
        onPressed: onPressed,
        icon: const Icon(Icons.cloud_done_outlined, color: AppColors.success),
      );
    }
    return const SizedBox.shrink();
  }
}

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
    final medicinesAsync = ref.watch(medicinesProvider);
    final occurrencesAsync = ref.watch(todayOccurrencesProvider);
    final stats = ref.watch(inventoryStatsProvider);
    final calculator = ref.watch(expiryCalculatorProvider);
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider).now();

    final stillLoading =
        (medicinesAsync.isLoading && !medicinesAsync.hasValue) ||
        (occurrencesAsync.isLoading && !occurrencesAsync.hasValue);
    if (stillLoading) return const _DashboardSkeleton();

    final error = medicinesAsync.error ?? occurrencesAsync.error;
    if (error != null) {
      return DwaErrorState(
        title: 'Impossible d’afficher votre foyer',
        message: 'Les données locales n’ont pas pu être lues.',
        detail: _messageFor(error),
        onRetry: () {
          ref.invalidate(medicinesProvider);
          ref.invalidate(todayOccurrencesProvider);
          ref.invalidate(inventoryRepositoryProvider);
          ref.invalidate(pillboxRepositoryProvider);
        },
      );
    }

    final medicines = medicinesAsync.asData?.value ?? const <Medicine>[];
    final occurrences = [
      ...occurrencesAsync.asData?.value ?? const <DoseOccurrence>[],
    ]..sort((a, b) => a.timeMinutes.compareTo(b.timeMinutes));
    final taken = occurrences.where((item) => item.isTaken).length;
    final progress = occurrences.isEmpty ? 0.0 : taken / occurrences.length;
    final alerts = buildStockAlerts(medicines, calculator, today);
    final watchlist = alerts.take(4).toList();
    DoseOccurrence? nextDose;
    for (final occurrence in occurrences) {
      if (!occurrence.isTaken) {
        nextDose = occurrence;
        break;
      }
    }
    final canManage = profile?.canManageHousehold ?? false;

    void openInventory(ExpiryStatus? status) {
      final notifier = ref.read(inventoryFilterProvider.notifier);
      if (status == null) {
        notifier.clear();
      } else {
        notifier.setStatus(status);
      }
      onNavigate(1);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = _pageGutter(constraints.maxWidth);
        return ListView(
          padding: EdgeInsets.fromLTRB(gutter, DwaSpacing.xs, gutter, 96),
          children: [
            DwaPageHeader(
              overline: 'Aujourd’hui · ${_todayLabel(today)}',
              title: 'Bonjour ${profile?.displayName ?? ''}'.trim(),
              trailing: profile == null ? null : _RoleBadge(role: profile.role),
            ),
            const SizedBox(height: DwaSpacing.md),
            _TodayProgressCard(
              taken: taken,
              total: occurrences.length,
              progress: progress,
              nextDose: nextDose,
              nowMinutes: now.hour * 60 + now.minute,
              onOpenPillbox: () => onNavigate(2),
            ),
            if (medicines.isEmpty && canManage) ...[
              const SizedBox(height: DwaSpacing.md),
              DwaEmptyState(
                illustration: DwaIllustrationKind.medicineCabinet,
                plateCaption: 'PL. I · L’ARMOIRE À PHARMACIE',
                title: 'Votre inventaire est vide',
                message:
                    'Ajoutez un premier médicament pour suivre les quantités '
                    'et les dates de péremption.',
                actionLabel: 'Ajouter un médicament',
                onAction: onAddMedicine,
              ),
            ],
            const SizedBox(height: DwaSpacing.xl),
            _InventorySummaryCard(
              stats: stats,
              onOpenAll: () => openInventory(null),
              onOpenExpiringSoon: () =>
                  openInventory(ExpiryStatus.expiringSoon),
              onOpenExpired: () => openInventory(ExpiryStatus.expired),
              onOpenLowStock: () => openInventory(null),
            ),
            const SizedBox(height: DwaSpacing.xl),
            DwaSectionHeader(
              title: 'Alertes',
              count: alerts.length,
              actionLabel: watchlist.isNotEmpty ? 'Tout voir' : null,
              onAction: watchlist.isEmpty ? null : () => openInventory(null),
            ),
            const SizedBox(height: DwaSpacing.sm - 2),
            if (watchlist.isEmpty)
              DwaCard(
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: DwaColors.successSoft,
                        borderRadius: BorderRadius.circular(DwaRadius.md),
                        border: Border.all(
                          color: DwaColors.success.withValues(alpha: 0.18),
                        ),
                      ),
                      child: const DwaGlyphIcon(
                        glyph: DwaGlyph.check,
                        size: 20,
                        color: DwaColors.success,
                        filled: true,
                      ),
                    ),
                    const SizedBox(width: DwaSpacing.sm),
                    Expanded(
                      child: Text(
                        'Aucune alerte de péremption ou de stock.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              DwaCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < watchlist.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _AlertTile(
                        alert: watchlist[i],
                        onTap: () => openInventory(switch (watchlist[i].kind) {
                          StockAlertKind.expired => ExpiryStatus.expired,
                          StockAlertKind.expiringSoon =>
                            ExpiryStatus.expiringSoon,
                          StockAlertKind.outOfStock => null,
                          StockAlertKind.lowStock => null,
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            _NextAppointmentCard(onOpen: () => onNavigate(4)),
            if (canManage) ...[
              const SizedBox(height: DwaSpacing.xl),
              const DwaSectionHeader(title: 'Actions rapides'),
              const SizedBox(height: DwaSpacing.sm - 2),
              Wrap(
                spacing: DwaSpacing.sm,
                runSpacing: DwaSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: onAddMedicine,
                    icon: const DwaGlyphIcon(
                      glyph: DwaGlyph.inventory,
                      size: 18,
                      color: DwaColors.primary,
                    ),
                    label: const Text('Médicament'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onAddSchedule,
                    icon: const Icon(Icons.alarm_add, size: 18),
                    label: const Text('Rappel'),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Pine hero card summarising today's doses and the next dose to take.
class _TodayProgressCard extends StatelessWidget {
  const _TodayProgressCard({
    required this.taken,
    required this.total,
    required this.progress,
    required this.nextDose,
    required this.nowMinutes,
    required this.onOpenPillbox,
  });

  final int taken;
  final int total;
  final double progress;
  final DoseOccurrence? nextDose;
  final int nowMinutes;
  final VoidCallback onOpenPillbox;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const cream = DwaColors.onPrimary;
    final remaining = total - taken;
    final summary = total == 0
        ? 'Aucune prise programmée pour aujourd’hui.'
        : progress >= 1
        ? 'Toutes les prises du jour sont enregistrées.'
        : remaining == 1
        ? 'Il reste 1 prise à enregistrer aujourd’hui.'
        : 'Il reste $remaining prises à enregistrer aujourd’hui.';
    return ClipRRect(
      borderRadius: BorderRadius.circular(DwaRadius.lg),
      child: Container(
        color: DwaColors.primary,
        child: Stack(
          children: [
            Positioned(
              right: -22,
              bottom: -16,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.14,
                  child: DwaIllustration(
                    kind: DwaIllustrationKind.medication,
                    width: 190,
                    height: 150,
                    color: cream,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DwaSpacing.lg,
                DwaSpacing.lg,
                DwaSpacing.lg,
                DwaSpacing.xs,
              ),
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
                              children: [
                                Container(
                                  width: 15,
                                  height: 1.4,
                                  color: DwaColors.apricot,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    'FEUILLE DU JOUR',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: DwaColors.apricot,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Prises du jour',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: cream,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      DwaDoseSeal(
                        progress: total == 0 ? 0 : progress,
                        centerText: '$taken/$total',
                        caption: 'prises',
                        size: 80,
                        onDark: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DwaCapsuleProgress(
                    progress: total == 0 ? 0 : progress,
                    height: 8,
                    color: DwaColors.apricot,
                    trackColor: cream.withValues(alpha: 0.16),
                    borderColor: cream.withValues(alpha: 0.32),
                    onDark: true,
                  ),
                  const SizedBox(height: DwaSpacing.sm),
                  Text(
                    summary,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cream.withValues(alpha: 0.84),
                      height: 1.45,
                    ),
                  ),
                  if (nextDose != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DwaSpacing.sm,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: cream.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(DwaRadius.md),
                        border: Border.all(
                          color: cream.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: DwaGlyphIcon(
                              glyph: DwaGlyph.reminder,
                              size: 18,
                              color: DwaColors.apricot,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${nextDose!.timeMinutes < nowMinutes ? 'À prendre' : 'Prochaine prise'} · '
                                  '${nextDose!.timeLabel}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: DwaColors.apricot,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${nextDose!.medicine.name} · ${nextDose!.member.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cream,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: DwaSpacing.xs),
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: cream.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onOpenPillbox,
                      style: TextButton.styleFrom(foregroundColor: cream),
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Ouvrir le pilulier'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact inventory metrics. Each metric opens the inventory screen with the
/// matching existing filter where one exists.
class _InventorySummaryCard extends StatelessWidget {
  const _InventorySummaryCard({
    required this.stats,
    required this.onOpenAll,
    required this.onOpenExpiringSoon,
    required this.onOpenExpired,
    required this.onOpenLowStock,
  });

  final InventoryStats stats;
  final VoidCallback onOpenAll;
  final VoidCallback onOpenExpiringSoon;
  final VoidCallback onOpenExpired;
  final VoidCallback onOpenLowStock;

  @override
  Widget build(BuildContext context) {
    return DwaCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DwaSpacing.md,
              DwaSpacing.xs,
              DwaSpacing.xs,
              DwaSpacing.xs,
            ),
            child: DwaCardHeader(
              title: 'Stock & péremption',
              trailing: TextButton(
                onPressed: onOpenAll,
                child: const Text('Tout voir'),
              ),
            ),
          ),
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: _InventoryMetric(
                  label: 'Médicaments',
                  value: stats.total,
                  tone: DwaColors.ink,
                  onTap: onOpenAll,
                ),
              ),
              const _MetricDivider(),
              Expanded(
                child: _InventoryMetric(
                  label: 'Expire bientôt',
                  value: stats.expiringSoon,
                  tone: AppColors.warning,
                  onTap: onOpenExpiringSoon,
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: _InventoryMetric(
                  label: 'Périmés',
                  value: stats.expired,
                  tone: AppColors.danger,
                  onTap: onOpenExpired,
                ),
              ),
              const _MetricDivider(),
              Expanded(
                child: _InventoryMetric(
                  label: 'Stock faible',
                  value: stats.lowStock + stats.outOfStock,
                  tone: AppColors.neutral,
                  onTap: onOpenLowStock,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InventoryMetric extends StatelessWidget {
  const _InventoryMetric({
    required this.label,
    required this.value,
    required this.tone,
    required this.onTap,
  });

  final String label;
  final int value;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$label : $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.md,
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$value',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: value == 0 ? DwaColors.inkMuted : tone,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: DwaColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 40, color: DwaColors.border);
  }
}

/// Layout-matched skeleton so the dashboard never shows invented zeros while
/// the local streams are loading.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.screen,
        DwaSpacing.xs,
        DwaSpacing.screen,
        96,
      ),
      children: const [
        DwaSkeletonBlock(width: 160, height: 10),
        SizedBox(height: 10),
        DwaSkeletonBlock(width: 220, height: 26),
        SizedBox(height: DwaSpacing.lg),
        DwaSkeletonBlock(height: 168, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.xl),
        DwaSkeletonBlock(height: 172, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.xl),
        DwaSkeletonBlock(width: 100, height: 18),
        SizedBox(height: 10),
        DwaSkeletonBlock(height: 72, radius: DwaRadius.lg),
      ],
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    // A role is identity, not health status: keep it neutral and let the label
    // do the talking.
    final tone = switch (role) {
      UserRole.admin => DwaStatusTone.primary,
      UserRole.member => DwaStatusTone.neutral,
      UserRole.viewer => DwaStatusTone.neutral,
    };
    return DwaStatus(
      label: role.labelFr,
      tone: tone,
      icon: Icons.verified_user_outlined,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.neutralSurface,
        borderRadius: BorderRadius.circular(DwaRadius.md),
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
    this.illustration,
    this.plateCaption,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final DwaIllustrationKind? illustration;
  final String? plateCaption;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return DwaEmptyState(
      icon: illustration == null ? icon : null,
      illustration: illustration,
      plateCaption: plateCaption,
      title: title,
      message: message,
    );
  }
}

// ---------------------------------------------------------------------------
// Add schedule dialog
// ---------------------------------------------------------------------------

const _newCategoryValue = -1;
const _maxPharmaciesShown = 60;

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

({String label, Color color, Color surface, IconData icon, DwaStatusTone tone})
_visualFor(ExpiryStatus status) {
  return switch (status) {
    ExpiryStatus.valid => (
      label: 'Valide',
      color: AppColors.success,
      surface: AppColors.successSurface,
      icon: Icons.check_circle_outline,
      tone: DwaStatusTone.success,
    ),
    ExpiryStatus.expiringSoon => (
      label: 'Bientôt',
      color: AppColors.warning,
      surface: AppColors.warningSurface,
      icon: Icons.warning_amber,
      tone: DwaStatusTone.warning,
    ),
    ExpiryStatus.expired => (
      label: 'Périmé',
      color: AppColors.danger,
      surface: AppColors.dangerSurface,
      icon: Icons.error_outline,
      tone: DwaStatusTone.danger,
    ),
    ExpiryStatus.noExpiry => (
      label: 'Sans date',
      color: AppColors.neutral,
      surface: AppColors.neutralSurface,
      icon: Icons.calendar_today_outlined,
      tone: DwaStatusTone.neutral,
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

/// Copies a household invitation code and confirms it with a snackbar.
void _copyHouseholdCode(BuildContext context, String code) {
  if (code.isEmpty) return;
  Clipboard.setData(ClipboardData(text: code));
  showDwaSnack(context, 'Code du foyer copié.');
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

DwaGlyph _slotGlyph(IntakeSlot slot) {
  return switch (slot) {
    IntakeSlot.matin => DwaGlyph.morning,
    IntakeSlot.midi => DwaGlyph.afternoon,
    IntakeSlot.soir => DwaGlyph.evening,
    IntakeSlot.autre => DwaGlyph.reminder,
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
