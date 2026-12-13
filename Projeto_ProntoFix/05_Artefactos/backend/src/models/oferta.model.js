// Ofertas de pedidos a técnicos (tabela pedido_oferta, ver sql/create.sql)
const db = require('../config/db');

const ESTADOS_OCUPADO = ['atribuido', 'a_caminho', 'no_local', 'em_curso'];

// Corre fn(conn) dentro de uma transação; confirma se devolver true, desfaz caso contrário.
// Regra de ordem dos bloqueios, em TODAS as transações: técnico → pedido → oferta.
// Se mesmo assim o MySQL detetar um deadlock, repete a transação.
async function transacao(fn) {
  for (let tentativa = 1; ; tentativa++) {
    const conn = await db.getConnection();
    try {
      await conn.beginTransaction();
      const ok = await fn(conn);
      if (ok) await conn.commit(); else await conn.rollback();
      return ok;
    } catch (err) {
      await conn.rollback();
      if (err.code === 'ER_LOCK_DEADLOCK' && tentativa < 3) continue; // o finally liberta antes de repetir
      throw err;
    } finally {
      conn.release();
    }
  }
}

// Propõe o pedido ao técnico: pedido criado → atribuido + oferta pendente com prazo.
// Devolve false se não foi possível (pedido já atribuído/cancelado, técnico entretanto
// ocupado, ou técnico já recebeu este pedido antes).
exports.ofertar = async (pedidoId, tecnicoId, segundos) => {
  try {
    return await transacao(async (conn) => {
      // Trava o técnico: dois pedidos em simultâneo não lhe podem ser propostos.
      await conn.execute('SELECT tec_id FROM tecnico WHERE tec_id = ? FOR UPDATE', [tecnicoId]);
      const [ocupado] = await conn.execute(
        `SELECT 1 FROM pedido WHERE ped_tec_id = ?
            AND ped_estado IN (${ESTADOS_OCUPADO.map(() => '?').join(',')}) LIMIT 1`,
        [tecnicoId, ...ESTADOS_OCUPADO]);
      if (ocupado.length) return false;

      const [r] = await conn.execute(
        "UPDATE pedido SET ped_tec_id = ?, ped_estado = 'atribuido' WHERE ped_id = ? AND ped_estado = 'criado'",
        [tecnicoId, pedidoId]);
      if (r.affectedRows !== 1) return false;

      await conn.execute(
        'INSERT INTO pedido_oferta (peo_ped_id, peo_tec_id, peo_expira_em) VALUES (?, ?, NOW() + INTERVAL ? SECOND)',
        [pedidoId, tecnicoId, segundos]);
      return true;
    });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') return false; // já lhe foi proposto
    throw err;
  }
};

// O técnico aceita: só vale se a oferta ainda estiver dentro do prazo.
exports.aceitar = (pedidoId, tecnicoId) => transacao(async (conn) => {
  const [p] = await conn.execute(
    "UPDATE pedido SET ped_estado = 'a_caminho' WHERE ped_id = ? AND ped_tec_id = ? AND ped_estado = 'atribuido'",
    [pedidoId, tecnicoId]);
  if (p.affectedRows !== 1) return false;
  const [o] = await conn.execute(
    `UPDATE pedido_oferta SET peo_estado = 'aceite', peo_respondida_em = NOW()
      WHERE peo_ped_id = ? AND peo_tec_id = ? AND peo_estado = 'pendente' AND peo_expira_em > NOW()`,
    [pedidoId, tecnicoId]);
  return o.affectedRows === 1; // fora do prazo → desfaz também a mudança do pedido
});

// Tira o pedido ao técnico (recusou ou não respondeu): volta a "criado" para a procura continuar.
// Devolve true se o pedido foi libertado.
exports.libertar = (pedidoId, tecnicoId, novoEstado) => transacao(async (conn) => {
  const [p] = await conn.execute(
    `UPDATE pedido SET ped_tec_id = NULL, ped_estado = 'criado'
      WHERE ped_id = ? AND ped_tec_id = ? AND ped_estado = 'atribuido'`,
    [pedidoId, tecnicoId]);
  // fecha a oferta mesmo que o pedido já tenha sido cancelado entretanto
  await conn.execute(
    `UPDATE pedido_oferta SET peo_estado = ?, peo_respondida_em = NOW()
      WHERE peo_ped_id = ? AND peo_tec_id = ? AND peo_estado = 'pendente'`,
    [novoEstado, pedidoId, tecnicoId]);
  return p.affectedRows === 1;
});

exports.expiradas = async () => {
  const [rows] = await db.execute(
    `SELECT peo_ped_id AS pedido_id, peo_tec_id AS tecnico_id
       FROM pedido_oferta WHERE peo_estado = 'pendente' AND peo_expira_em <= NOW()`);
  return rows;
};
