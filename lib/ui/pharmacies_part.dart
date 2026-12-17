part of '../main.dart';

// ---------------------------------------------------------------------------
// Pharmacies: a location-oriented directory with today's on-call marks.
// ---------------------------------------------------------------------------

class _PharmaciesView extends ConsumerStatefulWidget {
  const _PharmaciesView();

  @override
  ConsumerState<_PharmaciesView> createState() => _PharmaciesViewState();
}

class _PharmaciesViewState extends ConsumerState<_PharmaciesView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(pharmacyFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setQuery(String value) {
    ref.read(pharmacyFilterProvider.notifier).setQuery(value);
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(pharmacyFilterProvider.notifier).setQuery('');
    setState(() {});
  }

  void _clearFilters() {
    _searchController.clear();
    final notifier = ref.read(pharmacyFilterProvider.notifier);
    notifier.setQuery('');
    notifier.setNeighborhood(null);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pharmacies = ref.watch(filteredPharmaciesProvider);
    final filter = ref.watch(pharmacyFilterProvider);
    final neighborhoods = ref.watch(neighborhoodsProvider);
    final today = ref.watch(todayProvider);
    final isAdmin = ref.watch(isAdminProvider);
    final marks = ref.watch(guardMarksProvider).asData?.value ?? const [];
    final activeMarks = {
      for (final mark in marks)
        if (mark.isActiveOn(today)) mark.key: mark,
    };
    final hasFilters =
        filter.query.trim().isNotEmpty || filter.neighborhood != null;

    return pharmacies.when(
      loading: () => const _PharmaciesSkeleton(),
      error: (error, _) => DwaErrorState(
        title: 'Pharmacies indisponibles',
        message: 'Impossible de charger l’annuaire des pharmacies.',
        detail: _messageFor(error),
        onRetry: () {
          ref.invalidate(pharmaciesProvider);
          ref.invalidate(pharmacyLastUpdatedProvider);
        },
      ),
      data: (unsorted) {
        // Pharmacies marked "de garde" today come first, then the directory.
        final ordered = [
          ...unsorted.where((p) => activeMarks.containsKey(pharmacyKey(p))),
          ...unsorted.where((p) => !activeMarks.containsKey(pharmacyKey(p))),
        ];
        // Keep the original display cap, applied to the already ordered list.
        final shown = ordered.take(_maxPharmaciesShown).toList();
        final onDuty = shown
            .where((p) => activeMarks.containsKey(pharmacyKey(p)))
            .toList();
        final ordinary = shown
            .where((p) => !activeMarks.containsKey(pharmacyKey(p)))
            .toList();
        final hidden = ordered.length - shown.length;

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 1040;
            final gutter = wide
                ? (constraints.maxWidth - 1000) / 2
                : DwaSpacing.screen;
            final contentWidth = constraints.maxWidth - gutter * 2;
            final columns = contentWidth >= 840 ? 2 : 1;
            const gap = DwaSpacing.sm;
            final cardWidth = columns == 1
                ? contentWidth
                : (contentWidth - gap) / 2;

            Widget grid(List<Pharmacy> items, {required bool onDuty}) {
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final pharmacy in items)
                    SizedBox(
                      key: ValueKey('pharmacy-card-${pharmacy.id}'),
                      width: cardWidth,
                      child: _PharmacyCard(
                        pharmacy: pharmacy,
                        onDuty: onDuty,
                        mark: activeMarks[pharmacyKey(pharmacy)],
                        isAdmin: isAdmin,
                        onEditGuard: () => _editGuard(pharmacy, marks, onDuty),
                      ),
                    ),
                ],
              );
            }

            return ListView(
              key: const Key('pharmacy-list'),
              padding: EdgeInsets.fromLTRB(gutter, DwaSpacing.xs, gutter, 96),
              children: [
                DwaPageHeader(
                  overline: 'Annuaire · ${shown.length} pharmacies',
                  title: 'Pharmacies',
                  subtitle:
                      'Pharmacies issues d’OpenStreetMap (© contributeurs '
                      'OpenStreetMap, licence ODbL). Les gardes changent chaque '
                      'jour : vérifiez-les avant de vous déplacer.',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const Key('pharmacy-import'),
                        tooltip: 'Importer un fichier JSON',
                        onPressed: _importJson,
                        icon: const Icon(Icons.upload_file_outlined),
                      ),
                      IconButton(
                        key: const Key('pharmacy-export'),
                        tooltip: 'Exporter en JSON',
                        onPressed: _exportJson,
                        icon: const Icon(Icons.download_outlined),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DwaSpacing.md),
                _GuardTodayCard(
                  marks: activeMarks.values.toList(),
                  isAdmin: isAdmin,
                ),
                const SizedBox(height: DwaSpacing.sm),
                const _OnCallSourcesCard(),
                const SizedBox(height: DwaSpacing.lg),
                TextField(
                  key: const Key('pharmacy-search'),
                  controller: _searchController,
                  onChanged: _setQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Nom, adresse ou quartier',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Effacer la recherche',
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: DwaSpacing.sm),
                _PharmacyCityFilter(
                  neighborhoods: neighborhoods,
                  selected: filter.neighborhood,
                  onSelected: (value) {
                    ref
                        .read(pharmacyFilterProvider.notifier)
                        .setNeighborhood(value);
                    setState(() {});
                  },
                ),
                const SizedBox(height: DwaSpacing.md),
                LayoutBuilder(
                  builder: (context, resultConstraints) {
                    final stacked =
                        hasFilters &&
                        (resultConstraints.maxWidth < 220 ||
                            MediaQuery.textScalerOf(context).scale(1) > 1.3);
                    final label = Text(
                      _resultLabel(ordered.length),
                      style: theme.textTheme.titleSmall,
                    );
                    final clear = hasFilters
                        ? TextButton(
                            onPressed: _clearFilters,
                            child: const Text('Réinitialiser'),
                          )
                        : null;
                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label,
                          if (clear != null)
                            Align(
                              alignment: Alignment.centerRight,
                              child: clear,
                            ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: label),
                        ?clear,
                      ],
                    );
                  },
                ),
                if (hidden > 0) ...[
                  const SizedBox(height: DwaSpacing.xxs),
                  Text(
                    'Affinez la recherche ou choisissez une ville pour voir '
                    'les autres pharmacies.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DwaColors.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: DwaSpacing.xs),
                if (shown.isEmpty)
                  DwaEmptyState(
                    illustration: hasFilters
                        ? DwaIllustrationKind.searchEmpty
                        : DwaIllustrationKind.pharmacy,
                    plateCaption: hasFilters
                        ? 'Pl. · Recherche'
                        : 'Pl. IV · Pharmacie',
                    title: hasFilters
                        ? 'Aucune pharmacie trouvée'
                        : 'Annuaire vide',
                    message: hasFilters
                        ? 'Modifiez la recherche ou choisissez une autre '
                              'ville.'
                        : 'Aucune pharmacie n’est encore chargée. Importez un '
                              'annuaire vérifié au format DwaBox.',
                    actionLabel: hasFilters
                        ? 'Effacer les filtres'
                        : 'Importer un annuaire',
                    onAction: hasFilters ? _clearFilters : _importJson,
                  )
                else ...[
                  if (onDuty.isNotEmpty) ...[
                    DwaSectionHeader(
                      key: const Key('pharmacy-on-duty-section'),
                      title: 'De garde aujourd’hui',
                      count: onDuty.length,
                    ),
                    const SizedBox(height: DwaSpacing.xs),
                    grid(onDuty, onDuty: true),
                    const SizedBox(height: DwaSpacing.lg),
                  ],
                  if (ordinary.isNotEmpty) ...[
                    DwaSectionHeader(
                      key: const Key('pharmacy-directory-section'),
                      title: onDuty.isEmpty
                          ? 'Annuaire'
                          : 'Toutes les pharmacies',
                      count: ordinary.length,
                    ),
                    const SizedBox(height: DwaSpacing.xs),
                    grid(ordinary, onDuty: false),
                  ],
                ],
              ],
            );
          },
        );
      },
    );
  }

  String _resultLabel(int count) {
    if (count == 0) return 'Aucun résultat';
    return count == 1 ? '1 pharmacie' : '$count pharmacies';
  }

  Future<void> _editGuard(
    Pharmacy pharmacy,
    List<GuardMark> marks,
    bool active,
  ) async {
    final today = ref.read(todayProvider);
    DateTime? from;
    DateTime? to;
    if (!active) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const DwaGlyphIcon(
                    glyph: DwaGlyph.pharmacy,
                    size: 24,
                    color: DwaColors.primary,
                  ),
                  title: Text('${pharmacy.name} est de garde…'),
                  subtitle: Text(pharmacy.neighborhood),
                ),
                const Divider(height: 1),
                for (final (value, icon, label) in const [
                  ('today', Icons.today_outlined, 'Aujourd’hui'),
                  (
                    'night',
                    Icons.nights_stay_outlined,
                    'Cette nuit (jusqu’à demain)',
                  ),
                  ('week', Icons.date_range_outlined, 'Pendant 7 jours'),
                  (
                    'custom',
                    Icons.edit_calendar_outlined,
                    'Choisir les dates…',
                  ),
                ])
                  ListTile(
                    leading: Icon(icon, color: DwaColors.inkMuted),
                    title: Text(label),
                    onTap: () => Navigator.pop(sheetContext, value),
                  ),
              ],
            ),
          ),
        ),
      );
      if (choice == null || !mounted) return;
      DateTime plus(int days) =>
          DateTime(today.year, today.month, today.day + days);
      switch (choice) {
        case 'today':
          (from, to) = (today, today);
        case 'night':
          (from, to) = (today, plus(1));
        case 'week':
          (from, to) = (today, plus(6));
        default:
          final range = await showDateRangePicker(
            context: context,
            firstDate: today,
            lastDate: plus(60),
          );
          if (range == null) return;
          (from, to) = (range.start, range.end);
      }
    }
    try {
      await saveGuardMarks(
        ref,
        updateGuardMarks(marks, pharmacy, today: today, from: from, to: to),
      );
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
    }
  }

  Future<void> _importJson() async {
    final jsonText = await showDwaDialog<String>(
      context: context,
      builder: (_) => const _ImportPharmaciesDialog(),
    );
    if (jsonText == null || !mounted) return;
    try {
      final count = await ref
          .read(pharmacyRepositoryProvider)
          .importFromJson(jsonText);
      if (mounted) {
        showDwaSnack(context, '$count pharmacie(s) importée(s).');
      }
    } catch (error) {
      if (mounted) {
        showDwaSnack(context, 'Import impossible : $error');
      }
    }
  }

  Future<void> _exportJson() async {
    try {
      final json = await ref.read(pharmacyRepositoryProvider).exportJson();
      if (!mounted) return;
      await showDwaDialog<void>(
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
    } catch (error) {
      if (!mounted) return;
      showDwaSnack(context, _messageFor(error));
    }
  }
}

