
const crypto = require('crypto');
const pedidoModel = require('../models/pedido.model');
const estimativa = require('./estimativa.service');
const atribuicao = require('./atribuicao.service');
const AppError = require('../utils/AppError');
const fotos = require('./fotos.service');
const ofertaModel = require('../models/oferta.model');
const utilizadorModel = require('../models/utilizador.model');
const { maxFotosPedido } = require('../config/env');
const { chegadaRestante } = require('../utils/montecarlo');

// O prestador vê o codigo_qr; o cliente nunca.
// Os telefones só são partilhados enquanto o prestador está a caminho ou no local.
const ESTADOS_CONTACTO = ['a_caminho', 'no_local', 'em_curso'];
// A app fala em "MB Way / Cartão / Dinheiro"; o ENUM da base de dados é MBWay | Cartao | Monetario
const ROTULO_METODO = { MBWay: 'MB Way', Cartao: 'Cartão', Monetario: 'Dinheiro' };

const vista = (p, user) => {
  // As fotos vão como rotas autenticadas (GET /pedidos/:id/fotos/:fotoId), nunca como ficheiros
  const { foto_ids = [], prestador_foto_id, cliente_foto_id, ...dados } = p;
  const base = {
    ...dados,
    pago: Boolean(p.pago),
    pagamento_metodo: ROTULO_METODO[p.pagamento_metodo] || null,
    cliente_telefone: ESTADOS_CONTACTO.includes(p.estado) ? p.cliente_telefone || null : null,
    prestador_telefone: ESTADOS_CONTACTO.includes(p.estado) ? p.prestador_telefone || null : null,
    fotos: foto_ids.map((f) => `/pedidos/${p.id}/fotos/${f}`),
    // fotos de perfil: só se obtêm através do pedido, e só quem participa nele; ?v= muda quando a foto muda
    prestador_foto: prestador_foto_id ? `/pedidos/${p.id}/prestador/foto?v=${prestador_foto_id}` : null,
    cliente_foto: cliente_foto_id ? `/pedidos/${p.id}/cliente/foto?v=${cliente_foto_id}` : null,
  };
  if (user.role === 'tecnico') return base;
  const { codigo_qr, ...resto } = base;
  return resto;
};

function lerLocal(d) {
  if (d.latitude == null || d.longitude == null) throw new AppError('Localização em falta', 400);
  const latitude = Number(d.latitude), longitude = Number(d.longitude);
  if (!Number.isFinite(latitude) || Math.abs(latitude) > 90 ||
      !Number.isFinite(longitude) || Math.abs(longitude) > 180)
    throw new AppError('Localização inválida', 400);
  return { latitude, longitude };
}

// Carrega o pedido e garante que pertence a quem pergunta
async function carregar(user, id) {
  const p = await pedidoModel.obter(id);
  if (!p) throw new AppError('Pedido não encontrado', 404);
  const meu = user.role === 'cliente'
    ? p.cliente_id === user.perfilId
    : p.tecnico_id === user.perfilId;
  if (!meu) throw new AppError('Sem acesso a este pedido', 403);
  return p;
}

const recarregar = async (user, id) => vista(await pedidoModel.obter(id), user);

// ── Fase 1 ──────────────────────────────────────────
exports.estimar = async (d) => {
  if (!d.categoria_id) throw new AppError('Categoria em falta', 400);
  const { latitude, longitude } = lerLocal(d);
  return estimativa.calcular(d.categoria_id, latitude, longitude);
};

// "fotos": lista de refs devolvidas por POST /pedidos/foto (sem repetidas, no máximo maxFotosPedido)
async function lerFotos(refs) {
  if (refs == null) return [];
  if (!Array.isArray(refs) || refs.length > maxFotosPedido)
    throw new AppError(`Envie no máximo ${maxFotosPedido} fotos`, 400);
  const unicas = [...new Set(refs)];
  for (const ref of unicas)
    if (!(await fotos.caminho(ref))) throw new AppError('Foto inválida ou expirada', 400);
  return unicas;
}

