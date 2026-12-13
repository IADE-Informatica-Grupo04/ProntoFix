import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/estatisticas.dart';
import '../models/pagamento.dart';
import '../models/pedido.dart';
import '../models/servico.dart';
import 'sessao_storage.dart';

/// Endereço do servidor.
///
/// Por omissão usa 10.0.2.2, que é o "localhost" do computador visto a
/// partir do emulador Android. Num telemóvel verdadeiro, usar o IP do
/// computador na rede Wi-Fi:
///   flutter run --dart-define=API_URL=http://192.168.1.20:3000
const String enderecoApi = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

/// Erro devolvido pela API, já com uma mensagem pronta a mostrar.
class ApiException implements Exception {
  final String mensagem;
  final int? codigo;

  const ApiException(this.mensagem, [this.codigo]);

  @override
  String toString() => mensagem;
}

/// Utilizador com sessão iniciada.
class Utilizador {
  final int id;
  final String nome;
  final String email;
  final String? telefone;
  final bool prestador;
  final String? especialidade;

  /// Morada habitual (só clientes). Vem de GET /perfil.
  final String? morada;

  /// Foto de perfil (caminho da API, ex.: /perfil/foto?v=3), se tiver.
  final String? foto;

  const Utilizador({
    required this.id,
    required this.nome,
    required this.email,
    required this.prestador,
    this.telefone,
    this.especialidade,
    this.morada,
    this.foto,
  });

  String get primeiroNome => nome.trim().split(' ').first;

  factory Utilizador.fromJson(Map<String, dynamic> json) => Utilizador(
        id: json['id'] as int,
        nome: (json['nome'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        telefone: json['telefone'] as String?,
        prestador: json['tipo'] == 'tecnico' || json['tipo'] == 'prestador',
        especialidade: json['especialidade'] as String?,
        morada: json['morada'] as String?,
        foto: json['foto'] as String?,
      );

  /// Para guardar a sessão (mesmo formato que a API devolve).
  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'email': email,
        'telefone': telefone,
        'tipo': prestador ? 'tecnico' : 'cliente',
        'especialidade': especialidade,
        'morada': morada,
        'foto': foto,
      };
}

/// Estimativa devolvida por POST /pedidos/estimativa (ecrã CL5).
class Estimativa {
  final double precoEstimado;

  /// null quando não há prestador livre da categoria.
  final int? tempoEstimadoMin;

  const Estimativa(this.precoEstimado, this.tempoEstimadoMin);

  String get precoTexto => '≈ ${euros(precoEstimado)}';

  String get chegadaTexto => tempoEstimadoMin == null
      ? 'Sem prestadores livres agora: o pedido fica à espera.'
      : 'Chegada em cerca de $tempoEstimadoMin min.';
}

/// Localização usada enquanto a app não tem GPS (o mapa é ilustrativo).
/// Fica em Lisboa, perto dos prestadores de exemplo do populate.sql.
const double latitudeDemo = 38.7223;
const double longitudeDemo = -9.1393;

/// Ligação à API REST do ProntoFix.
///
/// Todos os pedidos HTTP da app passam por aqui: os ecrãs só chamam
/// estas funções e mostram o resultado (ou a mensagem de erro).
class Api {
  Api._();

  /// Token JWT e utilizador da sessão atual.
  static String? token;
  static Utilizador? utilizador;

  static bool get sessaoIniciada => token != null;

  static void terminarSessao() {
    token = null;
    utilizador = null;
    _servicos = null;
    _categoriaIds = null;
    unawaited(SessaoStorage.apagar()); // esquece a sessão guardada
  }