/// JSON import prompt. The controller lives with the dialog state so it is
/// disposed only after the route's closing animation has finished.
class _ImportPharmaciesDialog extends StatefulWidget {
  const _ImportPharmaciesDialog();

  @override
  State<_ImportPharmaciesDialog> createState() =>
      _ImportPharmaciesDialogState();
}

class _ImportPharmaciesDialogState extends State<_ImportPharmaciesDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Importer des pharmacies'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Collez un JSON au format DwaBox. Les entrées importées '
              'remplacent l’annuaire actuel. N’utilisez jamais de données '
              'réelles non vérifiées.',
            ),
            const SizedBox(height: DwaSpacing.sm),
            TextField(
              controller: _controller,
              minLines: 5,
              maxLines: 8,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                hintText: '{"pharmacies": [...]}',
                alignLabelWithHint: true,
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
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Importer'),
        ),
      ],
    );
  }
}

/// "Toutes" plus one chip per city, in a horizontal strip.
class _PharmacyCityFilter extends StatelessWidget {
  const _PharmacyCityFilter({
    required this.neighborhoods,
    required this.selected,
    required this.onSelected,
  });

  final List<String> neighborhoods;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    if (neighborhoods.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('pharmacy-city-all'),
            label: const Text('Toutes les villes'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final neighborhood in neighborhoods)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                key: ValueKey('pharmacy-city-$neighborhood'),
                label: Text(neighborhood),
                selected: selected == neighborhood,
                onSelected: (_) => onSelected(neighborhood),
              ),
            ),
        ],
      ),
    );
  }
}