// Minutos que faltam para o prestador chegar, dada a distância (km) que ainda tem de fazer
exports.tempoRestante = ({ distancia_km }) => {
  const km = Number(distancia_km);
  if (distancia_km == null || distancia_km === '' || !Number.isFinite(km) || km < 0 || km > 500)
    throw new AppError('distancia_km inválida', 400);
  return { tempo_min: chegadaRestante(km) };
};

exports.criar = async (user, d) => {
  const { categoria_id, descricao, morada } = d;
  if (!categoria_id || !descricao || !morada) throw new AppError('Dados em falta', 400);
  const { latitude, longitude } = lerLocal(d);
  const refs = await lerFotos(d.fotos);

  const est = await estimativa.calcular(categoria_id, latitude, longitude);  // recalculado no servidor
  const id = await pedidoModel.criar({
    cliente_id: user.perfilId, categoria_id, descricao, morada, latitude, longitude,
    ...est, codigo_qr: crypto.randomUUID(),
  }, refs, user.id);
  await atribuicao.atribuir(id, categoria_id, latitude, longitude);
  return recarregar(user, id);
};

// Foto de perfil do prestador (pedida pelo cliente) ou do cliente (pedida pelo prestador),
// só dentro de um pedido em que ambos participam.
exports.caminhoFotoPerfil = async (user, id, quem) => {
  await carregar(user, id);
  const uti = await pedidoModel.utilizadorDe(id, quem);
  const foto = uti ? await utilizadorModel.fotoPerfil(uti) : null;
  const ficheiro = foto && (await fotos.caminho(foto.url));
  if (!ficheiro) throw new AppError('Sem foto de perfil', 404);
  return ficheiro;
};

// Passo 1 das fotos: guarda UM ficheiro e devolve a ref a incluir em "fotos" no POST /pedidos
exports.carregarFoto = async (ficheiro) => ({ ref: await fotos.guardar(ficheiro) });

// Caminho do ficheiro de uma foto do pedido, só para o cliente dono ou o prestador atribuído
exports.caminhoFoto = async (user, id, fotoId) => {
  await carregar(user, id);
  const nome = Number.isInteger(fotoId) ? await pedidoModel.fotoDoPedido(id, fotoId) : null;
  const ficheiro = nome && (await fotos.caminho(nome));
  if (!ficheiro) throw new AppError('Foto não encontrada', 404);
  return ficheiro;
};

exports.listarDoCliente = async (user) =>
  (await pedidoModel.listarDoCliente(user.perfilId)).map((p) => vista(p, user));

exports.listarDoPrestador = async (user) =>
  (await pedidoModel.listarDoPrestador(user.perfilId)).map((p) => vista(p, user));

exports.obter = async (user, id) => vista(await carregar(user, id), user);

// O prestador só pode aceitar dentro do prazo da oferta (OFERTA_TIMEOUT_S)
exports.aceitar = async (user, id) => {
  await carregar(user, id);
  if (!(await ofertaModel.aceitar(id, user.perfilId)))
    throw new AppError('O tempo para aceitar este pedido terminou ou já não está disponível', 409);
  return recarregar(user, id);
};

// O prestador recusa: o pedido volta à fila e é proposto ao técnico seguinte
exports.recusar = async (user, id) => {
  await carregar(user, id);
  if (!(await ofertaModel.libertar(id, user.perfilId, 'recusada')))
    throw new AppError('Este pedido já não pode ser recusado', 409);
  return { mensagem: 'Pedido recusado' };
};

// ── Fase 2 ──────────────────────────────────────────
exports.cancelar = async (user, id) => {
  await carregar(user, id);
  const ok = await pedidoModel.transitar(id, ['criado', 'atribuido', 'a_caminho', 'no_local'], 'cancelado');
  if (!ok) throw new AppError('Este pedido já não pode ser cancelado', 409);
  return recarregar(user, id);
};

