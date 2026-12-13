import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/pedido.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pedido_card.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_estado_vazio.dart';
import '../widgets/pf_foto_pedido.dart';
import '../widgets/pf_titulo_seccao.dart';
import '../widgets/pf_top_bar.dart';

/// Detalhe de um pedido (aberto a partir do Histórico, para cliente e prestador):
/// serviço, datas, fotos, valores, pagamento e avaliação. Vem de GET /pedidos/:id.
class DetalhePedidoScreen extends StatefulWidget {
  /// Id do pedido no servidor.
  final int? pedidoId;

  const DetalhePedidoScreen({super.key, this.pedidoId});

  @override
  State<DetalhePedidoScreen> createState() => _DetalhePedidoScreenState();
}

class _DetalhePedidoScreenState extends State<DetalhePedidoScreen> {
  Pedido? _pedido;
  String? _erro;
  bool _aCarregar = true;

  bool get _prestador => Api.utilizador?.prestador ?? false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final int? id = widget.pedidoId;
    if (id == null) {
      setState(() {
        _erro = 'Pedido desconhecido.';
        _aCarregar = false;
      });
      return;
    }
    try {
      final Pedido p = await Api.pedido(id);
      if (!mounted) return;
      setState(() {
        _pedido = p;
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

  Future<void> _abrir(String rota) async {
    await Navigator.of(context).pushNamed(rota, arguments: widget.pedidoId);
    if (mounted) _carregar();
  }

  /// Botão de baixo (só cliente): pagar ou avaliar, se ainda faltar.
  Widget? _acao(Pedido p) {
    if (_prestador || p.estado != EstadoPedido.concluido) return null;
    if (!p.pago && p.estrelas == null) {
      return PFButton(
        texto: p.total != null ? 'Pagar ${euros(p.total!)}' : 'Pagar',
        icone: PFIcons.cartao,
        onPressed: () => _abrir(AppRoutes.pagamento),
      );
    }
    if (p.pago && p.estrelas == null) {
      return PFButton(
        texto: 'Avaliar serviço',
        icone: PFIcons.estrela,
        onPressed: () => _abrir(AppRoutes.avaliacao),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Pedido? p = _pedido;
    final Widget? acao = p == null ? null : _acao(p);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: 'Detalhe do pedido',
              subtitulo: p?.categoria,
              onVoltar: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _aCarregar
                  ? const Center(child: CircularProgressIndicator())
                  : p == null
                      ? PFEstadoVazio(
                          icone: PFIcons.aviso,
                          titulo: 'Não foi possível abrir o pedido',
                          texto: _erro ?? '',
                          acaoTexto: 'Tentar de novo',
                          onAcao: () {
                            setState(() => _aCarregar = true);
                            _carregar();
                          },
                        )
                      : _conteudo(p),
            ),
            if (acao != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  PFSpacing.margem,
                  PFSpacing.s,
                  PFSpacing.margem,
                  PFSpacing.m,
                ),
                child: acao,
              ),
          ],
        ),
      ),
    );
  }

  Widget _conteudo(Pedido p) {
    final String pessoa = _prestador ? 'Cliente' : 'Prestador';
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        PFSpacing.margem,
        PFSpacing.s,
        PFSpacing.margem,
        PFSpacing.l,
      ),
      children: [
        PFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tagDoEstado(p.estado),
              const SizedBox(height: PFSpacing.m),
              Text(p.descricao.isEmpty ? p.categoria : p.descricao,
                  style: PFText.h4),
            ],
          ),
        ),
        const PFTituloSeccao('Serviço', topo: PFSpacing.xl),
        _Dados([
          _Dado('Categoria', p.categoria),
          if (p.morada.isNotEmpty) _Dado('Morada', p.morada),
          _Dado(pessoa, p.contraparte),
          _Dado('Pedido feito', dataCurta(p.criadoEm)),
          if (p.concluidoEm != null)
            _Dado('Concluído', dataCurta(p.concluidoEm)),
        ]),
        if (p.temFoto) ...[
          const PFTituloSeccao('Fotos', topo: PFSpacing.xl),
          PFGaleriaFotos(caminhos: p.fotos),
        ],
        const PFTituloSeccao('Valores', topo: PFSpacing.xl),
        _Dados([
          if (p.precoEstimado != null)
            _Dado('Estimativa', euros(p.precoEstimado!)),
          if (p.precoFinal != null)
            _Dado('Preço final', euros(p.precoFinal!), forte: true),
          if (p.pago)
            _Dado(
              'Pagamento',
              '${euros(p.pagamentoValor ?? p.total ?? 0)} · ${p.pagamentoMetodo ?? ''}',
            ),
          if (p.pago && p.pagamentoEm != null)
            _Dado('Pago em', dataCurta(p.pagamentoEm)),
          if (!p.pago && p.estado == EstadoPedido.concluido)
            const _Dado('Pagamento', 'Por pagar'),
          if (p.estado == EstadoPedido.cancelado)
            const _Dado('Pagamento', 'Pedido cancelado'),
        ]),
        if (p.estrelas != null) ...[
          const PFTituloSeccao('Avaliação', topo: PFSpacing.xl),
          PFCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (int i = 1; i <= 5; i++)
                      Icon(
                        PFIcons.estrela,
                        size: 24,
                        color: i <= p.estrelas!
                            ? PFColors.warning
                            : PFColors.disabled,
                      ),
                    const SizedBox(width: PFSpacing.s),
                    Text('${p.estrelas} de 5', style: PFText.secundario),
                  ],
                ),
                if ((p.avaliacaoComentario ?? '').isNotEmpty) ...[
                  const SizedBox(height: PFSpacing.s),
                  Text(p.avaliacaoComentario!, style: PFText.corpo),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Dado {
  final String rotulo;
  final String valor;
  final bool forte;

  const _Dado(this.rotulo, this.valor, {this.forte = false});
}

/// Cartão com pares "rótulo → valor", separados por linhas finas.
class _Dados extends StatelessWidget {
  final List<_Dado> dados;

  const _Dados(this.dados);

  @override
  Widget build(BuildContext context) {
    return PFCard(
      child: Column(
        children: [
          for (int i = 0; i < dados.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: PFSpacing.s),
                child: Divider(height: 1, thickness: 1, color: PFColors.border),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(dados[i].rotulo, style: PFText.secundario),
                ),
                const SizedBox(width: PFSpacing.m),
                Expanded(
                  flex: 3,
                  child: Text(
                    dados[i].valor,
                    textAlign: TextAlign.right,
                    style: dados[i].forte ? PFText.corpoForte : PFText.corpo,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
