import 'package:flutter/material.dart';

import '../services/api.dart';
import '../widgets/common.dart';
import 'diploma_detail_screen.dart';

class UniversityHome extends StatefulWidget {
  const UniversityHome({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<UniversityHome> createState() => _UniversityHomeState();
}

class _UniversityHomeState extends State<UniversityHome> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = Api.instance.get('/university/diplomas').then((v) => v as List<dynamic>);
  }

  Future<void> _revoke(Map<String, dynamic> d) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Révoquer ce diplôme ?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(d['title'] ?? ''),
          const SizedBox(height: 12),
          TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Motif (obligatoire)')),
          const SizedBox(height: 8),
          const Text('La révocation est inscrite dans le registre sécurisé et ne peut pas être annulée.',
              style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE08A3C)),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Révoquer'),
          ),
        ],
      ),
    );
    if (reason == null || reason.length < 3) return;
    try {
      await Api.instance.post('/diplomas/${d['id']}/revoke', {'reason': reason});
      setState(_load);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _addStudent() async {
    final name = TextEditingController();
    final email = TextEditingController();
    bool visible = true;
    String? emailErr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ajouter un étudiant'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom et prénom')),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onChanged: (_) {
                if (emailErr != null) setD(() => emailErr = null);
              },
              decoration: InputDecoration(labelText: 'E-mail', hintText: 'prenom@etudiant.tn', errorText: emailErr),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Visible aux recruteurs'),
              value: visible,
              onChanged: (v) => setD(() => visible = v),
            ),
            const Text('Les identifiants de connexion seront envoyés à cette adresse e-mail.', style: TextStyle(fontSize: 12)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                final err = emailError(email.text);
                if (err != null) {
                  setD(() => emailErr = err);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final r = await Api.instance.post('/university/students', {
        'full_name': name.text.trim(),
        'email': email.text.trim(),
        'visible_to_recruiters': visible,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(r['email_sent'] == true
              ? 'Étudiant créé : identifiants envoyés par e-mail à ${r['email']}. Vous pouvez maintenant lui émettre un diplôme.'
              : 'Étudiant créé : ${r['email']} / ${r['password']}. Vous pouvez maintenant lui émettre un diplôme.')));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(Api.instance.user?['organization'] ?? 'Université'),
        actions: [
          IconButton(icon: const Icon(Icons.person_add), tooltip: 'Ajouter un étudiant', onPressed: _addStudent),
          LogoutButton(space: 'Institut', onLogout: widget.onLogout),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_load);
          await _future;
        },
        child: AsyncBody<List<dynamic>>(
          future: _future,
          onRetry: () => setState(_load),
          builder: (list) => ListView(padding: const EdgeInsets.all(16), children: [
            Text('${list.length} diplômes émis', style: Theme.of(context).textTheme.titleMedium),
            for (final raw in list)
              Builder(builder: (context) {
                final d = Map<String, dynamic>.from(raw);
                final fields = Map<String, dynamic>.from(d['fields'] ?? {});
                return Card(
                  child: ListTile(
                    leading: Icon(d['revoked'] == true ? Icons.block : Icons.verified,
                        color: d['revoked'] == true ? Colors.orange : Colors.green),
                    title: Text(fields['student_name'] ?? ''),
                    subtitle: Text('${d['title']} · ${d['graduation_year']}'),
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => DiplomaDetailScreen(diplomaId: d['id']))),
                    trailing: d['revoked'] == true
                        ? const Text('Révoqué')
                        : IconButton(icon: const Icon(Icons.block), tooltip: 'Révoquer', onPressed: () => _revoke(d)),
                  ),
                );
              }),
            const SizedBox(height: 80),
          ]),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Émettre un diplôme'),
        onPressed: () async {
          final created = await Navigator.push<bool>(
              context, MaterialPageRoute(builder: (_) => const IssueDiplomaScreen()));
          if (created == true) setState(_load);
        },
      ),
    );
  }
}

