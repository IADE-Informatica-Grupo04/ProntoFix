const prestadorModel = require('../models/prestador.model');
const AppError = require('../utils/AppError');

exports.definirDisponibilidade = async (user, { disponivel }) => {
  if (typeof disponivel !== 'boolean') throw new AppError('"disponivel" tem de ser true ou false', 400);
  await prestadorModel.definirDisponibilidade(user.perfilId, disponivel);
  return { disponivel };
};

exports.atualizarLocalizacao = async (user, d) => {
  const latitude = Number(d.latitude), longitude = Number(d.longitude);
  if (d.latitude == null || d.longitude == null ||
      !Number.isFinite(latitude) || Math.abs(latitude) > 90 ||
      !Number.isFinite(longitude) || Math.abs(longitude) > 180)
    throw new AppError('Localização inválida', 400);
  await prestadorModel.atualizarLocalizacao(user.perfilId, latitude, longitude);
  return { latitude, longitude };
};

const euros = (v) => Math.round(Number(v) * 100) / 100;

// Estatísticas do painel do prestador. taxa_aceitacao = ofertas aceites / ofertas a que
// respondeu ou deixou expirar (null enquanto não recebeu nenhuma).
exports.estatisticas = async (user) => {
  const e = await prestadorModel.estatisticas(user.perfilId);
  if (!e) throw new AppError('Prestador não encontrado', 404);
  const respondidas = Number(e.ofertas_respondidas);
  return {
    avaliacao_media: e.avaliacao_media == null ? null : Number(e.avaliacao_media),
    num_avaliacoes: Number(e.num_avaliacoes),
    servicos_concluidos: Number(e.servicos_concluidos),
    servicos_hoje: Number(e.servicos_hoje),
    recebido_total: euros(e.recebido_total),
    recebido_mes: euros(e.recebido_mes),
    recebido_hoje: euros(e.recebido_hoje),
    taxa_aceitacao: respondidas === 0 ? null : Math.round((100 * Number(e.ofertas_aceites)) / respondidas),
  };
};
