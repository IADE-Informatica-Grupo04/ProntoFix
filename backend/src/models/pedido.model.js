// src/models/pedido.model.js
// Único sítio que conhece os nomes das colunas (ped_*, cts_*, uti_* ...).
// Os aliases devolvem os nomes que o resto da aplicação e a app Flutter usam.
const db = require('../config/db');
const { FOTO_PERFIL_ID } = require('./utilizador.model');

const BASE = `
  SELECT p.ped_id AS id, p.ped_cli_id AS cliente_id, p.ped_tec_id AS tecnico_id,
         p.ped_cts_id AS categoria_id, p.ped_descricao AS descricao, p.ped_morada AS morada,
         p.ped_latitude AS latitude, p.ped_longitude AS longitude, p.ped_estado AS estado,
         p.ped_preco_estimado AS preco_estimado, p.ped_tempo_estimado_min AS tempo_estimado_min,
         p.ped_preco_final AS preco_final, p.ped_codigo_qr AS codigo_qr,
         p.ped_criado_em AS criado_em, p.ped_concluido_em AS concluido_em,
         c.cts_nome AS categoria,
         cu.uti_nome AS cliente_nome,
         cu.uti_telefone AS cliente_telefone,
         tu.uti_nome AS prestador_nome, tu.uti_telefone AS prestador_telefone,
         t.tec_avaliacao_media AS prestador_avaliacao,
         tu.uti_latitude AS prestador_latitude, tu.uti_longitude AS prestador_longitude,
         (SELECT GREATEST(TIMESTAMPDIFF(SECOND, NOW(), o.peo_expira_em), 0)
            FROM pedido_oferta o
           WHERE o.peo_ped_id = p.ped_id AND o.peo_tec_id = p.ped_tec_id
             AND o.peo_estado = 'pendente') AS oferta_segundos,
         (SELECT COUNT(*) FROM avaliacao a WHERE a.ava_tec_id = t.tec_id) AS prestador_num_avaliacoes,
         (SELECT COUNT(*) FROM pedido x
           WHERE x.ped_tec_id = t.tec_id AND x.ped_estado = 'concluido') AS prestador_servicos,
         (${FOTO_PERFIL_ID('tu.uti_id')}) AS prestador_foto_id,
         (${FOTO_PERFIL_ID('cu.uti_id')}) AS cliente_foto_id,
         av.ava_estrelas AS estrelas, av.ava_comentario AS avaliacao_comentario,
         g.pag_id IS NOT NULL AS pago, g.pag_metodo AS pagamento_metodo,
         g.pag_valor AS pagamento_valor, g.pag_pagamento_em AS pagamento_em
    FROM pedido p
    JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
    JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
    JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
    LEFT JOIN tecnico t      ON t.tec_id = p.ped_tec_id
    LEFT JOIN utilizador tu  ON tu.uti_id = t.tec_uti_id
    LEFT JOIN avaliacao av   ON av.ava_ped_id = p.ped_id
    LEFT JOIN pagamento g    ON g.pag_ped_id = p.ped_id`;

// Acrescenta a cada pedido foto_ids: [ids de foto, pela ordem de envio].
// Uma só query para todos os pedidos (em vez de uma por pedido).
async function anexarFotos(rows) {
  if (!rows.length) return rows;
  const [fotos] = await db.query(
    `SELECT fop_ped_id AS pedido_id, fop_fot_id AS foto_id
       FROM foto_pedido WHERE fop_ped_id IN (?) ORDER BY fop_id`,
    [rows.map((r) => r.id)]);
  const porPedido = new Map();
  for (const f of fotos) {
    if (!porPedido.has(f.pedido_id)) porPedido.set(f.pedido_id, []);
    porPedido.get(f.pedido_id).push(f.foto_id);
  }
  return rows.map((r) => ({ ...r, foto_ids: porPedido.get(r.id) || [] }));
}

