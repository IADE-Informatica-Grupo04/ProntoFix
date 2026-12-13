// Teste de integração da procura contínua e do prazo das ofertas.
// Precisa de MySQL/MariaDB e recria as tabelas a partir de sql/create.sql:
//   TEST_DB=1 DB_NAME=pf_test node --test tests/atribuicao.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const bd = require('./helpers/bd');

if (!bd.ativo) {
  test('atribuição (integração)', { skip: 'defina TEST_DB=1 e DB_NAME=<base>_test' }, () => {});
  return;
}

process.env.OFERTA_TIMEOUT_S = '60';
process.env.PROCURA_MAX_MIN = '15';
const db = require('../src/config/db');
const atribuicao = require('../src/services/atribuicao.service');
const ofertaModel = require('../src/models/oferta.model');
const pedidoModel = require('../src/models/pedido.model');

const LAT = 38.7223, LNG = -9.1393;
let cliente, categoria; const tecnicos = {};

async function sql(q, p = []) { return (await db.execute(q, p))[0]; }

async function criarTecnico(nome, deltaLat) {
  // a posição do técnico é a do seu utilizador (uti_latitude / uti_longitude)
  const u = await sql(
    "INSERT INTO utilizador (uti_nome, uti_email, uti_password_hash, uti_tipo, uti_latitude, uti_longitude) VALUES (?, ?, 'x', 'tecnico', ?, ?)",
    [nome, `tec${nome}@t.pt`, LAT + deltaLat, LNG]);
  const t = await sql(
    'INSERT INTO tecnico (tec_uti_id, tec_especialidade, tec_disponivel) VALUES (?, ?, 1)',
    [u.insertId, 'Canalização']);
  return t.insertId;
}
async function novoPedido() {
  const r = await sql(
    `INSERT INTO pedido (ped_cli_id, ped_cts_id, ped_descricao, ped_morada, ped_latitude, ped_longitude, ped_codigo_qr)
     VALUES (?, ?, 'fuga', 'Rua X 1', ?, ?, UUID())`, [cliente, categoria, LAT, LNG]);
  return r.insertId;
}
const ver = async (id) => (await sql('SELECT ped_estado AS estado, ped_tec_id AS tecnico_id FROM pedido WHERE ped_id = ?', [id]))[0];
const verOferta = async (id, tec) =>
  (await sql('SELECT peo_estado AS estado FROM pedido_oferta WHERE peo_ped_id = ? AND peo_tec_id = ?', [id, tec]))[0]?.estado;
const expirar = (id, tec) =>
  sql('UPDATE pedido_oferta SET peo_expira_em = NOW() - INTERVAL 1 SECOND WHERE peo_ped_id = ? AND peo_tec_id = ?', [id, tec]);

test.before(async () => {
  await bd.recriarBase();
  const uc = await sql("INSERT INTO utilizador (uti_nome, uti_email, uti_password_hash, uti_tipo) VALUES ('Cli', 'c@t.pt', 'x', 'cliente')");
  cliente = (await sql('INSERT INTO cliente (cli_uti_id) VALUES (?)', [uc.insertId])).insertId;
  categoria = (await sql("INSERT INTO categoria_servico (cts_nome) VALUES ('Canalização')")).insertId;
  tecnicos.A = await criarTecnico('A', 0.01);
  tecnicos.B = await criarTecnico('B', 0.02);
  tecnicos.C = await criarTecnico('C', 0.03);
});
test.after(async () => { await db.end(); });

async function limpar() {
  await sql('DELETE FROM pedido_oferta'); await sql('DELETE FROM pedido');
  await sql('UPDATE tecnico SET tec_disponivel = 1');
}

test('propõe ao técnico mais próximo e define o prazo', async () => {
  await limpar();
  const id = await novoPedido();
  assert.equal(await atribuicao.atribuir(id, categoria, LAT, LNG), tecnicos.A);
  assert.deepEqual(await ver(id), { estado: 'atribuido', tecnico_id: tecnicos.A });
  const p = await pedidoModel.obter(id);
  assert.ok(p.oferta_segundos > 55 && p.oferta_segundos <= 60, `oferta_segundos=${p.oferta_segundos}`);
});

test('um técnico com uma oferta pendente não recebe outro pedido', async () => {
  await limpar();
  const p1 = await novoPedido(), p2 = await novoPedido();
  await atribuicao.atribuir(p1, categoria, LAT, LNG);
  assert.equal(await atribuicao.atribuir(p2, categoria, LAT, LNG), tecnicos.B);
});

