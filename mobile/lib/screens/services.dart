import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import '../design.dart';
import 'communication.dart';

class ServicesScreen extends StatefulWidget {
  final bool mine, favorites;
  const ServicesScreen({super.key, this.mine = false, this.favorites = false});
  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final _search = TextEditingController(), _location = TextEditingController();
  String _category = '';
  int _refresh = 0;
  @override
  void dispose() {
    _search.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _edit([Json? service]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _ServiceEditor(service: service)),
    );
    if (result == true && mounted) setState(() => _refresh++);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final title = widget.mine
        ? 'Mes services'
        : widget.favorites
        ? 'Services enregistrés'
        : 'Services';
    return PageFrame(
      title: title,
      actions: [
        if (state.isWorker && state.workerMode)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: const Text('Publier un service'),
            ),
          ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: width < 640 ? width : width * .34,
                      child: TextField(
                        controller: _search,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          labelText: 'Trouver un service',
                        ),
                        onSubmitted: (_) => setState(() => _refresh++),
                      ),
                    ),
                    SizedBox(
                      width: width < 640 ? (width - 12) / 2 : width * .22,
                      child: TextField(
                        controller: _location,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.place_outlined),
                          labelText: 'Ville',
                        ),
                        onSubmitted: (_) => setState(() => _refresh++),
                      ),
                    ),
                    SizedBox(
                      width: width < 640 ? (width - 12) / 2 : width * .22,
                      child: DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Catégorie',
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Toutes'),
                          ),
                          ...categories.map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _category = v ?? '';
                          _refresh++;
                        }),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => setState(() => _refresh++),
                      icon: const Icon(Icons.tune),
                      label: const Text('Filtrer'),
                    ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: RemoteView(
              refreshKey:
                  '$_refresh-${state.revision}-${widget.mine}-${widget.favorites}',
              load: () => state.api.get('/services', {
                'search': _search.text.trim(),
                'location': _location.text.trim(),
                'category': _category,
                if (widget.mine) 'mine': 1,
                if (widget.favorites) 'favorites': 1,
              }),
              builder: (data, reload) {
                final services = rows(data);
                if (services.isEmpty) {
                  return EmptyState(
                    title: widget.mine
                        ? 'Présentez votre savoir-faire'
                        : 'Aucun service pour ces filtres',
                    message: widget.mine
                        ? 'Publiez votre premier service pour recevoir des demandes de clients.'
                        : 'Essayez une autre ville ou une autre catégorie.',
                    icon: Icons.storefront_outlined,
                    action: state.isWorker && state.workerMode
                        ? FilledButton.icon(
                            onPressed: _edit,
                            icon: const Icon(Icons.add),
                            label: const Text('Publier un service'),
                          )
                        : null,
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) => RefreshIndicator(
                    onRefresh: () async {
                      reload();
                    },
                    child: GridView.builder(
                      padding: const EdgeInsets.all(24),
                      physics: const AlwaysScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: constraints.maxWidth >= 760 ? 2 : 1,
                        mainAxisExtent: 325,
                        crossAxisSpacing: 18,
                        mainAxisSpacing: 18,
                      ),
                      itemCount: services.length,
                      itemBuilder: (context, index) {
                        final service = services[index];
                        final worker = obj(service['worker']);
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ServiceDetailScreen(
                                    id: number(service['id']),
                                  ),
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
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer
                                              .withValues(alpha: .6),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.auto_awesome_outlined,
                                          color: TaskPalette.primary,
                                          size: 23,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Flexible(
                                        child: Text(
                                          '${service['category'] ?? 'Service'}',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        onPressed: () async {
                                          await perform(context, () async {
                                            await state.api.post('/favorites', {
                                              'type': 'service',
                                              'id': service['id'],
                                            });
                                            reload();
                                          });
                                        },
                                        tooltip: 'Enregistrer le service',
                                        icon: Icon(
                                          service['is_favorite'] == true
                                              ? Icons.bookmark
                                              : Icons.bookmark_border,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${service['title'] ?? ''}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${service['description'] ?? ''}',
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
                                    height: 28,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant
                                        .withValues(alpha: .6),
                                  ),
                                  Row(
                                    children: [
                                      UserAvatar(worker, radius: 16),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${worker['name'] ?? 'Travailleur'}\n${service['location'] ?? ''}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelMedium,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        money(service['price']),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              fontWeight: FontWeight.w800,
                                            ),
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

class ServiceDetailScreen extends StatefulWidget {
  final int id;
  const ServiceDetailScreen({super.key, required this.id});
  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  int _refresh = 0;
  bool _busy = false;
  Future<void> _act(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    await perform(context, action, success: success);
    if (mounted) {
      setState(() {
        _busy = false;
        _refresh++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return PageFrame(
      title: 'Détail du service',
      child: RemoteView(
        refreshKey: _refresh,
        load: () => state.api.get('/services/${widget.id}'),
        builder: (data, reload) {
          final service = obj(data), worker = obj(obj(data)['worker']);
          final owner = number(service['worker_id']) == state.userId;
          final colors = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  Chip(label: Text('${service['category'] ?? 'Service'}')),
                  Chip(
                    avatar: const Icon(Icons.place_outlined, size: 18),
                    label: Text('${service['location'] ?? ''}'),
                  ),
                  if (owner)
                    Chip(
                      avatar: const Icon(Icons.visibility_outlined, size: 18),
                      label: Text('${number(service['views'])} vues'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '${service['title'] ?? ''}',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                money(service['price']),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 24),
              SelectableText(
                '${service['description'] ?? ''}',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      UserAvatar(worker, radius: 30),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${worker['name'] ?? 'Travailleur'}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text('${worker['skills'] ?? ''}'),
                            if (worker['rating_count'] != null)
                              Text(
                                '★ ${worker['rating_average'] ?? '—'} · ${worker['rating_count']} avis',
                              ),
                          ],
                        ),
                      ),
                      if (!owner)
                        PopupMenuButton<String>(
                          tooltip: 'Actions du profil',
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'report',
                              child: Text('Signaler ce profil'),
                            ),
                            PopupMenuItem(
                              value: 'block',
                              child: Text('Bloquer / débloquer'),
                            ),
                          ],
                          onSelected: (value) async {
                            if (value == 'report') {
                              await reportContent(
                                context,
                                state.api,
                                'user',
                                number(service['worker_id']),
                              );
                              return;
                            }
                            if (value == 'block') {
                              final ok = await confirm(
                                context,
                                'Modifier le blocage de ce contact ?',
                                'Les nouvelles interactions seront empêchées si vous bloquez ce contact.',
                              );
                              if (ok && mounted) {
                                await _act(() async {
                                  final result = obj(
                                    await state.api.post('/blocks', {
                                      'user_id': service['worker_id'],
                                    }),
                                  );
                                  if (context.mounted) {
                                    toast(
                                      context,
                                      result['blocked'] == true
                                          ? 'Contact bloqué.'
                                          : 'Contact débloqué.',
                                    );
                                  }
                                });
                              }
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (!owner)
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final form = await fieldsDialog(
                                context,
                                'Présenter votre besoin',
                                {'message': 'Votre message (facultatif)'},
                                optional: {'message'},
                                submit: 'Envoyer la demande',
                              );
                              if (form != null && context.mounted) {
                                await _act(
                                  () async {
                                    await state.api.post(
                                      '/services/${widget.id}/interests',
                                      form,
                                    );
                                    state.changed();
                                  },
                                  success:
                                      'Demande envoyée. Le chat s’ouvrira après acceptation.',
                                );
                              }
                            },
                      icon: const Icon(Icons.waving_hand_outlined),
                      label: const Text('Demander ce service'),
                    ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _act(() async {
                            await state.api.post('/favorites', {
                              'type': 'service',
                              'id': widget.id,
                            });
                          }),
                    icon: Icon(
                      service['is_favorite'] == true
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                    label: Text(
                      service['is_favorite'] == true
                          ? 'Enregistré'
                          : 'Enregistrer',
                    ),
                  ),
                  if (owner)
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final edited = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      _ServiceEditor(service: service),
                                ),
                              );
                              if (edited == true && mounted) {
                                setState(() => _refresh++);
                              }
                            },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Modifier'),
                    ),
                  if (owner)
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final ok = await confirm(
                                context,
                                'Supprimer ce service ?',
                                'Il ne sera plus visible sur le marketplace.',
                              );
                              if (ok && context.mounted) {
                                final success = await perform(
                                  context,
                                  () async {
                                    await state.api.delete(
                                      '/services/${widget.id}',
                                    );
                                    state.changed();
                                  },
                                );
                                if (success && context.mounted) {
                                  Navigator.pop(context);
                                }
                              }
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Supprimer'),
                    ),
                  if (!owner)
                    TextButton.icon(
                      onPressed: () => reportContent(
                        context,
                        state.api,
                        'service',
                        widget.id,
                      ),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Signaler'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                owner
                    ? 'Retrouvez les demandes de clients dans « Demandes de service ».'
                    : 'La personne qui propose le service accepte ou refuse votre demande. Vos échanges restent privés.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ServiceEditor extends StatefulWidget {
  final Json? service;
  const _ServiceEditor({this.service});
  @override
  State<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends State<_ServiceEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title, _description, _price, _location;
  late String _category;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    final value = widget.service ?? {};
    _title = TextEditingController(text: '${value['title'] ?? ''}');
    _description = TextEditingController(text: '${value['description'] ?? ''}');
    _price = TextEditingController(text: '${value['price'] ?? ''}');
    _location = TextEditingController(text: '${value['location'] ?? ''}');
    final category = '${value['category'] ?? categories.first}';
    _category = categories.contains(category) ? category : 'Autre';
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy) return;
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    if (price == null || price < 0 || price > 1000000) {
      toast(
        context,
        'Indiquez un prix valide entre 0 et 1 000 000 €.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    final state = context.read<AppState>();
    final payload = {
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
      'price': price,
      'location': _location.text.trim(),
    };
    final success = await perform(context, () async {
      if (widget.service == null) {
        await state.api.post('/services', payload);
      } else {
        await state.api.patch('/services/${widget.service!['id']}', payload);
      }
      state.changed();
    });
    if (mounted) {
      setState(() => _busy = false);
      if (success) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: widget.service == null
        ? 'Publier un service'
        : 'Modifier le service',
    subtitle: 'Expliquez ce que vous proposez et le prix de votre prestation.',
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Field(_title, 'Titre du service'),
              Field(_description, 'Description de votre prestation', lines: 5),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _category = v!),
                ),
              ),
              Field(
                _price,
                'Prix (€)',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              Field(_location, 'Ville / zone d’intervention'),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(
                  _busy
                      ? 'Enregistrement…'
                      : widget.service == null
                      ? 'Publier le service'
                      : 'Enregistrer les modifications',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});
  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  int _refresh = 0;
  int? _busyId;
  Future<void> _respond(Json interest, bool accept) async {
    final state = context.read<AppState>();
    final id = number(interest['id']);
    if (_busyId != null) return;
    setState(() => _busyId = id);
    Json result = {};
    final success = await perform(context, () async {
      result = obj(
        await state.api.post('/interests/$id/respond', {'accept': accept}),
      );
      state.changed();
    }, success: accept ? 'Demande acceptée.' : 'Demande refusée.');
    if (!mounted) return;
    setState(() {
      _busyId = null;
      _refresh++;
    });
    final conversation = number(
      result['conversation_id'] ?? obj(result['interest'])['conversation_id'],
    );
    if (success && conversation > 0) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            id: conversation,
            title: '${obj(interest['service'])['title'] ?? 'Conversation'}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return PageFrame(
      title: 'Demandes de service',
      subtitle:
          'Retrouvez les demandes reçues et celles que vous avez envoyées.',
      actions: [
        IconButton(
          onPressed: () => setState(() => _refresh++),
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh),
        ),
      ],
      child: RemoteView(
        refreshKey: '$_refresh-${state.revision}',
        load: () => state.api.get('/interests'),
        builder: (data, reload) {
          final value = obj(data);
          final interests = data is List
              ? rows(data)
              : [...rows(value['incoming']), ...rows(value['outgoing'])];
          final unique = <int, Json>{
            for (final item in interests) number(item['id']): item,
          }.values.toList();
          if (unique.isEmpty) {
            return const EmptyState(
              title: 'Aucune demande pour le moment',
              message:
                  'Les clients peuvent manifester leur intérêt depuis le détail d’un service.',
              icon: Icons.handshake_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              reload();
            },
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: unique.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final interest = unique[index],
                    service = obj(unique[index]['service']);
                final requester = obj(
                  interest['requester'] ?? interest['client'],
                );
                final incoming =
                    number(service['worker_id'] ?? interest['worker_id']) ==
                    state.userId;
                final contact = incoming ? requester : obj(service['worker']);
                final status = '${interest['status'] ?? 'pending'}';
                final conversation = number(interest['conversation_id']);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            UserAvatar(contact),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    incoming
                                        ? 'Demande reçue'
                                        : 'Demande envoyée',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${contact['name'] ?? (incoming ? 'Client' : 'Travailleur')}',
                                  ),
                                ],
                              ),
                            ),
                            StatusChip(status),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${service['title'] ?? 'Service'}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if ('${interest['message'] ?? ''}'.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('${interest['message']}'),
                          ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            if (incoming && status == 'pending')
                              FilledButton.icon(
                                onPressed: _busyId != null
                                    ? null
                                    : () => _respond(interest, true),
                                icon: const Icon(Icons.check),
                                label: const Text('Accepter et discuter'),
                              ),
                            if (incoming && status == 'pending')
                              OutlinedButton(
                                onPressed: _busyId != null
                                    ? null
                                    : () => _respond(interest, false),
                                child: const Text('Refuser'),
                              ),
                            if (conversation > 0)
                              FilledButton.tonalIcon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      id: conversation,
                                      title:
                                          '${service['title'] ?? 'Conversation'}',
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.chat_outlined),
                                label: const Text('Ouvrir le chat'),
                              ),
                            if (number(service['id']) > 0)
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ServiceDetailScreen(
                                      id: number(service['id']),
                                    ),
                                  ),
                                ),
                                child: const Text('Voir le service'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
