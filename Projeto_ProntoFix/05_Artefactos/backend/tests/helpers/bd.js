// Recria as tabelas de uma base de TESTES a partir de sql/create.sql.
// Só corre com TEST_DB=1 e numa base cujo nome termine em "_test" (apaga tudo!).
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

exports.ativo = process.env.TEST_DB === '1' && /_test$/.test(process.env.DB_NAME || '');

exports.recriarBase = async () => {
  const con = await mysql.createConnection({
    host: process.env.DB_HOST, port: process.env.DB_PORT || 3306,
    user: process.env.DB_USER, password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME, multipleStatements: true,
  });
  try {
    await con.query('SET FOREIGN_KEY_CHECKS = 0');
    const [tabelas] = await con.query('SHOW TABLES');
    for (const t of tabelas) await con.query(`DROP TABLE IF EXISTS \`${Object.values(t)[0]}\``);
    await con.query('SET FOREIGN_KEY_CHECKS = 1');
    const sql = fs.readFileSync(path.join(__dirname, '..', '..', 'sql', 'create.sql'), 'utf8')
      .replace(/^CREATE DATABASE.*$/m, '').replace(/^USE .*$/m, '');
    await con.query(sql);
  } finally {
    await con.end();
  }
};
