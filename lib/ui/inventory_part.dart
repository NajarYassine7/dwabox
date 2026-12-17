part of '../main.dart';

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
    final medicines = ref.watch(filteredMedicinesProvider);
    final filter = ref.watch(inventoryFilterProvider);
    final profile = ref.watch(currentProfileProvider);
    final canManage = profile?.canManageHousehold ?? false;
    final stats = ref.watch(inventoryStatsProvider);

    return medicines.when(
      loading: () => const _InventorySkeleton(),
      error: (error, _) => DwaErrorState(
        title: 'Inventaire indisponible',
        message: 'Impossible de charger l’inventaire.',
        detail: _messageFor(error),
        onRetry: () {
          ref.invalidate(medicinesProvider);
          ref.invalidate(inventoryRepositoryProvider);
        },
      ),
      data: (list) {
        final filtered =
            filter.query.trim().isNotEmpty || filter.status != null;
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.xs,
            DwaSpacing.screen,
            96,
          ),
          children: [
            DwaPageHeader(
              overline: 'Stock du foyer',
              title: 'Inventaire',
              subtitle:
                  'Suivez les quantités, les seuils et les dates de '
                  'péremption.',
              trailing: DwaStatus(
                label: '${stats.total} produit${stats.total > 1 ? 's' : ''}',
                tone: DwaStatusTone.primary,
                icon: Icons.inventory_2_outlined,
              ),
            ),
            if (stats.total > 0) ...[
              const SizedBox(height: DwaSpacing.md),
              _InventorySummary(stats: stats),
            ],
            const SizedBox(height: DwaSpacing.md),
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
                          ref
                              .read(inventoryFilterProvider.notifier)
                              .setQuery('');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: DwaSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: 'Tous',
                    selected: filter.status == null,
                    onTap: () => ref
                        .read(inventoryFilterProvider.notifier)
                        .setStatus(null),
                  ),
                  for (final status in const [
                    ExpiryStatus.valid,
                    ExpiryStatus.expiringSoon,
                    ExpiryStatus.expired,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: DwaSpacing.xs),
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
              const SizedBox(height: DwaSpacing.sm),
              const _ReadOnlyBanner(
                message:
                    'Votre rôle vous permet de consulter l’inventaire, sans le '
                    'modifier.',
              ),
            ],
            const SizedBox(height: DwaSpacing.md),
            if (list.isEmpty)
              _InventoryEmptyState(
                filtered: filtered,
                canManage: canManage,
                onClearFilters: () {
                  _searchController.clear();
                  ref.read(inventoryFilterProvider.notifier).clear();
                },
                onAdd: canManage ? () => _openMedicineEditor(context) : null,
              )
            else ...[
              DwaSectionHeader(title: 'Médicaments', count: list.length),
              const SizedBox(height: DwaSpacing.xs),
              for (final medicine in list) ...[
                _MedicineCard(
                  medicine: medicine,
                  canManage: canManage,
                  onEdit: canManage
                      ? () => _openMedicineEditor(context, medicine: medicine)
                      : null,
                  onDeleted: () =>
                      showDwaSnack(context, '« ${medicine.name} » supprimé.'),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// At-a-glance stock health: only the situations that need attention.
class _InventorySummary extends StatelessWidget {
  const _InventorySummary({required this.stats});

  final InventoryStats stats;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      if (stats.expired > 0)
        DwaStatus(
          label: '${stats.expired} périmé${stats.expired > 1 ? 's' : ''}',
          tone: DwaStatusTone.danger,
          icon: Icons.error_outline,
        ),
      if (stats.expiringSoon > 0)
        DwaStatus(
          label:
              '${stats.expiringSoon} bientôt périmé'
              '${stats.expiringSoon > 1 ? 's' : ''}',
          tone: DwaStatusTone.warning,
          icon: Icons.warning_amber,
        ),
      if (stats.outOfStock > 0)
        DwaStatus(
          label: '${stats.outOfStock} en rupture',
          tone: DwaStatusTone.danger,
          icon: Icons.inventory_2_outlined,
        ),
      if (stats.lowStock > 0)
        DwaStatus(
          label: '${stats.lowStock} stock faible',
          tone: DwaStatusTone.warning,
          icon: Icons.speed_outlined,
        ),
    ];
    if (items.isEmpty) {
      items.add(
        const DwaStatus(
          label: 'Stock sous contrôle',
          tone: DwaStatusTone.success,
          icon: Icons.verified_outlined,
        ),
      );
    }
    return DwaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DwaCardHeader(title: 'À surveiller'),
          const SizedBox(height: DwaSpacing.xs),
          Wrap(
            spacing: DwaSpacing.xs,
            runSpacing: DwaSpacing.xs,
            children: items,
          ),
        ],
      ),
    );
  }
}