  /// Chamada no arranque: recupera a sessão guardada e confirma no servidor
  /// que o token ainda é válido. Devolve true se há sessão.
  ///  - token recusado (401, p. ex. expirado) → apaga a sessão e devolve false;
  ///  - servidor inacessível → mantém a sessão (o utilizador pode estar offline).
  static Future<bool> restaurarSessao() async {
    final guardada = await SessaoStorage.ler();
    if (guardada == null) return false;
    try {
      utilizador = Utilizador.fromJson(guardada.utilizador);
      token = guardada.token;
    } catch (_) {
      terminarSessao();
      return false;
    }
    try {
      await _get('/auth/me').timeout(const Duration(seconds: 5));
    } on ApiException catch (e) {
      if (e.codigo == 401) return false; // _tratarResposta já limpou a sessão
    } on TimeoutException {
      // arranque lento: segue com a sessão guardada
    }
    return sessaoIniciada;
  }

  // -------------------------------------------------------------- base

  static Future<dynamic> _pedido(
    String metodo,
    String caminho, {
    Map<String, dynamic>? corpo,
  }) async {
    final Uri url = Uri.parse('$enderecoApi$caminho');
    final Map<String, String> cabecalhos = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    http.Response resposta;
    try {
      final String? json = corpo == null ? null : jsonEncode(corpo);
      switch (metodo) {
        case 'POST':
          resposta = await http.post(url, headers: cabecalhos, body: json);
          break;
        case 'PATCH':
          resposta = await http.patch(url, headers: cabecalhos, body: json);
          break;
        case 'DELETE':
          resposta = await http.delete(url, headers: cabecalhos);
          break;
        default:
          resposta = await http.get(url, headers: cabecalhos);
      }
    } on Exception {
      // Servidor desligado, endereço errado, sem rede...
      throw const ApiException(
          'Sem ligação ao servidor. Confirme que o servidor está ligado.');
    }

    return _tratarResposta(resposta);
  }

  /// Converte a resposta HTTP em JSON, ou lança [ApiException] com a mensagem
  /// de erro do servidor. Usado pelos pedidos JSON e pelo upload da foto.
  static dynamic _tratarResposta(http.Response resposta) {
    dynamic dados;
    try {
      final String texto = utf8.decode(resposta.bodyBytes);
      dados = texto.isEmpty ? null : jsonDecode(texto);
    } on FormatException {
      throw ApiException(
          'Resposta inválida do servidor (${resposta.statusCode}).',
          resposta.statusCode);
    }

    if (resposta.statusCode >= 200 && resposta.statusCode < 300) {
      return dados;
    }
    if (resposta.statusCode == 401 && token != null) {
      terminarSessao();
    }
    final String mensagem = dados is Map && dados['erro'] is String
        ? dados['erro'] as String
        : 'Ocorreu um erro (${resposta.statusCode}). Tente de novo.';
    throw ApiException(mensagem, resposta.statusCode);
  }

  static Future<dynamic> _get(String caminho) => _pedido('GET', caminho)
      .timeout(const Duration(seconds: 15), onTimeout: _demorou);

  static Future<dynamic> _post(String caminho, [Map<String, dynamic>? corpo]) =>
      _pedido('POST', caminho, corpo: corpo)
          .timeout(const Duration(seconds: 15), onTimeout: _demorou);

  static Future<dynamic> _patch(String caminho,
          [Map<String, dynamic>? corpo]) =>
      _pedido('PATCH', caminho, corpo: corpo)
          .timeout(const Duration(seconds: 15), onTimeout: _demorou);

  /// Cabeçalho de autenticação, para carregar imagens protegidas
  /// (Image.network(..., headers: Api.cabecalhosAutenticados)).
  static Map<String, String> get cabecalhosAutenticados =>
      {if (token != null) 'Authorization': 'Bearer $token'};

  /// Endereço completo de um caminho devolvido pela API (ex.: um item de Pedido.fotos).
  static String urlCompleto(String caminho) => '$enderecoApi$caminho';

  static Never _demorou() =>
      throw const ApiException('O servidor demorou demasiado a responder.');

  static bool get _vistaPrestador => utilizador?.prestador ?? false;

  static Pedido _lerPedido(dynamic json) => Pedido.fromJson(
      json as Map<String, dynamic>,
      vistaPrestador: _vistaPrestador);

