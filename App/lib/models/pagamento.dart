/// Um pagamento registado no servidor (GET /pagamentos).
class Pagamento {
  final int id;
  final int pedidoId;
  final double valor;

  /// "MB Way", "Cartão" ou "Dinheiro".
  final String metodo;
  final DateTime? pagoEm;
  final String categoria;

  /// Prestador (visto pelo cliente) ou cliente (visto pelo prestador).
  final String contraparte;

  const Pagamento({
    required this.id,
    required this.pedidoId,
    required this.valor,
    required this.metodo,
    required this.pagoEm,
    required this.categoria,
    required this.contraparte,
  });
}

/// Lista de pagamentos com o total.
class ResumoPagamentos {
  final double total;
  final List<Pagamento> itens;

  const ResumoPagamentos({required this.total, required this.itens});
}
