const prestadorModel = require('../models/prestador.model');
const pedidoModel = require('../models/pedido.model');
const ofertaModel = require('../models/oferta.model');
const { ofertaSegundos, procuraMaxMin, atribuicaoIntervaloS } = require('../config/env');

const TENTATIVAS = 3;

// Propõe o pedido ao técnico livre mais próximo que ainda não o recebeu.
// O técnico tem [ofertaSegundos] para aceitar; se não aceitar, o pedido volta
// à fila e processar() propõe-no ao seguinte. Devolve o id do técnico ou null.
exports.atribuir = async (pedidoId, categoriaId, lat, lng) => {
  for (let i = 0; i < TENTATIVAS; i++) {
    const t = await prestadorModel.maisProximo(categoriaId, Number(lat), Number(lng), pedidoId);
    if (!t) return null; // ninguém livre agora; processar() tenta de novo mais tarde
    if (await ofertaModel.ofertar(pedidoId, t.id, ofertaSegundos)) return t.id;
  }
  return null;
};

// Uma volta da procura contínua (corre de [atribuicaoIntervaloS] em [atribuicaoIntervaloS] s).
exports.processar = async () => {
  // 1) Ofertas cujo prazo acabou: o pedido volta a "criado"
  for (const o of await ofertaModel.expiradas()) {
    try { await ofertaModel.libertar(o.pedido_id, o.tecnico_id, 'expirada'); }
    catch (err) { console.error('[atribuição] expirar oferta:', err.message); }
  }
  // 2) Pedidos há demasiado tempo sem técnico são cancelados
  if (procuraMaxMin > 0) await pedidoModel.cancelarSemTecnico(procuraMaxMin);
  // 3) Procura de técnico para tudo o que está à espera
  for (const p of await pedidoModel.porAtribuir()) {
    try { await exports.atribuir(p.id, p.categoria_id, p.latitude, p.longitude); }
    catch (err) { console.error(`[atribuição] pedido ${p.id}:`, err.message); }
  }
};

let temporizador = null;
let aCorrer = false;

exports.iniciar = () => {
  if (temporizador) return;
  temporizador = setInterval(async () => {
    if (aCorrer) return; // a volta anterior ainda não acabou
    aCorrer = true;
    try { await exports.processar(); }
    catch (err) { console.error('[atribuição]', err.message); }
    finally { aCorrer = false; }
  }, atribuicaoIntervaloS * 1000);
  console.log(`Atribuição ativa: oferta de ${ofertaSegundos}s, procura máx. ${procuraMaxMin || '∞'} min`);
};

exports.parar = () => { clearInterval(temporizador); temporizador = null; };
