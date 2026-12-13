import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda a sessão no armazenamento seguro do telemóvel (Keychain no iOS, Keystore no Android), para o utilizador não ter de entrar de novo sempre que abre a app. 
//O token é uma credencial, por isso não vai para SharedPreferences que serve para textos simples.
class SessaoStorage {
  SessaoStorage._();

  static const FlutterSecureStorage _cofre = FlutterSecureStorage();
  static const String _chaveToken = 'sessao_token';
  static const String _chaveUtilizador = 'sessao_utilizador';

  static Future<void> guardar(
      String token, Map<String, dynamic> utilizador) async {
    try {
      await _cofre.write(key: _chaveToken, value: token);
      await _cofre.write(key: _chaveUtilizador, value: jsonEncode(utilizador));
    } catch (_) {
      // Sem armazenamento a sessão só dura até fechar a app;
    }
  }

  /// null se não há sessão guardada (ou se está corrompida).
  static Future<({String token, Map<String, dynamic> utilizador})?> ler() async {
    try {
      final String? token = await _cofre.read(key: _chaveToken);
      final String? utilizador = await _cofre.read(key: _chaveUtilizador);
      if (token == null || utilizador == null) return null;
      return (
        token: token,
        utilizador: jsonDecode(utilizador) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> apagar() async {
    try {
      await _cofre.delete(key: _chaveToken);
      await _cofre.delete(key: _chaveUtilizador);
    } catch (_) {}
  }
}
