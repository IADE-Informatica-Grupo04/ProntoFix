import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/pagamento.dart';
import '../models/pedido.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_estado_vazio.dart';
import '../widgets/pf_top_bar.dart';

/// Pagamentos que o cliente fez ou que o prestador recebeu (GET /pagamentos).
class PagamentosScreen extends StatefulWidget {
  const PagamentosScreen({super.key});

  @override
  State<PagamentosScreen> createState() => _PagamentosScreenState();
}

class _PagamentosScreenState extends State<PagamentosScreen> {
  ResumoPagamentos? _resumo;
  String? _erro;
  bool _aCarregar = true;

  bool get _prestador => Api.utilizador?.prestador ?? false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await Api.pagamentos();
      if (!mounted) return;
      setState(() {
        _resumo = r;
        _erro = null;
        _aCarregar = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.mensagem;
        _aCarregar = false;
      });
    }
  }

  IconData _icone(String metodo) {
    switch (metodo) {
      case 'MB Way':
        return PFIcons.telemovel;
      case 'Dinheiro':
        return PFIcons.dinheiro;
      default:
        return PFIcons.cartao;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String titulo = _prestador ? 'Recebimentos' : 'Pagamentos';
    final ResumoPagamentos? r = _resumo;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: titulo,
              onVoltar: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _aCarregar
                  ? const Center(child: CircularProgressIndicator())
                  : r == null
                      ? PFEstadoVazio(
                          icone: PFIcons.aviso,
                          titulo: 'Sem ligação',
                          texto: _erro ?? '',
                          acaoTexto: 'Tentar de novo',
                          onAcao: () {
                            setState(() => _aCarregar = true);
                            _carregar();
                          },
                        )
                      : r.itens.isEmpty
                          ? PFEstadoVazio(
                              icone: PFIcons.recibo,
                              titulo: _prestador
                                  ? 'Ainda sem recebimentos'
                                  : 'Ainda sem pagamentos',
                              texto: _prestador
                                  ? 'Os serviços pagos pelos clientes aparecem aqui.'
                                  : 'Os serviços que pagar aparecem aqui.',
                            )
                          : RefreshIndicator(
                              onRefresh: _carregar,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  PFSpacing.margem,
                                  PFSpacing.s,
                                  PFSpacing.margem,
                                  PFSpacing.l,
                                ),
                                children: [
                                  PFCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _prestador
                                              ? 'Total recebido'
                                              : 'Total pago',
                                          style: PFText.secundario,
                                        ),
                                        const SizedBox(height: PFSpacing.xs),
                                        Text(euros(r.total), style: PFText.h2),
                                        const SizedBox(height: PFSpacing.xs),
                                        Text(
                                          r.itens.length == 1
                                              ? '1 serviço'
                                              : '${r.itens.length} serviços',
                                          style: PFText.secundario,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: PFSpacing.l),
                                  for (final Pagamento p in r.itens)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: PFSpacing.m),
                                      child: PFCard(
                                        onTap: () =>
                                            Navigator.of(context).pushNamed(
                                          AppRoutes.detalhe,
                                          arguments: p.pedidoId,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 44,
                                              height: 44,
                                              decoration: const BoxDecoration(
                                                color: PFColors.tint,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                _icone(p.metodo),
                                                size: 24,
                                                color: PFColors.navy,
                                              ),
                                            ),
                                            const SizedBox(width: PFSpacing.m),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${p.categoria} · ${p.contraparte}',
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: PFText.h4,
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${dataCurta(p.pagoEm)} · ${p.metodo}',
                                                    style: PFText.secundario,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: PFSpacing.s),
                                            Text(euros(p.valor),
                                                style: PFText.corpoForte),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
