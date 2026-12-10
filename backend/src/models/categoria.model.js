const db = require('../config/db');

const CAMPOS = 'cts_id AS id, cts_nome AS nome, cts_preco_base AS preco_base';

exports.listar = async () => {
  const [rows] = await db.execute(`SELECT ${CAMPOS} FROM categoria_servico ORDER BY cts_nome`);
  return rows;
};
exports.porId = async (id) => {
  const [rows] = await db.execute(`SELECT ${CAMPOS} FROM categoria_servico WHERE cts_id = ?`, [id]);
  return rows[0] || null;
};
