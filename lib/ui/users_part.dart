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
        body: const _EmptyState(
          icon: Icons.lock_outline,
          title: 'Accès réservé',
          message: 'Seul l’administrateur du foyer peut gérer les utilisateurs.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Utilisateurs')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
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
                    profile.joinCode.isEmpty ? '—' : profile.joinCode,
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
                    onPressed: () => _copyJoinCode(profile.joinCode),
                    icon: const Icon(Icons.copy_all_outlined),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Comptes et droits (${members.length})'),
          const SizedBox(height: 8),
          Card(
            child: members.isEmpty
                ? const ListTile(
                    leading: Icon(Icons.group_outlined),
                    title: Text('Aucun membre synchronisé'),
                    subtitle: Text(
                      'Les membres apparaissent après leur connexion au foyer.',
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
          const SizedBox(height: 8),
          Text(
            linked.isEmpty
                ? 'Chaque nouveau compte peut être choisi directement lors de '
                    'l’ajout d’un rappel ou d’un rendez-vous.'
                : '${linked.length} compte(s) déjà présent(s) dans le pilulier. '
                    'Les autres peuvent être choisis lors de l’ajout d’un '
                    'rappel ou d’un rendez-vous.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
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
          content: Text('${member.displayName} est maintenant ${role.labelFr}.'),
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

  void _copyJoinCode(String code) {
    if (code.isEmpty) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code du foyer copié.')),
    );
  }
}
