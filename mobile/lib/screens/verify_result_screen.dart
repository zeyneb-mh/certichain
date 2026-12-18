import 'package:flutter/material.dart';

import '../services/api.dart';
import '../widgets/common.dart';

class VerifyResultScreen extends StatefulWidget {
  const VerifyResultScreen({super.key, required this.token});
  final String token;

  @override
  State<VerifyResultScreen> createState() => _VerifyResultScreenState();
}

class _VerifyResultScreenState extends State<VerifyResultScreen> {
  // une seule requête par ouverture de l'écran (chaque appel est inscrit au journal de l'étudiant)
  late final Future<dynamic> _future = Api.instance.get('/verify/${widget.token}');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Résultat de la vérification')),
      body: AsyncBody<dynamic>(
        future: _future,
        builder: (r) {
          final verdict = r['verdict'] as String;
          final chain = Map<String, dynamic>.from(r['chain'] ?? {});
          final issuedAt = (chain['issued_at'] as num?)?.toInt() ?? 0;
          final date = issuedAt > 0 ? DateTime.fromMillisecondsSinceEpoch(issuedAt * 1000) : null;
          return ListView(padding: const EdgeInsets.all(16), children: [
            VerdictBanner(
              haptic: true,
              verdict: verdict,
              detail: verdict == 'revoked' ? 'Motif : ${chain['revoke_reason']}' : r['message'],
            ),
            if (chain.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Column(children: [
                  ListTile(
                    leading: const Icon(Icons.account_balance),
                    title: Text(chain['issuer_name'] ?? ''),
                    subtitle: Text('Émetteur accrédité · ${chain['issuer']}'),
                  ),
                  if (date != null)
                    ListTile(
                      leading: const Icon(Icons.event),
                      title: const Text('Certifié sur la blockchain le'),
                      subtitle: Text('${date.day}/${date.month}/${date.year}'),
                    ),
                ]),
              ),
            ],
            if (r['disclosed'] != null)
              FieldsCard(
                fields: Map<String, dynamic>.from(r['disclosed']),
                hidden: List<String>.from(r['hidden_fields'] ?? []),
              ),
            if (verdict == 'authentic')
              SkillsCard(skills: r['skills'] == null ? null : Map<String, dynamic>.from(r['skills'])),
          ]);
        },
      ),
    );
  }
}
