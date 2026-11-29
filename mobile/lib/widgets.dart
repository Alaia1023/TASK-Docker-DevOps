import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'design.dart';

const categories = [
  'Bricolage',
  'Maison',
  'Informatique',
  'Cours',
  'Jardinage',
  'Transport',
  'Création',
  'Autre',
];
const statusLabels = {
  'draft': 'Brouillon',
  'open': 'Ouverte',
  'in_discussion': 'Offres reçues',
  'assigned': 'Attribuée',
  'in_progress': 'En cours',
  'completed': 'Terminée',
  'reviewed': 'Évaluée',
  'cancelled': 'Annulée',
  'disputed': 'En litige',
  'pending': 'En attente',
  'accepted': 'Acceptée',
  'rejected': 'Refusée',
  'withdrawn': 'Retirée',
};

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ),
  );
}

Future<bool> perform(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) toast(context, success);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, '$e', error: true);
    return false;
  }
}

Future<bool> confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    ) ??
    false;

class PageFrame extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  const PageFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canGoBack = Navigator.of(context).canPop();
    return Scaffold(
      appBar: canGoBack ? AppBar(title: Text(title)) : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(24, canGoBack ? 8 : 26, 24, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 620;
                    final heading = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!canGoBack) ...[
                          Text(
                            title,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: compact ? 24 : 28,
                            ),
                          ),
                        ],
                        if (subtitle != null) ...[
                          const SizedBox(height: 7),
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ],
                      ],
                    );
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          heading,
                          if (actions.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Wrap(spacing: 8, runSpacing: 8, children: actions),
                          ],
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: heading),
                        if (actions.isNotEmpty) const SizedBox(width: 24),
                        ...actions,
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String title, message;
  final IconData icon;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: .08),
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .08),
                width: 8,
              ),
            ),
            child: Icon(
              icon,
              size: 36,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 16), child: action),
        ],
      ),
    ),
  );
}

/// Reloadable asynchronous API view.
class RemoteView extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(dynamic data, VoidCallback reload) builder;
  final Object? refreshKey;
  const RemoteView({
    super.key,
    required this.load,
    required this.builder,
    this.refreshKey,
  });
  @override
  State<RemoteView> createState() => _RemoteViewState();
}

class _RemoteViewState extends State<RemoteView> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = widget.load();
  }

  @override
  void didUpdateWidget(RemoteView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) future = widget.load();
  }

  void reload() {
    if (mounted) setState(() => future = widget.load());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, s) {
      if (s.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (s.hasError) {
        return EmptyState(
          title: 'Chargement impossible',
          message: '${s.error}',
          icon: Icons.cloud_off_outlined,
          action: FilledButton.icon(
            onPressed: reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        );
      }
      return widget.builder(s.data, reload);
    },
  );
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = switch (status) {
      'completed' || 'reviewed' || 'accepted' => const Color(0xFF32876E),
      'cancelled' || 'rejected' || 'disputed' => const Color(0xFFC45B72),
      'pending' || 'in_discussion' => const Color(0xFFAA742B),
      'draft' || 'withdrawn' => const Color(0xFF8B849C),
      _ => dark ? TaskPalette.lilac : TaskPalette.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? .18 : .09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            statusLabels[status] ?? status,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  final Json user;
  final double radius;
  const UserAvatar(this.user, {super.key, this.radius = 22});
  @override
  Widget build(BuildContext context) {
    final url = user['avatar_url']?.toString();
    final name = user['name']?.toString() ?? '?';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first.toUpperCase())
        .join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF46335F)
          : TaskPalette.lavender,
      foregroundColor: Theme.of(context).colorScheme.primary,
      backgroundImage: url != null && url.startsWith('http')
          ? NetworkImage(url)
          : null,
      child: url == null || !url.startsWith('http')
          ? Text(
              initials.isEmpty ? '?' : initials,
              style: TextStyle(
                fontSize: radius * .57,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}

class Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool requiredField, obscure;
  final int lines;
  final TextInputType? keyboard;
  const Field(
    this.controller,
    this.label, {
    super.key,
    this.requiredField = true,
    this.obscure = false,
    this.lines = 1,
    this.keyboard,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      maxLines: lines,
      obscureText: obscure,
      keyboardType: keyboard,
      validator: (v) => requiredField && (v == null || v.trim().isEmpty)
          ? 'Ce champ est nécessaire.'
          : null,
    ),
  );
}

Future<Json?> fieldsDialog(
  BuildContext context,
  String title,
  Map<String, String> labels, {
  Json initial = const {},
  Set<String> optional = const {},
  String submit = 'Enregistrer',
}) async {
  final controllers = {
    for (final entry in labels.entries)
      entry.key: TextEditingController(
        text: initial[entry.key]?.toString() ?? '',
      ),
  };
  final form = GlobalKey<FormState>();
  final result = await showDialog<Json>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in labels.entries)
                  Field(
                    controllers[e.key]!,
                    e.value,
                    requiredField: !optional.contains(e.key),
                    lines:
                        [
                          'description',
                          'message',
                          'reason',
                          'details',
                          'notes',
                          'comment',
                          'bio',
                        ].contains(e.key)
                        ? 3
                        : 1,
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(c, {
                for (final e in controllers.entries) e.key: e.value.text.trim(),
              });
            }
          },
          child: Text(submit),
        ),
      ],
    ),
  );
  for (final c in controllers.values) {
    c.dispose();
  }
  return result;
}

Future<void> reportContent(
  BuildContext context,
  ApiClient api,
  String type,
  int id,
) async {
  final result = await fieldsDialog(
    context,
    'Signaler ce contenu',
    {'reason': 'Motif', 'details': 'Précisions (facultatif)'},
    optional: {'details'},
    submit: 'Envoyer le signalement',
  );
  if (result != null && context.mounted) {
    await perform(context, () async {
      await api.post('/reports', {
        ...result,
        'target_type': type,
        'target_id': id,
      });
    }, success: 'Signalement transmis à la modération.');
  }
}
