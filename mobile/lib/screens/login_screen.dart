import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/api.dart';
import '../widgets/common.dart';

/// Un espace de connexion (Ministère, Institut, Étudiant, Entreprise).
class RoleSpace {
  const RoleSpace({
    required this.role,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
  });
  final String role; // rôle attendu côté serveur
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
}

const roleSpaces = <RoleSpace>[
  RoleSpace(
    role: 'admin',
    title: 'Ministère',
    subtitle: 'Accrédite les institutions',
    icon: Icons.account_balance,
    colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
  ),
  RoleSpace(
    role: 'university',
    title: 'Institut',
    subtitle: 'Émet et révoque les diplômes',
    icon: Icons.school,
    colors: [Color(0xFF5B21B6), Color(0xFF8B5CF6)],
  ),
  RoleSpace(
    role: 'student',
    title: 'Étudiant',
    subtitle: 'Consulte et partage ses diplômes',
    icon: Icons.person,
    colors: [Color(0xFF047857), Color(0xFF10B981)],
  ),
  RoleSpace(
    role: 'employer',
    title: 'Entreprise',
    subtitle: 'Vérifie et recrute',
    icon: Icons.business_center,
    colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
  ),
];

/// Pendant la transition carte -> en-tête, on anime seulement le fond coloré :
/// le texte et les icônes ne tiennent pas dans les tailles intermédiaires
/// (sinon Flutter affiche une bande « overflow » jaune et noire).
Widget _roleFlight(RoleSpace s) => Material(
      color: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: s.colors),
        ),
      ),
    );

// ---------------------------------------------------------------------------
// Page 1 : choix de l'espace
// ---------------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onLoggedIn});
  final VoidCallback onLoggedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  Future<void> _editServer() async {
    final ctrl = TextEditingController(text: Api.instance.baseUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adresse du serveur'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, keyboardType: TextInputType.url),
          const SizedBox(height: 8),
          const Text('Sur un vrai iPhone : l\'IP de ton Mac, ex. http://192.168.1.20:8000',
              style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('OK')),
        ],
      ),
    );
    if (url != null && url.isNotEmpty) {
      await Api.instance.setBaseUrl(url);
      if (mounted) setState(() {});
    }
  }

  void _open(RoleSpace space) {
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => RoleLoginScreen(space: space, onLoggedIn: widget.onLoggedIn),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1E4A), Color(0xFF1E4FA3), Color(0xFF0E7490)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        icon: const Icon(Icons.dns_outlined, color: Colors.white70),
                        tooltip: 'Serveur',
                        onPressed: _editServer,
                      ),
                    ),
                    const _AppearOnStart(delay: 0, child: _Header()),
                    const SizedBox(height: 28),
                    const _AppearOnStart(
                      delay: 150,
                      child: Text('Choisissez votre espace',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.88,
                      children: [
                        for (var i = 0; i < roleSpaces.length; i++)
                          _AppearOnStart(
                            delay: 250 + i * 120,
                            child: _RoleCard(space: roleSpaces[i], onTap: () => _open(roleSpaces[i])),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const _AppearOnStart(
                      delay: 800,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.link, color: Colors.white54, size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text('Diplômes sécurisés et infalsifiables',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white54, fontSize: 12)),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Image.asset('assets/logo.png', width: 104, height: 104),
        ),
      ),
      const SizedBox(height: 16),
      const Text('CertiChain',
          style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
      const SizedBox(height: 6),
      const Text('Le diplôme qui prouve lui-même qu\'il est vrai',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 15)),
    ]);
  }
}

class _RoleCard extends StatefulWidget {
  const _RoleCard({required this.space, required this.onTap});
  final RoleSpace space;
  final VoidCallback onTap;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.space;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        child: Hero(
          tag: 'role-${s.role}',
          flightShuttleBuilder: (_, __, ___, ____, _____) => _roleFlight(s),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: s.colors,
                ),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 8))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
                  child: Icon(s.icon, color: Colors.white, size: 30),
                ),
                const Spacer(),
                Text(s.title,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(s.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Petite animation d'apparition (fondu + glissement) au démarrage.
class _AppearOnStart extends StatelessWidget {
  const _AppearOnStart({required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = 500 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Page 2 : connexion dans l'espace choisi
// ---------------------------------------------------------------------------

class RoleLoginScreen extends StatefulWidget {
  const RoleLoginScreen({super.key, required this.space, required this.onLoggedIn});
  final RoleSpace space;
  final VoidCallback onLoggedIn;

  @override
  State<RoleLoginScreen> createState() => _RoleLoginScreenState();
}

class _RoleLoginScreenState extends State<RoleLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hidden = true;
  bool _remember = true;
  static const _store = FlutterSecureStorage();

  String get _key => 'saved-${widget.space.role}';

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final email = await _store.read(key: '$_key-email');
      final pass = await _store.read(key: '$_key-password');
      if (!mounted || email == null) return;
      setState(() {
        _email.text = email;
        _password.text = pass ?? '';
      });
    } catch (_) {}
  }

  Future<void> _saveOrForget(String email) async {
    try {
      if (_remember) {
        await _store.write(key: '$_key-email', value: email);
        await _store.write(key: '$_key-password', value: _password.text);
      } else {
        await _store.delete(key: '$_key-email');
        await _store.delete(key: '$_key-password');
      }
    } catch (_) {}
  }

  String _spaceName(String role) {
    for (final s in roleSpaces) {
      if (s.role == role) return s.title;
    }
    return role;
  }

  Future<void> _login() async {
    final email = _email.text.trim();
    if (email.isEmpty || _password.text.isEmpty) {
      _message('Champs manquants', 'Saisissez votre e-mail et votre mot de passe.', Icons.edit_note);
      return;
    }
    setState(() => _loading = true);
    try {
      await Api.instance.login(email, _password.text);
      final role = Api.instance.role;
      if (role != widget.space.role) {
        await Api.instance.logout();
        if (!mounted) return;
        _message(
          'Mauvais espace',
          'Ce compte appartient à l\'espace « ${_spaceName(role)} ».\n'
              'Ici, seuls les comptes « ${widget.space.title} » peuvent se connecter.',
          Icons.block,
        );
        return;
      }
      await _saveOrForget(email);
      TextInput.finishAutofillContext();
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      widget.onLoggedIn();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String title, String text, IconData icon) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(icon, color: widget.space.colors.first, size: 40),
        title: Text(title),
        content: Text(text, textAlign: TextAlign.center),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Compris'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.space;
    final main = s.colors.first;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      body: ListView(padding: EdgeInsets.zero, children: [
        Hero(
          tag: 'role-${s.role}',
          flightShuttleBuilder: (_, __, ___, ____, _____) => _roleFlight(s),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 4, 16, 36),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: s.colors),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
                    child: Icon(s.icon, color: Colors.white, size: 44),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text('Espace ${s.title}',
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 4),
                Center(child: Text(s.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 14))),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Connexion', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  decoration: _deco('E-mail', Icons.alternate_email, main),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: _hidden,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _login(),
                  decoration: _deco('Mot de passe', Icons.lock_outline, main).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                CheckboxListTile(
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v ?? false),
                  title: const Text('Se souvenir de moi'),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  activeColor: main,
                  dense: true,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: main,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _loading ? null : _login,
                    child: _loading
                        ? const SizedBox(
                            height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : const Text('Se connecter', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
              ]),
                ),
            ),
          ),
        ),
      ]),
    );
  }

  InputDecoration _deco(String label, IconData icon, Color color) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0xFFF4F6FB),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: 2),
        ),
      );
}
