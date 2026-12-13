import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../app_routes.dart';
import '../models/pedido.dart';
import '../models/prestador.dart';
import '../services/api_service.dart';
import '../services/contactos.dart';
import '../services/seguimento_prestador.dart';
import 'ler_qr_screen.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/estado_stepper.dart';
import '../widgets/pf_mapa.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_chip.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_skeleton.dart';
import '../widgets/pf_top_bar.dart';
import '../widgets/pf_text_field.dart';
import '../widgets/prestador_card.dart';

/// Acompanhamento ao vivo (GET /pedidos/:id a cada 3 s): procurar → atribuído
/// → a caminho → no local (confirmado com o QR) → concluído. Sem barra inferior. Ajuda e cancelar separados (RU09).
class AcompanhamentoScreen extends StatefulWidget {
  /// Id do pedido no servidor.
  final int? pedidoId;

  const AcompanhamentoScreen({super.key, this.pedidoId});

  @override
  State<AcompanhamentoScreen> createState() => _AcompanhamentoScreenState();
}

class _AcompanhamentoScreenState extends State<AcompanhamentoScreen> {
  Pedido? _pedido;
  String? _erro;
  Timer? _atualizacao;

  /// Posição do prestador no mapa (real ou simulada: config/gps_config.dart).
  final SeguimentoPrestador _seguimento = SeguimentoPrestador();

  /// Minutos que faltam, recalculados com a distância atual do prestador (null
  /// até à primeira consulta: nessa altura vale a estimativa inicial do pedido).
  int? _etaMin;
  int? _ultimoBalde; // distância da última consulta, arredondada a 100 m
  DateTime _ultimaConsulta = DateTime.fromMillisecondsSinceEpoch(0);
  bool _aConsultarEta = false;
  bool _aChegar = false; // a menos de 80 m da morada

  LatLng? get _destino => (_pedido?.latitude != null && _pedido?.longitude != null)
      ? LatLng(_pedido!.latitude!, _pedido!.longitude!)
      : null;

  EstadoPedido get _estado => _pedido?.estado ?? EstadoPedido.procurar;

  /// Prestador atribuído (null enquanto o servidor ainda não encontrou nenhum).
  Prestador? get _prestador => _pedido?.prestador;

  String get _primeiroNome => _prestador?.primeiroNome ?? 'O prestador';

  String get _total =>
      _pedido?.total != null ? euros(_pedido!.total!) : '—';

