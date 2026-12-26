import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/api.dart';
import '../widgets/common.dart';
import 'verify_result_screen.dart';

class EmployerHome extends StatefulWidget {
  const EmployerHome({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<EmployerHome> createState() => _EmployerHomeState();
}

class _EmployerHomeState extends State<EmployerHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    const titles = ['Vérifier un diplôme', 'Vérifier un PDF', 'Trouver des candidats'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [LogoutButton(space: 'Entreprise', onLogout: widget.onLogout)],
      ),
      body: IndexedStack(index: _tab, children: [
        _VerifyHome(onTab: (i) => setState(() => _tab = i)),
        const _PdfTab(),
        const _SearchTab(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.verified_outlined), label: 'Vérifier'),
          NavigationDestination(icon: Icon(Icons.picture_as_pdf), label: 'PDF'),
          NavigationDestination(icon: Icon(Icons.manage_search), label: 'Recherche'),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ accueil : choix de la vérification

const _brown = Color(0xFF9C7656);

/// Ouvre le résultat de vérification à partir d'un lien ou d'un code saisi / scanné.
Future<void> _openToken(BuildContext context, String raw) async {
  final token = raw.split('/').last.trim();
  if (token.isEmpty) return;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => VerifyResultScreen(token: token)));
}

Future<void> _manualCode(BuildContext context) async {
  final ctrl = TextEditingController();
  final value = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.keyboard_outlined, color: _brown, size: 36),
      title: const Text('Saisir le lien ou le code'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        autocorrect: false,
        decoration: const InputDecoration(hintText: 'certichain://verify/...'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _brown),
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: const Text('Vérifier'),
        ),
      ],
    ),
  );
  if (value != null && value.trim().isNotEmpty && context.mounted) await _openToken(context, value);
}

class _VerifyHome extends StatelessWidget {
  const _VerifyHome({required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final org = Api.instance.user?['organization'] ?? '';
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Text('Bonjour${org.toString().isEmpty ? '' : ', $org'}',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1F2A44))),
      const SizedBox(height: 4),
      const Text('Comment voulez-vous vérifier le diplôme du candidat ?',
          style: TextStyle(fontSize: 15, color: Color(0xFF5B6472))),
      const SizedBox(height: 20),
      _Choice(
        icon: Icons.qr_code_scanner,
        title: 'Scanner un QR code',
        subtitle: 'Avec la caméra, sur le téléphone ou le PDF du candidat',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _ScannerPage())),
      ),
      _Choice(
        icon: Icons.keyboard_outlined,
        title: 'Saisir le code',
        subtitle: 'Le candidat vous a envoyé un lien ou un code de partage',
        onTap: () => _manualCode(context),
      ),
      _Choice(
        icon: Icons.picture_as_pdf_outlined,
        title: 'Importer un PDF',
        subtitle: 'Chaque champ du document est comparé au registre',
        onTap: () => onTab(1),
      ),
      _Choice(
        icon: Icons.manage_search,
        title: 'Trouver des candidats',
        subtitle: 'Recherche intelligente parmi les diplômés visibles',
        onTap: () => onTab(2),
      ),
    ]);
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7E5E0)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: _brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: _brown, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1F2A44))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF5B6472))),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF8A93A3)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ scan QR (page plein écran)

class _ScannerPage extends StatefulWidget {
  const _ScannerPage();

  @override
  State<_ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<_ScannerPage> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _busy = false;

  Future<void> _open(String raw) async {
    if (_busy) return;
    _busy = true;
    await _controller.stop();
    if (!mounted) return;
    await _openToken(context, raw);
    _busy = false;
    if (mounted) await _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scanner un QR code'),
      ),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final code = capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
            if (code != null && code.contains('verify')) _open(code);
          },
        ),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(24)),
          ),
        ),
        const Positioned(
          left: 24,
          right: 24,
          top: 24,
          child: Text('Placez le QR code du diplôme dans le cadre',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 15)),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 24,
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.keyboard),
            label: const Text('Saisir le code à la main'),
            onPressed: () async {
              await _controller.stop();
              if (!context.mounted) return;
              await _manualCode(context);
              if (mounted) await _controller.start();
            },
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ PDF