test('oferta expirada passa ao técnico seguinte, sem repetir o anterior', async () => {
  await limpar();
  const id = await novoPedido();
  await atribuicao.atribuir(id, categoria, LAT, LNG);            // A
  await expirar(id, tecnicos.A);
  await atribuicao.processar();
  assert.equal(await verOferta(id, tecnicos.A), 'expirada');
  assert.deepEqual(await ver(id), { estado: 'atribuido', tecnico_id: tecnicos.B });
  await expirar(id, tecnicos.B); await atribuicao.processar();   // C
  assert.deepEqual(await ver(id), { estado: 'atribuido', tecnico_id: tecnicos.C });
});

test('sem técnicos livres o pedido espera e é atribuído quando aparece um', async () => {
  await limpar();
  await sql('UPDATE tecnico SET tec_disponivel = 0');
  const id = await novoPedido();
  assert.equal(await atribuicao.atribuir(id, categoria, LAT, LNG), null);
  await atribuicao.processar();
  assert.equal((await ver(id)).estado, 'criado');
  await sql('UPDATE tecnico SET tec_disponivel = 1 WHERE tec_id = ?', [tecnicos.B]);
  await atribuicao.processar();
  assert.deepEqual(await ver(id), { estado: 'atribuido', tecnico_id: tecnicos.B });
});

test('quando todos já recusaram/expiraram, o pedido fica em "criado"', async () => {
  await limpar();
  const id = await novoPedido();
  for (const t of ['A', 'B', 'C']) {
    await atribuicao.processar();
    await expirar(id, tecnicos[t]);
  }
  await atribuicao.processar();
  assert.equal((await ver(id)).estado, 'criado');
  assert.equal(await verOferta(id, tecnicos.A), 'expirada');
});

test('aceitar dentro do prazo funciona; depois do prazo é recusado', async () => {
  await limpar();
  const id = await novoPedido();
  await atribuicao.atribuir(id, categoria, LAT, LNG);            // A
  assert.equal(await ofertaModel.aceitar(id, tecnicos.A), true);
  assert.deepEqual(await ver(id), { estado: 'a_caminho', tecnico_id: tecnicos.A });
  assert.equal(await verOferta(id, tecnicos.A), 'aceite');

  const id2 = await novoPedido();
  await atribuicao.atribuir(id2, categoria, LAT, LNG);           // B (A está ocupado)
  await expirar(id2, tecnicos.B);
  assert.equal(await ofertaModel.aceitar(id2, tecnicos.B), false); // ainda antes de o worker correr
  assert.equal((await ver(id2)).estado, 'atribuido');
});

test('recusar devolve o pedido à fila e propõe ao seguinte', async () => {
  await limpar();
  const id = await novoPedido();
  await atribuicao.atribuir(id, categoria, LAT, LNG);            // A
  assert.equal(await ofertaModel.libertar(id, tecnicos.A, 'recusada'), true);
  assert.equal(await verOferta(id, tecnicos.A), 'recusada');
  await atribuicao.processar();
  assert.deepEqual(await ver(id), { estado: 'atribuido', tecnico_id: tecnicos.B });
});

test('corrida aceitar vs expirar: só um ganha e o estado fica coerente', async () => {
  for (let i = 0; i < 15; i++) {
    await limpar();
    const id = await novoPedido();
    await atribuicao.atribuir(id, categoria, LAT, LNG);          // A
    const [aceitou, libertou] = await Promise.all([
      ofertaModel.aceitar(id, tecnicos.A),
      ofertaModel.libertar(id, tecnicos.A, 'expirada'),
    ]);
    assert.notEqual(aceitou, libertou, `ambos ou nenhum ganharam (iteração ${i})`);
    const p = await ver(id);
    if (aceitou) assert.deepEqual(p, { estado: 'a_caminho', tecnico_id: tecnicos.A });
    else assert.deepEqual(p, { estado: 'criado', tecnico_id: null });
  }
});

test('dois pedidos em simultâneo nunca ficam com o mesmo técnico', async () => {
  for (let i = 0; i < 10; i++) {
    await limpar();
    const [p1, p2] = [await novoPedido(), await novoPedido()];
    await Promise.all([ofertaModel.ofertar(p1, tecnicos.A, 60), ofertaModel.ofertar(p2, tecnicos.A, 60)]);
    const [{ n }] = await sql("SELECT COUNT(*) AS n FROM pedido WHERE ped_tec_id = ? AND ped_estado = 'atribuido'", [tecnicos.A]);
    assert.equal(n, 1, `iteração ${i}`);
  }
});

test('pedido há demasiado tempo sem técnico é cancelado', async () => {
  await limpar();
  await sql('UPDATE tecnico SET tec_disponivel = 0');
  const id = await novoPedido();
  await sql('UPDATE pedido SET ped_criado_em = NOW() - INTERVAL 20 MINUTE WHERE ped_id = ?', [id]);
  const recente = await novoPedido();
  await atribuicao.processar();
  assert.equal((await ver(id)).estado, 'cancelado');
  assert.equal((await ver(recente)).estado, 'criado');
});
