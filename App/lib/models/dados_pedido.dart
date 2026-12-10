import 'dart:typed_data';

/// Uma foto escolhida no passo 1 (já comprimida pelo image_picker).
class FotoLocal {
  final Uint8List bytes;
  final String nome;

  const FotoLocal(this.bytes, this.nome);
}

/// Dados recolhidos no passo 1 do pedido e passados ao passo 2.
class DadosPedido {
  final String categoria;
  final String descricao;
  final String urgencia;

  /// Fotos opcionais. Só são enviadas ao servidor no passo 2, quando o
  /// cliente confirma o pedido.
  final List<FotoLocal> fotos;

  const DadosPedido({
    required this.categoria,
    required this.descricao,
    required this.urgencia,
    this.fotos = const [],
  });
}