class IssueDiplomaScreen extends StatefulWidget {
  const IssueDiplomaScreen({super.key});

  @override
  State<IssueDiplomaScreen> createState() => _IssueDiplomaScreenState();
}

class _IssueDiplomaScreenState extends State<IssueDiplomaScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _degree = TextEditingController(text: "Diplôme national d'ingénieur");
  final _specialty = TextEditingController(text: 'Génie logiciel');
  final _year = TextEditingController(text: '${DateTime.now().year}');
  final _gpa = TextEditingController();
  final _dob = TextEditingController();
  final _modules = TextEditingController();
  final _pfe = TextEditingController();
  String _honors = 'Bien';
  bool _loading = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await Api.instance.post('/diplomas', {
        'student_email': _email.text.trim(),
        'degree': _degree.text.trim(),
        'specialty': _specialty.text.trim(),
        'graduation_year': int.parse(_year.text.trim()),
        'honors': _honors,
        if (_gpa.text.trim().isNotEmpty) 'gpa': double.parse(_gpa.text.trim().replaceAll(',', '.')),
        if (_dob.text.trim().isNotEmpty) 'date_of_birth': _dob.text.trim(),
        'modules': _modules.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        'final_project': _pfe.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Diplôme émis et inscrit dans le registre sécurisé')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickStudent() async {
    try {
      final list = await Api.instance.get('/university/students') as List<dynamic>;
      if (!mounted) return;
      final email = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const ListTile(title: Text('Choisir un étudiant', style: TextStyle(fontWeight: FontWeight.bold))),
            for (final st in list)
              ListTile(
                leading: const Icon(Icons.school),
                title: Text(st['full_name'] ?? ''),
                subtitle: Text(st['email'] ?? ''),
                onTap: () => Navigator.pop(ctx, st['email'] as String),
              ),
          ]),
        ),
      );
      if (email != null) setState(() => _email.text = email);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null;

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label, [String? hint]) =>
        InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder());
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: const Text('Émettre un diplôme')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
              controller: _email,
              decoration: deco('E-mail de l\'étudiant', 'ahmed@etudiant.tn').copyWith(
                suffixIcon: IconButton(
                  icon: const Icon(Icons.people),
                  tooltip: 'Choisir dans la liste',
                  onPressed: _pickStudent,
                ),
              ),
              keyboardType: TextInputType.emailAddress,
              validator: _required),
          gap,
          TextFormField(controller: _degree, decoration: deco('Diplôme'), validator: _required),
          gap,
          TextFormField(controller: _specialty, decoration: deco('Spécialité'), validator: _required),
          gap,
          Row(children: [
            Expanded(
              child: TextFormField(
                  controller: _year,
                  decoration: deco('Année'),
                  keyboardType: TextInputType.number,
                  validator: (v) => int.tryParse(v ?? '') == null ? 'Année invalide' : null),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                  controller: _gpa, decoration: deco('Moyenne /20'), keyboardType: TextInputType.number),
            ),
          ]),
          gap,
          DropdownButtonFormField<String>(
            initialValue: _honors,
            decoration: deco('Mention'),
            items: const ['Passable', 'Assez bien', 'Bien', 'Très bien']
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (v) => setState(() => _honors = v ?? 'Bien'),
          ),
          gap,
          TextFormField(controller: _dob, decoration: deco('Date de naissance', 'AAAA-MM-JJ')),
          gap,
          TextFormField(
              controller: _modules, decoration: deco('Modules (un par ligne)'), minLines: 3, maxLines: 8),
          gap,
          TextFormField(controller: _pfe, decoration: deco('Projet de fin d\'études'), maxLines: 2),
          const SizedBox(height: 20),
          FilledButton.icon(
            icon: _loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.link),
            label: const Text('Émettre et inscrire dans le registre'),
            onPressed: _loading ? null : _submit,
          ),
        ]),
      ),
    );
  }
}
