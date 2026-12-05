import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';

/// Foto do problema de um pedido, carregada de GET /pedidos/:id/foto.
/// A rota exige sessão, por isso o token vai nos cabeçalhos. Toque: ecrã inteiro.
class PFFotoPedido extends StatelessWidget {
  /// Valor de Pedido.fotoUrl (ex.: /pedidos/12/foto).
  final String caminho;
  final double altura;

  const PFFotoPedido({super.key, required this.caminho, this.altura = 160});

  Widget _imagem({BoxFit fit = BoxFit.cover, double? altura}) => Image.network(
        Api.urlCompleto(caminho),
        headers: Api.cabecalhosAutenticados,
        height: altura,
        width: double.infinity,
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
          child: _imagem(altura: altura),
        ),
      ),
    );
  }
}
