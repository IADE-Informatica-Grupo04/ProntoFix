import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';

/// Foto do problema de um pedido, carregada de GET /pedidos/:id/fotos/:fotoId.
/// A rota exige sessão, por isso o token vai nos cabeçalhos. Toque: ecrã inteiro.
class PFFotoPedido extends StatelessWidget {
  /// Um item de Pedido.fotos (ex.: /pedidos/12/fotos/5).
  final String caminho;
  final double altura;

  /// null = ocupa toda a largura disponível.
  final double? largura;

  const PFFotoPedido(
      {super.key, required this.caminho, this.altura = 160, this.largura});

  Widget _imagem(
          {BoxFit fit = BoxFit.cover, double? altura, double? largura}) =>
      Image.network(
        Api.urlCompleto(caminho),
        headers: Api.cabecalhosAutenticados,
        height: altura,
        width: largura ?? double.infinity,
        fit: fit,
        loadingBuilder: (context, filho, progresso) => progresso == null
            ? filho
            : SizedBox(
                height: altura,
                child: const Center(child: CircularProgressIndicator()),
              ),
        errorBuilder: (context, erro, pilha) => Container(
          height: altura ?? 160,
          alignment: Alignment.center,
          color: PFColors.tint,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(PFIcons.imagem,
                  size: 28, color: PFColors.primaryPressed),
              const SizedBox(height: PFSpacing.xs),
              Text('Não foi possível carregar a foto',
                  style: PFText.secundario),
            ],
          ),
        ),
      );

  void _ampliar(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                child: Center(child: _imagem(fit: BoxFit.contain)),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Fechar',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Foto do problema. Toque para ampliar',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _ampliar(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PFRadius.botao),
          child: _imagem(altura: altura, largura: largura),
        ),
      ),
    );
  }
}

/// Todas as fotos de um pedido: uma ocupa a largura toda, várias deslizam na horizontal.
class PFGaleriaFotos extends StatelessWidget {
  final List<String> caminhos;

  const PFGaleriaFotos({super.key, required this.caminhos});

  @override
  Widget build(BuildContext context) {
    if (caminhos.length == 1) return PFFotoPedido(caminho: caminhos.first);
    return SizedBox(
      height: 140,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: caminhos.length,
        separatorBuilder: (context, i) => const SizedBox(width: PFSpacing.s),
        itemBuilder: (context, i) =>
            PFFotoPedido(caminho: caminhos[i], altura: 140, largura: 180),
      ),
    );
  }
}
