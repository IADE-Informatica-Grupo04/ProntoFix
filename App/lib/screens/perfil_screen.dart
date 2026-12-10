import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_chip.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_top_bar.dart';

/// Perfil: dados da conta, pagamentos/recebimentos, ajuda e terminar sessão.
class PerfilScreen extends StatefulWidget {
  final bool prestador;

  const PerfilScreen({super.key, required this.prestador});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  @override
  void initState() {
    super.initState();
    _atualizar();
  }

  /// GET /perfil — traz telefone, morada e especialidade.
  Future<void> _atualizar() async {
    try {
      await Api.perfil();
      if (mounted) setState(() {});
    } on ApiException {
      // fica com o que já se sabe da sessão
    }
  }

  Future<void> _abrir(String rota) async {
    await Navigator.of(context).pushNamed(rota);
    if (mounted) setState(() {});
  }

  Future<void> _terminarSessao() async {
    final bool sair = await PFDialogo.confirmar(
      context,
      icone: PFIcons.sair,
      titulo: 'Terminar sessão?',
      texto: 'Vai voltar ao ecrã inicial.',
      textoSeguro: 'Ficar',
      textoAcao: 'Terminar sessão',
      destrutivo: true,
    );
    if (sair && mounted) {
      Api.terminarSessao(); // apaga o token da sessão
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.splash, (rota) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = Api.utilizador;
    final String nome = u?.nome ?? '—';
    final String email = u?.email ?? '';
    final String? telefone =
        (u?.telefone ?? '').isEmpty ? null : u!.telefone;
    final String? especialidade = u?.especialidade;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const PFTopBar(titulo: 'Perfil'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  PFSpacing.margem,
                  PFSpacing.s,
                  PFSpacing.margem,
                  PFSpacing.l,
                ),
                children: [
                  PFCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: PFColors.tint,
                          child: Text(
                            nome.isEmpty ? '?' : nome.substring(0, 1),
                            style: PFText.h3.copyWith(
                              color: PFColors.primaryPressed,
                            ),
                          ),
                        ),
                        const SizedBox(width: PFSpacing.l),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(nome, style: PFText.h3),
                              const SizedBox(height: 2),
                              Text(email, style: PFText.secundario),
                              if (telefone != null)
                                Text(telefone, style: PFText.secundario),
                              const SizedBox(height: PFSpacing.s),
                              PFTag(
                                texto: widget.prestador
                                    ? (especialidade == null
                                        ? 'Prestador'
                                        : 'Prestador · $especialidade')
                                    : 'Cliente',
                                tipo: widget.prestador
                                    ? PFTagTipo.sucesso
                                    : PFTagTipo.info,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PFSpacing.l),
                  PFCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _Linha(
                          icone: PFIcons.utilizador,
                          texto: 'Dados pessoais',
                          onTap: () => _abrir(AppRoutes.dadosPessoais),
                        ),
                        const _Divisor(),
                        _Linha(
                          icone: PFIcons.cartao,
                          texto:
                              widget.prestador ? 'Recebimentos' : 'Pagamentos',
                          onTap: () => _abrir(AppRoutes.pagamentos),
                        ),
                        const _Divisor(),
                        _Linha(
                          icone: PFIcons.ajuda,
                          texto: 'Ajuda',
                          onTap: () => _abrir(AppRoutes.ajuda),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PFSpacing.xxl),
                  PFButton(
                    texto: 'Terminar sessão',
                    icone: PFIcons.sair,
                    variante: PFVariante.contornoDestrutivo,
                    onPressed: _terminarSessao,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divisor extends StatelessWidget {
  const _Divisor();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: PFColors.border);
  }
}

class _Linha extends StatelessWidget {
  final IconData icone;
  final String texto;
  final VoidCallback onTap;

  const _Linha({
    required this.icone,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PFSpacing.l),
          child: Row(
            children: [
              Icon(icone, size: 24, color: PFColors.primaryPressed),
              const SizedBox(width: PFSpacing.l),
              Expanded(child: Text(texto, style: PFText.corpoForte)),
              const Icon(PFIcons.direita, size: 20, color: PFColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
