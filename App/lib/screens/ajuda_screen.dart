import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/contactos.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_acordeao.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_top_bar.dart';

/// Ajuda: perguntas frequentes e contacto com o suporte por email (RF29).
class AjudaScreen extends StatelessWidget {
  const AjudaScreen({super.key});

  static const List<PFItemAcordeao> _perguntas = [
    PFItemAcordeao(
      'Quanto tempo demora a chegar um prestador?',
      'Depende da distância do prestador livre mais próximo. Antes de confirmar vê o tempo estimado e, depois, acompanha o prestador no mapa.',
    ),
    PFItemAcordeao(
      'Como sei quanto vou pagar?',
      'Antes de confirmar mostramos uma estimativa em euros. Ao concluir, o prestador indica o valor final, e é esse valor que fica registado no pagamento.',
    ),
    PFItemAcordeao(
      'Para que serve o QR de chegada?',
      'Quando chega, o prestador mostra-lhe um código QR. Ao lê-lo (ou ao escrever o código) confirma que ele está mesmo no local, e o serviço pode começar.',
    ),
    PFItemAcordeao(
      'E se o prestador não aceitar o pedido?',
      'Cada prestador tem um tempo limitado para aceitar. Se não responder ou recusar, o pedido passa automaticamente ao seguinte, sem ter de fazer nada.',
    ),
    PFItemAcordeao(
      'Como pago o serviço?',
      'Paga diretamente ao prestador (MB Way, cartão ou dinheiro) e escolhe na app o método usado. A app regista o valor no pedido, e pode consultá-lo em Perfil > Pagamentos.',
    ),
    PFItemAcordeao(
      'Posso cancelar um pedido?',
      'Sim. No acompanhamento, escolha "Cancelar pedido" e confirme, enquanto o serviço não tiver começado.',
    ),
  ];

  Future<void> _contactar(BuildContext context) async {
    final bool ok = await escreverPara(emailSuporte, assunto: 'Ajuda ProntoFix');
    if (!ok && context.mounted) {
      PFFeedback.mostrar(
        context,
        PFTipoFeedback.erro,
        'Não foi possível abrir o email. Escreva para $emailSuporte.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: 'Ajuda',
              subtitulo: 'Perguntas frequentes',
              onVoltar: () => Navigator.of(context).maybePop(),
            ),
            const Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  PFSpacing.margem,
                  PFSpacing.s,
                  PFSpacing.margem,
                  PFSpacing.l,
                ),
                child: PFAcordeao(itens: _perguntas),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PFSpacing.margem,
                PFSpacing.s,
                PFSpacing.margem,
                PFSpacing.m,
              ),
              child: PFButton(
                texto: 'Contactar o suporte',
                icone: PFIcons.mail,
                onPressed: () => _contactar(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