/// The household's on-call list for today, shown as a highlighted card.
class _GuardTodayCard extends StatelessWidget {
  const _GuardTodayCard({required this.marks, required this.isAdmin});

  final List<GuardMark> marks;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const cream = DwaColors.onPrimary;
    return DwaCard(
      color: DwaColors.primary,
      borderColor: DwaColors.primary,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            bottom: -16,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.13,
                child: DwaIllustration(
                  kind: DwaIllustrationKind.pharmacy,
                  width: 176,
                  height: 128,
                  color: cream,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cream.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(DwaRadius.md),
                      border: Border.all(color: cream.withValues(alpha: 0.22)),
                    ),
                    child: const DwaGlyphIcon(
                      glyph: DwaGlyph.pharmacy,
                      size: 21,
                      color: DwaColors.apricot,
                    ),
                  ),
                  const SizedBox(width: DwaSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'De garde aujourd’hui',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: cream,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          marks.isEmpty
                              ? (isAdmin
                                    ? 'Aucune pharmacie marquée. Vérifiez la garde, '
                                          'puis touchez « De garde » sur la pharmacie : '
                                          'tout le foyer la verra.'
                                    : 'Aucune pharmacie marquée par l’administrateur '
                                          'du foyer.')
                              : 'Ces pharmacies sont marquées par le foyer. '
                                    'Confirmez toujours la garde par téléphone.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cream.withValues(alpha: 0.84),
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (marks.isNotEmpty) ...[
                const SizedBox(height: DwaSpacing.sm),
                for (final mark in marks)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.check_circle_outline,
                            size: 16,
                            color: DwaColors.apricot,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${mark.name} — ${mark.city}, jusqu’au '
                            '${_fmtDate(mark.to)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cream,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// External directories used to confirm today's on-call pharmacies.
class _OnCallSourcesCard extends StatelessWidget {
  const _OnCallSourcesCard();

  static final _sources = <(String, Uri)>[
    (
      'med.ma — gardes 24h/24 par ville',
      Uri.parse('https://www.med.ma/pharmacie/garde-24-24'),
    ),
    (
      'Telecontact — pharmacies de garde',
      Uri.parse('https://www.telecontact.ma/services/pharmacies-de-garde.html'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DwaCard(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.md,
        DwaSpacing.sm,
        DwaSpacing.md,
        DwaSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DwaCardHeader(title: 'Vérifier les gardes du jour'),
          const SizedBox(height: 4),
          Text(
            'Listes publiées par des annuaires privés (pas de source '
            'officielle ouverte). Confirmez toujours par téléphone.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: DwaColors.inkMuted,
              height: 1.4,
            ),
          ),
          for (final (label, uri) in _sources)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.open_in_new, size: 18),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _openExternal(context, uri),
            ),
        ],
      ),
    );
  }
}

