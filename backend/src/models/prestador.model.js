const db = require('../config/db');

// Técnico livre, da categoria certa, mais próximo (Haversine em km)
// Se vier pedidoId, ignora os técnicos a quem esse pedido já foi proposto.
exports.maisProximo = async (categoriaId, lat, lng, pedidoId = null) => {
  const [rows] = await db.execute(
    `SELECT t.tec_id AS id,
            6371 * 2 * ASIN(SQRT(
              POWER(SIN(RADIANS(u.uti_latitude - ?) / 2), 2) +
              COS(RADIANS(?)) * COS(RADIANS(u.uti_latitude)) *
              POWER(SIN(RADIANS(u.uti_longitude - ?) / 2), 2)
            )) AS distancia_km
       FROM tecnico t
       JOIN utilizador u ON u.uti_id = t.tec_uti_id
       JOIN categoria_servico c ON c.cts_id = ? AND t.tec_especialidade = c.cts_nome
      WHERE t.tec_disponivel = 1
        AND u.uti_latitude IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM pedido p
                         WHERE p.ped_tec_id = t.tec_id
                           AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))
        ${pedidoId == null ? '' : `AND NOT EXISTS (SELECT 1 FROM pedido_oferta o
                         WHERE o.peo_ped_id = ? AND o.peo_tec_id = t.tec_id)`}
      ORDER BY distancia_km ASC
      LIMIT 1`,
    pedidoId == null ? [lat, lat, lng, categoriaId] : [lat, lat, lng, categoriaId, pedidoId]
  );
  return rows[0] || null;
};

exports.definirDisponibilidade = (id, disponivel) =>
  db.execute('UPDATE tecnico SET tec_disponivel = ? WHERE tec_id = ?', [disponivel ? 1 : 0, id]);

// A posição atual do técnico é a do seu utilizador (uti_latitude/uti_longitude);
// tec_localizacao_em regista quando foi atualizada.
exports.atualizarLocalizacao = (id, lat, lng) =>
  db.execute(
    `UPDATE tecnico t JOIN utilizador u ON u.uti_id = t.tec_uti_id
        SET u.uti_latitude = ?, u.uti_longitude = ?, t.tec_localizacao_em = NOW()
      WHERE t.tec_id = ?`,
    [lat, lng, id]);
