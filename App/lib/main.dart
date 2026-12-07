import 'package:flutter/material.dart';

import 'app_routes.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Recupera a sessão guardada (se houver) antes de desenhar o primeiro ecrã. (utiliza o flutter secure storage e não o SharedPreferences)
  final bool temSessao = await Api.restaurarSessao();
  runApp(ProntoFixApp(temSessao: temSessao));
}

class ProntoFixApp extends StatelessWidget {
  final bool temSessao;

  const ProntoFixApp({super.key, this.temSessao = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ProntoFix',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Com sessão guardada abre logo o ecrã principal (cliente ou prestador).
      onGenerateInitialRoutes: (String inicial) {
        final String nome = temSessao ? AppRoutes.home : AppRoutes.splash;
        return [
          MaterialPageRoute<void>(
            settings: RouteSettings(
              name: nome,
              arguments: temSessao ? Api.utilizador!.prestador : null,
            ),
            builder: AppRoutes.routes[nome]!,
          ),
        ];
      },
      routes: AppRoutes.routes,
    );
  }
}
