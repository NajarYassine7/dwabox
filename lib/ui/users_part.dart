part of '../main.dart';

// ---------------------------------------------------------------------------
// User management (administrators only)
// ---------------------------------------------------------------------------

class _UsersPage extends ConsumerStatefulWidget {
  const _UsersPage();

  @override
  ConsumerState<_UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<_UsersPage> {
  var _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(currentProfileProvider);
    final members = ref.watch(householdMembersProvider).asData?.value ??
        const <HouseholdMember>[];
    final pillboxProfiles =
        ref.watch(membersProvider).asData?.value ?? const <FamilyMember>[];
    final linked = {
      for (final member in pillboxProfiles)
        if (member.accountUid != null) member.accountUid!,
    };

    if (profile == null || !profile.canManageHousehold) {
      return Scaffold(
        appBar: AppBar(title: const Text('Utilisateurs')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.sm,
            DwaSpacing.screen,
            DwaSpacing.xxxl,
          ),
          children: const [
            _EmptyState(
              icon: Icons.lock_outline,
              title: 'Accès réservé',
              message:
                  'Seul l’administrateur du foyer peut gérer les utilisateurs.',
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Utilisateurs')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          DwaSpacing.screen,
          DwaSpacing.sm,
          DwaSpacing.screen,
          DwaSpacing.xxxl,
        ),
        children: [
          Text(
            'Invitez votre famille à partager l’armoire et le pilulier, puis '
            'choisissez ce que chacun peut faire.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: DwaColors.inkMuted,
            ),
          ),
          const SizedBox(height: DwaSpacing.lg),
          _SettingsSection(
            title: 'Foyer',
            child: _HouseholdCard(profile: profile, members: members),
          ),
          _SettingsSection(
            title: 'Rôles et droits',
            child: const _RoleLegendCard(),
          ),
          _SettingsSection(
            title: 'Comptes (${members.length})',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DwaCard(
                  padding: EdgeInsets.zero,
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
                const SizedBox(height: DwaSpacing.xs),
                Text(
                  linked.isEmpty
                      ? 'Chaque nouveau compte peut être choisi directement '
                          'lors de l’ajout d’un rappel ou d’un rendez-vous.'
                      : '${linked.length} compte(s) déjà présent(s) dans le '
                          'pilulier. Les autres peuvent être choisis lors de '
                          'l’ajout d’un rappel ou d’un rendez-vous.',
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

  Future<void> _changeRole(HouseholdMember member, UserRole role) async {
    final profile = ref.read(currentProfileProvider);
    if (profile == null) return;
    final isSelf = member.uid == profile.uid;
    if (isSelf && role != UserRole.admin) {
      final confirmed = await showDwaConfirmDialog(
        context,
        title: 'Changer votre propre rôle ?',
        message: 'Vous perdrez l’accès à la gestion du foyer, des médicaments '
            'et des droits. Un autre administrateur devra vous les rendre.',
        confirmLabel: 'Changer mon rôle',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider)?.updateMemberRole(
            householdId: profile.householdId,
            memberUid: member.uid,
            role: role,
          );
      ref.invalidate(authStateProvider);
      if (!mounted) return;
      showDwaSnack(
        context,
        '${member.displayName} est maintenant ${role.labelFr}.',
      );
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _RoleLegendCard extends StatelessWidget {
  const _RoleLegendCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < UserRole.values.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              leading: Icon(
                switch (UserRole.values[i]) {
                  UserRole.admin => Icons.admin_panel_settings_outlined,
                  UserRole.member => Icons.person_outline,
                  UserRole.viewer => Icons.visibility_outlined,
                },
                color: UserRole.values[i].isAdmin
                    ? DwaColors.onPrimarySoft
                    : DwaColors.inkMuted,
              ),
              title: Text(UserRole.values[i].labelFr),
              subtitle: Text(UserRole.values[i].descriptionFr),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DwaSpacing.md,
              DwaSpacing.xs,
              DwaSpacing.md,
              DwaSpacing.sm,
            ),
            child: Text(
              'Les droits sont contrôlés par les règles de sécurité du foyer : '
              'les actions non autorisées restent refusées même hors de cette '
              'application.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkFaint,
              ),
            ),
          ),
        ],
      ),
    );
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
    // ListTile trailing widgets cannot host a wide role badge plus a menu at
    // large text scales. A custom row lets the badge wrap below the identity
    // details while keeping the menu button and its 48px target reachable.
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DwaSpacing.md,
        vertical: DwaSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: DwaColors.primarySoft,
            child: Text(
              _initials(member.displayName),
              style: theme.textTheme.labelLarge?.copyWith(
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
                  isSelf ? '${member.displayName} (vous)' : member.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
                if (member.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    member.email,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 2),
                  Text(
                    member.role.descriptionFr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ],
                if (member.joinedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Membre depuis le ${_fmtDate(member.joinedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkFaint,
                    ),
                  ),
                ],
                const SizedBox(height: DwaSpacing.xs),
                Wrap(
                  spacing: DwaSpacing.xs,
                  runSpacing: DwaSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _RoleBadge(role: member.role),
                    PopupMenuButton<UserRole>(
                      enabled: enabled,
                      tooltip: 'Modifier les droits',
                      initialValue: member.role,
                      onSelected: onRoleChanged,
                      icon: const Icon(Icons.more_vert),
                      itemBuilder: (context) => [
                        for (final role in UserRole.values)
                          PopupMenuItem<UserRole>(
                            value: role,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(role.labelFr),
                                      Text(
                                        role.descriptionFr,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: DwaColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (role == member.role)
                                  const Padding(
                                    padding: EdgeInsets.only(
                                      left: DwaSpacing.xs,
                                    ),
                                    child: Icon(
                                      Icons.check,
                                      size: 18,
                                      color: DwaColors.primary,
                                    ),
                                  ),
                              ],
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
