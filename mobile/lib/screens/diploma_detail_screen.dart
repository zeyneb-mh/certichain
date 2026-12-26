import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../widgets/common.dart';
import 'share_screen.dart';

class DiplomaDetailScreen extends StatefulWidget {
  const DiplomaDetailScreen({super.key, required this.diplomaId});
  final int diplomaId;

  @override
  State<DiplomaDetailScreen> createState() => _DiplomaDetailScreenState();
}

class _DiplomaDetailScreenState extends State<DiplomaDetailScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = Api.instance.get('/diplomas/${widget.diplomaId}').then((v) => Map<String, dynamic>.from(v));
  }

  Future<void> _sharePdf(Map<String, dynamic> d, {bool forged = false}) async {
    if (forged) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.science_outlined, color: Colors.orange, size: 40),
          title: const Text('Version falsifiée (démo)'),
          content: const Text('Ce PDF est une copie retouchée : la mention a été augmentée. '
              'Envoyez-le à l\'entreprise et importez-le dans son onglet « PDF » : '
              'CertiChain doit afficher « Falsifié » et surligner la mention.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Créer')),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      final bytes = await Api.instance.getBytes('/diplomas/${d['id']}/pdf${forged ? '?forged=true' : ''}');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${d['public_id']}${forged ? '-FALSIFIE-demo' : ''}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Diplôme ${d['public_id']}',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStudent = Api.instance.role == 'student';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diplôme'),
        actions: [
          // menu ⋮ : la version falsifiée de démonstration n'encombre plus l'écran (idée de Salma Rezgui)
          if (isStudent)
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'forged') _sharePdf(await _future, forged: true);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'forged',
                  child: ListTile(
                    leading: Icon(Icons.science_outlined, color: Color(0xFFE08A3C)),
                    title: Text('Générer un PDF falsifié (test)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: AsyncBody<Map<String, dynamic>>(
        future: _future,
        onRetry: () => setState(_load),
        builder: (d) {
          final chain = Map<String, dynamic>.from(d['chain'] ?? {});
          return ListView(padding: const EdgeInsets.all(16), children: [
            VerdictBanner(
              verdict: chain['verdict'] ?? 'unknown',
              detail: chain['verdict'] == 'revoked' ? 'Motif : ${chain['revoke_reason']}' : null,
            ),
            const SizedBox(height: 12),
            FieldsCard(fields: Map<String, dynamic>.from(d['fields'] ?? {})),
            SkillsCard(skills: d['skills'] == null ? null : Map<String, dynamic>.from(d['skills'])),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.fingerprint),
                  title: const Text('Empreinte dans le registre sécurisé'),
                  subtitle: SelectableText(d['root'] ?? '', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                ),
                ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: const Text('Preuve d\'inscription'),
                  subtitle: SelectableText(d['tx_hash'] ?? '', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  trailing: d['tx_url'] != null ? const Icon(Icons.open_in_new) : null,
                  onTap: d['tx_url'] != null ? () => launchUrl(Uri.parse(d['tx_url'])) : null,
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                  title: const Text('Télécharger / partager le PDF'),
                  subtitle: Text('Diplôme officiel · identifiant ${d['public_id']}'),
                  trailing: const Icon(Icons.ios_share),
                  onTap: () => _sharePdf(d),
                ),
              ]),
            ),
            const SizedBox(height: 80),
          ]);
        },
      ),
      floatingActionButton: isStudent
          ? FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                final d = snap.data;
                if (d == null || d['revoked'] == true) return const SizedBox.shrink();
                return FloatingActionButton.extended(
                  icon: const Icon(Icons.qr_code),
                  label: const Text('Partager'),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => ShareScreen(diploma: d))),
                );
              },
            )
          : null,
    );
  }
}