class _InventoryEmptyState extends StatelessWidget {
  const _InventoryEmptyState({
    required this.filtered,
    required this.canManage,
    required this.onClearFilters,
    required this.onAdd,
  });

  final bool filtered;
  final bool canManage;
  final VoidCallback onClearFilters;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    if (filtered) {
      return DwaEmptyState(
        illustration: DwaIllustrationKind.searchEmpty,
        plateCaption: 'Pl. II · Recherche',
        title: 'Aucun résultat',
        message:
            'Aucun médicament ne correspond à cette recherche ou à ce '
            'filtre. Essayez une autre recherche.',
        actionLabel: 'Effacer les filtres',
        onAction: onClearFilters,
      );
    }
    return DwaEmptyState(
      illustration: DwaIllustrationKind.medicineCabinet,
      plateCaption: 'Pl. I · Armoire à pharmacie',
      title: canManage ? 'Votre inventaire est vide' : 'Aucun médicament',
      message: canManage
          ? 'Ajoutez un premier médicament pour suivre les quantités, le seuil '
                'd’alerte et la date de péremption.'
          : 'Le responsable du foyer n’a pas encore ajouté de médicament.',
      actionLabel: canManage ? 'Ajouter le premier médicament' : null,
      onAction: canManage ? onAdd : null,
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
    final status = medicine.expiryStatus(calculator, today);
    final visual = _visualFor(status);
    final stockTone = medicine.isOutOfStock
        ? DwaStatusTone.danger
        : medicine.isLowStock
        ? DwaStatusTone.warning
        : DwaStatusTone.success;
    final stockLabel = medicine.isOutOfStock
        ? 'Rupture'
        : medicine.isLowStock
        ? 'Stock faible'
        : 'En stock';
    // The leading accent highlights the most urgent situation on the card.
    final accent = switch (status) {
      ExpiryStatus.expired => AppColors.danger,
      ExpiryStatus.expiringSoon => AppColors.warning,
      _ =>
        medicine.isOutOfStock
            ? AppColors.danger
            : medicine.isLowStock
            ? AppColors.warning
            : Colors.transparent,
    };

    final card = DwaCard(
      padding: EdgeInsets.zero,
      onTap: onEdit,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.sm + 2,
            DwaSpacing.sm + 2,
            DwaSpacing.sm + 2,
            DwaSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_photoExists(medicine.photoPath))
                    _MedicineThumbnail(path: medicine.photoPath!, size: 48)
                  else
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: visual.surface,
                        borderRadius: BorderRadius.circular(DwaRadius.md),
                        border: Border.all(
                          color: visual.color.withValues(alpha: 0.22),
                        ),
                      ),
                      child: DwaGlyphIcon(
                        glyph: DwaGlyph.inventory,
                        size: 22,
                        color: visual.color,
                      ),
                    ),
                  const SizedBox(width: DwaSpacing.sm),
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
                          (medicine.categoryName ?? '').trim().isEmpty
                              ? 'Général'
                              : medicine.categoryName!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: DwaColors.inkMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.event_outlined,
                              size: 13,
                              color: status == ExpiryStatus.valid ||
                                      status == ExpiryStatus.noExpiry
                                  ? DwaColors.inkFaint
                                  : visual.color,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Exp. ${_fmtDate(medicine.expiryDate)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: status == ExpiryStatus.valid ||
                                          status == ExpiryStatus.noExpiry
                                      ? DwaColors.inkMuted
                                      : visual.color,
                                  fontWeight:
                                      status == ExpiryStatus.expired ||
                                          status == ExpiryStatus.expiringSoon
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DwaSpacing.sm),
              Wrap(
                spacing: DwaSpacing.xs,
                runSpacing: 6,
                children: [
                  DwaStatus(
                    label: visual.label,
                    tone: visual.tone,
                    icon: visual.icon,
                  ),
                  DwaStatus(
                    label: stockLabel,
                    tone: stockTone,
                    icon: Icons.inventory_2_outlined,
                  ),
                ],
              ),
              const SizedBox(height: DwaSpacing.xxs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Seuil d’alerte : ${medicine.lowStockThreshold}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DwaColors.inkMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (canManage) ...[
                    _QuantityStepper(
                      quantity: medicine.quantity,
                      color: medicine.isOutOfStock
                          ? AppColors.danger
                          : medicine.isLowStock
                          ? AppColors.warning
                          : DwaColors.ink,
                      onChanged: (delta) async {
                        try {
                          await ref
                              .read(inventoryRepositoryProvider)
                              .adjustQuantity(medicine.id, delta);
                        } catch (error) {
                          if (!context.mounted) return;
                          showDwaSnack(context, _messageFor(error));
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Modifier',
                      visualDensity: VisualDensity.compact,
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                  ] else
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
      confirmDismiss: (_) => showDwaConfirmDialog(
        context,
        title: 'Supprimer ce médicament ?',
        message:
            '« ${medicine.name} » sera retiré du foyer, ainsi que ses '
            'rappels associés.',
        confirmLabel: 'Supprimer',
        destructive: true,
      ),
      onDismissed: (_) async {
        try {
          await ref
              .read(inventoryRepositoryProvider)
              .deleteMedicine(medicine.id);
          onDeleted?.call();
        } catch (error) {
          if (!context.mounted) return;
          showDwaSnack(context, _messageFor(error));
        }
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: DwaSpacing.lg),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: DwaColors.danger,
          borderRadius: BorderRadius.circular(DwaRadius.lg),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: card,
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    required this.onChanged,
    this.color,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final motion = DwaMotion.resolve(context, DwaMotion.fast);
    final baseStyle =
        (theme.textTheme.titleSmall ?? const TextStyle()).copyWith(
          fontWeight: FontWeight.w700,
          color: color ?? DwaColors.ink,
        );
    return Container(
      decoration: BoxDecoration(
        color: DwaColors.surfaceMuted,
        borderRadius: BorderRadius.circular(DwaRadius.pill),
        border: Border.all(color: DwaColors.border),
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
          Semantics(
            liveRegion: true,
            label: 'Quantité : $quantity',
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 20),
                child: Center(
                  child: TweenAnimationBuilder<int>(
                    tween: IntTween(end: quantity),
                    duration: motion,
                    curve: DwaMotion.curve,
                    builder: (context, value, _) => AnimatedDefaultTextStyle(
                      duration: motion,
                      curve: DwaMotion.curve,
                      style: baseStyle,
                      child: Text('$value'),
                    ),
                  ),
                ),
              ),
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

class _InventorySkeleton extends StatelessWidget {
  const _InventorySkeleton();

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
        const DwaSkeletonBlock(width: 150, height: 28),
        const SizedBox(height: DwaSpacing.xs),
        const DwaSkeletonBlock(width: 250, height: 14),
        const SizedBox(height: DwaSpacing.lg),
        const DwaSkeletonBlock(height: 86, radius: DwaRadius.lg),
        const SizedBox(height: DwaSpacing.md),
        const DwaSkeletonBlock(height: 52, radius: DwaRadius.md),
        const SizedBox(height: DwaSpacing.sm),
        const DwaSkeletonBlock(width: 300, height: 32, radius: DwaRadius.pill),
        const SizedBox(height: DwaSpacing.lg),
        for (var i = 0; i < 4; i++) ...[
          const DwaSkeletonBlock(height: 136, radius: DwaRadius.lg),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Medicine editor
// ---------------------------------------------------------------------------

/// Opens the full-screen medicine form, for creation or edition.
Future<void> _openMedicineEditor(BuildContext context, {Medicine? medicine}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _MedicineFormPage(medicine: medicine),
    ),
  );
}

class _MedicineFormPage extends ConsumerStatefulWidget {
  const _MedicineFormPage({this.medicine});

  final Medicine? medicine;

  @override
  ConsumerState<_MedicineFormPage> createState() => _MedicineFormPageState();
}

class _MedicineFormPageState extends ConsumerState<_MedicineFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _thresholdController;
  late final List<Category> _categories;
  DateTime? _expiryDate;
  int? _categoryId;
  String? _photoPath;
  bool _saving = false;

  bool get _isEditing => widget.medicine != null;

  @override
  void initState() {
    super.initState();
    final medicine = widget.medicine;
    _nameController = TextEditingController(text: medicine?.name ?? '');
    _quantityController = TextEditingController(
      text: '${medicine?.quantity ?? 10}',
    );
    _thresholdController = TextEditingController(
      text: '${medicine?.lowStockThreshold ?? 3}',
    );
    _expiryDate =
        medicine?.expiryDate ??
        (medicine == null
            ? DateTime.now().add(const Duration(days: 60))
            : null);
    _photoPath = medicine?.photoPath;
    _categories = [
      ...ref.read(categoriesProvider).asData?.value ?? const <Category>[],
    ];
    _categoryId = medicine?.categoryId;
    // New medicines start on the first known category; editing keeps an
    // explicit "no category" choice untouched.
    if (!_isEditing && _categoryId == null && _categories.isNotEmpty) {
      _categoryId = _categories.first.id;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) =>
      (value ?? '').trim().isEmpty ? 'Indiquez le nom du médicament.' : null;

  String? _validateCount(String? value, {required String label}) {
    final parsed = int.tryParse((value ?? '').trim());
    if (parsed == null) return 'Entrez un nombre entier.';
    if (parsed < 0) return '$label ne peut pas être négatif.';
    if (parsed > 9999) return 'Maximum 9 999.';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final draft = MedicineDraft(
      name: _nameController.text.trim(),
      categoryId: _categoryId,
      quantity: int.parse(_quantityController.text.trim()),
      expiryDate: _expiryDate,
      lowStockThreshold: int.parse(_thresholdController.text.trim()),
      photoPath: _photoPath,
    );
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await ref
            .read(inventoryRepositoryProvider)
            .updateMedicine(widget.medicine!.id, draft);
      } else {
        await ref.read(inventoryRepositoryProvider).addMedicine(draft);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showDwaSnack(context, _messageFor(error));
    }
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _expiryDate = picked);
  }

  /// Asks for a category name, stores it and returns it, so it becomes one
  /// of the options for every next medicine.
  Future<Category?> _askNewCategory() async {
    final name = await showDwaDialog<String>(
      context: context,
      builder: (_) => DwaTextInputDialog(
        title: 'Nouvelle catégorie',
        label: 'Nom de la catégorie',
        confirmLabel: 'Ajouter',
        validator: (value) =>
            value.trim().isEmpty ? 'Indiquez le nom de la catégorie.' : null,
      ),
    );
    if (name == null || name.isEmpty) return null;
    try {
      final id = await ref.read(inventoryRepositoryProvider).addCategory(name);
      return Category(id: id, name: name);
    } catch (error) {
      if (mounted) showDwaSnack(context, _messageFor(error));
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final stackFields = scale > 1.3;

    final quantityField = TextFormField(
      controller: _quantityController,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      validator: (value) => _validateCount(value, label: 'La quantité'),
      decoration: const InputDecoration(
        labelText: 'Quantité',
        prefixIcon: Icon(Icons.numbers),
      ),
    );
    final thresholdField = TextFormField(
      controller: _thresholdController,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      validator: (value) => _validateCount(value, label: 'Le seuil'),
      decoration: const InputDecoration(
        labelText: 'Seuil faible',
        prefixIcon: Icon(Icons.speed_outlined),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Annuler',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(
          _isEditing ? 'Modifier le médicament' : 'Ajouter un médicament',
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.md,
            DwaSpacing.screen,
            DwaSpacing.xxl,
          ),
          children: [
            Text(
              _isEditing
                  ? 'Mettez à jour la fiche de ce médicament.'
                  : 'Renseignez la fiche du médicament à suivre dans le foyer.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.lg),
            const DwaSectionHeader(title: 'Identité'),
            const SizedBox(height: DwaSpacing.xs),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: _validateName,
              decoration: const InputDecoration(
                labelText: 'Nom du médicament *',
                prefixIcon: Icon(Icons.medication_outlined),
                helperText: 'Nom affiché dans l’inventaire et le pilulier.',
              ),
            ),
            const SizedBox(height: DwaSpacing.sm),
            DropdownButtonFormField<int?>(
              key: ValueKey('category-$_categoryId-${_categories.length}'),
              initialValue: _categoryId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Catégorie (facultatif)',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Sans catégorie'),
                ),
                for (final category in _categories)
                  DropdownMenuItem<int?>(
                    value: category.id,
                    child: Text(category.name),
                  ),
                const DropdownMenuItem<int?>(
                  value: _newCategoryValue,
                  child: Text('Autre (nouvelle catégorie)...'),
                ),
              ],
              onChanged: (value) async {
                if (value != _newCategoryValue) {
                  setState(() => _categoryId = value);
                  return;
                }
                final created = await _askNewCategory();
                if (!mounted) return;
                setState(() {
                  if (created != null) {
                    _categories.removeWhere((c) => c.id == created.id);
                    _categories.add(created);
                    _categoryId = created.id;
                  }
                });
              },
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Stock'),
            const SizedBox(height: DwaSpacing.xs),
            if (stackFields) ...[
              quantityField,
              const SizedBox(height: DwaSpacing.sm),
              thresholdField,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: quantityField),
                  const SizedBox(width: DwaSpacing.sm),
                  Expanded(child: thresholdField),
                ],
              ),
            const SizedBox(height: DwaSpacing.xs),
            Text(
              'Le seuil déclenche une alerte de stock faible quand la quantité '
              'restante l’atteint.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: DwaColors.inkMuted,
              ),
            ),
            const SizedBox(height: DwaSpacing.xl),
            const DwaSectionHeader(title: 'Péremption'),
            const SizedBox(height: DwaSpacing.xs),
            DwaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        size: 20,
                        color: DwaColors.inkMuted,
                      ),
                      const SizedBox(width: DwaSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Date de péremption',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: DwaColors.inkMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _expiryDate == null
                                  ? 'Sans date de péremption'
                                  : 'Expiration : ${_fmtDate(_expiryDate)}',
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DwaSpacing.xxs),
                  Wrap(
                    spacing: DwaSpacing.xs,
                    children: [
                      TextButton(
                        onPressed: _pickExpiryDate,
                        child: const Text('Choisir'),
                      ),
                      if (_expiryDate != null)
                        TextButton(
                          onPressed: () => setState(() => _expiryDate = null),
                          child: const Text('Retirer la date'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_photosSupported) ...[
              const SizedBox(height: DwaSpacing.xl),
              const DwaSectionHeader(title: 'Photo'),
              const SizedBox(height: DwaSpacing.xs),
              _PhotoField(
                path: _photoPath,
                onChanged: (value) => setState(() => _photoPath = value),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: DwaColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            DwaSpacing.screen,
            DwaSpacing.sm,
            DwaSpacing.screen,
            DwaSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text(
                    'Annuler',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: DwaSpacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    _saving ? 'Enregistrement…' : 'Enregistrer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
