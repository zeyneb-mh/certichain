import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api.dart';
import '../widgets/common.dart';

/// Ministère : ajoute et accrédite les universités (portefeuille blockchain créé automatiquement)
/// et crée les comptes des entreprises.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  late Future<List<dynamic>> _unis;
  late Future<List<dynamic>> _employers;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _unis = Api.instance.get('/issuers').then((v) => v as List<dynamic>);
    _employers = Api.instance.get('/admin/employers').then((v) => v as List<dynamic>);
  }

  /// Petit formulaire générique : renvoie les valeurs saisies, ou null si annulé.
  Future<Map<String, String>?> _form(String title, List<(String, String, String)> fields, String action) {
    final ctrls = {for (final f in fields) f.$1: TextEditingController()};
    String? emailErr;
    return showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: ctrls[f.$1],
                  keyboardType: f.$1 == 'email' ? TextInputType.emailAddress : TextInputType.text,
                  autocorrect: false,
                  onChanged: f.$1 == 'email' && emailErr != null ? (_) => setD(() => emailErr = null) : null,
                  decoration: InputDecoration(
                    labelText: f.$2,
                    hintText: f.$3,
                    errorText: f.$1 == 'email' ? emailErr : null,
                  ),
                ),
              ),
            const Text('Les identifiants de connexion seront envoyés à cette adresse e-mail.', style: TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () {
              if (ctrls.containsKey('email')) {
                final err = emailError(ctrls['email']!.text);
                if (err != null) {
                  setD(() => emailErr = err);
                  return;
                }
              }
              Navigator.pop(ctx, {for (final e in ctrls.entries) e.key: e.value.text.trim()});
            },
            child: Text(action),
          ),
        ],
      )),
    );
  }

  Future<void> _addUniversity() async {
    final v = await _form('Ajouter une université', [
      ('name', 'Nom de l\'établissement', 'École Nationale des Sciences de l\'Informatique'),
      ('email', 'E-mail du service de scolarité', 'scolarite@ensi.tn'),
    ], 'Créer et accréditer');
    if (v == null) return;
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 16),
          Expanded(child: Text('Création du portefeuille et accréditation dans le registre sécurisé…')),
        ]),
      ),
    );
    try {
      final r = Map<String, dynamic>.from(await Api.instance.post('/admin/universities', v));
      if (!mounted) return;
      Navigator.pop(context);
      setState(_load);
      final txs = Map<String, dynamic>.from(r['transactions'] ?? {});
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.verified, color: Colors.green, size: 40),
          title: Text('${r['name']} est accréditée'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Adresse du portefeuille (générée automatiquement) :'),
            Row(children: [
              Expanded(
                child: SelectableText(r['address'] ?? '',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => Clipboard.setData(ClipboardData(text: r['address'] ?? '')),
              ),
            ]),
            const SizedBox(height: 8),
            Text(r['email_sent'] == true
                ? 'Identifiants envoyés par e-mail à ${r['email']} ✉️'
                : 'Connexion : ${r['email']}\nMot de passe : ${r['password']}'),
            if (txs.containsKey('funding'))
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Frais de transaction envoyés au portefeuille ✔', style: TextStyle(color: Colors.green)),
              ),
            if (txs.containsKey('funding_error'))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${txs['funding_error']}', style: const TextStyle(color: Colors.orange)),
              ),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      showError(context, e);
    }
  }

  Future<void> _addEmployer() async {
    final v = await _form('Ajouter une entreprise', [
      ('organization', 'Nom de l\'entreprise', 'DataNova'),
      ('full_name', 'Nom du recruteur', 'Hichem Mansouri'),
      ('email', 'E-mail du recruteur', 'rh@entreprise.tn'),
    ], 'Créer le compte');
    if (v == null) return;
    try {
      final r = await Api.instance.post('/admin/employers', v);
      if (!mounted) return;
      setState(_load);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(r['email_sent'] == true
              ? 'Compte créé : identifiants envoyés par e-mail à ${r['email']}'
              : 'Compte créé : ${r['email']} / ${r['password']}')));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _remove(Map<String, dynamic> u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retirer l\'accréditation ?'),
        content: Text('${u['name']} ne pourra plus émettre de diplômes, et ses diplômes apparaîtront '
            '« université non accréditée ».'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.delete('/issuers/${u['address']}');
      if (mounted) setState(_load);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'Universités accréditées' : 'Entreprises'),
        actions: [LogoutButton(space: 'Ministère', onLogout: widget.onLogout)],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_load);
          await (_tab == 0 ? _unis : _employers);
        },
        child: _tab == 0 ? _universities() : _companies(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: Icon(_tab == 0 ? Icons.add_business : Icons.person_add),
        label: Text(_tab == 0 ? 'Ajouter une université' : 'Ajouter une entreprise'),
        onPressed: _tab == 0 ? _addUniversity : _addEmployer,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.account_balance), label: 'Universités'),
          NavigationDestination(icon: Icon(Icons.business_center), label: 'Entreprises'),
        ],
      ),
    );
  }

  Widget _universities() {
    return AsyncBody<List<dynamic>>(
      future: _unis,
      onRetry: () => setState(_load),
      builder: (list) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Seules les universités accréditées peuvent inscrire des diplômes dans le registre sécurisé. '
            'Chaque université a son propre portefeuille, créé automatiquement.'),
        const SizedBox(height: 12),
        for (final raw in list)
          Builder(builder: (context) {
            final u = Map<String, dynamic>.from(raw);
            final active = u['active'] == true;
            return Card(
              child: ListTile(
                leading: Icon(Icons.account_balance, color: active ? Colors.green : Colors.orange),
                title: Text(u['name'] ?? ''),
                subtitle: Text('${u['email']}\n${u['address']}', style: const TextStyle(fontSize: 11)),
                isThreeLine: true,
                trailing: active
                    ? IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        tooltip: 'Retirer l\'accréditation',
                        onPressed: () => _remove(u),
                      )
                    : const Chip(label: Text('Retirée')),
              ),
            );
          }),
        const SizedBox(height: 80),
      ]),
    );
  }

  Widget _companies() {
    return AsyncBody<List<dynamic>>(
      future: _employers,
      onRetry: () => setState(_load),
      builder: (list) => ListView(padding: const EdgeInsets.all(16), children: [
        if (list.isEmpty) const Text('Aucune entreprise pour le moment.'),
        for (final raw in list)
          Builder(builder: (context) {
            final u = Map<String, dynamic>.from(raw);
            return Card(
              child: ListTile(
                leading: const Icon(Icons.business_center),
                title: Text(u['organization'] ?? ''),
                subtitle: Text('${u['full_name']} · ${u['email']}'),
              ),
            );
          }),
        const SizedBox(height: 80),
      ]),
    );
  }
}
