import 'package:flutter/material.dart';

import 'screens/admin_screen.dart';
import 'screens/employer_home.dart';
import 'screens/login_screen.dart';
import 'screens/student_home.dart';
import 'screens/university_home.dart';
import 'services/api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.init();
  runApp(const CertiChainApp());
}

class CertiChainApp extends StatelessWidget {
  const CertiChainApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Palette claire et sobre : bleu ardoise (couleur principale), fonds ivoire
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF3E5C88));
    return MaterialApp(
      title: 'CertiChain',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8F8F6),
        cardTheme: CardThemeData(
          margin: const EdgeInsets.symmetric(vertical: 6),
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE7E5E0)),
          ),
        ),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF8F8F6), surfaceTintColor: Colors.transparent),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3E5C88), brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: const RootScreen(),
    );
  }
}

/// Affiche l'écran d'accueil correspondant au rôle de l'utilisateur connecté.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  void _refresh() => setState(() {});

  Future<void> _logout() async {
    await Api.instance.logout();
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final api = Api.instance;
    if (api.user == null) return LoginScreen(onLoggedIn: _refresh);
    switch (api.role) {
      case 'admin':
        return AdminScreen(onLogout: _logout);
      case 'university':
        return UniversityHome(onLogout: _logout);
      case 'student':
        return StudentHome(onLogout: _logout);
      case 'employer':
        return EmployerHome(onLogout: _logout);
      default:
        return LoginScreen(onLoggedIn: _refresh);
    }
  }
}
