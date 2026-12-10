// Fluxo completo por HTTP contra a base criada por sql/create.sql (inclui registo, fotos, pagamento).
//   TEST_DB=1 DB_NAME=pf_test node --test --test-concurrency=1 tests/e2e.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('os');
const fs = require('fs');
const path = require('path');
const bd = require('./helpers/bd');

if (!bd.ativo) {
  test('e2e (integração)', { skip: 'defina TEST_DB=1 e DB_NAME=<base>_test' }, () => {});
  return;
}

process.env.UPLOADS_DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'pf-e2e-'));
const db = require('../src/config/db');
const app = require('../src/app');

const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64)]);
const LAT = 38.7223, LNG = -9.1393;
let base, server;

async function api(metodo, url, { token, body } = {}) {
  const r = await fetch(`${base}${url}`, {
    method: metodo,
    headers: { ...(body ? { 'Content-Type': 'application/json' } : {}), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: r.status, json: await r.json().catch(() => null) };
}
async function carregarFoto(token) {
  const f = new FormData();
  f.append('foto', new Blob([JPEG]), 'x.jpg');
  const r = await fetch(`${base}/pedidos/foto`, { method: 'POST', headers: { Authorization: `Bearer ${token}` }, body: f });
  return (await r.json()).ref;
}
async function registar(nome, tipo, especialidade) {
  const r = await api('POST', '/auth/register', {
    body: { nome, email: `${nome.toLowerCase()}@t.pt`, password: '123456', tipo, especialidade } });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  return r.json.token;
}

let ana, bia, rui, categoriaId;

test.before(async () => {
  await bd.recriarBase();
  await db.execute("INSERT INTO categoria_servico (cts_nome, cts_preco_base) VALUES ('Canalização', 40)");
  server = await new Promise((ok) => { const s = app.listen(0, () => ok(s)); });
  base = `http://127.0.0.1:${server.address().port}`;

  ana = await registar('Ana', 'Cliente');
  bia = await registar('Bia', 'Cliente');
  rui = await registar('Rui', 'Prestador', 'Canalização');
  await api('PATCH', '/prestadores/me/localizacao', { token: rui, body: { latitude: 38.73, longitude: -9.14 } });
  await api('PATCH', '/prestadores/me/disponibilidade', { token: rui, body: { disponivel: true } });
  categoriaId = (await api('GET', '/categorias', { token: ana })).json[0].id;
});
test.after(async () => { server.close(); await db.end(); });

test('login com o tipo certo funciona e com o tipo errado falha', async () => {
  const ok = await api('POST', '/auth/login', { body: { email: 'ana@t.pt', password: '123456', tipo: 'Cliente' } });
  assert.equal(ok.status, 200);
  assert.equal(ok.json.utilizador.tipo, 'cliente');
  assert.equal((await api('POST', '/auth/login', { body: { email: 'ana@t.pt', password: '123456', tipo: 'Prestador' } })).status, 401);
  assert.equal((await api('POST', '/auth/register', { body: { nome: 'Ana', email: 'ana@t.pt', password: '123456', tipo: 'Cliente' } })).status, 409);
});

test('estimativa usa o técnico mais próximo', async () => {
  const r = await api('POST', '/pedidos/estimativa', { token: ana, body: { categoria_id: categoriaId, latitude: LAT, longitude: LNG } });
  assert.equal(r.status, 200);
  assert.ok(r.json.preco_estimado >= 40);
  assert.ok(r.json.tempo_estimado_min > 0);
});

let pedidoId, qr;

test('pedido com 2 fotos é atribuído ao técnico e fica visível só para os dois', async () => {
  const refs = [await carregarFoto(ana), await carregarFoto(ana)];
  const r = await api('POST', '/pedidos', { token: ana, body: {
    categoria_id: categoriaId, descricao: 'Fuga na cozinha', morada: 'Rua das Flores 24, Lisboa',
    latitude: LAT, longitude: LNG, fotos: refs } });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  const p = r.json;
  pedidoId = p.id;
  assert.equal(p.estado, 'atribuido');
  assert.equal(p.categoria, 'Canalização');
  assert.equal(p.cliente_nome, 'Ana');
  assert.equal(p.prestador_nome, 'Rui');
  assert.equal(p.pago, false);
  assert.equal(p.estrelas, null);
  assert.equal(p.codigo_qr, undefined);                       // o cliente nunca vê o QR
  assert.equal(p.fotos.length, 2);
  assert.ok(p.oferta_segundos > 0);

  const lista = await api('GET', '/prestadores/me/pedidos', { token: rui });
  assert.equal(lista.json.length, 1);
  qr = lista.json[0].codigo_qr;
  assert.ok(qr);                                              // o prestador vê o QR
  assert.deepEqual(lista.json[0].fotos, p.fotos);

  for (const f of p.fotos) {
    assert.equal((await fetch(`${base}${f}`, { headers: { Authorization: `Bearer ${ana}` } })).status, 200);
    assert.equal((await fetch(`${base}${f}`, { headers: { Authorization: `Bearer ${rui}` } })).status, 200);
    assert.equal((await fetch(`${base}${f}`, { headers: { Authorization: `Bearer ${bia}` } })).status, 403);
  }
  assert.equal((await api('GET', `/pedidos/${pedidoId}`, { token: bia })).status, 403);
  const [[n]] = await db.query('SELECT (SELECT COUNT(*) FROM foto) AS fotos, (SELECT COUNT(*) FROM foto_pedido) AS ligacoes');
  assert.deepEqual({ ...n }, { fotos: 2, ligacoes: 2 });
});

test('fotos inválidas são rejeitadas e um pedido sem fotos funciona', async () => {
  const body = { categoria_id: categoriaId, descricao: 'x', morada: 'y', latitude: LAT, longitude: LNG };
  assert.equal((await api('POST', '/pedidos', { token: bia, body: { ...body, fotos: ['inventada.jpg'] } })).status, 400);
  const seis = await Promise.all([1, 2, 3, 4, 5, 6].map(() => carregarFoto(bia)));
  assert.equal((await api('POST', '/pedidos', { token: bia, body: { ...body, fotos: seis } })).status, 400);
  assert.equal((await api('POST', '/pedidos', { token: bia, body: { ...body, fotos: 'nao-e-lista' } })).status, 400);
  const sem = await api('POST', '/pedidos', { token: bia, body });   // Rui está ocupado → fica "criado"
  assert.equal(sem.status, 201);
  assert.deepEqual(sem.json.fotos, []);
  assert.equal(sem.json.estado, 'criado');
});

test('aceitar → chegada com QR → em curso → concluído', async () => {
  assert.equal((await api('POST', `/pedidos/${pedidoId}/aceitar`, { token: rui })).json.estado, 'a_caminho');
  assert.equal((await api('POST', `/pedidos/${pedidoId}/chegada`, { token: ana, body: { codigo: 'errado' } })).status, 400);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/chegada`, { token: ana, body: { codigo: qr } })).json.estado, 'no_local');
  assert.equal((await api('PATCH', `/pedidos/${pedidoId}/estado`, { token: rui, body: { estado: 'em_curso' } })).json.estado, 'em_curso');
  // ainda não se pode pagar
  assert.equal((await api('POST', `/pedidos/${pedidoId}/pagamento`, { token: ana, body: { metodo: 'Cartão' } })).status, 409);
  const fim = await api('PATCH', `/pedidos/${pedidoId}/estado`, { token: rui, body: { estado: 'concluido', preco_final: 55 } });
  assert.equal(fim.json.estado, 'concluido');
  assert.equal(Number(fim.json.preco_final), 55);
});

test('pagamento fica guardado na base de dados e não se repete', async () => {
  assert.equal((await api('POST', `/pedidos/${pedidoId}/pagamento`, { token: ana, body: { metodo: 'Bitcoin' } })).status, 400);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/pagamento`, { token: bia, body: { metodo: 'Cartão' } })).status, 403);
  const r = await api('POST', `/pedidos/${pedidoId}/pagamento`, { token: ana, body: { metodo: 'Dinheiro' } });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  assert.equal(r.json.pago, true);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/pagamento`, { token: ana, body: { metodo: 'MB Way' } })).status, 409);
  const [[pg]] = await db.query('SELECT pag_metodo AS metodo FROM pagamento WHERE pag_ped_id = ?', [pedidoId]);
  assert.equal(pg.metodo, 'Monetário');
  // "MB Way" e "Cartão" da app mapeiam para os valores do ENUM
  const [[col]] = await db.query("SELECT COLUMN_TYPE AS t FROM information_schema.COLUMNS WHERE TABLE_NAME = 'pagamento' AND COLUMN_NAME = 'pag_metodo' AND TABLE_SCHEMA = DATABASE()");
  assert.match(col.t, /MBWay.*Cartão.*Monetário/);
  // a lista do cliente já mostra pago (o que faz o pedido deixar de aparecer como "por pagar")
  const lista = await api('GET', '/pedidos', { token: ana });
  assert.equal(lista.json.find((p) => p.id === pedidoId).pago, true);
});

test('avaliação atualiza estrelas, média e contadores do técnico', async () => {
  assert.equal((await api('POST', `/pedidos/${pedidoId}/avaliacao`, { token: ana, body: { estrelas: 7 } })).status, 400);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/avaliacao`, { token: ana, body: { estrelas: 4, comentario: 'Bom trabalho' } })).status, 201);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/avaliacao`, { token: ana, body: { estrelas: 5 } })).status, 409);
  const p = (await api('GET', `/pedidos/${pedidoId}`, { token: ana })).json;
  assert.equal(p.estrelas, 4);
  assert.equal(Number(p.prestador_avaliacao), 4);
  assert.equal(p.prestador_num_avaliacoes, 1);
  assert.equal(p.prestador_servicos, 1);
  const [[t]] = await db.query('SELECT tec_avaliacao_media AS m FROM tecnico');
  assert.equal(Number(t.m), 4);
});

test('quando o técnico fica livre, o pedido da Bia é-lhe atribuído', async () => {
  const atribuicao = require('../src/services/atribuicao.service');
  await atribuicao.processar();
  const lista = await api('GET', '/pedidos', { token: bia });
  assert.equal(lista.json[0].estado, 'atribuido');
  assert.equal(lista.json[0].prestador_nome, 'Rui');
});