  @override
  void initState() {
    super.initState();
    _seguimento.posicao.addListener(_aoMoverPrestador);
    _carregar();
    // "Tempo real": pergunta o estado ao servidor a cada 3 segundos.
    _atualizacao = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _carregar(),
    );
  }

  @override
  void dispose() {
    _atualizacao?.cancel();
    _seguimento.posicao.removeListener(_aoMoverPrestador);
    _seguimento.dispose();
    super.dispose();
  }

  /// GET /pedidos/:id
  Future<void> _carregar() async {
    final int? id = widget.pedidoId;
    if (id == null) {
      setState(() => _erro = 'Pedido não indicado.');
      return;
    }
    try {
      final Pedido novo = await Api.pedido(id);
      if (!mounted) return;
      final EstadoPedido? antes = _pedido?.estado;
      setState(() {
        _pedido = novo;
        _erro = null;
      });
      _seguimento.atualizar(novo);
      if (antes != null && antes != novo.estado) _avisarMudanca(novo);
      if (!novo.ativo) _atualizacao?.cancel();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.mensagem);
    }
  }

  /// Mensagem curta quando o estado muda (notificação dentro da app).
  void _avisarMudanca(Pedido p) {
    final String nome = p.prestador?.primeiroNome ?? 'O prestador';
    final String? texto = switch (p.estado) {
      EstadoPedido.atribuido => '$nome aceitou o seu pedido.',
      EstadoPedido.aCaminho => '$nome está a caminho.',
      EstadoPedido.noLocal => '$nome chegou ao local.',
      EstadoPedido.concluido => 'Serviço concluído.',
      EstadoPedido.cancelado => 'Pedido cancelado.',
      EstadoPedido.procurar => null,
    };
    if (texto != null) {
      PFFeedback.mostrar(context, PFTipoFeedback.sucesso, texto);
    }
  }

  void _irParaInicio() {
    Navigator.of(context).popUntil(ModalRoute.withName(AppRoutes.home));
  }

  Future<void> _cancelar() async {
    final bool cancelar = await PFDialogo.confirmar(
      context,
      icone: PFIcons.aviso,
      titulo: 'Cancelar o pedido?',
      texto: 'O prestador deixa de ir a caminho. Pode fazer um novo pedido quando quiser.',
      textoSeguro: 'Manter pedido',
      textoAcao: 'Cancelar pedido',
      destrutivo: true,
    );
    if (!cancelar || !mounted || _pedido == null) return;
    try {
      await Api.cancelar(_pedido!.id); // PATCH /pedidos/:id/cancelar
      if (!mounted) return;
      PFFeedback.mostrar(context, PFTipoFeedback.aviso, 'Pedido cancelado.');
      _irParaInicio();
    } on ApiException catch (e) {
      if (!mounted) return;
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  /// POST /pedidos/:id/chegada {codigo} — o cliente lê o QR do prestador.
  /// Lê com a câmara; se falhar, o cliente pode escrever o código à mão.
  Future<void> _confirmarChegada() async {
    final Pedido? p = _pedido;
    if (p == null) return;
    final ResultadoQr? lido = await Navigator.of(context).push<ResultadoQr>(
      MaterialPageRoute(builder: (_) => LerQrScreen(pedidoId: p.id)),
    );
    if (lido == null || !mounted) return;
    String? codigo = lido.codigo;
    if (lido.manual) {
      codigo = await showDialog<String>(
        context: context,
        builder: (_) => const _DialogoCodigoQr(),
      );
    }
    if (codigo == null || codigo.trim().isEmpty || !mounted) return;
    try {
      final Pedido novo = await Api.confirmarChegada(p.id, codigo);
      if (!mounted) return;
      setState(() => _pedido = novo);
      _seguimento.atualizar(novo);
      PFFeedback.mostrar(
          context, PFTipoFeedback.sucesso, 'Chegada confirmada.');
    } on ApiException catch (e) {
      if (!mounted) return;
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  /// Cada vez que o prestador se mexe (real ou simulado): se a distância mudou
  /// uns 100 m, pede ao servidor o tempo que falta para essa distância.
  void _aoMoverPrestador() {
    final LatLng? pos = _seguimento.posicao.value;
    final LatLng? destino = _destino;
    if (pos == null || destino == null || _estado != EstadoPedido.aCaminho) {
      return;
    }
    final double metros = const Distance()(pos, destino);

    final bool chegando = metros < 80;
    if (chegando != _aChegar) setState(() => _aChegar = chegando);

    final int balde = (metros / 100).round();
    if (balde == _ultimoBalde || _aConsultarEta) return;
    if (DateTime.now().difference(_ultimaConsulta) <
        const Duration(seconds: 3)) {
      return; // no máximo uma consulta de 3 em 3 segundos
    }
    _consultarEta(metros, balde);
  }

  Future<void> _consultarEta(double metros, int balde) async {
    _aConsultarEta = true;
    _ultimaConsulta = DateTime.now();
    try {
      final int minutos = await Api.chegadaRestante(metros / 1000);
      if (!mounted) return;
      setState(() {
        _etaMin = minutos;
        _ultimoBalde = balde;
      });
    } on ApiException {
      // fica com o valor anterior e tenta de novo no próximo movimento
    } finally {
      _aConsultarEta = false;
    }
  }

  /// Abre a aplicação de telefone com o número do prestador.
  Future<void> _ligar(String telefone) async {
    final bool ok = await ligarPara(telefone);
    if (!ok && mounted) {
      PFFeedback.mostrar(context, PFTipoFeedback.erro,
          'Não foi possível abrir o telefone. O número é $telefone.');
    }
  }

  void _pagarOuAvaliar() {
    final Pedido? p = _pedido;
    if (p == null) return;
    Navigator.of(context).pushNamed(
      p.pago ? AppRoutes.avaliacao : AppRoutes.pagamento,
      arguments: p.id,
    );
  }

  String get _titulo {
    switch (_estado) {
      case EstadoPedido.procurar:
        return 'A procurar o prestador mais próximo…';
      case EstadoPedido.atribuido:
        return '$_primeiroNome vai atender o pedido';
      case EstadoPedido.aCaminho:
        if (_aChegar) return '$_primeiroNome está a chegar';
        return '$_primeiroNome chega em ${_etaMin ?? _pedido?.tempoEstimadoMin ?? _prestador?.etaMinutos ?? 15} min';
      case EstadoPedido.noLocal:
        return '$_primeiroNome está à sua porta';
      case EstadoPedido.concluido:
        return 'Serviço concluído';
      case EstadoPedido.cancelado:
        return 'Pedido cancelado';
    }
  }

  /// Botão de baixo: muda com o estado que vem do servidor.
  Widget _botaoInferior() {
    switch (_estado) {
      case EstadoPedido.procurar:
        return const PFButton(
          texto: 'A procurar prestador…',
          carregando: true,
          onPressed: null,
        );
      case EstadoPedido.atribuido:
        // O prestador tem um tempo limitado para aceitar; só depois há telefone.
        return PFButton(
          texto: 'À espera que $_primeiroNome aceite…',
          carregando: true,
          onPressed: null,
        );
      case EstadoPedido.aCaminho:
      case EstadoPedido.noLocal:
        {
          final String? telefone = _prestador?.telefone;
          return PFButton(
            texto: telefone == null
                ? 'Telefone do prestador indisponível'
                : 'Ligar a $_primeiroNome',
            icone: PFIcons.telefone,
            variante: PFVariante.secundario,
            onPressed: telefone == null ? null : () => _ligar(telefone),
          );
        }
      case EstadoPedido.concluido:
        if (_pedido?.estrelas != null) {
          return PFButton(texto: 'Voltar ao início', onPressed: _irParaInicio);
        }
        return PFButton(
          texto: _pedido?.pago == true ? 'Avaliar serviço' : 'Pagar $_total',
          icone: _pedido?.pago == true ? PFIcons.estrela : PFIcons.cartao,
          onPressed: _pagarOuAvaliar,
        );
      case EstadoPedido.cancelado:
        return PFButton(texto: 'Voltar ao início', onPressed: _irParaInicio);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool procura = _estado == EstadoPedido.procurar;
    final bool concluido = _estado == EstadoPedido.concluido;
    final bool prestadorVisivel = _estado == EstadoPedido.aCaminho ||
        _estado == EstadoPedido.noLocal;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? resultado) {
        if (!didPop) _irParaInicio();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              PFTopBar(
                titulo: 'A sua reparação',
                subtitulo: _estado.rotulo,
                onVoltar: _irParaInicio,
                trailing: const PFTag(
                  texto: 'Ao vivo',
                  tipo: PFTagTipo.sucesso,
                  icone: PFIcons.localizacao,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    PFSpacing.margem,
                    PFSpacing.s,
                    PFSpacing.margem,
                    PFSpacing.l,
                  ),
                  children: [
                    PFMapa(
                      altura: 200,
                      destino: _destino,
                      prestador: _seguimento.posicao,
                      mostrarPrestador: prestadorVisivel,
                    ),
                    const SizedBox(height: PFSpacing.l),
                    Text(_titulo, style: PFText.h2),
                    const SizedBox(height: PFSpacing.l),
                    if (_erro != null) ...[
                      PFCard(
                        cor: PFColors.warningBg,
                        corBorda: PFColors.warningBg,
                        child: Text(
                          _erro!,
                          style: PFText.secundario.copyWith(
                            color: PFColors.warningText,
                          ),
                        ),
                      ),
                      const SizedBox(height: PFSpacing.l),
                    ],
                    if (!procura) ...[
                      EstadoStepper(atual: _estado),
                      const SizedBox(height: PFSpacing.l),
                      if (_prestador != null)
                        PrestadorCard(
                          prestador: _prestador!,
                          etaMinutos:
                              _estado == EstadoPedido.aCaminho ? _etaMin : null,
                        ),
                    ] else
                      const PFCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PFSkeleton(altura: 20, largura: 180),
                            SizedBox(height: PFSpacing.m),
                            PFSkeleton(altura: 14),
                            SizedBox(height: PFSpacing.s),
                            PFSkeleton(altura: 14, largura: 120),
                          ],
                        ),
                      ),
                    if (!procura &&
                        !concluido &&
                        _estado != EstadoPedido.cancelado) ...[
                      const SizedBox(height: PFSpacing.l),
                      // Chegada confirmada com o QR que o prestador mostra.
                      PFButton(
                        texto: _estado == EstadoPedido.aCaminho
                            ? 'Confirmar chegada (QR)'
                            : 'Chegada confirmada',
                        icone: PFIcons.qr,
                        variante: PFVariante.secundario,
                        onPressed: _estado == EstadoPedido.aCaminho
                            ? _confirmarChegada
                            : null,
                      ),
                    ],
                    if (!concluido && _estado != EstadoPedido.cancelado) ...[
                      const SizedBox(height: PFSpacing.xl),
                      PFButton(
                        texto: 'Ajuda',
                        icone: PFIcons.ajuda,
                        variante: PFVariante.contorno,
                        onPressed: () =>
                            Navigator.of(context).pushNamed(AppRoutes.ajuda),
                      ),
                      // Só se cancela antes de o prestador sair.
                      // A API deixa cancelar até o serviço começar (em_curso).
                      if (_pedido != null && !_pedido!.emCurso) ...[
                        const SizedBox(height: PFSpacing.l),
                        PFButton(
                          texto: 'Cancelar pedido',
                          variante: PFVariante.contornoDestrutivo,
                          onPressed: _cancelar,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  PFSpacing.margem,
                  PFSpacing.s,
                  PFSpacing.margem,
                  PFSpacing.m,
                ),
                child: _botaoInferior(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Janela para introduzir à mão o código do QR que o prestador mostra no ecrã
/// (alternativa à leitura com a câmara, em LerQrScreen).
class _DialogoCodigoQr extends StatefulWidget {
  const _DialogoCodigoQr();

  @override
  State<_DialogoCodigoQr> createState() => _DialogoCodigoQrState();
}

class _DialogoCodigoQrState extends State<_DialogoCodigoQr> {
  final TextEditingController _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _colar() async {
    final ClipboardData? dados = await Clipboard.getData(Clipboard.kTextPlain);
    if (dados?.text != null) setState(() => _codigo.text = dados!.text!.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirmar chegada'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Peça ao prestador para mostrar o código QR e introduza o código.',
            style: PFText.secundario,
          ),
          const SizedBox(height: PFSpacing.l),
          PFTextField(
            etiqueta: 'Código',
            dica: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
            controlador: _codigo,
            iconePrefixo: PFIcons.qr,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: PFSpacing.s),
          TextButton(onPressed: _colar, child: const Text('Colar código')),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _codigo.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_codigo.text.trim()),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
