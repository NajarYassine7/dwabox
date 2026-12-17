part of '../main.dart';

// ---------------------------------------------------------------------------
// Settings: account and household, preferences, sync and legal notes.
//
// The screen mirrors the values stored in [AppSettings] exactly; it only
// reorganises them into labelled sections so families can scan them quickly.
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
    final settings = ref.watch(appSettingsProvider);
    final profile = ref.watch(currentProfileProvider);
    final firebaseAvailable = ref.watch(firebaseBootstrapProvider).available;
    final isAdmin = profile?.canManageHousehold ?? false;
    final members = ref.watch(householdMembersProvider).asData?.value ??
        const <HouseholdMember>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: settings.when(
        loading: () => const _SettingsSkeleton(),
        error: (error, _) => DwaErrorState(
          title: 'Réglages indisponibles',
          message: 'Impossible de charger les paramètres.',
          detail: _messageFor(error),
          onRetry: () => ref.invalidate(appSettingsProvider),
        ),
        data: (value) {
          final days = {7, 14, 30, 60, 90, value.expirySoonDays}.toList()
            ..sort();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              DwaSpacing.screen,
              DwaSpacing.sm,
              DwaSpacing.screen,
              DwaSpacing.xxxl,
            ),
            children: [
              if (profile != null) _ProfileSummaryCard(profile: profile),
              if (profile != null && firebaseAvailable) ...[
                const SizedBox(height: DwaSpacing.xl),
                _SettingsSection(
                  title: 'Foyer',
                  actionLabel: isAdmin ? 'Gérer' : null,
                  onAction: isAdmin
                      ? () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const _UsersPage(),
                            ),
                          )
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HouseholdCard(
                        profile: profile,
                        members: members,
                        showJoinCode: isAdmin,
                      ),
                      if (!isAdmin) ...[
                        const SizedBox(height: DwaSpacing.xs),
                        const _ReadOnlyBanner(
                          message: 'Seul l’administrateur du foyer peut '
                              'inviter des personnes et modifier les droits.',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: DwaSpacing.xl),
              _SettingsSection(
                title: 'Alertes',
                child: _PreferencesCard(
                  settings: value,
                  days: days,
                  isAdmin: isAdmin,
                  busy: _busy,
                  onChanged: (option) =>
                      _save(value.copyWith(expirySoonDays: option)),
                ),
              ),
              _SettingsSection(
                title: 'Synchronisation',
                child: _SyncCard(
                  firebaseAvailable: firebaseAvailable,
                  householdName: profile?.householdName ?? '',
                  busy: _busy,
                  onSync: _syncNow,
                ),
              ),
              _SettingsSection(
                title: 'Avertissement médical',
                child: const _MedicalDisclaimerCard(),
              ),
              const _SettingsSection(
                title: 'Annuaire',
                child: _PharmaciesInfoCard(),
              ),
              if (firebaseAvailable && profile != null)
                _SettingsSection(
                  title: 'Compte',
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _signOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('Se déconnecter'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: DwaSpacing.xs),
              Text(
                'DwaBox 1.0 • Données locales et synchronisation Firestore',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkFaint,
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
      if (!mounted) return;
      showDwaSnack(context, 'Réglage enregistré.');
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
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
      showDwaSnack(context, 'Foyer synchronisé.');
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDwaConfirmDialog(
      context,
      title: 'Se déconnecter ?',
      message: 'Vos données locales restent sur cet appareil. Vous pourrez '
          'vous reconnecter à tout moment.',
      confirmLabel: 'Se déconnecter',
      destructive: true,
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider)?.signOut();
      ref.invalidate(authStateProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Section wrapper: consistent title/action row and spacing between blocks.
class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DwaSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DwaSectionHeader(
            title: title,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
          const SizedBox(height: DwaSpacing.xs),
          child,
        ],
      ),
    );
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DwaColors.primarySoft,
              borderRadius: BorderRadius.circular(DwaRadius.lg),
            ),
            child: Text(
              _initials(profile.displayName),
              style: theme.textTheme.titleLarge?.copyWith(
                color: DwaColors.onPrimarySoft,
              ),
            ),
          ),
          const SizedBox(width: DwaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                if (profile.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    profile.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: DwaSpacing.xs),
                Wrap(
                  spacing: DwaSpacing.xs,
                  runSpacing: DwaSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _RoleBadge(role: profile.role),
                    if (profile.householdName.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.home_outlined,
                            size: 15,
                            color: DwaColors.inkMuted,
                          ),
                          const SizedBox(width: DwaSpacing.xxs),
                          Flexible(
                            child: Text(
                              profile.householdName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: DwaColors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Household identity and invitation code. Shared with the users screen.
class _HouseholdCard extends StatelessWidget {
  const _HouseholdCard({
    required this.profile,
    required this.members,
    this.showJoinCode = true,
  });

  final UserProfile profile;
  final List<HouseholdMember> members;
  final bool showJoinCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: Text(
              profile.householdName.isEmpty ? 'Foyer' : profile.householdName,
            ),
            subtitle: const Text('Espace partagé de la famille'),
          ),
          if (showJoinCode && profile.joinCode.isNotEmpty) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: Text(
                profile.joinCode,
                style: theme.textTheme.titleMedium?.copyWith(
                  letterSpacing: 3,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: const Text(
                'Code à partager pour rejoindre le foyer (rôle Lecteur '
                'par défaut).',
              ),
              trailing: IconButton(
                tooltip: 'Copier le code',
                onPressed: () =>
                    _copyHouseholdCode(context, profile.joinCode),
                icon: const Icon(Icons.copy_all_outlined),
              ),
            ),
          ],
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.group_outlined),
            title: Text(
              '${members.length} compte${members.length > 1 ? 's' : ''}',
            ),
            subtitle: const Text(
              'Administrateurs, membres et lecteurs rattachés au foyer.',
            ),
          ),
        ],
      ),
    );
  }
}

