import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/api.dart';
import '../widgets/common.dart';

/// Divulgation sélective : l'étudiant choisit les champs à montrer et la durée du QR.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.diploma});
  final Map<String, dynamic> diploma;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  late final Map<String, bool> _selected;
  int _hours = 24;
  Map<String, dynamic>? _share;
  bool _loading = false;
  late Future<List<dynamic>> _shares;

  static const _sensitive = {'date_of_birth', 'gpa'};

  @override
  void initState() {
    super.initState();
    final fields = Map<String, dynamic>.from(widget.diploma['fields']);
    _selected = {for (final k in fieldLabels.keys) if (fields.containsKey(k)) k: !_sensitive.contains(k)};
    _loadShares();
  }

  void _loadShares() {
    _shares = Api.instance.get('/diplomas/${widget.diploma['id']}/shares').then((v) => v as List<dynamic>);
  }

  Future<void> _create() async {
    setState(() => _loading = true);
    try {
      final fields = _selected.entries.where((e) => e.value).map((e) => e.key).toList();
      final s = await Api.instance
          .post('/diplomas/${widget.diploma['id']}/share', {'fields': fields, 'ttl_hours': _hours});
      setState(() {
        _share = Map<String, dynamic>.from(s);
        _loadShares();
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Partager mon diplôme')),
      body: _share != null ? _qrView() : _form(),
    );
  }

  Widget _qrView() {
    final s = _share!;
    final expires = DateTime.parse(s['expires_at']).toLocal();
    return ListView(padding: const EdgeInsets.all(24), children: [
      Center(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: QrImageView(data: s['qr_payload'], size: 260),
        ),
      ),
      const SizedBox(height: 16),
      Text('Montre ce QR code au recruteur.',
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      Text('Valable jusqu\'au ${expires.day}/${expires.month} à ${expires.hour}h${expires.minute.toString().padLeft(2, '0')}',
          textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Text('Champs montrés : ${(s['fields'] as List).map((f) => fieldLabels[f] ?? f).join(', ')}',
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          title: const Text('Code de vérification'),
          subtitle: SelectableText(s['qr_payload'], style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          trailing: IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copier',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: s['qr_payload']));
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Code copié : colle-le dans « Saisir le code à la main »')));
            },
          ),
        ),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Nouveau QR code'),
        onPressed: () => setState(() => _share = null),
      ),
    ]);
  }

  Widget _form() {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Choisis ce que le recruteur verra. Les champs cachés restent prouvés par le registre sécurisé, '
          'mais leur contenu n\'est pas révélé.'),
      const SizedBox(height: 8),
      Card(
        child: Column(children: [
          for (final k in _selected.keys)
            CheckboxListTile(
              value: _selected[k],
              title: Text(fieldLabels[k]!),
              subtitle: _sensitive.contains(k) ? const Text('Donnée sensible') : null,
              onChanged: (v) => setState(() => _selected[k] = v ?? false),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Text('Durée de validité', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 1, label: Text('1 h')),
          ButtonSegment(value: 24, label: Text('24 h')),
          ButtonSegment(value: 168, label: Text('7 jours')),
          ButtonSegment(value: 720, label: Text('30 jours')),
        ],
        selected: {_hours},
        onSelectionChanged: (v) => setState(() => _hours = v.first),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        icon: const Icon(Icons.qr_code_2),
        label: const Text('Générer le QR code'),
        onPressed: _loading ? null : _create,
      ),
      const SizedBox(height: 24),
      Text('QR codes déjà créés', style: Theme.of(context).textTheme.titleSmall),
      AsyncBody<List<dynamic>>(
        future: _shares,
        builder: (list) => Column(children: [
          if (list.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Aucun.')),
          for (final s in list)
            ListTile(
              dense: true,
              leading: Icon(s['active'] == true ? Icons.qr_code : Icons.qr_code_2,
                  color: s['active'] == true ? Colors.green : Colors.grey),
              title: Text((s['fields'] as List).map((f) => fieldLabels[f] ?? f).join(', '),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(s['active'] == true ? 'Actif' : 'Expiré ou retiré'),
              trailing: s['active'] == true
                  ? TextButton(
                      child: const Text('Retirer'),
                      onPressed: () async {
                        await Api.instance.delete('/shares/${s['id']}');
                        setState(_loadShares);
                      },
                    )
                  : null,
            ),
        ]),
      ),
    ]);
  }
}
