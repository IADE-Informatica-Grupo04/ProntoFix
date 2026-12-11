/// Profissional que atende o pedido (dados vindos do servidor).
class Prestador {
  final String nome;
  final String profissao;
  final double avaliacao;
  final int numAvaliacoes;
  final int servicos;
  final int etaMinutos;
  final int? id;
  final String? telefone;

  /// Foto de perfil (caminho da API), se tiver.
  final String? foto;

  const Prestador({
    required this.nome,
    required this.profissao,
    required this.avaliacao,
    required this.numAvaliacoes,
    required this.servicos,
    required this.etaMinutos,
    this.id,
    this.telefone,
    this.foto,
  });

  /// Avaliação com vírgula decimal, por exemplo "4,8".
  String get avaliacaoTexto => avaliacao.toStringAsFixed(1).replaceAll('.', ',');

  /// Primeiro nome, para frases como "O João chega em 12 min."
  String get primeiroNome => nome.split(' ').first;
}