  static List<Pedido> _lerLista(dynamic json) =>
      (json as List).map(_lerPedido).toList();

  // ------------------------------------------------------------ sessão

  static void _guardarSessao(dynamic json) {
    token = json['token'] as String;
    utilizador =
        Utilizador.fromJson(json['utilizador'] as Map<String, dynamic>);
    unawaited(SessaoStorage.guardar(
        token!, json['utilizador'] as Map<String, dynamic>));
  }

  /// POST /auth/login
  static Future<Utilizador> login(String email, String palavraPasse) async {
    _guardarSessao(await _post('/auth/login', {
      'email': email,
      'password': palavraPasse,
    }));
    return utilizador!;
  }

  /// POST /auth/register — [especialidade] é obrigatória para prestadores.
  static Future<Utilizador> registar({
    required String nome,
    required String email,
    required String palavraPasse,
    required bool prestador,
    String? telefone,
    String? especialidade,
  }) async {
    _guardarSessao(await _post('/auth/register', {
      'nome': nome,
      'email': email,
      'password': palavraPasse,
      'tipo': prestador ? 'prestador' : 'cliente',
      if (telefone != null && telefone.isNotEmpty) 'telefone': telefone,
      if (especialidade != null) 'especialidade': especialidade,
    }));
    return utilizador!;
  }

  // -------------------------------------------------------- categorias

  static List<Servico>? _servicos;
  static Map<String, int>? _categoriaIds;

  static Future<void> _carregarCategorias() async {
    if (_servicos != null) return;
    final List lista = await _get('/categorias') as List;
    _categoriaIds = {
      for (final c in lista) c['nome'] as String: (c['id'] as num).toInt(),
    };
    _servicos = [for (final c in lista) servicoDaCategoria(c['nome'] as String)];
  }

  /// GET /categorias — as categorias de serviço que existem no servidor
  /// (não precisa de sessão: também serve para o registo do prestador).
  static Future<List<Servico>> categorias() async {
    await _carregarCategorias();
    return _servicos!;
  }

  /// Id da categoria com este nome.
  static Future<int> idDaCategoria(String nome) async {
    await _carregarCategorias();
    final int? id = _categoriaIds![nome];
    if (id == null) throw ApiException('Categoria desconhecida: $nome');
    return id;
  }

  // ----------------------------------------------------------- cliente

  /// POST /pedidos/estimativa {categoria_id, latitude, longitude}
  static Future<Estimativa> estimativa(String categoria,
      {double latitude = latitudeDemo, double longitude = longitudeDemo}) async {
    final json = await _post('/pedidos/estimativa', {
      'categoria_id': await idDaCategoria(categoria),
      'latitude': latitude,
      'longitude': longitude,
    });
    return Estimativa(
      (json['preco_estimado'] as num).toDouble(),
      (json['tempo_estimado_min'] as num?)?.toInt(),
    );
  }

  /// POST /pedidos/foto (multipart/form-data, campo "foto") → ref.
  /// Envia UMA foto; as refs vão depois em criarPedido(fotos: [...]).
  /// Máximo 5 MB por foto; JPEG, PNG ou WebP.
  static Future<String> carregarFoto(Uint8List bytes, String nome) async {
    final http.MultipartRequest pedido = http.MultipartRequest(
        'POST', Uri.parse('$enderecoApi/pedidos/foto'))
      ..headers.addAll(cabecalhosAutenticados)
      ..files.add(http.MultipartFile.fromBytes('foto', bytes, filename: nome));

    Future<String> enviar() async {
      http.Response resposta;
      try {
        resposta = await http.Response.fromStream(await pedido.send());
      } on Exception {
        throw const ApiException(
            'Sem ligação ao servidor. Confirme que o servidor está ligado.');
      }
      final dados = _tratarResposta(resposta);
      return dados['ref'] as String;
    }

    return enviar().timeout(const Duration(seconds: 30), onTimeout: _demorou);
  }

