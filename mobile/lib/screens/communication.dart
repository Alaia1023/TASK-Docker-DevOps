import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import '../design.dart';
import 'tasks.dart';

String _time(dynamic value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return '';
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)} · ${two(date.hour)}:${two(date.minute)}';
}

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  List<Json>? _items;
  String? _error;
  bool _loading = false;
  bool _visible = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_visible && (ModalRoute.of(context)?.isCurrent ?? true)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    _loading = true;
    try {
      final items = rows(
        await context.read<AppState>().api.get('/conversations'),
      );
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Messages',
    actions: [
      IconButton(
        onPressed: _load,
        tooltip: 'Actualiser',
        icon: const Icon(Icons.refresh),
      ),
    ],
    child: _items == null
        ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(
                  title: 'Messages indisponibles',
                  message: _error!,
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Réessayer'),
                  ),
                ))
        : Column(
            children: [
              if (_error != null) _ConnectionNotice(message: _error!),
              Expanded(
                child: _items!.isEmpty
                    ? const EmptyState(
                        title: 'Pas encore de conversation',
                        message:
                            'Sélectionnez une offre ou acceptez une demande du marketplace pour démarrer un échange.',
                        icon: Icons.forum_outlined,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _items!.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final conversation = _items![index];
                            final other = obj(conversation['other_user']);
                            final last = conversation['last_message'];
                            final preview = last is Map
                                ? '${last['body'] ?? ''}'
                                : '${last ?? 'Commencez la conversation'}';
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                leading: UserAvatar(other),
                                title: Text(
                                  '${conversation['title'] ?? other['name'] ?? 'Conversation'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${other['name'] ?? ''}\n$preview',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                isThreeLine: true,
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ChatScreen(
                                        id: number(conversation['id']),
                                        title:
                                            '${conversation['title'] ?? 'Conversation'}',
                                      ),
                                    ),
                                  );
                                  _load();
                                },
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
  );
}