/// A pharmacy entry: identity, contact details and external actions.
class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({
    required this.pharmacy,
    required this.onDuty,
    required this.mark,
    required this.isAdmin,
    required this.onEditGuard,
  });

  final Pharmacy pharmacy;
  final bool onDuty;
  final GuardMark? mark;
  final bool isAdmin;
  final VoidCallback onEditGuard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhone = _hasPhone(pharmacy);
    return DwaCard(
      padding: EdgeInsets.zero,
      color: onDuty ? DwaColors.primarySoft : null,
      borderColor: onDuty ? DwaColors.primary : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: onDuty ? DwaColors.primary : DwaColors.borderStrong,
              width: 4,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.sm,
            DwaSpacing.xs,
          ),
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
                      color: onDuty ? DwaColors.primary : DwaColors.surface,
                      borderRadius: BorderRadius.circular(DwaRadius.md),
                      border: Border.all(
                        color: onDuty ? DwaColors.primary : DwaColors.border,
                      ),
                    ),
                    child: DwaGlyphIcon(
                      glyph: DwaGlyph.pharmacy,
                      size: 23,
                      color: onDuty ? DwaColors.onPrimary : DwaColors.primary,
                    ),
                  ),
                  const SizedBox(width: DwaSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pharmacy.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${pharmacy.neighborhood} · ${pharmacy.address}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: DwaColors.inkMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (onDuty ||
                  (mark != null) ||
                  pharmacy.guardPeriod.isNotEmpty ||
                  pharmacy.isSample ||
                  hasPhone) ...[
                const SizedBox(height: DwaSpacing.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (onDuty)
                      const DwaStatus(
                        label: 'De garde',
                        tone: DwaStatusTone.success,
                        icon: Icons.medical_services_outlined,
                      ),
                    if (mark != null)
                      DwaStatus(
                        label: 'Jusqu’au ${_fmtDate(mark!.to)}',
                        tone: DwaStatusTone.primary,
                        icon: Icons.event_available_outlined,
                      ),
                    if (pharmacy.guardPeriod.isNotEmpty)
                      DwaStatus(
                        label: pharmacy.guardPeriod,
                        tone: DwaStatusTone.neutral,
                        icon: Icons.info_outline,
                      ),
                    if (pharmacy.isSample)
                      const DwaStatus(
                        label: 'EXEMPLE',
                        tone: DwaStatusTone.neutral,
                        icon: Icons.info_outline,
                      ),
                    if (hasPhone)
                      DwaStatus(
                        label: pharmacy.phone,
                        tone: DwaStatusTone.neutral,
                        icon: Icons.phone_outlined,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: DwaSpacing.xs),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 4,
                runSpacing: 2,
                children: [
                  if (isAdmin)
                    TextButton.icon(
                      onPressed: onEditGuard,
                      icon: const DwaGlyphIcon(
                        glyph: DwaGlyph.pharmacy,
                        size: 18,
                      ),
                      label: Text(onDuty ? 'Retirer la garde' : 'De garde'),
                    ),
                  if (hasPhone && !pharmacy.isSample)
                    TextButton.icon(
                      onPressed: () =>
                          _openExternal(context, _telUri(pharmacy.phone)),
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('Appeler'),
                    ),
                  TextButton.icon(
                    onPressed: () =>
                        _openExternal(context, _osmSearchUri(pharmacy)),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Voir sur la carte'),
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

class _PharmaciesSkeleton extends StatelessWidget {
  const _PharmaciesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DwaSpacing.screen,
        DwaSpacing.xs,
        DwaSpacing.screen,
        96,
      ),
      children: [
        const DwaSkeletonBlock(width: 150, height: 12),
        const SizedBox(height: DwaSpacing.xs),
        const DwaSkeletonBlock(width: 190, height: 30),
        const SizedBox(height: DwaSpacing.xs),
        const DwaSkeletonBlock(height: 54),
        const SizedBox(height: DwaSpacing.md),
        const DwaSkeletonBlock(height: 132, radius: DwaRadius.lg),
        const SizedBox(height: DwaSpacing.sm),
        const DwaSkeletonBlock(height: 100, radius: DwaRadius.lg),
        const SizedBox(height: DwaSpacing.lg),
        const DwaSkeletonBlock(height: 48, radius: DwaRadius.md),
        const SizedBox(height: DwaSpacing.md),
        for (var i = 0; i < 3; i++) ...[
          const DwaSkeletonBlock(height: 156, radius: DwaRadius.lg),
          const SizedBox(height: DwaSpacing.sm),
        ],
      ],
    );
  }
}
