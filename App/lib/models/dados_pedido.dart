import 'dart:typed_data';

/// Dados recolhidos no passo 1 do pedido e passados ao passo 2.
class DadosPedido {
  final String categoria;
  final String descricao;
  final String urgencia;

  /// Foto opcional (já comprimida pelo image_picker). Só é enviada ao servidor
  /// no passo 2, quando o cliente confirma o pedido.
  final Uint8List? fotoBytes;
  final String? fotoNome;

  const DadosPedido({
    required this.categoria,
    required this.descricao,
    required this.urgencia,
    this.fotoBytes,
    this.fotoNome,
  });
}
