import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../app_state.dart';
import '../design.dart';
import '../widgets.dart';
import 'tasks.dart';
import 'services.dart';
import 'communication.dart';

/// Overview of the authenticated user's activity.
class DashboardScreen extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const DashboardScreen({super.key, required this.onNavigate});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int refresh = 0;
  Future<Json> load() async {
    final api = context.read<AppState>().api;
    final results = await Future.wait([
      api.get('/tasks', {'mine': 1}),
      api.get('/notifications'),
      api.get('/conversations'),
      api.get('/services', {'mine': 1}),
    ]);
    return {
      'tasks': rows(results[0]),
      'notifications': rows(results[1]),
      'conversations': rows(results[2]),
      'services': rows(results[3]),
    };
  }

  void open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  Future<void> publish() async {
    final app = context.read<AppState>();
    if (app.workerMode) {
      widget.onNavigate(1);
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const TaskForm(),
    );
    if (saved == true && mounted) {
      app.changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final fullName = '${state.user?['name'] ?? ''}'.trim();
    final firstName = fullName.isEmpty ? 'vous' : fullName.split(' ').first;
    final theme = Theme.of(context);
    return RemoteView(
      refreshKey: '${state.revision}-$refresh-${state.workerMode}',
      load: load,
      builder: (data, reload) {
        final tasks = rows(data['tasks']),
            notifications = rows(data['notifications']),
            conversations = rows(data['conversations']),
            services = rows(data['services']);
        final active = tasks
            .where((t) => ['assigned', 'in_progress'].contains(t['status']))
            .length;
        final completed = tasks
            .where((t) => ['completed', 'reviewed'].contains(t['status']))
            .length;
        final unread = notifications.where((n) => n['read_at'] == null).length;
        final counts = <String, int>{
          'À pourvoir': tasks
              .where((t) => ['open', 'in_discussion'].contains(t['status']))
              .length,
          'En cours': active,
          'Terminées': completed,
          'Autres': tasks
              .where(
                (t) => ['draft', 'cancelled', 'disputed'].contains(t['status']),
              )
              .length,
        };
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => refresh++);
          },
          child: LayoutBuilder(
            builder: (context, limits) {
              final narrow = limits.maxWidth < 700;
              final generous = limits.maxWidth >= 1100;
              final inset = narrow ? 18.0 : 32.0;
              return ListView(
                padding: EdgeInsets.fromLTRB(inset, 29, inset, 28),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tableau de bord',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualiser le tableau de bord',
                        onPressed: reload,
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF8055E8), Color(0xFF6541CA)],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -45,
                          top: -90,
                          child: _ring(260, .08),
                        ),
                        Positioned(
                          right: 20,
                          bottom: -130,
                          child: _ring(300, .055),
                        ),
                        if (!narrow)
                          const Positioned(
                            right: 39,
                            top: 34,
                            child: _HeroMotif(),
                          ),
                        Padding(
                          padding: EdgeInsets.all(narrow ? 24 : 30),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                  right: narrow ? 0 : 150,
                                ),
                                child: Text(
                                  'Bonjour $firstName',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: narrow ? 24 : 28,
                                    height: 1.27,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.8,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Padding(
                                padding: EdgeInsets.only(
                                  right: narrow ? 0 : 150,
                                ),
                                child: Text(
                                  state.workerMode
                                      ? 'Consultez les missions et suivez vos échanges.'
                                      : 'Publiez une mission et suivez vos échanges.',
                                  style: const TextStyle(
                                    color: Color(0xFFE5DBFB),
                                    fontSize: 14,
                                    height: 1.7,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: TaskPalette.primaryDeep,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 17,
                                      ),
                                      minimumSize: const Size(0, 42),
                                    ),
                                    onPressed: publish,
                                    icon: Icon(
                                      state.workerMode
                                          ? Icons.search_rounded
                                          : Icons.add_rounded,
                                      size: 17,
                                    ),
                                    label: Text(
                                      state.workerMode
                                          ? 'Découvrir les missions'
                                          : 'Publier une mission',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 42),
                                    ),
                                    onPressed: () =>
                                        open(const TasksScreen(mine: true)),
                                    child: const Text(
                                      'Retrouver mes missions',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 23),
                  LayoutBuilder(
                    builder: (context, c) {
                      final columns = c.maxWidth >= 800 ? 4 : 2;
                      final width = (c.maxWidth - (columns - 1) * 14) / columns;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          _StatCard(
                            width: width,
                            title: 'Missions en cours',
                            value: '$active',
                            caption: 'Attribuées ou démarrées',
                            icon: Icons.work_outline_rounded,
                            tint: TaskPalette.primary,
                            onTap: () => open(const TasksScreen(mine: true)),
                          ),
                          _StatCard(
                            width: width,
                            title: 'Missions terminées',
                            value: '$completed',
                            caption: 'Livrées ou évaluées',
                            icon: Icons.task_alt_rounded,
                            tint: const Color(0xFF469E85),
                            onTap: () => open(const TasksScreen(mine: true)),
                          ),
                          _StatCard(
                            width: width,
                            title: 'Conversations',
                            value: '${conversations.length}',
                            caption: 'Échanges privés',
                            icon: Icons.chat_bubble_outline_rounded,
                            tint: const Color(0xFFDD9474),
                            onTap: () => widget.onNavigate(3),
                          ),
                          _StatCard(
                            width: width,
                            title: 'Notifications',
                            value: '$unread',
                            caption: 'Notifications non lues',
                            icon: Icons.notifications_none_rounded,
                            tint: const Color(0xFF7B99C7),
                            onTap: () => open(const NotificationsScreen()),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 26),
                  if (narrow) ...[
                    _recentTasks(context, tasks),
                    const SizedBox(height: 22),
                    _statusSummary(context, counts, tasks.length),
                    const SizedBox(height: 22),
                    _activity(context, notifications),
                    const SizedBox(height: 22),
                    _conversations(context, conversations),
                    const SizedBox(height: 22),
                    _services(context, services, state),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: generous ? 7 : 6,
                          child: Column(
                            children: [
                              _recentTasks(context, tasks),
                              const SizedBox(height: 22),
                              _activity(context, notifications),
                            ],
                          ),
                        ),
                        const SizedBox(width: 22),
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              _statusSummary(context, counts, tasks.length),
                              const SizedBox(height: 22),
                              _conversations(context, conversations),
                              const SizedBox(height: 22),
                              _services(context, services, state),
                            ],
                          ),
                        ),
                      ],
                    ),
                  if (tasks.length >= 100 ||
                      notifications.length >= 100 ||
                      conversations.length >= 100 ||
                      services.length >= 100) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Aperçu limité aux 100 derniers éléments.',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _ring(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        width: 36,
        color: Colors.white.withValues(alpha: alpha),
      ),
    ),
  );

  Widget _panel(
    BuildContext context,
    String title,
    String eyebrow,
    Widget child, {
    VoidCallback? onAll,
  }) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: Theme.of(context).dividerColor.withValues(alpha: .55),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(21, 21, 16, 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.2,
                      ),
                    ),
                    if (eyebrow.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        eyebrow,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onAll != null)
                TextButton(
                  onPressed: onAll,
                  child: const Text(
                    'Tout voir',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        child,
      ],
    ),
  );

  Widget _empty(BuildContext context, String text, IconData icon) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 3, 22, 25),
    child: Row(
      children: [
        Icon(icon, size: 24, color: TaskPalette.lilac),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _recentTasks(BuildContext context, List<Json> tasks) {
    final recent = [...tasks]
      ..sort((a, b) => number(b['id']).compareTo(number(a['id'])));
    return _panel(
      context,
      'Missions récentes',
      '',
      onAll: () => open(const TasksScreen(mine: true)),
      recent.isEmpty
          ? _empty(
              context,
              'Vous n’avez pas encore de mission.',
              Icons.work_outline_rounded,
            )
          : Column(
              children: [
                for (final task in recent.take(4))
                  InkWell(
                    onTap: () => open(TaskDetailScreen(id: number(task['id']))),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(21, 15, 21, 15),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Theme.of(
                              context,
                            ).dividerColor.withValues(alpha: .45),
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: TaskPalette.lavender,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: TaskPalette.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${task['title']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${task['category']} · ${task['location']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                money(task['budget']),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              _smallStatus('${task['status']}'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _smallStatus(String status) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: ['completed', 'reviewed'].contains(status)
          ? const Color(0xFFE9F5EF)
          : TaskPalette.lavender,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      statusLabels[status] ?? status,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: ['completed', 'reviewed'].contains(status)
            ? const Color(0xFF40896E)
            : TaskPalette.primaryDeep,
      ),
    ),
  );

  Widget _statusSummary(
    BuildContext context,
    Map<String, int> counts,
    int total,
  ) {
    final shades = [
      TaskPalette.primary,
      TaskPalette.lilac,
      TaskPalette.mint,
      TaskPalette.coral,
    ];
    return _panel(
      context,
      'Statut des missions',
      '',
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 21),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$total',
                  style: const TextStyle(
                    fontSize: 37,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    letterSpacing: -1.4,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    'missions au total',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 13,
                child: total == 0
                    ? Container(color: TaskPalette.lavender)
                    : Row(
                        children: [
                          for (var i = 0; i < counts.length; i++)
                            if (counts.values.elementAt(i) > 0)
                              Expanded(
                                flex: counts.values.elementAt(i),
                                child: Container(color: shades[i]),
                              ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            for (var i = 0; i < counts.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: shades[i],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        counts.keys.elementAt(i),
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      '${counts.values.elementAt(i)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _activity(BuildContext context, List<Json> notifications) => _panel(
    context,
    'Notifications récentes',
    '',
    onAll: () => open(const NotificationsScreen()),
    notifications.isEmpty
        ? _empty(
            context,
            'Aucune notification.',
            Icons.notifications_none_rounded,
          )
        : Column(
            children: [
              for (final n in notifications.take(4))
                InkWell(
                  onTap: () => open(const NotificationsScreen()),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(21, 5, 21, 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: n['read_at'] == null
                                ? TaskPalette.lavender
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            n['type']?.toString().contains('message') == true
                                ? Icons.chat_bubble_outline_rounded
                                : Icons.bolt_rounded,
                            size: 14,
                            color: TaskPalette.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${n['title']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${n['body'] ?? ''}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (n['read_at'] == null)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(top: 6, left: 10),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: TaskPalette.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );

  Widget _conversations(
    BuildContext context,
    List<Json> conversations,
  ) => _panel(
    context,
    'Conversations',
    '',
    onAll: () => widget.onNavigate(3),
    conversations.isEmpty
        ? _empty(
            context,
            'Aucune conversation.',
            Icons.chat_bubble_outline_rounded,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 17),
            child: Column(
              children: [
                for (final c in conversations.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () => open(
                        ChatScreen(
                          id: number(c['id']),
                          title: '${c['title'] ?? 'Conversation'}',
                        ),
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Row(
                        children: [
                          UserAvatar(obj(c['other_user']), radius: 17),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${obj(c['other_user'])['name'] ?? 'Votre interlocuteur'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${obj(c['last_message'])['body'] ?? c['title'] ?? ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: TaskPalette.muted,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );

  Widget _services(
    BuildContext context,
    List<Json> services,
    AppState state,
  ) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF352749)
          : TaskPalette.lavender,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.auto_awesome_outlined,
          color: TaskPalette.primary,
          size: 22,
        ),
        const SizedBox(height: 13),
        Text(
          state.isWorker ? 'Mes services' : 'Services',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Text(
          state.isWorker
              ? '${services.length} service${services.length > 1 ? 's' : ''} publié${services.length > 1 ? 's' : ''}.'
              : 'Consultez les services des travailleurs.',
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 15),
        TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 30),
            alignment: Alignment.centerLeft,
          ),
          onPressed: () {
            if (state.isWorker) {
              open(const ServicesScreen(mine: true));
            } else {
              widget.onNavigate(2);
            }
          },
          child: Text(
            state.isWorker ? 'Gérer mes services' : 'Voir les services',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _StatCard extends StatelessWidget {
  final double width;
  final String title, value, caption;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;
  const _StatCard({
    required this.width,
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.tint,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    key: ValueKey('dashboard-stat-$title'),
    width: width,
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: .55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 35,
                    height: 35,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, color: tint, size: 18),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.more_horiz_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 40,
                child: Text(
                  title,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 36,
                child: Text(
                  caption,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _HeroMotif extends StatelessWidget {
  const _HeroMotif();
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 125,
    height: 125,
    child: Stack(
      children: [
        Positioned(
          left: 18,
          top: 8,
          child: Transform.rotate(
            angle: -.14,
            child: Container(
              width: 78,
              height: 93,
              decoration: BoxDecoration(
                color: const Color(0xFFE6DCFF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.task_alt_rounded,
                    color: TaskPalette.primaryDeep,
                    size: 35,
                  ),
                  SizedBox(height: 11),
                  SizedBox(
                    width: 35,
                    child: Divider(color: TaskPalette.lilac, thickness: 4),
                  ),
                  SizedBox(
                    width: 24,
                    child: Divider(color: TaskPalette.lilac, thickness: 4),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 2,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: TaskPalette.coral,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF7650D9), width: 5),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
        ),
        const Positioned(
          left: 0,
          top: 12,
          child: Icon(Icons.add_rounded, color: Color(0xFFE1D3FF), size: 19),
        ),
        const Positioned(
          right: 0,
          top: 1,
          child: Icon(
            Icons.auto_awesome_rounded,
            color: Color(0xFFE1D3FF),
            size: 17,
          ),
        ),
      ],
    ),
  );
}
