import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../design.dart';
import '../widgets.dart';
import 'tasks.dart';
import 'services.dart';
import 'communication.dart';
import 'profile.dart';
import 'admin.dart';
import 'dashboard.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;
  static const labels = [
    'Tableau de bord',
    'Missions',
    'Services',
    'Messages',
    'Mon profil',
  ];
  static const icons = [
    Icons.space_dashboard_outlined,
    Icons.work_outline_rounded,
    Icons.storefront_outlined,
    Icons.chat_bubble_outline_rounded,
    Icons.person_outline_rounded,
  ];

  void open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void select(int value) => setState(() => index = value);

  void shortcut(String value) {
    switch (value) {
      case 'mine':
        open(const TasksScreen(mine: true));
      case 'saved':
        open(const TasksScreen(favorites: true));
      case 'savedServices':
        open(const ServicesScreen(favorites: true));
      case 'interests':
        open(const InterestsScreen());
      case 'workers':
        open(const WorkersScreen());
      case 'myServices':
        open(const ServicesScreen(mine: true));
      case 'admin':
        open(const AdminScreen());
      case 'logout':
        perform(context, context.read<AppState>().logout);
    }
  }

  Widget sidebar(AppState state) => Container(
    width: 236,
    color: TaskPalette.sidebar,
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 32, 24, 29),
            child: Row(
              children: [
                _TaskMark(),
                SizedBox(width: 12),
                Text(
                  'task',
                  style: TextStyle(
                    fontSize: 30,
                    letterSpacing: -1.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '.',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: TaskPalette.lilac,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  sectionLabel('VOTRE ESPACE'),
                  for (var i = 0; i < labels.length; i++)
                    navTile(
                      labels[i],
                      icons[i],
                      selected: index == i,
                      onTap: () => select(i),
                    ),
                  const SizedBox(height: 25),
                  sectionLabel('MON ACTIVITÉ'),
                  navTile(
                    'Mes missions',
                    Icons.checklist_rounded,
                    onTap: () => shortcut('mine'),
                  ),
                  navTile(
                    'Mes favoris',
                    Icons.bookmark_border_rounded,
                    onTap: () => shortcut('saved'),
                  ),
                  navTile(
                    'Demandes reçues',
                    Icons.inbox_outlined,
                    onTap: () => shortcut('interests'),
                  ),
                  if (state.isWorker)
                    navTile(
                      'Mes services',
                      Icons.inventory_2_outlined,
                      onTap: () => shortcut('myServices'),
                    ),
                  const SizedBox(height: 25),
                  sectionLabel('COMMUNAUTÉ'),
                  navTile(
                    'Les talents',
                    Icons.people_outline_rounded,
                    onTap: () => shortcut('workers'),
                  ),
                  if (state.isAdmin)
                    navTile(
                      'Modération',
                      Icons.shield_outlined,
                      onTap: () => shortcut('admin'),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: navTile(
              'Se déconnecter',
              Icons.logout_rounded,
              onTap: () => shortcut('logout'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget sectionLabel(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(13, 0, 0, 12),
    child: Text(
      label,
      style: const TextStyle(
        color: Color(0xFF8F81AC),
        fontWeight: FontWeight.w600,
        letterSpacing: 1.5,
        fontSize: 11,
      ),
    ),
  );

  Widget navTile(
    String label,
    IconData icon, {
    bool selected = false,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Material(
      color: selected ? TaskPalette.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? Colors.white : const Color(0xFFB3A7CB),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? Colors.white : const Color(0xFFC6BBD9),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final showProfile = MediaQuery.sizeOf(context).width >= 850;
    final pages = [
      DashboardScreen(onNavigate: select),
      TasksScreen(key: ValueKey('tasks-${state.workerMode}')),
      const ServicesScreen(),
      const ConversationsScreen(),
      const ProfileScreen(),
    ];
    final surface = Theme.of(context).colorScheme.surface;
    return Scaffold(
      body: Row(
        children: [
          if (wide) sidebar(state),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: mobile ? 75 : 89,
                  padding: EdgeInsets.symmetric(horizontal: mobile ? 16 : 32),
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border(
                      bottom: BorderSide(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: .45),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        if (!wide)
                          const Padding(
                            padding: EdgeInsets.only(right: 14),
                            child: _TaskMark(size: 32),
                          ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mobile
                                    ? 'task.'
                                    : 'Mon espace / ${labels[index]}',
                                style: TextStyle(
                                  fontSize: mobile ? 24 : 14,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (state.isWorker && !mobile)
                          Padding(
                            padding: const EdgeInsets.only(right: 18),
                            child: Tooltip(
                              message: 'Changer de rôle',
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: Theme.of(context).dividerColor,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                ),
                                onPressed: state.toggleMode,
                                icon: Icon(
                                  state.workerMode
                                      ? Icons.construction_outlined
                                      : Icons.person_outline,
                                  size: 16,
                                ),
                                label: Text(
                                  state.workerMode
                                      ? 'Mode travailleur'
                                      : 'Mode client',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Notifications',
                          onPressed: () => open(const NotificationsScreen()),
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            size: 23,
                          ),
                        ),
                        if (showProfile)
                          Container(
                            height: 30,
                            width: 1,
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            color: Theme.of(context).dividerColor,
                          ),
                        if (showProfile) ...[
                          UserAvatar(state.user!, radius: 19),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 118,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${state.user!['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  state.isAdmin
                                      ? 'Modération'
                                      : state.workerMode
                                      ? 'Travailleur'
                                      : 'Compte client',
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
                        ],
                        PopupMenuButton<String>(
                          tooltip: 'Autres espaces',
                          icon: const Icon(Icons.more_horiz_rounded),
                          onSelected: (value) {
                            if (value == 'mode') {
                              state.toggleMode();
                            } else {
                              shortcut(value);
                            }
                          },
                          itemBuilder: (c) => [
                            if (state.isWorker && mobile)
                              PopupMenuItem(
                                value: 'mode',
                                child: Text(
                                  state.workerMode
                                      ? 'Passer en mode client'
                                      : 'Passer en mode travailleur',
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'mine',
                              child: Text('Mes missions'),
                            ),
                            const PopupMenuItem(
                              value: 'saved',
                              child: Text('Missions enregistrées'),
                            ),
                            const PopupMenuItem(
                              value: 'savedServices',
                              child: Text('Services enregistrés'),
                            ),
                            const PopupMenuItem(
                              value: 'interests',
                              child: Text('Demandes de contact'),
                            ),
                            const PopupMenuItem(
                              value: 'workers',
                              child: Text('Trouver un travailleur'),
                            ),
                            if (state.isWorker)
                              const PopupMenuItem(
                                value: 'myServices',
                                child: Text('Mes services'),
                              ),
                            if (state.isAdmin)
                              const PopupMenuItem(
                                value: 'admin',
                                child: Text('Modération'),
                              ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'logout',
                              child: Text('Se déconnecter'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: pages[index]),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              height: 76,
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationDestination(
                    icon: Icon(icons[i], size: 21),
                    label: [
                      'Accueil',
                      'Missions',
                      'Services',
                      'Messages',
                      'Profil',
                    ][i],
                  ),
              ],
            ),
    );
  }
}

class _TaskMark extends StatelessWidget {
  final double size;
  const _TaskMark({this.size = 36});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: TaskPalette.primary,
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: Icon(Icons.bolt_rounded, color: Colors.white, size: size * .65),
  );
}
