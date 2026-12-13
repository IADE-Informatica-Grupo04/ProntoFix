import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';

/// Avatar redondo: a foto de perfil (se existir) ou a inicial do nome.
/// A foto vem de uma rota protegida da API, por isso leva o token nos cabeçalhos.
class PFAvatar extends StatelessWidget {
  /// Caminho da API (ex.: /perfil/foto?v=3). null = sem foto.
  final String? foto;
  final String nome;
  final double raio;

  const PFAvatar({
    super.key,
    required this.foto,
    required this.nome,
    this.raio = 28,
  });

  @override
  Widget build(BuildContext context) {
    final bool temFoto = foto != null && foto!.isNotEmpty;
    return CircleAvatar(
      radius: raio,
      backgroundColor: PFColors.tint,
      // Se a foto não carregar, fica visível a inicial por baixo.
      foregroundImage: temFoto
          ? NetworkImage(Api.urlCompleto(foto!),
              headers: Api.cabecalhosAutenticados)
          : null,
      onForegroundImageError: temFoto ? (erro, pilha) {} : null,
      child: nome.trim().isEmpty
          ? Icon(PFIcons.utilizador,
              size: raio, color: PFColors.primaryPressed)
          : Text(
              nome.trim().substring(0, 1).toUpperCase(),
              style: PFText.h3.copyWith(
                color: PFColors.primaryPressed,
                fontSize: raio * 0.8,
              ),
            ),
    );
  }
}
