/// Números do painel do prestador (GET /prestadores/me/estatisticas).
class EstatisticasPrestador {
  /// Média das avaliações (null enquanto não tem nenhuma).
  final double? avaliacaoMedia;
  final int numAvaliacoes;
  final int servicosConcluidos;
  final int servicosHoje;
  final double recebidoTotal;
  final double recebidoMes;
  final double recebidoHoje;

  /// Percentagem de pedidos propostos que aceitou (null enquanto não recebeu nenhum).
  final int? taxaAceitacao;

  const EstatisticasPrestador({
    required this.avaliacaoMedia,
    required this.numAvaliacoes,
    required this.servicosConcluidos,
    required this.servicosHoje,
    required this.recebidoTotal,
    required this.recebidoMes,
    required this.recebidoHoje,
    required this.taxaAceitacao,
  });

  factory EstatisticasPrestador.fromJson(Map<String, dynamic> json) =>
      EstatisticasPrestador(
        avaliacaoMedia: (json['avaliacao_media'] as num?)?.toDouble(),
        numAvaliacoes: (json['num_avaliacoes'] as num).toInt(),
        servicosConcluidos: (json['servicos_concluidos'] as num).toInt(),
        servicosHoje: (json['servicos_hoje'] as num).toInt(),
        recebidoTotal: (json['recebido_total'] as num).toDouble(),
        recebidoMes: (json['recebido_mes'] as num).toDouble(),
        recebidoHoje: (json['recebido_hoje'] as num).toDouble(),
        taxaAceitacao: (json['taxa_aceitacao'] as num?)?.toInt(),
      );
}
