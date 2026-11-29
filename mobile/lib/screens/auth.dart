import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../design.dart';
import '../widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      phone = TextEditingController(),
      skills = TextEditingController(),
      bio = TextEditingController(),
      location = TextEditingController();
  bool register = false, worker = false, busy = false, showPassword = false;
  String? error;

  @override
  void dispose() {
    for (final controller in [
      name,
      email,
      password,
      phone,
      skills,
      bio,
      location,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    final state = context.read<AppState>();
    try {
      if (register) {
        await state.register({
          'name': name.text.trim(),
          'email': email.text.trim(),
          'phone': phone.text.trim(),
          'password': password.text,
          'password_confirmation': password.text,
          'is_worker': worker,
          'skills': skills.text.trim(),
          'bio': bio.text.trim(),
          'location': location.text.trim(),
        });
      } else {
        await state.login(email.text.trim(), password.text);
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void changeRegister(bool value) {
    if (busy) return;
    setState(() {
      register = value;
      error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF171321) : TaskPalette.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 980;
          if (!desktop) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _CompactBrand(),
                        const SizedBox(height: 24),
                        _formCard(context, compact: true),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(flex: 54, child: _BrandPanel()),
                const SizedBox(width: 24),
                Expanded(
                  flex: 46,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: dark
                          ? Theme.of(context).colorScheme.surface
                          : Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: dark
                            ? Colors.white.withValues(alpha: .06)
                            : TaskPalette.border,
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: constraints.maxWidth < 1200 ? 28 : 48,
                              vertical: 32,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(height: 14),
                                _formCard(context),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _formCard(BuildContext context, {bool compact = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final formBody = AutofillGroup(
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              register ? 'Créer un compte' : 'Se connecter',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontSize: compact ? 31 : 39,
                height: 1.14,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
              ),
            ),
            const SizedBox(height: 28),
            if (error != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 19,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (register) Field(name, 'Nom complet'),
            TextFormField(
              controller: email,
              decoration: const InputDecoration(
                labelText: 'Adresse e-mail',
                prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
              ),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              validator: (v) =>
                  v != null &&
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                  ? null
                  : 'Saisir une adresse e-mail valide.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: password,
              decoration: InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                suffixIcon: IconButton(
                  tooltip: showPassword
                      ? 'Masquer le mot de passe'
                      : 'Afficher le mot de passe',
                  onPressed: () => setState(() => showPassword = !showPassword),
                  icon: Icon(
                    showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                ),
              ),
              obscureText: !showPassword,
              autofillHints: [
                register ? AutofillHints.newPassword : AutofillHints.password,
              ],
              validator: (v) => v == null || v.length < (register ? 10 : 1)
                  ? 'Au moins ${register ? 10 : 1} caractères.'
                  : null,
              onFieldSubmitted: (_) {
                if (!busy) submit();
              },
            ),
            const SizedBox(height: 16),
            if (register) ...[
              Field(
                phone,
                'Téléphone (facultatif)',
                requiredField: false,
                keyboard: TextInputType.phone,
              ),
              Field(location, 'Ville', requiredField: false),
              Material(
                color: dark
                    ? TaskPalette.primary.withValues(alpha: .12)
                    : const Color(0xFFF7F4FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: dark ? Colors.white12 : TaskPalette.border,
                  ),
                ),
                child: SwitchListTile(
                  title: const Text(
                    'Je souhaite aussi travailler',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Faire découvrir mes compétences',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: worker,
                  onChanged: busy ? null : (v) => setState(() => worker = v),
                ),
              ),
              const SizedBox(height: 16),
              if (worker) ...[
                Field(skills, 'Compétences (séparées par des virgules)'),
                Field(bio, 'Présentez vos services', lines: 3),
              ],
            ],
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: busy ? null : submit,
                style: FilledButton.styleFrom(
                  backgroundColor: TaskPalette.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: busy
                    ? const SizedBox(
                        width: 21,
                        height: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        register ? 'Créer mon compte' : 'Se connecter',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: busy ? null : () => changeRegister(!register),
              child: Text(
                register
                    ? 'Déjà un compte ? Se connecter'
                    : 'Nouveau ici ? Créer un compte',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: compact
          ? Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: dark
                    ? Theme.of(context).colorScheme.surface
                    : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: dark ? Colors.white10 : TaskPalette.border,
                ),
              ),
              child: formBody,
            )
          : formBody,
    );
  }
}

class _CompactBrand extends StatelessWidget {
  const _CompactBrand();
  @override
  Widget build(BuildContext context) => const _TaskMark();
}

class _TaskMark extends StatelessWidget {
  final bool inverse;
  const _TaskMark({this.inverse = false});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: inverse
              ? Colors.white.withValues(alpha: .16)
              : TaskPalette.primary,
          borderRadius: BorderRadius.circular(11),
          border: inverse
              ? Border.all(color: Colors.white.withValues(alpha: .2))
              : null,
        ),
        child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
      ),
      const SizedBox(width: 10),
      Text(
        'TASK.',
        style: TextStyle(
          fontSize: 26,
          letterSpacing: -1.1,
          fontWeight: FontWeight.w900,
          color: inverse ? Colors.white : TaskPalette.primary,
        ),
      ),
    ],
  );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7953DF), Color(0xFF5D36BA), Color(0xFF35235C)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _PanelTexture())),
          Padding(
            padding: const EdgeInsets.fromLTRB(42, 38, 42, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _TaskMark(inverse: true),
                const SizedBox(height: 42),
                const Text(
                  'Un coup de main.\nUn vrai talent.',
                  style: TextStyle(
                    fontSize: 45,
                    height: 1.12,
                    letterSpacing: -1.7,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 28),
                const Expanded(
                  child: ExcludeSemantics(child: _TalentIllustration()),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _TalentIllustration extends StatelessWidget {
  const _TalentIllustration();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final h = size.maxHeight;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: AspectRatio(
            aspectRatio: 1.25,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _OrbitPainter()),
                ),
                Align(
                  alignment: const Alignment(.38, -.35),
                  child: Transform.rotate(
                    angle: -.08,
                    child: Container(
                      width: h < 260 ? 175 : 206,
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F5FF),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x30251948),
                            blurRadius: 25,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _ArtIcon(Icons.auto_awesome_rounded),
                              SizedBox(width: 9),
                              Expanded(child: _ArtLine(width: 75)),
                            ],
                          ),
                          SizedBox(height: 16),
                          _ArtLine(width: 100),
                          SizedBox(height: 7),
                          _ArtLine(width: 135),
                          SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: TaskPalette.primary,
                                size: 16,
                              ),
                              SizedBox(width: 6),
                              Expanded(child: _ArtLine(width: 95)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(-.68, .5),
                  child: Transform.rotate(
                    angle: .075,
                    child: Container(
                      width: 189,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F0FF),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x25251948),
                            blurRadius: 20,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: Color(0xFFE6DBFF),
                            child: Icon(
                              Icons.handshake_outlined,
                              size: 19,
                              color: TaskPalette.primary,
                            ),
                          ),
                          SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ArtLine(width: 72),
                                SizedBox(height: 3),
                                _ArtLine(width: 94),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ArtIcon extends StatelessWidget {
  final IconData icon;
  const _ArtIcon(this.icon);
  @override
  Widget build(BuildContext context) => Container(
    width: 35,
    height: 35,
    decoration: BoxDecoration(
      color: const Color(0xFFE6DAFF),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Icon(icon, size: 20, color: TaskPalette.primary),
  );
}

class _ArtLine extends StatelessWidget {
  final double width;
  const _ArtLine({required this.width});
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 6,
    decoration: BoxDecoration(
      color: const Color(0xFFE7E0F4),
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _PanelTexture extends CustomPainter {
  const _PanelTexture();
  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader =
          const RadialGradient(
            colors: [Color(0x207FC9FF), Color(0x007FC9FF)],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width, size.height * .15),
              radius: size.width,
            ),
          );
    canvas.drawRect(Offset.zero & size, glow);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .055);
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(size.width * 1.05, size.height * .12),
        130 + i * 56,
        ring,
      );
    }
    final dots = Paint()..color = Colors.white.withValues(alpha: .09);
    for (var x = 18.0; x < size.width; x += 22) {
      for (var y = size.height * .65; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), .8, dots);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .48, size.height * .49);
    final radius = size.width * .29;
    final shadow = Paint()
      ..shader =
          const RadialGradient(
            colors: [Color(0x400D052C), Color(0x000D052C)],
          ).createShader(
            Rect.fromCenter(
              center: center + Offset(0, radius * .85),
              width: radius * 3,
              height: radius * 1.2,
            ),
          );
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, radius * .85),
        width: radius * 3,
        height: radius * 1.2,
      ),
      shadow,
    );
    final planet = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.65, -.65),
        radius: 1.2,
        colors: [Color(0xFFEAE0FF), Color(0xFFB69AEA), Color(0xFF7954CA)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, planet);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.38);
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0xFFDBCAFF).withValues(alpha: .58);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 3.3,
        height: radius * 1.2,
      ),
      orbit,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 3.3,
        height: radius * 1.2,
      ),
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFFE2D3FF),
    );
    canvas.restore();
    final accent = center + Offset(-radius * 1.15, -radius * .85);
    final marble = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.4, -.4),
        colors: [Color(0xFFFFDBC8), Color(0xFFF0A78E)],
      ).createShader(Rect.fromCircle(center: accent, radius: radius * .24));
    canvas.drawCircle(accent, radius * .24, marble);
    canvas.drawCircle(
      center + Offset(radius * 1.34, radius * .58),
      radius * .085,
      Paint()..color = const Color(0xFFB6E8D4),
    );
    final spark = Paint()..color = const Color(0xFFE4D7FF);
    final p = center + Offset(radius * 1.12, -radius * .8);
    canvas.drawLine(
      p - const Offset(5, 0),
      p + const Offset(5, 0),
      spark..strokeWidth = 1.5,
    );
    canvas.drawLine(p - const Offset(0, 5), p + const Offset(0, 5), spark);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