class ChatScreen extends StatefulWidget {
  final int id;
  final String title;
  const ChatScreen({super.key, required this.id, this.title = 'Conversation'});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  List<Json>? _messages;
  String? _error;
  bool _busy = false, _loading = false, _visible = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_visible && (ModalRoute.of(context)?.isCurrent ?? true)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
  }

  Future<void> _load({bool forceScroll = false}) async {
    if (_loading || !mounted) return;
    _loading = true;
    final wasBottom =
        !_scroll.hasClients ||
        _scroll.position.maxScrollExtent - _scroll.offset < 100;
    try {
      final messages = rows(
        await context.read<AppState>().api.get(
          '/conversations/${widget.id}/messages',
        ),
      );
      messages.sort((a, b) => number(a['id']).compareTo(number(b['id'])));
      if (mounted) {
        final changed =
            _messages == null ||
            (_messages!.isEmpty ? 0 : number(_messages!.last['id'])) !=
                (messages.isEmpty ? 0 : number(messages.last['id']));
        setState(() {
          _messages = messages;
          _error = null;
        });
        if ((wasBottom && changed) || forceScroll) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scroll.hasClients) {
              _scroll.animateTo(
                _scroll.position.maxScrollExtent,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
              );
            }
          });
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _loading = false;
    }
  }

  Future<void> _send() async {
    final body = _composer.text.trim();
    if (body.isEmpty || _busy) return;
    if (body.length > 5000) {
      toast(
        context,
        'Le message doit contenir au maximum 5 000 caractères.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    final success = await perform(context, () async {
      await context.read<AppState>().api.post(
        '/conversations/${widget.id}/messages',
        {'body': body},
      );
    });
    if (success) {
      _composer.clear();
      await _load(forceScroll: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _messageMenu(Json message, String choice) async {
    final state = context.read<AppState>();
    if (choice == 'report') {
      await reportContent(context, state.api, 'message', number(message['id']));
      return;
    }
    if (choice == 'block' && number(message['sender_id']) != state.userId) {
      final accepted = await confirm(
        context,
        'Bloquer ce contact ?',
        'Le blocage empêche les nouvelles interactions. Cette action permet aussi de lever un blocage déjà actif.',
      );
      if (accepted && mounted) {
        await perform(context, () async {
          final result = obj(
            await state.api.post('/blocks', {
              'user_id': number(message['sender_id']),
            }),
          );
          if (mounted) {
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
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final colors = Theme.of(context).colorScheme;
    return PageFrame(
      title: widget.title,
      actions: [
        IconButton(
          onPressed: _load,
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh),
        ),
      ],
      child: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: .4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: TaskPalette.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Échange privé · actualisation automatique toutes les 5 secondes',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) _ConnectionNotice(message: _error!),
          Expanded(
            child: _messages == null
                ? (_error == null
                      ? const Center(child: CircularProgressIndicator())
                      : EmptyState(
                          title: 'Conversation indisponible',
                          message: _error!,
                          action: FilledButton(
                            onPressed: _load,
                            child: const Text('Réessayer'),
                          ),
                        ))
                : _messages!.isEmpty
                ? const EmptyState(
                    title: 'Le début d’un échange',
                    message:
                        'Présentez-vous et précisez les prochaines étapes de la mission.',
                    icon: Icons.chat_bubble_outline,
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(20),
                    itemCount: _messages!.length,
                    itemBuilder: (context, index) {
                      final message = _messages![index];
                      final mine = number(message['sender_id']) == state.userId;
                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 630),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.fromLTRB(20, 10, 12, 16),
                            decoration: BoxDecoration(
                              color: mine ? colors.primary : colors.surface,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(20),
                                topRight: const Radius.circular(20),
                                bottomLeft: Radius.circular(mine ? 20 : 5),
                                bottomRight: Radius.circular(mine ? 5 : 20),
                              ),
                              border: mine
                                  ? null
                                  : Border.all(
                                      color: colors.outlineVariant.withValues(
                                        alpha: .7,
                                      ),
                                    ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        mine
                                            ? 'Vous'
                                            : '${obj(message['sender'])['name'] ?? 'Votre contact'}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: mine
                                              ? colors.onPrimary
                                              : colors.primary,
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      iconColor: mine
                                          ? colors.onPrimary.withValues(
                                              alpha: .8,
                                            )
                                          : colors.onSurfaceVariant,
                                      tooltip: 'Options du message',
                                      onSelected: (choice) =>
                                          _messageMenu(message, choice),
                                      itemBuilder: (_) => [
                                        const PopupMenuItem(
                                          value: 'report',
                                          child: Text('Signaler'),
                                        ),
                                        if (!mine)
                                          const PopupMenuItem(
                                            value: 'block',
                                            child: Text(
                                              'Bloquer / débloquer le contact',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                SelectableText(
                                  '${message['body'] ?? ''}',
                                  style: TextStyle(
                                    color: mine
                                        ? colors.onPrimary
                                        : colors.onSurface,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _time(message['created_at']),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: mine
                                            ? colors.onPrimary.withValues(
                                                alpha: .65,
                                              )
                                            : colors.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.outlineVariant)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 5000,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        hintText: 'Écrire un message…',
                        counterText: '',
                      ),
                      enabled: !_busy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.filled(
                    onPressed: _busy ? null : _send,
                    tooltip: 'Envoyer',
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  List<Json>? _items;
  String? _error;
  bool _loading = false, _onlyUnread = false, _visible = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_visible && (ModalRoute.of(context)?.isCurrent ?? true)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    _loading = true;
    try {
      final value = rows(
        await context.read<AppState>().api.get('/notifications', {
          if (_onlyUnread) 'unread': 1,
        }),
      );
      if (mounted) {
        setState(() {
          _items = value;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _loading = false;
    }
  }

  Future<void> _open(Json notification) async {
    final state = context.read<AppState>();
    final success = await perform(context, () async {
      await state.api.post('/notifications/${notification['id']}/read');
    });
    if (!success || !mounted) return;
    final type = '${notification['target_type'] ?? ''}';
    final id = number(notification['target_id']);
    if (id > 0 && type == 'task') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TaskDetailScreen(id: id)),
      );
    }
    if (mounted && id > 0 && type == 'conversation') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatScreen(id: id)),
      );
    }
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Notifications',
    actions: [
      IconButton(
        onPressed: _load,
        tooltip: 'Actualiser',
        icon: const Icon(Icons.refresh),
      ),
    ],
    child: Column(
      children: [
        SwitchListTile(
          title: const Text('Afficher seulement les non lues'),
          value: _onlyUnread,
          onChanged: (value) {
            setState(() => _onlyUnread = value);
            _load();
          },
        ),
        if (_error != null) _ConnectionNotice(message: _error!),
        Expanded(
          child: _items == null
              ? (_error == null
                    ? const Center(child: CircularProgressIndicator())
                    : EmptyState(
                        title: 'Notifications indisponibles',
                        message: _error!,
                        action: FilledButton(
                          onPressed: _load,
                          child: const Text('Réessayer'),
                        ),
                      ))
              : _items!.isEmpty
              ? const EmptyState(
                  title: 'Vous êtes à jour',
                  message: 'Vos prochaines notifications apparaîtront ici.',
                  icon: Icons.notifications_none,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: _items!.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = _items![index];
                      final unread = item['read_at'] == null;
                      return Card(
                        color: unread
                            ? Theme.of(context).colorScheme.primaryContainer
                                  .withValues(alpha: .4)
                            : null,
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: Icon(
                            unread
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_none,
                          ),
                          title: Text(
                            '${item['title'] ?? 'Notification'}',
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            '${item['body'] ?? ''}\n${_time(item['created_at'])}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(item),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );
}

class _ConnectionNotice extends StatelessWidget {
  final String message;
  const _ConnectionNotice({required this.message});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    color: Theme.of(context).colorScheme.errorContainer,
    child: Text(
      'Actualisation interrompue : $message',
      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
    ),
  );
}
