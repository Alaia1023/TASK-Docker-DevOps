import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import '../design.dart';
import 'communication.dart';

bool _truth(dynamic value) => value == true || value == 1;
String _date(dynamic value) {
  final date = DateTime.tryParse('$value');
  return date == null
      ? 'Non précisée'
      : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class TasksScreen extends StatefulWidget {
  final bool mine, favorites;
  const TasksScreen({super.key, this.mine = false, this.favorites = false});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final search = TextEditingController();
  final location = TextEditingController();
  final minimum = TextEditingController();
  final maximum = TextEditingController();
  String category = '', status = '';
  Json query = {};
  int filterVersion = 0;
  @override
  void dispose() {
    search.dispose();
    location.dispose();
    minimum.dispose();
    maximum.dispose();
    super.dispose();
  }

  void applyFilters() {
    if (minimum.text.isNotEmpty && double.tryParse(minimum.text) == null ||
        maximum.text.isNotEmpty && double.tryParse(maximum.text) == null) {
      toast(context, 'Les budgets doivent être des nombres.', error: true);
      return;
    }
    setState(() {
      query = {
        'search': search.text.trim(),
        'location': location.text.trim(),
        'min_budget': minimum.text.trim(),
        'max_budget': maximum.text.trim(),
        'category': category,
        'status': status,
      };
      filterVersion++;
    });
  }

  Future<void> create() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const TaskForm(),
    );
    if (saved == true && mounted) context.read<AppState>().changed();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return PageFrame(
      title: widget.favorites
          ? 'Missions enregistrées'
          : widget.mine
          ? 'Mes missions'
          : 'Missions',
      subtitle: widget.mine
          ? 'Vos tâches publiées et les missions qui vous sont attribuées.'
          : 'Parcourez les missions disponibles.',
      actions: [
        if (!app.workerMode)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: create,
              icon: const Icon(Icons.add),
              label: const Text('Publier'),
            ),
          ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
            child: ExpansionTile(
              initiallyExpanded: MediaQuery.sizeOf(context).width >= 900,
              tilePadding: EdgeInsets.zero,
              title: const Text('Recherche et filtres'),
              leading: const Icon(Icons.tune),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      child: TextField(
                        controller: search,
                        decoration: const InputDecoration(
                          labelText: 'Rechercher une mission',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onSubmitted: (_) => applyFilters(),
                      ),
                    ),
                    SizedBox(
                      width: 190,
                      child: TextField(
                        controller: location,
                        decoration: const InputDecoration(
                          labelText: 'Ville ou quartier',
                        ),
                        onSubmitted: (_) => applyFilters(),
                      ),
                    ),
                    SizedBox(
                      width: 190,
                      child: DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'Catégorie',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Toutes'),
                          ),
                          ...categories.map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          ),
                        ],
                        onChanged: (v) => setState(() => category = v ?? ''),
                      ),
                    ),
                    SizedBox(
                      width: 115,
                      child: TextField(
                        controller: minimum,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Budget min.',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 115,
                      child: TextField(
                        controller: maximum,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Budget max.',
                        ),
                      ),
                    ),
                    if (widget.mine)
                      SizedBox(
                        width: 180,
                        child: DropdownButtonFormField<String>(
                          initialValue: status,
                          decoration: const InputDecoration(labelText: 'État'),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Tous'),
                            ),
                            ...statusLabels.entries
                                .where(
                                  (e) => [
                                    'draft',
                                    'open',
                                    'in_discussion',
                                    'assigned',
                                    'in_progress',
                                    'completed',
                                    'reviewed',
                                    'cancelled',
                                    'disputed',
                                  ].contains(e.key),
                                )
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(e.value),
                                  ),
                                ),
                          ],
                          onChanged: (v) => setState(() => status = v ?? ''),
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: applyFilters,
                      icon: const Icon(Icons.search),
                      label: const Text('Rechercher'),
                    ),
                    TextButton(
                      onPressed: () {
                        search.clear();
                        location.clear();
                        minimum.clear();
                        maximum.clear();
                        setState(() {
                          category = '';
                          status = '';
                        });
                        applyFilters();
                      },
                      child: const Text('Effacer'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          Expanded(
            child: RemoteView(
              refreshKey:
                  '${app.revision}-$filterVersion-${widget.mine}-${widget.favorites}',
              load: () => app.api.get('/tasks', {
                ...query,
                if (widget.mine) 'mine': 1,
                if (widget.favorites) 'favorites': 1,
              }),
              builder: (data, reload) {
                final tasks = rows(data);
                if (tasks.isEmpty) {
                  return EmptyState(
                    title: 'Aucune mission pour le moment',
                    message: widget.mine
                        ? 'Publiez votre première tâche ou candidatez à une mission ouverte.'
                        : 'Essayez une autre ville ou une autre catégorie.',
                    icon: Icons.work_outline,
                    action: TextButton.icon(
                      onPressed: reload,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualiser'),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => reload(),
                  child: LayoutBuilder(
                    builder: (context, constraints) => GridView.builder(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                      physics: const AlwaysScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: constraints.maxWidth >= 780 ? 2 : 1,
                        mainAxisExtent: constraints.maxWidth >= 780 ? 330 : 350,
                        crossAxisSpacing: 18,
                        mainAxisSpacing: 18,
                      ),
                      itemCount: tasks.length,
                      itemBuilder: (_, index) {
                        final task = tasks[index];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      TaskDetailScreen(id: number(task['id'])),
                                ),
                              );
                              if (mounted) reload();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Wrap(
                                          spacing: 10,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            _MissionCategory(
                                              '${task['category'] ?? 'Mission'}',
                                            ),
                                            StatusChip('${task['status']}'),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Enregistrer la mission',
                                        onPressed: () async {
                                          if (await perform(context, () async {
                                            await app.api.post('/favorites', {
                                              'type': 'task',
                                              'id': task['id'],
                                            });
                                          })) {
                                            app.changed();
                                            reload();
                                          }
                                        },
                                        icon: Icon(
                                          _truth(task['is_favorite'])
                                              ? Icons.bookmark
                                              : Icons.bookmark_border,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${task['title']}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${task['description']}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      height: 1.5,
                                    ),
                                  ),
                                  const Spacer(),
                                  Divider(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant
                                        .withValues(alpha: .6),
                                    height: 30,
                                  ),
                                  Wrap(
                                    spacing: 22,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        money(task['budget']),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      _IconText(
                                        Icons.location_on_outlined,
                                        '${task['location']}',
                                      ),
                                      _IconText(
                                        Icons.event_outlined,
                                        _date(task['deadline']),
                                      ),
                                      _IconText(
                                        Icons.people_outline,
                                        '${task['offers_count'] ?? 0} offre(s)',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionCategory extends StatelessWidget {
  final String label;
  const _MissionCategory(this.label);
  @override
  Widget build(BuildContext context) {
    final icon = switch (label) {
      'Bricolage' => Icons.handyman_outlined,
      'Informatique' => Icons.laptop_mac_outlined,
      'Cours' => Icons.school_outlined,
      'Jardinage' => Icons.yard_outlined,
      'Transport' => Icons.local_shipping_outlined,
      'Maison' => Icons.home_outlined,
      'Création' || 'Design' => Icons.palette_outlined,
      _ => Icons.auto_awesome_outlined,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: TaskPalette.primary),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _IconText extends StatelessWidget {
  final IconData icon;
  final String text;
  const _IconText(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Flexible(child: Text(text)),
    ],
  );
}

class TaskForm extends StatefulWidget {
  final Json? task;
  const TaskForm({super.key, this.task});
  @override
  State<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<TaskForm> {
  final form = GlobalKey<FormState>();
  late TextEditingController title, description, budget, location;
  late String category, status;
  late DateTime deadline;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final t = widget.task ?? <String, dynamic>{};
    title = TextEditingController(text: t['title']?.toString() ?? '');
    description = TextEditingController(
      text: t['description']?.toString() ?? '',
    );
    budget = TextEditingController(text: t['budget']?.toString() ?? '');
    location = TextEditingController(text: t['location']?.toString() ?? '');
    category = categories.contains(t['category'])
        ? '${t['category']}'
        : categories.first;
    status = t['status'] == 'draft' ? 'draft' : 'open';
    deadline =
        DateTime.tryParse('${t['deadline']}') ??
        DateTime.now().add(const Duration(days: 7));
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    budget.dispose();
    location.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final amount = double.tryParse(budget.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      toast(context, 'Le budget doit être supérieur à zéro.', error: true);
      return;
    }
    setState(() => busy = true);
    final payload = <String, dynamic>{
      'title': title.text.trim(),
      'description': description.text.trim(),
      'budget': amount,
      'category': category,
      'location': location.text.trim(),
      'deadline':
          '${deadline.year}-${deadline.month.toString().padLeft(2, '0')}-${deadline.day.toString().padLeft(2, '0')}',
      if (widget.task == null ||
          ['draft', 'open'].contains(widget.task!['status']))
        'status': status,
    };
    final api = context.read<AppState>().api;
    final ok = await perform(context, () async {
      if (widget.task == null) {
        await api.post('/tasks', payload);
      } else {
        await api.patch('/tasks/${widget.task!['id']}', payload);
      }
    });
    if (mounted) {
      setState(() => busy = false);
      if (ok) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.task == null ? 'Publier une tâche' : 'Modifier la tâche',
    ),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Field(title, 'Titre précis'),
              Field(description, 'Décrivez le besoin', lines: 4),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => category = v!),
              ),
              const SizedBox(height: 16),
              Field(
                budget,
                'Budget proposé (€)',
                keyboard: TextInputType.number,
              ),
              Field(location, 'Ville ou quartier'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text('Échéance : ${_date(deadline)}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: busy
                    ? null
                    : () async {
                        final now = DateUtils.dateOnly(DateTime.now());
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: deadline.isBefore(now) ? now : deadline,
                          firstDate: now,
                          lastDate: now.add(const Duration(days: 365 * 3)),
                        );
                        if (picked != null && mounted) {
                          setState(() => deadline = picked);
                        }
                      },
              ),
              if (widget.task == null ||
                  ['draft', 'open'].contains(widget.task!['status']))
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Publication'),
                  items: const [
                    DropdownMenuItem(
                      value: 'open',
                      child: Text('Publier maintenant'),
                    ),
                    DropdownMenuItem(
                      value: 'draft',
                      child: Text('Garder en brouillon'),
                    ),
                  ],
                  onChanged: (v) => setState(() => status = v!),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Enregistrement…' : 'Enregistrer'),
      ),
    ],
  );
}

class TaskDetailScreen extends StatefulWidget {
  final int id;
  const TaskDetailScreen({super.key, required this.id});
  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  bool busy = false;
  int revision = 0;
  Future<bool> action(
    Future<void> Function() operation, {
    String? success,
  }) async {
    if (busy) return false;
    setState(() => busy = true);
    final ok = await perform(context, operation, success: success);
    if (mounted) {
      setState(() {
        busy = false;
        if (ok) revision++;
      });
      if (ok) context.read<AppState>().changed();
    }
    return ok;
  }

  Future<void> chat(int id, String title) async {
    if (id > 0 && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(id: id, title: title),
        ),
      );
    }
  }

  Future<void> offer(Json task) async {
    final result = await fieldsDialog(
      context,
      'Votre proposition',
      {'amount': 'Votre prix (€)', 'message': 'Présentez votre proposition'},
      initial: {'amount': '${task['budget']}'},
    );
    if (result == null || !mounted) return;
    final amount = double.tryParse('${result['amount']}'.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      toast(context, 'Indiquez un prix positif.', error: true);
      return;
    }
    await action(() async {
      await context.read<AppState>().api.post('/tasks/${widget.id}/offers', {
        ...result,
        'amount': amount,
      });
    }, success: 'Votre proposition a été envoyée.');
  }

  Future<void> cancel() async {
    final result = await fieldsDialog(context, 'Demander une annulation', {
      'reason': 'Pourquoi souhaitez-vous annuler ?',
    }, submit: 'Envoyer');
    if (result != null && mounted) {
      await action(() async {
        await context.read<AppState>().api.post(
          '/tasks/${widget.id}/cancel',
          result,
        );
      }, success: 'La demande a été prise en compte.');
    }
  }

  Future<void> dispute() async {
    final result = await fieldsDialog(context, 'Ouvrir un litige', {
      'reason': 'Expliquez le désaccord',
    }, submit: 'Transmettre à la modération');
    if (result != null && mounted) {
      await action(() async {
        await context.read<AppState>().api.post(
          '/tasks/${widget.id}/disputes',
          result,
        );
      }, success: 'Le litige a été transmis.');
    }
  }

  Future<void> review() async {
    int rating = 5;
    final comment = TextEditingController();
    final result = await showDialog<Json>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('Évaluer la mission'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Votre évaluation sera visible sur le profil de l’autre participant.',
                ),
                const SizedBox(height: 16),
                Wrap(
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      tooltip: '${i + 1} étoile(s)',
                      onPressed: () => update(() => rating = i + 1),
                      icon: Icon(
                        i < rating ? Icons.star : Icons.star_border,
                        color: Colors.amber.shade700,
                      ),
                    ),
                  ),
                ),
                TextField(
                  controller: comment,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Commentaire (facultatif)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, {
                'rating': rating,
                'comment': comment.text.trim(),
              }),
              child: const Text('Publier mon avis'),
            ),
          ],
        ),
      ),
    );
    comment.dispose();
    if (result != null && mounted) {
      await action(() async {
        await context.read<AppState>().api.post(
          '/tasks/${widget.id}/reviews',
          result,
        );
      }, success: 'Merci, votre avis a été publié.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return PageFrame(
      title: 'Détail de la mission',
      child: RemoteView(
        refreshKey: '$revision-${app.revision}',
        load: () => app.api.get('/tasks/${widget.id}'),
        builder: (value, reload) {
          final task = obj(value);
          final owner = number(task['client_id']) == app.userId;
          final selected = number(task['worker_id']) == app.userId;
          final participant = owner || selected;
          final status = '${task['status']}';
          final client = obj(task['client']);
          final worker = obj(task['worker']);
          final myOffer = obj(task['my_offer']);
          final cancellation = obj(task['cancellation']);
          final reviews = rows(task['reviews']);
          final editable =
              owner && ['draft', 'open', 'in_discussion'].contains(status);
          final canReview =
              participant &&
              ['completed', 'reviewed'].contains(status) &&
              !reviews.any(
                (r) => number(r['author_id'] ?? r['reviewer_id']) == app.userId,
              );
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusChip(status),
                          Text(
                            '${task['category']}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${task['title']}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '${task['description']}',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 28,
                        runSpacing: 12,
                        children: [
                          Text(
                            money(task['budget']),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          _IconText(
                            Icons.location_on_outlined,
                            '${task['location']}',
                          ),
                          _IconText(
                            Icons.event_outlined,
                            'Avant le ${_date(task['deadline'])}',
                          ),
                        ],
                      ),
                      const Divider(height: 36),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: UserAvatar(client),
                        title: Text('${client['name'] ?? 'Client'}'),
                        subtitle: const Text('Mission publiée par'),
                        trailing: owner
                            ? const Chip(label: Text('Vous'))
                            : TextButton(
                                onPressed: () =>
                                    showWorkerProfile(context, client),
                                child: const Text('Voir le profil'),
                              ),
                      ),
                      if (worker.isNotEmpty)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(worker),
                          title: Text('${worker['name']}'),
                          subtitle: const Text('Travailleur sélectionné'),
                          trailing: selected
                              ? const Chip(label: Text('Vous'))
                              : null,
                        ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (editable)
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      final saved = await showDialog<bool>(
                                        context: context,
                                        builder: (_) => TaskForm(task: task),
                                      );
                                      if (saved == true && mounted) {
                                        app.changed();
                                        reload();
                                      }
                                    },
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Modifier'),
                            ),
                          if (owner &&
                              [
                                'cancelled',
                                'completed',
                                'reviewed',
                              ].contains(status))
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (!await confirm(
                                        context,
                                        'Republier une copie ?',
                                        'Un nouveau brouillon sera créé, sans les anciennes offres, conversations ni évaluations. Vous pourrez le modifier avant de le publier.',
                                      )) {
                                        return;
                                      }
                                      if (!mounted) return;
                                      int newId = 0;
                                      final created = await action(() async {
                                        final copy = obj(
                                          await app.api.post(
                                            '/tasks/${widget.id}/reopen',
                                          ),
                                        );
                                        newId = number(copy['id']);
                                      });
                                      if (context.mounted &&
                                          created &&
                                          newId > 0) {
                                        await Navigator.pushReplacement<
                                          void,
                                          void
                                        >(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                TaskDetailScreen(id: newId),
                                          ),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.copy_outlined),
                              label: const Text('Republier une copie'),
                            ),
                          if (owner && ['draft', 'open'].contains(status))
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (await confirm(
                                            context,
                                            'Supprimer la tâche ?',
                                            'Cette action supprimera la tâche non attribuée.',
                                          ) &&
                                          mounted) {
                                        final deleted = await action(() async {
                                          await app.api.delete(
                                            '/tasks/${widget.id}',
                                          );
                                        });
                                        if (context.mounted && deleted) {
                                          app.changed();
                                          Navigator.pop(context);
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Supprimer'),
                            ),
                          if (!owner &&
                              app.isWorker &&
                              ['open', 'in_discussion'].contains(status) &&
                              (myOffer.isEmpty ||
                                  [
                                    'withdrawn',
                                    'rejected',
                                  ].contains(myOffer['status'])))
                            FilledButton.icon(
                              onPressed: busy ? null : () => offer(task),
                              icon: const Icon(Icons.handshake_outlined),
                              label: const Text('Proposer mes services'),
                            ),
                          if (myOffer['status'] == 'pending')
                            OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => action(
                                      () async {
                                        await app.api.delete(
                                          '/offers/${myOffer['id']}',
                                        );
                                      },
                                      success:
                                          'Votre candidature a été retirée.',
                                    ),
                              child: const Text('Retirer ma proposition'),
                            ),
                          if (participant &&
                              number(task['conversation_id']) > 0)
                            FilledButton.icon(
                              onPressed: () => chat(
                                number(task['conversation_id']),
                                '${task['title']}',
                              ),
                              icon: const Icon(Icons.chat_bubble_outline),
                              label: const Text('Ouvrir le chat'),
                            ),
                          if (participant && status == 'assigned')
                            FilledButton(
                              onPressed: busy
                                  ? null
                                  : () => action(
                                      () async {
                                        await app.api.post(
                                          '/tasks/${widget.id}/start',
                                        );
                                      },
                                      success:
                                          'La mission est maintenant en cours.',
                                    ),
                              child: const Text('Commencer la mission'),
                            ),
                          if (owner && status == 'in_progress')
                            FilledButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (await confirm(
                                            context,
                                            'Valider la fin de mission ?',
                                            'Vous confirmez que le travail a été effectué.',
                                          ) &&
                                          mounted) {
                                        await action(
                                          () async {
                                            await app.api.post(
                                              '/tasks/${widget.id}/complete',
                                            );
                                          },
                                          success:
                                              'La mission est terminée. Vous pouvez laisser un avis.',
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Valider la fin'),
                            ),
                          if (canReview)
                            FilledButton.icon(
                              onPressed: busy ? null : review,
                              icon: const Icon(Icons.star_outline),
                              label: const Text('Laisser un avis'),
                            ),
                          if (participant &&
                              [
                                'draft',
                                'open',
                                'in_discussion',
                                'assigned',
                                'in_progress',
                              ].contains(status))
                            TextButton(
                              onPressed: busy ? null : cancel,
                              child: Text(
                                ['assigned', 'in_progress'].contains(status)
                                    ? 'Demander une annulation'
                                    : 'Annuler la tâche',
                              ),
                            ),
                          if (participant &&
                              ['assigned', 'in_progress'].contains(status))
                            TextButton(
                              onPressed: busy ? null : dispute,
                              child: const Text('Ouvrir un litige'),
                            ),
                          OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () => action(() async {
                                    await app.api.post('/favorites', {
                                      'type': 'task',
                                      'id': widget.id,
                                    });
                                  }),
                            icon: Icon(
                              _truth(task['is_favorite'])
                                  ? Icons.bookmark
                                  : Icons.bookmark_outline,
                            ),
                            label: const Text('Enregistrer'),
                          ),
                          if (!owner)
                            TextButton.icon(
                              onPressed: () => reportContent(
                                context,
                                app.api,
                                'task',
                                widget.id,
                              ),
                              icon: const Icon(Icons.flag_outlined),
                              label: const Text('Signaler'),
                            ),
                        ],
                      ),
                      if (busy)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: LinearProgressIndicator(),
                        ),
                    ],
                  ),
                ),
              ),
              if (myOffer.isNotEmpty)
                Card(
                  child: ListTile(
                    title: Text(
                      'Votre proposition : ${money(myOffer['amount'])}',
                    ),
                    subtitle: Text('${myOffer['message']}'),
                    trailing: StatusChip('${myOffer['status']}'),
                  ),
                ),
              if (cancellation.isNotEmpty &&
                  cancellation['status'] == 'pending')
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Une annulation est demandée',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${cancellation['reason'] ?? 'L’autre participant souhaite annuler cette mission.'}',
                        ),
                        const SizedBox(height: 12),
                        if (number(cancellation['requested_by']) != app.userId)
                          Wrap(
                            spacing: 12,
                            children: [
                              FilledButton(
                                onPressed: busy
                                    ? null
                                    : () => action(() async {
                                        await app.api.post(
                                          '/cancellations/${cancellation['id']}/respond',
                                          {'accept': true},
                                        );
                                      }),
                                child: const Text('Accepter l’annulation'),
                              ),
                              OutlinedButton(
                                onPressed: busy
                                    ? null
                                    : () => action(() async {
                                        await app.api.post(
                                          '/cancellations/${cancellation['id']}/respond',
                                          {'accept': false},
                                        );
                                      }),
                                child: const Text(
                                  'Refuser et ouvrir un litige',
                                ),
                              ),
                            ],
                          )
                        else
                          const Text(
                            'En attente de la réponse de l’autre participant.',
                          ),
                      ],
                    ),
                  ),
                ),
              if (owner) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
                  child: Text(
                    'Propositions reçues',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (rows(task['offers']).isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Aucune proposition pour le moment.'),
                    ),
                  ),
                ...rows(task['offers']).map(
                  (offer) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: UserAvatar(obj(offer['worker'])),
                            title: Text(
                              '${obj(offer['worker'])['name'] ?? 'Travailleur'}',
                            ),
                            subtitle: Text(money(offer['amount'])),
                            trailing: StatusChip('${offer['status']}'),
                            onTap: () => showWorkerProfile(
                              context,
                              obj(offer['worker']),
                            ),
                          ),
                          Text('${offer['message']}'),
                          if (offer['status'] == 'pending' &&
                              ['open', 'in_discussion'].contains(status))
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: FilledButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        if (!await confirm(
                                          context,
                                          'Sélectionner ce travailleur ?',
                                          'Une seule candidature peut être acceptée. Un chat privé sera ouvert.',
                                        )) {
                                          return;
                                        }
                                        if (!mounted) return;
                                        await action(() async {
                                          final result = obj(
                                            await app.api.post(
                                              '/offers/${offer['id']}/accept',
                                            ),
                                          );
                                          if (mounted) {
                                            await chat(
                                              number(result['conversation_id']),
                                              '${task['title']}',
                                            );
                                          }
                                        });
                                      },
                                child: const Text('Choisir ce travailleur'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (reviews.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
                  child: Text(
                    'Avis de la mission',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ...reviews.map(
                (review) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.star, color: Colors.amber),
                    title: Text(
                      '${review['rating']}/5 · ${obj(review['author'] ?? review['reviewer'])['name'] ?? 'Participant'}',
                    ),
                    subtitle: Text('${review['comment'] ?? ''}'),
                    trailing: IconButton(
                      tooltip: 'Signaler cet avis',
                      onPressed: () => reportContent(
                        context,
                        app.api,
                        'review',
                        number(review['id']),
                      ),
                      icon: const Icon(Icons.flag_outlined),
                    ),
                  ),
                ),
              ),
              if (status == 'disputed')
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'La mission est en litige. La modération examinera les éléments et rendra une décision.',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});
  @override
  State<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends State<WorkersScreen> {
  final search = TextEditingController(), location = TextEditingController();
  int revision = 0;
  @override
  void dispose() {
    search.dispose();
    location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return PageFrame(
      title: 'Des talents près de vous',
      subtitle: 'Découvrez les compétences et les profils des travailleurs.',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: TextField(
                    controller: search,
                    decoration: const InputDecoration(
                      labelText: 'Nom ou compétence',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onSubmitted: (_) => setState(() => revision++),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: location,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    onSubmitted: (_) => setState(() => revision++),
                  ),
                ),
                FilledButton(
                  onPressed: () => setState(() => revision++),
                  child: const Text('Rechercher'),
                ),
              ],
            ),
          ),
          Expanded(
            child: RemoteView(
              refreshKey: '$revision-${app.revision}',
              load: () => app.api.get('/workers', {
                'search': search.text.trim(),
                'location': location.text.trim(),
              }),
              builder: (value, reload) {
                final workers = rows(value);
                if (workers.isEmpty) {
                  return const EmptyState(
                    title: 'Aucun profil trouvé',
                    message: 'Essayez une autre recherche.',
                    icon: Icons.people_outline,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: workers.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final worker = workers[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(20),
                        leading: UserAvatar(worker, radius: 28),
                        title: Text(
                          '${worker['name']}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${worker['skills'] ?? 'Compétences à découvrir'}\n${worker['location'] ?? ''} · ${worker['rating_average'] ?? '—'}/5 (${worker['rating_count'] ?? 0} avis)',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showWorkerProfile(context, worker),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showWorkerProfile(BuildContext context, Json user) async {
  final app = context.read<AppState>();
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Row(
        children: [
          UserAvatar(user),
          const SizedBox(width: 12),
          Expanded(child: Text('${user['name'] ?? 'Profil'}')),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${user['location'] ?? 'Localisation non renseignée'}'),
              const SizedBox(height: 16),
              Text(
                '${user['bio'] ?? 'Ce profil n’a pas encore de présentation.'}',
              ),
              if (user['skills'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text('Compétences : ${user['skills']}'),
                ),
              if (user['experience'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Expérience : ${user['experience']}'),
                ),
              if (user['portfolio_url'] != null &&
                  '${user['portfolio_url']}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SelectableText('Portfolio : ${user['portfolio_url']}'),
                ),
              const Divider(height: 30),
              Text(
                'Évaluation : ${user['rating_average'] ?? '—'}/5 · ${user['rating_count'] ?? 0} avis',
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (number(user['id']) != app.userId)
          TextButton(
            onPressed: () =>
                reportContent(c, app.api, 'user', number(user['id'])),
            child: const Text('Signaler'),
          ),
        if (number(user['id']) != app.userId)
          TextButton(
            onPressed: () async {
              if (!await confirm(
                c,
                'Modifier le blocage ?',
                'Le blocage empêche les nouveaux messages et interactions. Si la personne est déjà bloquée, elle sera débloquée.',
              )) {
                return;
              }
              if (!c.mounted) return;
              await perform(c, () async {
                final response = obj(
                  await app.api.post('/blocks', {'user_id': user['id']}),
                );
                if (c.mounted) {
                  toast(
                    c,
                    _truth(response['blocked'])
                        ? 'Utilisateur bloqué.'
                        : 'Utilisateur débloqué.',
                  );
                }
                app.changed();
              });
            },
            child: const Text('Bloquer / débloquer'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}