  /// POST /pedidos — o servidor atribui logo o prestador livre mais próximo.
  static Future<Pedido> criarPedido({
    required String categoria,
    required String descricao,
    required String morada,
    double latitude = latitudeDemo,
    double longitude = longitudeDemo,
    List<String> fotos = const [],
  }) async {
    return _lerPedido(await _post('/pedidos', {
      if (fotos.isNotEmpty) 'fotos': fotos,
      'categoria_id': await idDaCategoria(categoria),
      'descricao': descricao.isEmpty ? categoria : descricao,
      'morada': morada,
      'latitude': latitude,
      'longitude': longitude,
    }));
  }

  /// GET /pedidos (cliente) ou GET /prestadores/me/pedidos (prestador).
  static Future<List<Pedido>> meusPedidos() async => _lerLista(
      await _get(_vistaPrestador ? '/prestadores/me/pedidos' : '/pedidos'));

  /// Pedidos já terminados (concluídos ou cancelados): GET /pedidos para o
  /// cliente, GET /prestadores/me/historico para o prestador.
  static Future<List<Pedido>> historico() async {
    if (_vistaPrestador) {
      return _lerLista(await _get('/prestadores/me/historico'));
    }
    return (await meusPedidos()).where((p) => !p.ativo).toList();
  }

  /// GET /pedidos/chegada?distancia_km= — minutos que faltam para o prestador
  /// chegar, dada a distância que ainda tem de percorrer. É o mesmo modelo da
  /// estimativa inicial, mas sem o tempo de arranque (ele já saiu).
  static Future<int> chegadaRestante(double km) async {
    final json = await _get('/pedidos/chegada?distancia_km=${km.toStringAsFixed(2)}')
        as Map<String, dynamic>;
    return (json['tempo_min'] as num).toInt();
  }

  /// GET /prestadores/me/estatisticas — números do painel do prestador.
  static Future<EstatisticasPrestador> estatisticas() async =>
      EstatisticasPrestador.fromJson(
          await _get('/prestadores/me/estatisticas') as Map<String, dynamic>);

  /// GET /pedidos/:id
  static Future<Pedido> pedido(int id) async =>
      _lerPedido(await _get('/pedidos/$id'));

  /// PATCH /pedidos/:id/cancelar
  static Future<Pedido> cancelar(int id) async =>
      _lerPedido(await _patch('/pedidos/$id/cancelar'));

  /// POST /pedidos/:id/chegada {codigo} — o código lido do QR do prestador.
  static Future<Pedido> confirmarChegada(int id, String codigo) async =>
      _lerPedido(await _post('/pedidos/$id/chegada', {'codigo': codigo.trim()}));

  /// POST /pedidos/:id/pagamento {metodo} — o servidor regista o pagamento
  /// (aceita "MB Way", "Cartão" ou "Dinheiro"). Só se paga um pedido concluído.
  static Future<void> pagar(int id, String metodo) async {
    await _post('/pedidos/$id/pagamento', {'metodo': metodo});
  }

  /// POST /pedidos/:id/avaliacao {estrelas, comentario}
  static Future<void> avaliar(int id, int estrelas, String comentario) async {
    await _post('/pedidos/$id/avaliacao', {
      'estrelas': estrelas,
      if (comentario.isNotEmpty) 'comentario': comentario,
    });
  }

  // --------------------------------------------------------- prestador

  /// POST /pedidos/:id/aceitar — atribuido → a_caminho (devolve o codigo_qr).
  static Future<Pedido> aceitar(int id) async =>
      _lerPedido(await _post('/pedidos/$id/aceitar'));

  /// POST /pedidos/:id/recusar — o pedido volta à fila e vai para outro prestador.
  static Future<void> recusar(int id) async {
    await _post('/pedidos/$id/recusar');
  }

  /// PATCH /pedidos/:id/estado {estado: 'em_curso'} — só depois de no_local.
  static Future<Pedido> iniciarServico(int id) async =>
      _lerPedido(await _patch('/pedidos/$id/estado', {'estado': 'em_curso'}));

