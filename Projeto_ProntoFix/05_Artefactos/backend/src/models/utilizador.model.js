const db = require('../config/db');

// Foto de perfil = a foto MAIS RECENTE do utilizador que não pertence a nenhum pedido
// (as fotos dos pedidos também têm fot_uti_id, mas estão ligadas em foto_pedido).
const FOTO_PERFIL_ID = (utilizadorSql) => `SELECT f.fot_id FROM foto f
    WHERE f.fot_uti_id = ${utilizadorSql}
      AND NOT EXISTS (SELECT 1 FROM foto_pedido fp WHERE fp.fop_fot_id = f.fot_id)
    ORDER BY f.fot_criado_em DESC, f.fot_id DESC LIMIT 1`;
exports.FOTO_PERFIL_ID = FOTO_PERFIL_ID;

// Utilizador + id do perfil (cliente.cli_id ou tecnico.tec_id) numa só query.
// Os aliases mantêm o formato que o resto da aplicação já usa.
exports.findByEmail = async (email) => {
  const [rows] = await db.execute(
    `SELECT u.uti_id AS id, u.uti_nome AS nome, u.uti_email AS email,
            u.uti_password_hash AS password_hash, u.uti_tipo AS tipo,
            c.cli_id AS cliente_id, t.tec_id AS tecnico_id
       FROM utilizador u
       LEFT JOIN cliente c ON c.cli_uti_id = u.uti_id
       LEFT JOIN tecnico t ON t.tec_uti_id = u.uti_id
      WHERE u.uti_email = ?`,
    [email]
  );
  return rows[0] || null;
};

// Cria utilizador + cliente/tecnico na mesma transação
exports.criar = async ({ nome, email, passwordHash, telefone, tipo, especialidade }) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    const [u] = await conn.execute(
      `INSERT INTO utilizador (uti_nome, uti_email, uti_password_hash, uti_telefone, uti_tipo)
       VALUES (?, ?, ?, ?, ?)`,
      [nome, email, passwordHash, telefone || null, tipo]
    );

    let perfilId;
    if (tipo === 'cliente') {
      const [c] = await conn.execute(
        'INSERT INTO cliente (cli_uti_id) VALUES (?)', [u.insertId]);
      perfilId = c.insertId;
    } else {
      const [t] = await conn.execute(
        'INSERT INTO tecnico (tec_uti_id, tec_especialidade) VALUES (?, ?)',
        [u.insertId, especialidade]);
      perfilId = t.insertId;
    }

    await conn.commit();
    return { id: u.insertId, perfilId };

  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// ---- Perfil (dados da conta) ----

// Dados editáveis + morada (clientes) / especialidade (técnicos)
exports.perfil = async (utilizadorId) => {
  const [rows] = await db.execute(
    `SELECT u.uti_id AS id, u.uti_nome AS nome, u.uti_email AS email,
            u.uti_telefone AS telefone, u.uti_tipo AS tipo,
            c.cli_morada AS morada, t.tec_especialidade AS especialidade,
            (${FOTO_PERFIL_ID('u.uti_id')}) AS foto_id
       FROM utilizador u
       LEFT JOIN cliente c ON c.cli_uti_id = u.uti_id
       LEFT JOIN tecnico t ON t.tec_uti_id = u.uti_id
      WHERE u.uti_id = ?`,
    [utilizadorId]
  );
  return rows[0] || null;
};

// morada === undefined → não mexe (só os clientes têm morada)
exports.atualizarPerfil = async (utilizadorId, { nome, telefone, morada }) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    await conn.execute('UPDATE utilizador SET uti_nome = ?, uti_telefone = ? WHERE uti_id = ?',
      [nome, telefone, utilizadorId]);
    if (morada !== undefined)
      await conn.execute('UPDATE cliente SET cli_morada = ? WHERE cli_uti_id = ?', [morada, utilizadorId]);
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

exports.hashDaPalavraPasse = async (utilizadorId) => {
  const [rows] = await db.execute('SELECT uti_password_hash AS hash FROM utilizador WHERE uti_id = ?', [utilizadorId]);
  return rows[0]?.hash || null;
};

exports.definirPalavraPasse = (utilizadorId, hash) =>
  db.execute('UPDATE utilizador SET uti_password_hash = ? WHERE uti_id = ?', [hash, utilizadorId]);

// ---- Foto de perfil (tabela foto, dono = fot_uti_id) ----

// { id, url } da foto atual, ou null
exports.fotoPerfil = async (utilizadorId) => {
  const [rows] = await db.execute(
    `SELECT f.fot_id AS id, f.fot_url AS url FROM foto f
      WHERE f.fot_id = (${FOTO_PERFIL_ID('?')})`,
    [utilizadorId]);
  return rows[0] || null;
};

const FOTOS_DE_PERFIL = `SELECT f.fot_id AS id, f.fot_url AS url FROM foto f
   WHERE f.fot_uti_id = ?
     AND NOT EXISTS (SELECT 1 FROM foto_pedido fp WHERE fp.fop_fot_id = f.fot_id)`;

// Guarda a nova foto e apaga as anteriores (só fica uma). Devolve os ficheiros antigos,
// para o serviço os apagar do disco.
exports.definirFotoPerfil = async (utilizadorId, ref) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [antigas] = await conn.execute(FOTOS_DE_PERFIL, [utilizadorId]);
    await conn.execute('INSERT INTO foto (fot_url, fot_uti_id) VALUES (?, ?)', [ref, utilizadorId]);
    if (antigas.length) await conn.query('DELETE FROM foto WHERE fot_id IN (?)', [antigas.map((a) => a.id)]);
    await conn.commit();
    return antigas.map((a) => a.url);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// Apaga todas as fotos de perfil (RGPD: direito ao apagamento). Devolve os ficheiros a apagar.
exports.removerFotosPerfil = async (utilizadorId) => {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [fotos] = await conn.execute(FOTOS_DE_PERFIL, [utilizadorId]);
    if (fotos.length) await conn.query('DELETE FROM foto WHERE fot_id IN (?)', [fotos.map((f) => f.id)]);
    await conn.commit();
    return fotos.map((f) => f.url);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};
