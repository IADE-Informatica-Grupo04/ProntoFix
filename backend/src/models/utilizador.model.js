const db = require('../config/db');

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
            c.cli_morada AS morada, t.tec_especialidade AS especialidade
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
