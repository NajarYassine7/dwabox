part of '../main.dart';

// ---------------------------------------------------------------------------
// Medicine photos and external links (OpenStreetMap, on-call lists)
// ---------------------------------------------------------------------------

/// Photos are stored on the device only (not in Firestore).
bool get _photosSupported => !kIsWeb;

/// Takes or picks a photo and copies it into the app folder, because the
/// picker's own file lives in a cache the system may clear.
Future<String?> _pickMedicinePhoto(ImageSource source) async {
  final picked = await ImagePicker().pickImage(
    source: source,
    // Small enough to be shared through Firestore (~100 KB).
    maxWidth: 900,
    imageQuality: 60,
  );
  if (picked == null) return null;
  final directory = await getApplicationDocumentsDirectory();
  final folder = Directory('${directory.path}/medicine_photos');
  if (!folder.existsSync()) folder.createSync(recursive: true);
  final extension = picked.path.contains('.')
      ? picked.path.substring(picked.path.lastIndexOf('.'))
      : '.jpg';
  final target =
      '${folder.path}/${DateTime.now().millisecondsSinceEpoch}$extension';
  await File(picked.path).copy(target);
  return target;
}

bool _photoExists(String? path) =>
    _photosSupported && path != null && File(path).existsSync();

class _MedicineThumbnail extends StatelessWidget {
  const _MedicineThumbnail({required this.path, this.size = 44});

  final String path;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.pop(dialogContext),
            child: Image.file(File(path), fit: BoxFit.contain),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// Photo row of the add / edit medicine dialog.
class _PhotoField extends StatelessWidget {
  const _PhotoField({required this.path, required this.onChanged});

  final String? path;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _photoExists(path);
    return Row(
      children: [
        if (hasPhoto)
          _MedicineThumbnail(path: path!, size: 56)
        else
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.photo_camera_outlined),
          ),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => _pick(context, ImageSource.camera),
                child: const Text('Prendre une photo'),
              ),
              TextButton(
                onPressed: () => _pick(context, ImageSource.gallery),
                child: const Text('Galerie'),
              ),
              if (hasPhoto)
                TextButton(
                  onPressed: () => onChanged(null),
                  child: const Text('Retirer'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pick(BuildContext context, ImageSource source) async {
    try {
      final saved = await _pickMedicinePhoto(source);
      if (saved != null) onChanged(saved);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo impossible : $error')),
      );
    }
  }
}

/// Phone numbers from OpenStreetMap are optional; '-' marks a missing one.
bool _hasPhone(Pharmacy pharmacy) =>
    RegExp(r'\d{6,}').hasMatch(pharmacy.phone.replaceAll(RegExp(r'\D'), ''));

Uri _telUri(String phone) =>
    Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), ''));

Future<void> _openExternal(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossible d’ouvrir le lien.')),
    );
  }
}

/// OpenStreetMap search for a pharmacy. Sample entries only search their
/// neighbourhood, since their names and addresses are fictitious.
Uri _osmSearchUri(Pharmacy pharmacy) {
  if (pharmacy.hasPosition) {
    final lat = pharmacy.latitude!.toStringAsFixed(6);
    final lon = pharmacy.longitude!.toStringAsFixed(6);
    return Uri.parse(
      'https://www.openstreetmap.org/?mlat=$lat&mlon=$lon#map=18/$lat/$lon',
    );
  }
  final query = pharmacy.isSample
      ? 'pharmacie ${pharmacy.neighborhood}, Maroc'
      : '${pharmacy.name}, ${pharmacy.address}, ${pharmacy.neighborhood}, Maroc';
  return Uri.https('www.openstreetmap.org', '/search', {'query': query});
}

/// External, non-official lists of today's on-call pharmacies in Morocco.
class _OnCallSourcesCard extends StatelessWidget {
  const _OnCallSourcesCard();

  static final _sources = <(String, Uri)>[
    ('med.ma — gardes 24h/24 par ville',
        Uri.parse('https://www.med.ma/pharmacie/garde-24-24')),
    ('Telecontact — pharmacies de garde',
        Uri.parse('https://www.telecontact.ma/services/pharmacies-de-garde.html')),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gardes du jour', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Listes publiées par des annuaires privés (pas de source '
              'officielle ouverte). Confirmez toujours par téléphone.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final (label, uri) in _sources)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.open_in_new, size: 20),
                title: Text(label),
                onTap: () => _openExternal(context, uri),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pharmacies the household administrator marked as on call today.
class _GuardSummaryCard extends StatelessWidget {
  const _GuardSummaryCard({required this.marks, required this.isAdmin});

  final List<GuardMark> marks;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              marks.isEmpty
                  ? 'De garde aujourd’hui'
                  : 'De garde aujourd’hui (${marks.length})',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            if (marks.isEmpty)
              Text(
                isAdmin
                    ? 'Aucune pharmacie marquée. Vérifiez la garde (liens '
                        'ci-dessous ou téléphone), puis touchez « De garde » '
                        'sur la pharmacie : tout le foyer la verra.'
                    : 'Aucune pharmacie marquée par l’administrateur du foyer.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final mark in marks)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${mark.name} — ${mark.city}, jusqu’au ${_fmtDate(mark.to)}',
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