class _PdfTab extends StatefulWidget {
  const _PdfTab();

  @override
  State<_PdfTab> createState() => _PdfTabState();
}

class _PdfTabState extends State<_PdfTab> {
  Map<String, dynamic>? _result;
  bool _loading = false;

  Future<void> _pick() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    final path = picked?.files.single.path;
    if (path == null) return;
    setState(() => _loading = true);
    try {
      _result = Map<String, dynamic>.from(await Api.instance.uploadPdf('/verify/pdf', path));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Un candidat vous a envoyé son diplôme en PDF ? CertiChain compare chaque champ '
          'avec le diplôme enregistré et repère toute modification.'),
      const SizedBox(height: 16),
      FilledButton.icon(
        icon: const Icon(Icons.upload_file),
        label: const Text('Choisir un PDF'),
        onPressed: _loading ? null : _pick,
      ),
      if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      if (r != null) ...[
        const SizedBox(height: 16),
        VerdictBanner(key: ObjectKey(r), haptic: true, verdict: r['verdict'], detail: r['message']),
        const SizedBox(height: 8),
        for (final f in (r['fields'] as List? ?? []))
          Card(
            color: f['status'] == 'ok' ? null : Colors.red.withValues(alpha: 0.08),
            child: ListTile(
              leading: Icon(f['status'] == 'ok' ? Icons.check_circle : Icons.error,
                  color: f['status'] == 'ok' ? Colors.green : Colors.red),
              title: Text(f['label']),
              subtitle: f['status'] == 'ok'
                  ? Text('${f['found']}')
                  : Text('Dans le PDF : ${f['found'] ?? 'absent'}\nEnregistré : ${f['expected']}'),
              isThreeLine: f['status'] != 'ok',
            ),
          ),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ recherche

class _SearchTab extends StatefulWidget {
  const _SearchTab();

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  final _query = TextEditingController();
  List<dynamic>? _results;
  bool _loading = false;

  static const examples = [
    'Compétences en intelligence artificielle et cybersécurité',
    'Développeur mobile Flutter',
    'Profil réseaux et cloud',
  ];

  Future<void> _search([String? q]) async {
    if (q != null) _query.text = q;
    if (_query.text.trim().length < 3) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final r = await Api.instance.post('/search', {'query': _query.text.trim()});
      _results = r['results'] as List<dynamic>;
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        controller: _query,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
        decoration: InputDecoration(
          hintText: 'Décrivez le profil recherché…',
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _search),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in examples) ActionChip(label: Text(e), onPressed: () => _search(e)),
      ]),
      if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      if (_results != null && !_loading) ...[
        const SizedBox(height: 12),
        if (_results!.isEmpty) const Text('Aucun candidat visible ne correspond.'),
        for (final c in _results!) _CandidateCard(c: Map<String, dynamic>.from(c)),
        const SizedBox(height: 8),
        Text('Seuls les étudiants ayant accepté d\'être visibles apparaissent.',
            style: Theme.of(context).textTheme.bodySmall),
      ],
    ]);
  }
}

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({required this.c});
  final Map<String, dynamic> c;

  @override
  Widget build(BuildContext context) {
    final pct = (c['score_percent'] as num?)?.toInt() ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(child: Text((c['name'] as String).substring(0, 1))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(c['name'], style: Theme.of(context).textTheme.titleMedium)),
                  if (c['verified'] == true) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, color: Colors.green, size: 18),
                  ],
                ]),
                Text('${c['diploma']} · ${c['year']}', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            Text('$pct %', style: Theme.of(context).textTheme.titleLarge),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: pct / 100),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.auto_awesome, size: 16),
            const SizedBox(width: 6),
            Expanded(child: Text(c['why'] ?? '')),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final s in (c['skills'] as List).take(6))
              Chip(label: Text(s, style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
          ]),
        ]),
      ),
    );
  }
}