exports.chegada = async (user, id, { codigo }) => {
  const p = await carregar(user, id);
  if (p.estado !== 'a_caminho') throw new AppError('O prestador ainda não está a caminho', 409);
  if (String(codigo || '').trim() !== p.codigo_qr) throw new AppError('Código QR inválido', 400);
  await pedidoModel.transitar(id, ['a_caminho'], 'no_local');
  return recarregar(user, id);
};

const ESTADOS_PRESTADOR = { em_curso: ['no_local'], concluido: ['em_curso'] };

exports.atualizarEstado = async (user, id, { estado, preco_final }) => {
  const p = await carregar(user, id);
  const de = ESTADOS_PRESTADOR[estado];
  if (!de) throw new AppError('Estado inválido (usa em_curso ou concluido)', 400);

  let campos = {};
  if (estado === 'concluido') {
    const preco = preco_final == null ? p.preco_estimado : Number(preco_final);
    if (!Number.isFinite(preco) || preco < 0) throw new AppError('Preço final inválido', 400);
    campos = { preco_final: preco, concluido_em: new Date() };
  }
  if (!(await pedidoModel.transitar(id, de, estado, campos)))
    throw new AppError(`Não é possível passar a "${estado}" a partir de "${p.estado}"`, 409);
  return recarregar(user, id);
};

// A app manda "MB Way", "Cartão" ou "Dinheiro"; a base de dados conhece MBWay | Cartão | Monetário
const METODOS_PAGAMENTO = {
  mbway: 'MBWay', cartao: 'Cartao', 'cartão': 'Cartao', dinheiro: 'Monetario',
  monetario: 'Monetario', 'monetário': 'Monetario',
};

exports.pagar = async (user, id, { metodo }) => {
  const p = await carregar(user, id);
  if (p.estado !== 'concluido') throw new AppError('Só se paga um pedido concluído', 409);
  const m = METODOS_PAGAMENTO[String(metodo || '').toLowerCase().replace(/\s+/g, '')];
  if (!m) throw new AppError('Método de pagamento inválido (MB Way, Cartão ou Dinheiro)', 400);
  const valor = Number(p.preco_final ?? p.preco_estimado);   // o valor vem do servidor, nunca da app
  if (!Number.isFinite(valor)) throw new AppError('Este pedido ainda não tem valor', 409);
  try {
    await pedidoModel.pagar(id, m, valor);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('Este pedido já foi pago', 409);
    throw err;
  }
  return recarregar(user, id);
};

// Histórico do prestador: serviços já terminados (concluídos ou cancelados)
exports.historicoDoPrestador = async (user) =>
  (await pedidoModel.listarHistoricoDoPrestador(user.perfilId)).map((p) => vista(p, user));

// Pagamentos feitos (cliente) ou recebidos (prestador), com o total
exports.pagamentos = async (user) => {
  const linhas = await pedidoModel.listarPagamentos(user.role === 'cliente' ? 'cliente' : 'tecnico', user.perfilId);
  const pagamentos = linhas.map((l) => ({ ...l, valor: Number(l.valor), metodo: ROTULO_METODO[l.metodo] || l.metodo }));
  const total = Math.round(pagamentos.reduce((soma, l) => soma + l.valor, 0) * 100) / 100;
  return { total, pagamentos };
};

exports.avaliar = async (user, id, { estrelas, comentario }) => {
  const p = await carregar(user, id);
  if (p.estado !== 'concluido') throw new AppError('Só se avalia um pedido concluído', 409);
  const n = Number(estrelas);
  if (!Number.isInteger(n) || n < 1 || n > 5) throw new AppError('Estrelas: de 1 a 5', 400);
  try {
    await pedidoModel.avaliar({
      pedido_id: id, cliente_id: p.cliente_id, tecnico_id: p.tecnico_id,
      estrelas: n, comentario: comentario || null,
    });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('Este pedido já foi avaliado', 409);
    throw err;
  }
  return { mensagem: 'Avaliação guardada' };
};