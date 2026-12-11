import 'package:flutter/material.dart';

import '../models/prestador.dart';
import '../theme/app_theme.dart';
import 'pf_avatar.dart';
import '../theme/pf_icons.dart';
import 'pf_card.dart';

/// Cartão do prestador (RF25): avaliação, número de serviços e chegada,
/// sempre visíveis antes de qualquer decisão.
class PrestadorCard extends StatelessWidget {
  final Prestador prestador;
  final Widget? rodape;

  /// Minutos que faltam (recalculados com a posição atual). Sem valor, mostra a
  /// estimativa inicial do prestador.
  final int? etaMinutos;

  const PrestadorCard({
    super.key,
    required this.prestador,
    this.rodape,
    this.etaMinutos,
  });

  @override
  Widget build(BuildContext context) {
    return PFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PFAvatar(foto: prestador.foto, nome: prestador.nome, raio: 28),
              const SizedBox(width: PFSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(prestador.nome, style: PFText.h4),
                    Text(prestador.profissao, style: PFText.secundario),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PFSpacing.m),
          Wrap(
            spacing: PFSpacing.l,
            runSpacing: PFSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    PFIcons.estrela,
                    size: 16,
                    color: PFColors.warningText,
                  ),
                  const SizedBox(width: PFSpacing.xs),
                  Text(
                    prestador.avaliacaoTexto,
                    style: PFText.secundario.copyWith(
                      color: PFColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: PFSpacing.xs),
                  Text('(${prestador.numAvaliacoes})', style: PFText.secundario),
                ],
              ),
              Text(
                '${prestador.servicos} serviços',
                style: PFText.secundario.copyWith(
                  color: PFColors.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${etaMinutos ?? prestador.etaMinutos} min',
                style: PFText.secundario.copyWith(
                  color: PFColors.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (rodape != null) ...[
            const SizedBox(height: PFSpacing.l),
            rodape!,
          ],
        ],
      ),
    );
  }
}