class _PreferencesCard extends StatelessWidget {
  const _PreferencesCard({
    required this.settings,
    required this.days,
    required this.isAdmin,
    required this.busy,
    required this.onChanged,
  });

  final AppSettings settings;
  final List<int> days;
  final bool isAdmin;
  final bool busy;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  borderRadius: BorderRadius.circular(DwaRadius.md),
                ),
                child: const Icon(
                  Icons.event_busy_outlined,
                  size: 20,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: DwaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alerte avant expiration',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAdmin
                          ? 'Les médicaments concernés passent en orange.'
                          : 'Seul l’administrateur peut modifier ce réglage.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: DwaSpacing.sm),
          DropdownButtonFormField<int>(
            key: ValueKey('expiry-${settings.expirySoonDays}'),
            initialValue: settings.expirySoonDays,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Délai d’alerte',
              prefixIcon: Icon(Icons.schedule_outlined),
            ),
            items: [
              for (final option in days)
                DropdownMenuItem<int>(
                  value: option,
                  child: Text(_expiryLabel(option)),
                ),
            ],
            onChanged: !isAdmin || busy
                ? null
                : (option) {
                    if (option == null || option == settings.expirySoonDays) {
                      return;
                    }
                    onChanged(option);
                  },
          ),
        ],
      ),
    );
  }
}

class _SyncCard extends StatelessWidget {
  const _SyncCard({
    required this.firebaseAvailable,
    required this.householdName,
    required this.busy,
    required this.onSync,
  });

  final bool firebaseAvailable;
  final String householdName;
  final bool busy;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: Icon(
              firebaseAvailable ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
              color: firebaseAvailable ? AppColors.success : AppColors.neutral,
            ),
            title: Text(
              firebaseAvailable ? 'Foyer synchronisé' : 'Mode local',
            ),
            subtitle: Text(
              firebaseAvailable
                  ? 'Vos données sont miroir dans Cloud Firestore pour le '
                      'foyer « $householdName ». Elles restent disponibles '
                      'hors ligne.'
                  : localDataNotice,
            ),
          ),
          if (firebaseAvailable) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(DwaSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Dernière synchronisation manuelle',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: DwaSpacing.xs),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.tonalIcon(
                      onPressed: busy ? null : onSync,
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text('Synchroniser'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MedicalDisclaimerCard extends StatelessWidget {
  const _MedicalDisclaimerCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DwaSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningSurface,
        borderRadius: BorderRadius.circular(DwaRadius.lg),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber, color: AppColors.warning),
          const SizedBox(width: DwaSpacing.sm),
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
    );
  }
}

class _PharmaciesInfoCard extends StatelessWidget {
  const _PharmaciesInfoCard();

  @override
  Widget build(BuildContext context) {
    return const DwaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: DwaGlyphIcon(
          glyph: DwaGlyph.pharmacy,
          size: 24,
          color: DwaColors.primary,
        ),
        title: Text('Pharmacies de garde'),
        subtitle: Text(
          'Annuaire issu d’OpenStreetMap. Les gardes du jour se vérifient sur '
          'les listes externes ou par téléphone.',
        ),
      ),
    );
  }
}

class _SettingsSkeleton extends StatelessWidget {
  const _SettingsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.screen,
        DwaSpacing.sm,
        DwaSpacing.screen,
        DwaSpacing.xxxl,
      ),
      children: const [
        DwaSkeletonBlock(height: 96, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.xl),
        DwaSkeletonBlock(width: 110, height: 14),
        SizedBox(height: DwaSpacing.xs),
        DwaSkeletonBlock(height: 88, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.xl),
        DwaSkeletonBlock(width: 90, height: 14),
        SizedBox(height: DwaSpacing.xs),
        DwaSkeletonBlock(height: 132, radius: DwaRadius.lg),
        SizedBox(height: DwaSpacing.xl),
        DwaSkeletonBlock(width: 140, height: 14),
        SizedBox(height: DwaSpacing.xs),
        DwaSkeletonBlock(height: 96, radius: DwaRadius.lg),
      ],
    );
  }
}