// Cria o pedido e regista as suas fotos (foto + foto_pedido) na mesma transação.
// fotosRefs: nomes de ficheiro já guardados em disco (ver fotos.service.js);
// utilizadorId fica como dono de cada foto (foto.fot_uti_id).
exports.criar = async (p, fotosRefs = [], utilizadorId = null) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [r] = await conn.execute(
      `INSERT INTO pedido (ped_cli_id, ped_cts_id, ped_descricao, ped_morada, ped_latitude, ped_longitude,
                           ped_preco_estimado, ped_tempo_estimado_min, ped_codigo_qr)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [p.cliente_id, p.categoria_id, p.descricao, p.morada, p.latitude, p.longitude,
       p.preco_estimado, p.tempo_estimado_min, p.codigo_qr]
    );
    for (const ref of fotosRefs) {
      const [f] = await conn.execute('INSERT INTO foto (fot_url, fot_uti_id) VALUES (?, ?)', [ref, utilizadorId]);
      await conn.execute('INSERT INTO foto_pedido (fop_fot_id, fop_ped_id) VALUES (?, ?)',
        [f.insertId, r.insertId]);
    }
    await conn.commit();
    return r.insertId;
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// Id do utilizador do prestador ou do cliente de um pedido (quem: 'prestador' | 'cliente')
exports.utilizadorDe = async (pedidoId, quem) => {
  const sql = quem === 'prestador'
    ? 'SELECT t.tec_uti_id AS uti FROM pedido p JOIN tecnico t ON t.tec_id = p.ped_tec_id WHERE p.ped_id = ?'
    : 'SELECT c.cli_uti_id AS uti FROM pedido p JOIN cliente c ON c.cli_id = p.ped_cli_id WHERE p.ped_id = ?';
  const [rows] = await db.execute(sql, [pedidoId]);
  return rows[0]?.uti ?? null;
};

exports.obter = async (id) => {
  const [rows] = await db.execute(`${BASE} WHERE p.ped_id = ?`, [id]);
  return rows[0] ? (await anexarFotos([rows[0]]))[0] : null;
};

exports.listarDoCliente = async (clienteId) => {
  const [rows] = await db.execute(`${BASE} WHERE p.ped_cli_id = ? ORDER BY p.ped_criado_em DESC`, [clienteId]);
  return anexarFotos(rows);
};

exports.listarDoPrestador = async (tecnicoId) => {
  const [rows] = await db.execute(
    `${BASE} WHERE p.ped_tec_id = ?
        AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso')
      ORDER BY p.ped_criado_em DESC`, [tecnicoId]);
  return anexarFotos(rows);
};

// Serviços já terminados do prestador (concluídos ou cancelados), os mais recentes primeiro
exports.listarHistoricoDoPrestador = async (tecnicoId) => {
  const [rows] = await db.execute(
    `${BASE} WHERE p.ped_tec_id = ? AND p.ped_estado IN ('concluido','cancelado')
      ORDER BY COALESCE(p.ped_concluido_em, p.ped_criado_em) DESC`, [tecnicoId]);
  return anexarFotos(rows);
};

// Pagamentos de um cliente (coluna ped_cli_id) ou de um técnico (ped_tec_id)
exports.listarPagamentos = async (coluna, perfilId) => {
  const filtro = { cliente: 'p.ped_cli_id', tecnico: 'p.ped_tec_id' }[coluna];
  if (!filtro) throw new Error(`Filtro inválido: ${coluna}`);
  const [rows] = await db.execute(
    `SELECT g.pag_id AS id, g.pag_ped_id AS pedido_id, g.pag_valor AS valor,
            g.pag_metodo AS metodo, g.pag_pagamento_em AS pago_em,
            c.cts_nome AS categoria, cu.uti_nome AS cliente_nome, tu.uti_nome AS prestador_nome
       FROM pagamento g
       JOIN pedido p            ON p.ped_id = g.pag_ped_id
       JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
       JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
       JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
       LEFT JOIN tecnico t      ON t.tec_id = p.ped_tec_id
       LEFT JOIN utilizador tu  ON tu.uti_id = t.tec_uti_id
      WHERE ${filtro} = ?
      ORDER BY g.pag_pagamento_em DESC, g.pag_id DESC`, [perfilId]);
  return rows;
};

// Nome do ficheiro de uma foto, só se pertencer mesmo a esse pedido (senão null)
exports.fotoDoPedido = async (pedidoId, fotoId) => {
  const [rows] = await db.execute(
    `SELECT f.fot_url AS url FROM foto f
       JOIN foto_pedido fp ON fp.fop_fot_id = f.fot_id
      WHERE fp.fop_ped_id = ? AND f.fot_id = ?`,
    [pedidoId, fotoId]);
  return rows[0]?.url || null;
};

// Pedidos à espera de técnico (os mais antigos primeiro)
exports.porAtribuir = async () => {
  const [rows] = await db.execute(
    `SELECT ped_id AS id, ped_cts_id AS categoria_id, ped_latitude AS latitude, ped_longitude AS longitude
       FROM pedido WHERE ped_estado = 'criado' ORDER BY ped_criado_em LIMIT 50`);
  return rows;
};

// Desiste dos pedidos que ficaram demasiado tempo sem técnico
exports.cancelarSemTecnico = async (minutos) => {
  const [r] = await db.execute(
    "UPDATE pedido SET ped_estado = 'cancelado' WHERE ped_estado = 'criado' AND ped_criado_em < NOW() - INTERVAL ? MINUTE",
    [minutos]);
  return r.affectedRows;
};

// Colunas que uma transição pode preencher (nome lógico → coluna)
const COLUNAS_TRANSICAO = { preco_final: 'ped_preco_final', concluido_em: 'ped_concluido_em' };

// Transição atómica: só muda se o estado atual for um dos permitidos
exports.transitar = async (id, de, para, campos = {}) => {
  const chaves = Object.keys(campos);
  for (const k of chaves) if (!COLUNAS_TRANSICAO[k]) throw new Error(`Campo não permitido: ${k}`);
  const sets = ['ped_estado = ?', ...chaves.map((k) => `${COLUNAS_TRANSICAO[k]} = ?`)];
  const [r] = await db.execute(
    `UPDATE pedido SET ${sets.join(', ')}
      WHERE ped_id = ? AND ped_estado IN (${de.map(() => '?').join(',')})`,
    [para, ...chaves.map((k) => campos[k]), id, ...de]
  );
  return r.affectedRows === 1;
};

// Guarda a avaliação e recalcula a média do técnico, tudo ou nada
exports.avaliar = async ({ pedido_id, cliente_id, tecnico_id, estrelas, comentario }) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    await conn.execute(
      `INSERT INTO avaliacao (ava_ped_id, ava_cli_id, ava_tec_id, ava_estrelas, ava_comentario)
       VALUES (?, ?, ?, ?, ?)`,
      [pedido_id, cliente_id, tecnico_id, estrelas, comentario]
    );
    await conn.execute(
      `UPDATE tecnico
          SET tec_avaliacao_media = (SELECT AVG(ava_estrelas) FROM avaliacao WHERE ava_tec_id = ?)
        WHERE tec_id = ?`,
      [tecnico_id, tecnico_id]
    );
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// Regista o pagamento (1 por pedido: pag_ped_id é UNIQUE → ER_DUP_ENTRY se já pago).
// metodo: MBWay | Cartao | Monetario (ENUM da tabela); valor em euros.
exports.pagar = (pedidoId, metodo, valor) =>
  db.execute('INSERT INTO pagamento (pag_ped_id, pag_metodo, pag_valor) VALUES (?, ?, ?)', [pedidoId, metodo, valor]);
