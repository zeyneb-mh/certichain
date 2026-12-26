import 'dart:convert';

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
    colors: [Color(0xFF3E5C88), Color(0xFF5B7BA8)],
  ),
  RoleSpace(
    role: 'university',
    title: 'Institut',
    subtitle: 'Émet et révoque les diplômes',
    icon: Icons.school,
    colors: [Color(0xFF7A5C8E), Color(0xFF9A7FAE)],
  ),
  RoleSpace(
    role: 'student',
    title: 'Étudiant',
    subtitle: 'Consulte et partage ses diplômes',
    icon: Icons.person,
    colors: [Color(0xFF4F7F72), Color(0xFF6E9E90)],
  ),
  RoleSpace(
    role: 'employer',
    title: 'Entreprise',
    subtitle: 'Vérifie et recrute',
    icon: Icons.business_center,
    colors: [Color(0xFF9C7656), Color(0xFFB99472)],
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
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, Api.defaultBaseUrl), child: const Text('Par défaut')),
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
            colors: [Color(0xFFFBFAF7), Color(0xFFF1F3F7), Color(0xFFE9EEF4)],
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
                        icon: const Icon(Icons.dns_outlined, color: Color(0xFF5B6472)),
                        tooltip: 'Serveur',
                        onPressed: _editServer,
                      ),
                    ),
                    const _AppearOnStart(delay: 0, child: _Header()),
                    const SizedBox(height: 28),
                    const _AppearOnStart(
                      delay: 150,
                      child: Text('Choisissez votre espace',
                          style: TextStyle(color: Color(0xFF1F2A44), fontSize: 18, fontWeight: FontWeight.w600)),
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
                        Icon(Icons.link, color: Color(0xFF8A93A3), size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text('Diplômes sécurisés et infalsifiables',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF8A93A3), fontSize: 12)),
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
          boxShadow: const [BoxShadow(color: Color(0x261F2A44), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Image.asset('assets/logo.png', width: 104, height: 104),
        ),
      ),
      const SizedBox(height: 16),
      const Text('CertiChain',
          style: TextStyle(color: Color(0xFF1F2A44), fontSize: 34, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
      const SizedBox(height: 6),
      const Text('Le diplôme qui prouve lui-même qu\'il est vrai',
          textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF5B6472), fontSize: 15)),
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
                boxShadow: const [BoxShadow(color: Color(0x261F2A44), blurRadius: 18, offset: Offset(0, 8))],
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

  // ------------------------------------------------ comptes enregistrés sur ce téléphone
  // Les champs restent vides : un toucher sur « E-mail » propose les comptes enregistrés
  // de cet espace (stockage chiffré : Trousseau iOS / Keystore Android).

  List<Map<String, String>> _saved = [];

  Future<void> _loadSaved() async {
    try {
      final raw = await _store.read(key: '$_key-accounts');
      var list = <Map<String, String>>[];
      if (raw != null) {
        list = [for (final a in jsonDecode(raw) as List) Map<String, String>.from(a as Map)];
      } else {
        // ancienne version de l'app : un seul compte enregistré
        final email = await _store.read(key: '$_key-email');
        if (email != null) list = [{'email': email, 'password': await _store.read(key: '$_key-password') ?? ''}];
      }
      if (mounted) setState(() => _saved = list);
    } catch (_) {}
  }

  Future<void> _writeSaved() async {
    try {
      await _store.write(key: '$_key-accounts', value: jsonEncode(_saved));
      await _store.delete(key: '$_key-email');
      await _store.delete(key: '$_key-password');
    } catch (_) {}
  }

  Future<void> _saveOrForget(String email) async {
    _saved.removeWhere((a) => a['email'] == email);
    if (_remember) _saved.insert(0, {'email': email, 'password': _password.text});
    await _writeSaved();
  }

  Future<void> _pickAccount() async {
    if (_saved.isEmpty) return;
    final main = widget.space.colors.first;
    final picked = await showModalBottomSheet<Map<String, String>>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Comptes enregistrés · ${widget.space.title}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            for (final a in List.of(_saved))
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: main.withValues(alpha: 0.12),
                  child: Text(a['email']!.substring(0, 1).toUpperCase(), style: TextStyle(color: main)),
                ),
                title: Text(a['email']!),
                subtitle: const Text('Mot de passe enregistré'),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Oublier ce compte',
                  onPressed: () async {
                    _saved.removeWhere((x) => x['email'] == a['email']);
                    await _writeSaved();
                    setSheet(() {});
                    if (mounted) setState(() {});
                    if (_saved.isEmpty && ctx.mounted) Navigator.pop(ctx);
                  },
                ),
                onTap: () => Navigator.pop(ctx, a),
              ),
            ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFF3F4F6), child: Icon(Icons.person_add_alt)),
              title: const Text('Utiliser un autre compte'),
              onTap: () => Navigator.pop(ctx),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _email.text = picked['email']!;
      _password.text = picked['password'] ?? '';
    });
    FocusScope.of(context).unfocus();
  }

  String _spaceName(String role) {
    for (final s in roleSpaces) {
      if (s.role == role) return s.title;
    }
    return role;
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _login() async {
    final email = _email.text.trim().toLowerCase();
    if (email.isEmpty || _password.text.isEmpty) {
      _message('Champs manquants', 'Saisissez votre e-mail et votre mot de passe.', Icons.edit_note);
      return;
    }
    if (!_emailRe.hasMatch(email)) {
      _message('E-mail invalide', 'Vérifiez l\'adresse saisie (exemple : prenom.nom@ensi-uma.tn).', Icons.alternate_email);
      return;
    }
    setState(() => _loading = true);
    try {
      final pending = await Api.instance.login(email, _password.text, role: widget.space.role);
      if (pending != null) {
        if (mounted) setState(() => _loading = false);
        final ok = await _askCode(pending);
        if (!ok) return;
      }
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
    } on ApiException catch (e) {
      if (!mounted) return;
      final text = '$e';
      if (text.startsWith('Mauvais espace')) {
        _message('Mauvais espace',
            '${text.replaceFirst('Mauvais espace : ', '')}\nIci, seuls les comptes « ${widget.space.title} » peuvent se connecter.',
            Icons.block);
      } else {
        showError(context, e);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Fenêtre de saisie du code reçu par e-mail. Retourne true si la session est ouverte.
  Future<bool> _askCode(Map<String, dynamic> first) async {
    var pending = first;
    final code = TextEditingController();
    String? error;
    bool busy = false;
    final main = widget.space.colors.first;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        Future<void> submit() async {
          if (code.text.trim().length != 6) {
            setD(() => error = 'Le code contient 6 chiffres');
            return;
          }
          setD(() {
            busy = true;
            error = null;
          });
          try {
            await Api.instance.verifyOtp(pending['challenge'], code.text.trim());
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (e) {
            setD(() {
              busy = false;
              error = '$e';
            });
          }
        }

        return AlertDialog(
          icon: Icon(Icons.mark_email_read_outlined, color: main, size: 40),
          title: Text(pending['reason'] == 'verify' ? 'Confirmez votre e-mail' : 'Code de vérification'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Un code à 6 chiffres a été envoyé à\n${pending['sent_to']}', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(
              controller: code,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              maxLength: 6,
              textAlign: TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.bold),
              onChanged: (v) {
                if (v.length == 6 && !busy) submit();
              },
              decoration: InputDecoration(counterText: '', errorText: error, hintText: '••••••'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Renvoyer le code'),
              onPressed: busy
                  ? null
                  : () async {
                      try {
                        pending = await Api.instance.resendOtp(pending['challenge']);
                        setD(() {
                          error = null;
                          code.clear();
                        });
                      } catch (e) {
                        setD(() => error = '$e');
                      }
                    },
            ),
          ]),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: main),
              onPressed: busy ? null : submit,
              child: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Valider'),
            ),
          ],
        );
      }),
    );
    return ok == true;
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
      backgroundColor: const Color(0xFFF8F8F6),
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
                  onTap: () {
                    if (_email.text.isEmpty && _saved.isNotEmpty) _pickAccount();
                  },
                  decoration: _deco('E-mail', Icons.alternate_email, main).copyWith(
                    suffixIcon: _saved.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.people_alt_outlined),
                            tooltip: 'Comptes enregistrés',
                            onPressed: _pickAccount,
                          ),
                  ),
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
        fillColor: const Color(0xFFF3F4F6),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: 2),
        ),
      );
}
