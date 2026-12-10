import 'package:url_launcher/url_launcher.dart';

/// Vazio é válido (o telefone é opcional). Mesma regra do servidor: só números,
/// espaços e um + inicial, com 6 a 19 caracteres.
bool telefoneValido(String texto) {
  final String t = texto.trim();
  return t.isEmpty || RegExp(r'^\+?[0-9 ]{6,19}$').hasMatch(t);
}

/// Abre a aplicação de telefone com o número já marcado. false se não foi possível
/// (por exemplo num emulador sem telefone).
Future<bool> ligarPara(String numero) async {
  final String limpo = numero.replaceAll(RegExp(r'[^0-9+]'), '');
  if (limpo.isEmpty) return false;
  try {
    return await launchUrl(Uri(scheme: 'tel', path: limpo));
  } catch (_) {
    return false;
  }
}

/// Abre a aplicação de email com destinatário e assunto preenchidos.
Future<bool> escreverPara(String email, {String assunto = ''}) async {
  try {
    return await launchUrl(Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: assunto.isEmpty ? null : {'subject': assunto},
    ));
  } catch (_) {
    return false;
  }
}
