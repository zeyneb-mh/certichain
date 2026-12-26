import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const fieldLabels = {
  'student_name': 'Titulaire',
  'date_of_birth': 'Date de naissance',
  'degree': 'Diplôme',
  'specialty': 'Spécialité',
  'institution': 'Établissement',
  'graduation_year': 'Année',
  'honors': 'Mention',
  'gpa': 'Moyenne générale',
  'modules': 'Modules',
  'final_project': "Projet de fin d'études",
};

String formatValue(dynamic v) => v is List ? v.join(', ') : '$v';

class VerdictStyle {
  const VerdictStyle(this.color, this.icon, this.title, this.subtitle);
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;

  static VerdictStyle of(String verdict) {
    switch (verdict) {
      case 'authentic':
        return const VerdictStyle(Color(0xFF2E9E6A), Icons.verified, 'Authentique',
            'Ce diplôme est enregistré dans le registre sécurisé et n\'a pas été modifié.');
      case 'revoked':
        return const VerdictStyle(Color(0xFFE08A3C), Icons.block, 'Révoqué',
            'L\'université a annulé ce diplôme.');
      case 'issuer_inactive':
        return const VerdictStyle(Color(0xFFE08A3C), Icons.domain_disabled, 'Université non accréditée',
            'L\'établissement émetteur a perdu son accréditation.');
      case 'expired':
        return const VerdictStyle(Color(0xFF8A94A6), Icons.timer_off, 'QR code expiré',
            'Demandez un nouveau QR code à l\'étudiant.');
      case 'tampered':
        return const VerdictStyle(Color(0xFFE0565B), Icons.gpp_bad, 'Falsifié',
            'Le contenu ne correspond pas au diplôme enregistré.');
      default:
        return const VerdictStyle(Color(0xFFE0565B), Icons.help_outline, 'Inconnu',
            'Aucun diplôme correspondant dans le registre sécurisé.');
    }
  }
}

class VerdictBanner extends StatefulWidget {
  const VerdictBanner({super.key, required this.verdict, this.detail, this.haptic = false});
  final String verdict;
  final String? detail;

  /// Vibration à l'affichage (écrans de vérification) : courte si authentique, double et forte si falsifié.
  final bool haptic;

  @override
  State<VerdictBanner> createState() => _VerdictBannerState();
}

class _VerdictBannerState extends State<VerdictBanner> {
  @override
  void initState() {
    super.initState();
    if (widget.haptic) _vibrate();
  }

  Future<void> _vibrate() async {
    switch (widget.verdict) {
      case 'authentic':
        await HapticFeedback.mediumImpact();
      case 'tampered':
      case 'unknown':
        await HapticFeedback.heavyImpact();
        await Future.delayed(const Duration(milliseconds: 180));
        await HapticFeedback.heavyImpact();
      default:
        await HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = VerdictStyle.of(widget.verdict);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0).toDouble(),
        child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: s.color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: s.color.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Column(children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.3, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (context, k, child) => Transform.scale(scale: k, child: child),
            child: Icon(s.icon, color: Colors.white, size: 72),
          ),
          const SizedBox(height: 8),
          Text(s.title, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(widget.detail ?? s.subtitle,
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
        ]),
      ),
    );
  }
}

class SkillsCard extends StatelessWidget {
  const SkillsCard({super.key, required this.skills});
  final Map<String, dynamic>? skills;

  @override
  Widget build(BuildContext context) {
    if (skills == null) return const SizedBox.shrink();
    final list = List<Map<String, dynamic>>.from(
        (skills!['skills'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text('Compétences (analyse IA)', style: Theme.of(context).textTheme.titleMedium),
          ]),
          const SizedBox(height: 8),
          Text(skills!['summary'] ?? ''),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in list)
              Chip(
                label: Text(s['name'] ?? ''),
                avatar: s['level'] == 'Avancé' ? const Icon(Icons.star, size: 16) : null,
                visualDensity: VisualDensity.compact,
              ),
          ]),
        ]),
      ),
    );
  }
}

class FieldsCard extends StatelessWidget {
  const FieldsCard({super.key, required this.fields, this.hidden = const []});
  final Map<String, dynamic> fields;
  final List<String> hidden;

  @override
  Widget build(BuildContext context) {
    final grey = Theme.of(context).colorScheme.outline;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: [
          for (final key in fieldLabels.keys)
            if (fields.containsKey(key))
              ListTile(
                dense: true,
                title: Text(fieldLabels[key]!),
                subtitle: Text(formatValue(fields[key]), style: const TextStyle(fontSize: 15)),
              )
            else if (hidden.contains(key))
              ListTile(
                dense: true,
                leading: Icon(Icons.visibility_off, color: grey),
                title: Text(fieldLabels[key]!, style: TextStyle(color: grey)),
                subtitle: Text('Masqué par l\'étudiant — preuve vérifiée quand même',
                    style: TextStyle(color: grey)),
              ),
        ]),
      ),
    );
  }
}

class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.future, required this.builder, this.onRetry});
  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 8),
                Text('${snap.error}', textAlign: TextAlign.center),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('Réessayer')),
              ]),
            ),
          );
        }
        return builder(snap.data as T);
      },
    );
  }
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
}

/// Bouton de déconnexion avec confirmation (proposé par Salma Rezgui).
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key, required this.space, required this.onLogout});
  final String space;
  final VoidCallback onLogout;

  Future<void> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.logout, size: 36),
        title: const Text('Se déconnecter ?'),
        content: Text('Voulez-vous vraiment quitter votre espace $space ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitter')),
        ],
      ),
    );
    if (ok == true) onLogout();
  }

  @override
  Widget build(BuildContext context) =>
      IconButton(icon: const Icon(Icons.logout), tooltip: 'Se déconnecter', onPressed: () => _confirm(context));
}

final _emailPattern = RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$');

/// Message d'erreur pour une adresse e-mail saisie, ou null si elle est correcte.
String? emailError(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Saisissez une adresse e-mail';
  if (!_emailPattern.hasMatch(v)) return 'Adresse e-mail non correcte';
  return null;
}
