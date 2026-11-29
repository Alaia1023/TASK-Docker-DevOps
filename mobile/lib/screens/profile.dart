import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import '../design.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  Future<void> edit(BuildContext context, AppState state) async {
    final data = await fieldsDialog(
      context,
      'Modifier mon profil',
      {
        'name': 'Nom complet',
        'phone': 'Téléphone',
        'location': 'Ville',
        'skills': 'Compétences',
        'experience': 'Expérience',
        'bio': 'Présentation',
        'portfolio_url': 'Lien de portfolio (https://)',
      },
      initial: state.user!,
      optional: {
        'phone',
        'location',
        'skills',
        'experience',
        'bio',
        'portfolio_url',
      },
    );
    if (data != null && context.mounted) {
      await perform(
        context,
        () => state.updateProfile(data),
        success: 'Profil mis à jour.',
      );
    }
  }

  Future<void> photo(BuildContext context, AppState state) async {
    await perform(context, () async {
      final selected = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
        withData: true,
        allowMultiple: false,
      );
      if (selected == null) return;
      final file = selected.files.single;
      if (file.bytes == null) {
        throw const ApiException('Impossible de lire cette image.');
      }
      final user = await state.api.uploadAvatar(file.bytes!, file.name);
      state.setUser(user);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>(), u = state.user!;
    return PageFrame(
      title: 'Mon profil',
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: .45),
                    Theme.of(context).colorScheme.surface,
                  ],
                ),
              ),
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(u, radius: 37),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${u['name']}',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${u['email']}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ProfileBadge(
                        state.isWorker
                            ? 'Client + travailleur'
                            : 'Espace client',
                        Icons.verified_user_outlined,
                      ),
                      if (state.isAdmin)
                        const _ProfileBadge(
                          'Modération',
                          Icons.shield_outlined,
                        ),
                      _ProfileBadge(
                        '${u['rating_count'] ?? 0} avis reçus',
                        Icons.star_outline_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => edit(context, state),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Modifier mon profil'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => photo(context, state),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Changer ma photo'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  Wrap(
                    spacing: 30,
                    runSpacing: 20,
                    children: [
                      _info(
                        context,
                        'Localisation',
                        '${u['location'] ?? 'Non renseignée'}',
                        Icons.place_outlined,
                      ),
                      _info(
                        context,
                        'Évaluation',
                        '${u['rating_average'] ?? '—'} / 5 · ${u['rating_count'] ?? 0} avis',
                        Icons.star_outline,
                      ),
                      _info(
                        context,
                        'Mode',
                        state.isWorker ? 'Client + travailleur' : 'Client',
                        Icons.badge_outlined,
                      ),
                    ],
                  ),
                  if ((u['bio'] ?? '').toString().isNotEmpty) ...[
                    const Divider(height: 40),
                    Text(
                      '${u['bio']}',
                      style: const TextStyle(height: 1.6, fontSize: 16),
                    ),
                  ],
                  if ((u['skills'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Compétences',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      u['skills'] is List
                          ? (u['skills'] as List).join(' · ')
                          : '${u['skills']}',
                    ),
                  ],
                  if ((u['experience'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('Expérience : ${u['experience']}'),
                  ],
                  if ((u['portfolio_url'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SelectableText('Portfolio : ${u['portfolio_url']}'),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        color: TaskPalette.primary,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Préférences',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.isWorker)
                  SwitchListTile(
                    title: const Text('Mode travailleur'),
                    subtitle: const Text(
                      'Explorer les missions et proposer mes services',
                    ),
                    secondary: const Icon(Icons.construction_outlined),
                    value: state.workerMode,
                    onChanged: (_) => state.toggleMode(),
                  )
                else
                  ListTile(
                    leading: const Icon(Icons.construction_outlined),
                    title: const Text('Proposer aussi mes talents'),
                    subtitle: const Text(
                      'Activer mon profil travailleur sur ce même compte',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final data = await fieldsDialog(
                        context,
                        'Activer le profil travailleur',
                        {
                          'skills': 'Compétences',
                          'bio': 'Présentation de vos services',
                        },
                      );
                      if (data != null && context.mounted) {
                        await perform(
                          context,
                          () =>
                              state.updateProfile({...data, 'is_worker': true}),
                          success: 'Profil travailleur activé.',
                        );
                      }
                    },
                  ),
                SwitchListTile(
                  title: const Text('Thème sombre'),
                  secondary: const Icon(Icons.dark_mode_outlined),
                  value: state.dark,
                  onChanged: (_) => perform(context, state.toggleTheme),
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Se déconnecter'),
                  onTap: () => perform(context, state.logout),
                ),
              ],
            ),
          ),
          if (state.isAdmin) ...[
            const SizedBox(height: 12),
            const Text(
              'Compte de modération : l’espace de supervision est accessible dans le menu supérieur.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _info(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) => SizedBox(
    width: 230,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProfileBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  const _ProfileBadge(this.label, this.icon);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: .8),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(
        color: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: .6),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: TaskPalette.primary, size: 15),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
