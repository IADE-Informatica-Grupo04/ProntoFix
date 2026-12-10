import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';

/// Categoria de serviço (ex.: Canalização). A lista vem da API (GET /categorias);
/// aqui só se decide o ícone e a cor de cada uma.
class Servico {
  final String nome;
  final IconData icone;
  final Color corFundo;

  const Servico({
    required this.nome,
    required this.icone,
    required this.corFundo,
  });
}

/// Ícone e cor de uma categoria. Categorias novas usam o ícone por omissão.
Servico servicoDaCategoria(String nome) {
  switch (nome) {
    case 'Canalização':
      return Servico(nome: nome, icone: PFIcons.gota, corFundo: PFColors.tint);
    case 'Eletricidade':
      return Servico(nome: nome, icone: PFIcons.raio, corFundo: PFColors.warningBg);
    case 'Serralharia':
      return Servico(nome: nome, icone: PFIcons.chave, corFundo: PFColors.accentBg);
    case 'Pintura':
      return Servico(nome: nome, icone: Icons.format_paint_outlined, corFundo: PFColors.successBg);
    case 'Carpintaria':
      return Servico(nome: nome, icone: Icons.handyman_outlined, corFundo: PFColors.warningBg);
    case 'Limpeza':
      return Servico(nome: nome, icone: Icons.cleaning_services_outlined, corFundo: PFColors.tint);
    default:
      return Servico(nome: nome, icone: PFIcons.chaveInglesa, corFundo: PFColors.tint);
  }
}
