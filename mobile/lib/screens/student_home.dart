import 'package:flutter/material.dart';

import '../services/api.dart';
import '../widgets/common.dart';
import 'diploma_detail_screen.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  int _tab = 0;
  late Future<List<dynamic>> _diplomas;
  late Future<List<dynamic>> _log;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _diplomas = Api.instance.get('/me/diplomas').then((v) => v as List<dynamic>);
    _log = Api.instance.get('/me/verifications').then((v) => v as List<dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    final name = Api.instance.user?['full_name'] ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'Mon portefeuille' : 'Journal'),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: widget.onLogout)],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_reload);
          await (_tab == 0 ? _diplomas : _log);
        },
        child: _tab == 0 ? _wallet(name) : _journal(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          _reload();
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wallet), label: 'Diplômes'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Journal'),
        ],
      ),
    );
  }

  Widget _wallet(String name) {
    return AsyncBody<List<dynamic>>(
      future: _diplomas,
      onRetry: () => setState(_reload),
      builder: (list) => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Bonjour $name', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (list.isEmpty) const Text('Aucun diplôme pour le moment.'),
        for (final d in list) _DiplomaCard(diploma: Map<String, dynamic>.from(d), onChanged: () => setState(_reload)),
      ]),
    );
  }

  Widget _journal() {
    final visible = Api.instance.user?['visible_to_recruiters'] == true;
    return AsyncBody<List<dynamic>>(
      future: _log,
      onRetry: () => setState(_reload),
      builder: (list) => ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: SwitchListTile(
            title: const Text('Visible aux recruteurs'),
            subtitle: const Text('Les entreprises peuvent me trouver avec la recherche intelligente'),
            value: visible,
            onChanged: (v) async {
              try {
                Api.instance.user = await Api.instance.patch('/me/visibility', {'visible': v});
                setState(() {});
              } catch (e) {
                if (mounted) showError(context, e);
              }
            },
          ),
        ),
        const SizedBox(height: 8),
        Text('Qui a vérifié mes diplômes', style: Theme.of(context).textTheme.titleMedium),
        if (list.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Aucune vérification pour le moment.')),
        for (final v in list)
          Card(
            child: ListTile(
              leading: Icon(VerdictStyle.of(v['verdict']).icon, color: VerdictStyle.of(v['verdict']).color),
              title: Text(v['verifier'] ?? ''),
              subtitle: Text('${v['diploma']} · ${v['method'] == 'pdf' ? 'PDF' : 'QR code'}\n${_date(v['at'])}'),
              isThreeLine: true,
            ),
          ),
      ]),
    );
  }
}

String _date(String iso) {
  final d = DateTime.parse(iso).toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} à ${two(d.hour)}:${two(d.minute)}';
}

class _DiplomaCard extends StatelessWidget {
  const _DiplomaCard({required this.diploma, required this.onChanged});
  final Map<String, dynamic> diploma;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final revoked = diploma['revoked'] == true;
    final colors = revoked
        ? [const Color(0xFF9CA3AF), const Color(0xFF6B7280)]
        : [const Color(0xFF1E4FA3), const Color(0xFF3B82F6)];
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => DiplomaDetailScreen(diplomaId: diploma['id'])));
        onChanged();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        height: 190,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.account_balance, color: Colors.white70),
            const SizedBox(width: 8),
            Expanded(
              child: Text(diploma['institution'] ?? '',
                  style: const TextStyle(color: Colors.white70), overflow: TextOverflow.ellipsis),
            ),
          ]),
          const Spacer(),
          Text(diploma['title'] ?? '',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(children: [
            Text('${diploma['graduation_year']}', style: const TextStyle(color: Colors.white)),
            const Spacer(),
            Icon(revoked ? Icons.block : Icons.link, color: Colors.white, size: 16),
            const SizedBox(width: 4),
            Text(revoked ? 'Révoqué' : 'Ancré sur la blockchain',
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}
