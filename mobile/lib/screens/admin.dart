import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import '../design.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int tab = 0, rev = 0;
  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    if (!state.isAdmin) {
      return const PageFrame(
        title: 'Modération',
        child: EmptyState(
          title: 'Accès réservé',
          message: 'Cet espace est réservé aux modérateurs.',
        ),
      );
    }
    final paths = [
      '/admin/overview',
      '/admin/reports',
      '/admin/disputes',
      '/admin/users',
    ];
    return PageFrame(
      title: 'Espace de modération',
      subtitle:
          'Examiner les signalements, résoudre les litiges et protéger la communauté.',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < 4; i++)
                  ChoiceChip(
                    label: Text(
                      [
                        'Vue d’ensemble',
                        'Signalements',
                        'Litiges',
                        'Comptes',
                      ][i],
                    ),
                    selected: tab == i,
                    onSelected: (_) => setState(() => tab = i),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RemoteView(
              refreshKey: '$tab-$rev',
              load: () => state.api.get(paths[tab]),
              builder: (data, reload) {
                if (tab == 0) return _overview(context, obj(data));
                final list = rows(data);
                if (list.isEmpty) {
                  return EmptyState(
                    title: 'Rien à traiter',
                    message: 'Cette liste ne contient aucun élément.',
                    action: OutlinedButton.icon(
                      onPressed: reload,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualiser'),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => setState(() => rev++),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: list.length,
                    itemBuilder: (c, i) => _record(c, list[i], state, reload),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _overview(BuildContext context, Json data) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1000 ? 4 : 2;
      final cardWidth =
          (constraints.maxWidth - 48 - (columns - 1) * 16) / columns;
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final e in [
                ('users', 'Comptes', Icons.people_outline),
                ('tasks', 'Missions', Icons.work_outline),
                ('reports', 'Signalements', Icons.flag_outlined),
                ('disputes', 'Litiges', Icons.gavel_outlined),
              ])
                SizedBox(
                  width: cardWidth,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              e.$3,
                              color: TaskPalette.primary,
                              size: 23,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '${data[e.$1] ?? 0}',
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            e.$2,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Text(
                'Le score de risque est un indicateur de modération fondé sur les signalements et les décisions confirmées. Il ne s’agit ni d’une prédiction d’intelligence artificielle ni d’une décision automatique de sanction.',
                style: TextStyle(height: 1.6),
              ),
            ),
          ),
        ],
      );
    },
  );
  Widget _record(
    BuildContext context,
    Json row,
    AppState state,
    VoidCallback reload,
  ) {
    final id = number(row['id']);
    if (tab == 3) {
      final suspended = row['suspended_at'] != null;
      return Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(18),
          leading: UserAvatar(row),
          title: Text('${row['name']}'),
          subtitle: Text(
            '${row['email'] ?? ''}\nRisque : ${row['risk_score'] ?? 0} · ${suspended ? 'Suspendu' : 'Actif'}',
          ),
          isThreeLine: true,
          trailing: id == state.userId
              ? const Chip(label: Text('Vous'))
              : OutlinedButton(
                  onPressed: () async {
                    if (await confirm(
                      context,
                      suspended
                          ? 'Réactiver ce compte ?'
                          : 'Suspendre ce compte ?',
                      suspended
                          ? 'La personne pourra se reconnecter.'
                          : 'Ses sessions seront révoquées.',
                    )) {
                      if (context.mounted) {
                        await perform(context, () async {
                          await state.api.patch('/admin/users/$id', {
                            'suspended': !suspended,
                          });
                          reload();
                        }, success: 'Compte mis à jour.');
                      }
                    }
                  },
                  child: Text(suspended ? 'Réactiver' : 'Suspendre'),
                ),
        ),
      );
    }
    final task = obj(row['task']), reporter = obj(row['reporter']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tab == 1 ? 'Signalement #$id' : 'Litige #$id',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Chip(label: Text('${row['status'] ?? 'pending'}')),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${row['reason'] ?? row['details'] ?? 'Aucun motif renseigné'}',
            ),
            if (tab == 1) ...[
              const SizedBox(height: 6),
              Text(
                'Cible : ${row['target_type']} #${row['target_id']} · Par ${reporter['name'] ?? row['reporter_id'] ?? ''}',
              ),
              if (row['details'] != null) Text('${row['details']}'),
            ],
            if (tab == 2) ...[
              const SizedBox(height: 6),
              Text('Mission : ${task['title'] ?? row['task_id'] ?? ''}'),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: tab == 1
                  ? [
                      OutlinedButton(
                        onPressed: () =>
                            _reportAction(context, state, row, reload),
                        child: const Text('Examiner et décider'),
                      ),
                    ]
                  : [
                      OutlinedButton(
                        onPressed: () =>
                            _dispute(context, state, id, 'resume', reload),
                        child: const Text('Reprendre la mission'),
                      ),
                      FilledButton(
                        onPressed: () =>
                            _dispute(context, state, id, 'cancel', reload),
                        child: const Text('Annuler la mission'),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _dispute(
    BuildContext context,
    AppState state,
    int id,
    String decision,
    VoidCallback reload,
  ) async {
    final data = await fieldsDialog(context, 'Décision sur le litige', {
      'notes': 'Motif de la décision',
    });
    if (data != null && context.mounted) {
      await perform(context, () async {
        await state.api.patch('/admin/disputes/$id', {
          'resolution': decision,
          ...data,
        });
        reload();
      }, success: 'Décision enregistrée.');
    }
  }

  Future<void> _reportAction(
    BuildContext context,
    AppState state,
    Json report,
    VoidCallback reload,
  ) async {
    String action = 'none';
    final notes = TextEditingController();
    final result = await showDialog<Json>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Décision de modération'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: action,
                  decoration: const InputDecoration(labelText: 'Action'),
                  items: const [
                    DropdownMenuItem(
                      value: 'none',
                      child: Text('Clôturer sans sanction'),
                    ),
                    DropdownMenuItem(value: 'warn', child: Text('Avertir')),
                    DropdownMenuItem(
                      value: 'suspend',
                      child: Text('Suspendre le compte'),
                    ),
                    DropdownMenuItem(
                      value: 'remove_content',
                      child: Text('Retirer le contenu'),
                    ),
                  ],
                  onChanged: (v) => set(() => action = v!),
                ),
                const SizedBox(height: 16),
                Field(
                  notes,
                  'Motif de décision',
                  requiredField: false,
                  lines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Retour'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, {
                'status': 'dismissed',
                'action': 'none',
                'notes': notes.text,
              }),
              child: const Text('Classer sans suite'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, {
                'status': 'reviewed',
                'action': action,
                'notes': notes.text,
              }),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      ),
    );
    notes.dispose();
    if (result != null && context.mounted) {
      await perform(context, () async {
        await state.api.patch('/admin/reports/${report['id']}', result);
        reload();
      }, success: 'Signalement traité.');
    }
  }
}