  /// PATCH /pedidos/:id/estado {estado: 'concluido', preco_final}
  /// Sem [precoFinal], o servidor usa o preço estimado.
  static Future<Pedido> concluir(int id, [double? precoFinal]) async =>
      _lerPedido(await _patch('/pedidos/$id/estado', {
        'estado': 'concluido',
        if (precoFinal != null) 'preco_final': precoFinal,
      }));

  /// PATCH /prestadores/me/disponibilidade {disponivel}
  static Future<void> definirDisponibilidade(bool disponivel) async {
    await _patch('/prestadores/me/disponibilidade', {'disponivel': disponivel});
  }

  /// PATCH /prestadores/me/localizacao {latitude, longitude}
  static Future<void> atualizarLocalizacao(
      {double latitude = latitudeDemo, double longitude = longitudeDemo}) async {
    await _patch('/prestadores/me/localizacao', {
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  // ------------------------------------------------------------ conta

  static Utilizador _guardarPerfil(dynamic json) {
    final Utilizador u = Utilizador.fromJson(json as Map<String, dynamic>);
    utilizador = u;
    if (token != null) unawaited(SessaoStorage.guardar(token!, u.toJson()));
    return u;
  }

  /// GET /perfil — dados da conta (inclui telefone e morada).
  static Future<Utilizador> perfil() async => _guardarPerfil(await _get('/perfil'));

  /// PATCH /perfil — [morada] só se aplica a clientes (null = não mexer).
  static Future<Utilizador> atualizarPerfil({
    required String nome,
    String telefone = '',
    String? morada,
  }) async =>
      _guardarPerfil(await _patch('/perfil', {
        'nome': nome,
        'telefone': telefone,
        if (morada != null) 'morada': morada,
      }));

  /// PUT /perfil/foto (multipart, campo "foto") — define a foto de perfil.
  /// Substitui a anterior. JPEG, PNG ou WebP, até 5 MB.
  static Future<Utilizador> definirFotoPerfil(Uint8List bytes, String nome) async {
    final http.MultipartRequest pedido = http.MultipartRequest(
        'PUT', Uri.parse('$enderecoApi/perfil/foto'))
      ..headers.addAll(cabecalhosAutenticados)
      ..files.add(http.MultipartFile.fromBytes('foto', bytes, filename: nome));

    Future<Utilizador> enviar() async {
      http.Response resposta;
      try {
        resposta = await http.Response.fromStream(await pedido.send());
      } on Exception {
        throw const ApiException(
            'Sem ligação ao servidor. Confirme que o servidor está ligado.');
      }
      return _guardarPerfil(_tratarResposta(resposta));
    }

    return enviar().timeout(const Duration(seconds: 30), onTimeout: _demorou);
  }

  /// DELETE /perfil/foto — apaga a foto de perfil.
  static Future<Utilizador> removerFotoPerfil() async =>
      _guardarPerfil(await _pedido('DELETE', '/perfil/foto'));

  /// POST /perfil/palavra-passe
  static Future<void> alterarPalavraPasse(String atual, String nova) async {
    await _post('/perfil/palavra-passe', {'atual': atual, 'nova': nova});
  }

  /// GET /pagamentos — o que o cliente pagou ou o que o prestador recebeu.
  static Future<ResumoPagamentos> pagamentos() async {
    final json = await _get('/pagamentos') as Map<String, dynamic>;
    return ResumoPagamentos(
      total: (json['total'] as num).toDouble(),
      itens: [
        for (final p in json['pagamentos'] as List)
          Pagamento(
            id: (p['id'] as num).toInt(),
            pedidoId: (p['pedido_id'] as num).toInt(),
            valor: (p['valor'] as num).toDouble(),
            metodo: (p['metodo'] ?? '') as String,
            pagoEm: DateTime.tryParse('${p['pago_em'] ?? ''}'),
            categoria: (p['categoria'] ?? '') as String,
            contraparte: ((_vistaPrestador ? p['cliente_nome'] : p['prestador_nome']) ?? '') as String,
          ),
      ],
    );
  }
}
