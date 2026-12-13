import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_routes.dart';
import '../models/dados_pedido.dart';
import '../models/servico.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_chip.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_fluxo_pedido.dart';
import '../widgets/pf_text_field.dart';
import '../widgets/pf_top_bar.dart';

/// Passo 1 de 3: o que se passa. Sem barra inferior (RU03); sair a meio pede
/// confirmação. Pedido possível em: abrir → descrever → Continuar → Confirmar.
class NovoPedidoScreen extends StatefulWidget {
  final String? categoriaInicial;

  const NovoPedidoScreen({super.key, this.categoriaInicial});

  @override
  State<NovoPedidoScreen> createState() => _NovoPedidoScreenState();
}

class _NovoPedidoScreenState extends State<NovoPedidoScreen> {
  final TextEditingController _descricao = TextEditingController();
  String _categoria = '';
  List<Servico> _servicos = [];
  bool _aCarregarServicos = true;
  final List<FotoLocal> _fotos = <FotoLocal>[];

  /// Limites do servidor: 5 fotos por pedido, 5 MB cada (o image_picker já
  /// reduz e comprime).
  static const int _maxFotos = 5;
  static const int _tamanhoMaxFoto = 5 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _carregarServicos();
  }

  /// GET /categorias — os serviços que existem no servidor.
  Future<void> _carregarServicos() async {
    setState(() => _aCarregarServicos = true);
    try {
      final lista = await Api.categorias();
      if (!mounted) return;
      setState(() {
        _servicos = lista;
        final bool existe =
            lista.any((s) => s.nome == widget.categoriaInicial);
        _categoria = existe
            ? widget.categoriaInicial!
            : (lista.isEmpty ? '' : lista.first.nome);
        _aCarregarServicos = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _aCarregarServicos = false);
    }
  }

  @override
  void dispose() {
    _descricao.dispose();
    super.dispose();
  }

  void _continuar() {
    Navigator.of(context).pushNamed(
      AppRoutes.localizacao,
      arguments: DadosPedido(
        categoria: _categoria,
        descricao: _descricao.text.trim(),
        fotos: List<FotoLocal>.of(_fotos),
      ),
    );
  }

  Future<void> _escolherFoto() async {
    if (_fotos.length >= _maxFotos) {
      PFFeedback.mostrar(context, PFTipoFeedback.info,
          'Pode juntar no máximo $_maxFotos fotos.');
      return;
    }
    final ImageSource? origem = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: PFColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PFRadius.cartao),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(PFSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Adicionar fotos', style: PFText.h3),
              const SizedBox(height: PFSpacing.s),
              _OpcaoFoto(
                icone: PFIcons.camara,
                texto: 'Tirar foto',
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              _OpcaoFoto(
                icone: PFIcons.galeria,
                texto: 'Escolher da galeria (várias)',
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
              _OpcaoFoto(
                icone: PFIcons.direita,
                texto: 'Saltar',
                onTap: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || origem == null) return;
    await _obterFoto(origem);
  }

  Future<void> _obterFoto(ImageSource origem) async {
    try {
      final ImagePicker picker = ImagePicker();
      final List<XFile> escolhidas;
      if (origem == ImageSource.camera) {
        final XFile? f = await picker.pickImage(
            source: origem, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
        escolhidas = f == null ? <XFile>[] : <XFile>[f];
      } else {
        escolhidas = await picker.pickMultiImage(
            maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      }
      if (escolhidas.isEmpty || !mounted) return; // cancelou

      final int lugares = _maxFotos - _fotos.length;
      int grandes = 0;
      final List<FotoLocal> novas = <FotoLocal>[];
      for (final XFile f in escolhidas.take(lugares)) {
        final Uint8List bytes = await f.readAsBytes();
        if (bytes.length > _tamanhoMaxFoto) {
          grandes++;
          continue;
        }
        novas.add(FotoLocal(bytes, f.name.isEmpty ? 'foto.jpg' : f.name));
      }
      if (!mounted) return;
      setState(() => _fotos.addAll(novas));
      if (grandes > 0) {
        PFFeedback.mostrar(context, PFTipoFeedback.erro,
            grandes == 1
                ? 'Uma foto é demasiado grande (máximo 5 MB).'
                : '$grandes fotos são demasiado grandes (máximo 5 MB).');
      } else if (escolhidas.length > lugares) {
        PFFeedback.mostrar(context, PFTipoFeedback.info,
            'Só cabem $_maxFotos fotos: juntei as primeiras $lugares.');
      }
    } catch (_) {
      // Permissão recusada, sem câmara, etc.
      if (!mounted) return;
      PFFeedback.mostrar(
        context,
        PFTipoFeedback.erro,
        origem == ImageSource.camera
            ? 'Não foi possível abrir a câmara. Verifique as permissões.'
            : 'Não foi possível abrir a galeria. Verifique as permissões.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool podeContinuar =
        _descricao.text.trim().isNotEmpty && _categoria.isNotEmpty;

    return PFFluxoPedido(
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              PFTopBar(
                titulo: 'Novo pedido',
                subtitulo: 'Diga-nos o que se passa',
                passo: 1,
                onVoltar: () => PFFluxoPedido.confirmarSaida(context),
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
                    Text('Serviço', style: PFText.corpoForte),
                    const SizedBox(height: PFSpacing.s),
                    if (_aCarregarServicos)
                      const Center(child: CircularProgressIndicator())
                    else if (_servicos.isEmpty)
                      PFCard(
                        cor: PFColors.warningBg,
                        corBorda: PFColors.warningBg,
                        onTap: _carregarServicos,
                        child: Text(
                          'Não foi possível carregar os serviços. Toque para tentar de novo.',
                          style: PFText.secundario.copyWith(
                            color: PFColors.warningText,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: PFSpacing.s,
                        runSpacing: PFSpacing.s,
                        children: [
                          for (final s in _servicos)
                            PFChip(
                              texto: s.nome,
                              icone: s.icone,
                              selecionado: _categoria == s.nome,
                              onTap: () => setState(() => _categoria = s.nome),
                            ),
                        ],
                      ),
                    const SizedBox(height: PFSpacing.xl),
                    PFTextField(
                      etiqueta: 'O que se passa?',
                      dica: 'Ex.: fuga de água debaixo do lava-loiça',
                      controlador: _descricao,
                      linhas: 3,
                      ajuda: 'Uma frase curta chega.',
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: PFSpacing.xl),
                    Row(
                      children: [
                        Text('Fotos', style: PFText.corpoForte),
                        const SizedBox(width: PFSpacing.s),
                        Text('(opcional)', style: PFText.secundario),
                      ],
                    ),
                    const SizedBox(height: PFSpacing.s),
                    _CaixaFotos(
                      fotos: _fotos,
                      maximo: _maxFotos,
                      onAdicionar: _escolherFoto,
                      onRemover: (i) => setState(() => _fotos.removeAt(i)),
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
                  texto: 'Continuar',
                  iconeDepois: PFIcons.direita,
                  onPressed: podeContinuar ? _continuar : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpcaoFoto extends StatelessWidget {
  final IconData icone;
  final String texto;
  final VoidCallback onTap;

  const _OpcaoFoto({
    required this.icone,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(PFRadius.botao),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(icone, size: 24, color: PFColors.primaryPressed),
            const SizedBox(width: PFSpacing.l),
            Text(texto, style: PFText.corpoForte),
          ],
        ),
      ),
    );
  }
}

class _CaixaFotos extends StatelessWidget {
  final List<FotoLocal> fotos;
  final int maximo;
  final VoidCallback onAdicionar;
  final void Function(int indice) onRemover;

  const _CaixaFotos({
    required this.fotos,
    required this.maximo,
    required this.onAdicionar,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    if (fotos.isNotEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(PFSpacing.m),
        decoration: BoxDecoration(
          color: PFColors.surface,
          borderRadius: BorderRadius.circular(PFRadius.cartao),
          border: Border.all(color: PFColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: PFSpacing.s,
              runSpacing: PFSpacing.s,
              children: [
                for (int i = 0; i < fotos.length; i++)
                  _Miniatura(foto: fotos[i], indice: i, onRemover: onRemover),
                if (fotos.length < maximo) _BotaoMaisFoto(onTap: onAdicionar),
              ],
            ),
            const SizedBox(height: PFSpacing.s),
            Text('${fotos.length} de $maximo fotos',
                style: PFText.secundario),
          ],
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Adicionar fotos',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onAdicionar,
        child: CustomPaint(
          painter: const _BordaTracejada(),
          child: Container(
            height: 96,
            width: double.infinity,
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  PFIcons.camara,
                  size: 24,
                  color: PFColors.primaryPressed,
                ),
                const SizedBox(width: PFSpacing.s),
                Text(
                  'Adicionar fotos',
                  style: PFText.corpoForte.copyWith(
                    color: PFColors.primaryPressed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  final FotoLocal foto;
  final int indice;
  final void Function(int indice) onRemover;

  const _Miniatura({
    required this.foto,
    required this.indice,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(PFRadius.botao),
              child: Image.memory(
                foto.bytes,
                fit: BoxFit.cover,
                semanticLabel: 'Foto ${indice + 1}',
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              button: true,
              label: 'Remover foto ${indice + 1}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onRemover(indice),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoMaisFoto extends StatelessWidget {
  final VoidCallback onTap;

  const _BotaoMaisFoto({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Adicionar mais fotos',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: PFColors.tint,
            borderRadius: BorderRadius.circular(PFRadius.botao),
            border: Border.all(color: PFColors.border),
          ),
          child: const Icon(Icons.add, size: 28, color: PFColors.primaryPressed),
        ),
      ),
    );
  }
}

class _BordaTracejada extends CustomPainter {
  const _BordaTracejada();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint pincel = Paint()
      ..color = PFColors.muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final Path caminho = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(PFRadius.cartao),
        ),
      );
    for (final metrica in caminho.computeMetrics()) {
      double distancia = 0;
      while (distancia < metrica.length) {
        final double fim = distancia + 6;
        canvas.drawPath(metrica.extractPath(distancia, fim), pincel);
        distancia += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter antigo) => false;
}
