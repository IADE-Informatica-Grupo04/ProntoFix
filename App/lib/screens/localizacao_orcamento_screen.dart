import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../app_routes.dart';
import '../models/dados_pedido.dart';
import '../services/api_service.dart';
import '../services/gps_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_mapa.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_text_field.dart';
import '../widgets/pf_top_bar.dart';

/// Passo 2 de 3: localização e estimativa. Pede permissão de GPS com
/// alternativa por escrito (RM02) e mostra o preço antes de confirmar.
class LocalizacaoOrcamentoScreen extends StatefulWidget {
  final DadosPedido dados;

  const LocalizacaoOrcamentoScreen({super.key, required this.dados});

  @override
  State<LocalizacaoOrcamentoScreen> createState() =>
      _LocalizacaoOrcamentoScreenState();
}

class _LocalizacaoOrcamentoScreenState
    extends State<LocalizacaoOrcamentoScreen> {
  final TextEditingController _morada = TextEditingController();
  bool _tentou = false;
  bool _aEnviar = false;

  /// Posição do GPS (null se o cliente não a deu) e a morada que dela veio.
  /// Se o cliente alterar a morada à mão, as coordenadas passam a vir dela.
  LatLng? _posicao;
  String _moradaDoGps = '';

  /// Refs das fotos já enviadas ao servidor (pela ordem de dados.fotos). Guardadas
  /// para que, se a criação do pedido falhar, tentar de novo não as reenvie.
  final List<String> _refs = <String>[];

  /// Estimativa pedida ao servidor (POST /pedidos/estimativa).
  Estimativa? _estimativa;
  String? _erroEstimativa;

  @override
  void initState() {
    super.initState();
    _carregarEstimativa();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pedirPermissao());
  }

  Future<void> _carregarEstimativa() async {
    try {
      // POST /pedidos/estimativa {categoria_id, latitude, longitude}
      final e = await Api.estimativa(
        widget.dados.categoria,
        latitude: _posicao?.latitude ?? latitudeDemo,
        longitude: _posicao?.longitude ?? longitudeDemo,
      );
      if (mounted) setState(() => _estimativa = e);
    } on ApiException catch (e) {
      if (mounted) setState(() => _erroEstimativa = e.mensagem);
    }
  }

  @override
  void dispose() {
    _morada.dispose();
    super.dispose();
  }

  Future<void> _pedirPermissao() async {
    if (!mounted) return;
    final bool permitir = await PFDialogo.confirmar(
      context,
      icone: PFIcons.localizacao,
      titulo: 'Usar a sua localização?',
      texto:
          'Usamos o GPS para enviar o prestador certo. Se preferir, escreva a morada.',
      textoSeguro: 'Escrever morada',
      textoAcao: 'Permitir',
    );
    if (!mounted) return;
    if (permitir) {
      await _usarGps();
    } else {
      PFFeedback.mostrar(
        context,
        PFTipoFeedback.info,
        'Sem problema. Escreva a morada abaixo.',
      );
    }
  }

  /// GPS → posição, morada (geocodificação inversa) e nova estimativa.
  Future<void> _usarGps() async {
    try {
      final LatLng pos = await Gps.posicaoAtual();
      final String? morada = await Gps.moradaDe(pos);
      if (!mounted) return;
      setState(() {
        _posicao = pos;
        _moradaDoGps = morada ?? '';
        if (morada != null) _morada.text = morada;
        _estimativa = null;
        _erroEstimativa = null;
      });
      PFFeedback.mostrar(
        context,
        morada == null ? PFTipoFeedback.info : PFTipoFeedback.sucesso,
        morada == null
            ? 'Localização encontrada. Escreva a morada.'
            : 'Localização encontrada.',
      );
      _carregarEstimativa();
    } on GpsException catch (e) {
      if (!mounted) return;
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  bool get _moradaTemNumero => RegExp(r'\d').hasMatch(_morada.text);

  String? get _erroMorada {
    if (!_tentou) return null;
    if (_morada.text.trim().isEmpty) return 'Indique a morada.';
    if (!_moradaTemNumero) return 'Indique o número da porta.';
    return null;
  }

  Future<void> _confirmar() async {
    setState(() => _tentou = true);
    if (_erroMorada != null) return;

    // POST /pedidos — o servidor guarda o pedido, atribui o prestador
    // livre mais próximo e devolve o id.
    setState(() => _aEnviar = true);
    try {
      // Coordenadas: do GPS, ou da morada escrita se foi alterada à mão
      LatLng? local = _posicao;
      if (local == null || _morada.text.trim() != _moradaDoGps) {
        local = await Gps.coordenadasDe(_morada.text.trim()) ?? local;
      }
      if (local == null) {
        if (!mounted) return;
        setState(() => _aEnviar = false);
        PFFeedback.mostrar(context, PFTipoFeedback.erro,
            'Não foi possível localizar esta morada. Use o GPS ou confirme a morada.');
        return;
      }
      // 1) Fotos (opcionais): POST /pedidos/foto, uma a uma → ref
      final List<FotoLocal> fotos = widget.dados.fotos;
      while (_refs.length < fotos.length) {
        final FotoLocal f = fotos[_refs.length];
        _refs.add(await Api.carregarFoto(f.bytes, f.nome));
      }
      // 2) Pedido, com as refs das fotos
      final pedido = await Api.criarPedido(
        categoria: widget.dados.categoria,
        descricao: widget.dados.descricao,
        morada: _morada.text.trim(),
        latitude: local.latitude,
        longitude: local.longitude,
        fotos: _refs,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.acompanhamento,
        ModalRoute.withName(AppRoutes.home),
        arguments: pedido.id,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aEnviar = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dados = widget.dados;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: 'Onde e quanto',
              subtitulo: '${dados.categoria} · ${dados.urgencia}',
              passo: 2,
              onVoltar: () => Navigator.of(context).maybePop(),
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
                  PFMapa(altura: 180, destino: _posicao),
                  const SizedBox(height: PFSpacing.l),
                  PFTextField(
                    etiqueta: 'Morada',
                    dica: 'Rua e número da porta',
                    controlador: _morada,
                    iconePrefixo: PFIcons.localizacao,
                    erro: _erroMorada,
                    ajuda: 'Pode usar o GPS ou escrever a morada.',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: PFSpacing.s),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(PFSpacing.alvo, PFSpacing.alvo),
                      ),
                      onPressed: _usarGps,
                      icon: const Icon(
                        PFIcons.navegacao,
                        size: 20,
                        color: PFColors.primaryPressed,
                      ),
                      label: Text(
                        'Usar a minha localização',
                        style: PFText.secundario.copyWith(
                          color: PFColors.primaryPressed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: PFSpacing.l),
                  PFCard(
                    corBorda: PFColors.primary,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Estimativa', style: PFText.secundario),
                        const SizedBox(height: PFSpacing.xs),
                        Text(
                          _estimativa?.precoTexto ??
                              (_erroEstimativa == null ? 'A calcular…' : '—'),
                          style: PFText.h1.copyWith(color: PFColors.text),
                        ),
                        const SizedBox(height: PFSpacing.s),
                        Row(
                          children: [
                            const Icon(
                              PFIcons.relogio,
                              size: 20,
                              color: PFColors.textSecondary,
                            ),
                            const SizedBox(width: PFSpacing.s),
                            Expanded(
                              child: Text(
                                _estimativa?.chegadaTexto ??
                                    _erroEstimativa ??
                                    'A calcular…',
                                style: PFText.corpoForte,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PFSpacing.m),
                        Text(
                          'Sem custos escondidos: o valor final só muda se o prestador o confirmar consigo.',
                          style: PFText.secundario,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PFSpacing.l),
                  PFCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('O seu pedido', style: PFText.secundario),
                        const SizedBox(height: PFSpacing.xs),
                        Text(
                          dados.descricao.isEmpty
                              ? dados.categoria
                              : dados.descricao,
                          style: PFText.corpoForte,
                        ),
                        if (dados.fotos.isNotEmpty) ...[
                          const SizedBox(height: PFSpacing.m),
                          SizedBox(
                            height: 72,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: dados.fotos.length,
                              separatorBuilder: (context, i) =>
                                  const SizedBox(width: PFSpacing.s),
                              itemBuilder: (context, i) => ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(PFRadius.botao),
                                child: Image.memory(
                                  dados.fotos[i].bytes,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Foto ${i + 1} do problema',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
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
              child: PFButton(
                texto: 'Confirmar pedido',
                icone: PFIcons.certo,
                carregando: _aEnviar,
                onPressed: _aEnviar ? null : _confirmar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
