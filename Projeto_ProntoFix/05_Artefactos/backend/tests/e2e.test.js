// Fluxo completo por HTTP contra a base de dados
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
async function registar(nome, tipo, especialidade, telefone) {
  const r = await api('POST', '/auth/register', {
    body: { nome, email: `${nome.toLowerCase()}@t.pt`, password: '123456', tipo, especialidade, telefone } });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  return r.json.token;
}

let ana, bia, rui, categoriaId;

test.before(async () => {
  await bd.recriarBase();
  await db.execute("INSERT INTO categoria_servico (cts_nome, cts_preco_base) VALUES ('Canalização', 40)");
  server = await new Promise((ok) => { const s = app.listen(0, () => ok(s)); });
  base = `http://127.0.0.1:${server.address().port}`;

  ana = await registar('Ana', 'Cliente', undefined, '912345678');
  bia = await registar('Bia', 'Cliente');
  rui = await registar('Rui', 'Prestador', 'Canalização', '965111222');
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
  assert.equal(p.prestador_telefone, null);                   // telefones só depois de o prestador sair
  assert.equal(p.cliente_telefone, null);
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
  const [[n]] = await db.query('SELECT (SELECT COUNT(*) FROM foto) AS fotos, (SELECT COUNT(*) FROM foto_pedido) AS ligacoes, (SELECT COUNT(*) FROM foto WHERE fot_uti_id = (SELECT uti_id FROM utilizador WHERE uti_email = \'ana@t.pt\')) AS da_ana');
  assert.deepEqual({ ...n }, { fotos: 2, ligacoes: 2, da_ana: 2 });   // cada foto fica a pertencer a quem a enviou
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
  // agora o prestador está a caminho: cada um vê o telefone do outro
  const aCaminho = (await api('GET', `/pedidos/${pedidoId}`, { token: ana })).json;
  assert.equal(aCaminho.prestador_telefone, '965111222');
  assert.equal((await api('GET', `/pedidos/${pedidoId}`, { token: rui })).json.cliente_telefone, '912345678');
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
  const [[pg]] = await db.query('SELECT pag_metodo AS metodo, pag_valor AS valor FROM pagamento WHERE pag_ped_id = ?', [pedidoId]);
  assert.equal(pg.metodo, 'Monetario');       // "Dinheiro" da app → ENUM da base
  assert.equal(Number(pg.valor), 55);         // o valor é o preço final, calculado no servidor
  assert.equal(r.json.pagamento_metodo, 'Dinheiro');
  assert.equal(Number(r.json.pagamento_valor), 55);
  // a lista do cliente já mostra pago (o que faz o pedido deixar de aparecer como "por pagar")
  const lista = await api('GET', '/pedidos', { token: ana });
  assert.equal(lista.json.find((p) => p.id === pedidoId).pago, true);
});

test('avaliação atualiza estrelas, média e contadores do técnico', async () => {
  assert.equal((await api('POST', `/pedidos/${pedidoId}/avaliacao`, { token: ana, body: { estrelas: 7 } })).status, 400);
  assert.equal((await api('POST', `/pedidos/${pedidoId}/avaliacao`, { token: ana, body: { estrelas: 4, comentario: 'Bom trabalho' } })).status, 201);
  assert.equal((await api('GET', `/pedidos/${pedidoId}`, { token: ana })).json.avaliacao_comentario, 'Bom trabalho');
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

test('pagamentos: o cliente vê o que pagou e o prestador o que recebeu', async () => {
  const cli = (await api('GET', '/pagamentos', { token: ana })).json;
  assert.equal(cli.total, 55);
  assert.equal(cli.pagamentos.length, 1);
  assert.deepEqual(
    { pedido_id: cli.pagamentos[0].pedido_id, valor: cli.pagamentos[0].valor, metodo: cli.pagamentos[0].metodo, categoria: cli.pagamentos[0].categoria },
    { pedido_id: pedidoId, valor: 55, metodo: 'Dinheiro', categoria: 'Canalização' });
  const prest = (await api('GET', '/pagamentos', { token: rui })).json;
  assert.equal(prest.total, 55);
  assert.equal(prest.pagamentos[0].cliente_nome, 'Ana');
  assert.deepEqual((await api('GET', '/pagamentos', { token: bia })).json, { total: 0, pagamentos: [] });
  assert.equal((await api('GET', '/pagamentos')).status, 401);
});

test('histórico do prestador mostra os serviços terminados', async () => {
  const h = (await api('GET', '/prestadores/me/historico', { token: rui })).json;
  assert.equal(h.length, 1);
  assert.equal(h[0].id, pedidoId);
  assert.equal(h[0].estado, 'concluido');
  assert.equal(h[0].prestador_telefone, null);       // já terminou: telefones deixam de ser partilhados
  assert.equal((await api('GET', '/prestadores/me/historico', { token: ana })).status, 403);
  // a lista de ativos já não o inclui
  assert.equal((await api('GET', '/prestadores/me/pedidos', { token: rui })).json.every((p) => p.id !== pedidoId), true);
});

test('perfil: ver, editar (morada só para clientes) e validar', async () => {
  const antes = (await api('GET', '/perfil', { token: ana })).json;
  assert.deepEqual({ nome: antes.nome, telefone: antes.telefone, morada: antes.morada, tipo: antes.tipo },
    { nome: 'Ana', telefone: '912345678', morada: null, tipo: 'cliente' });

  const r = await api('PATCH', '/perfil', { token: ana, body: { nome: ' Ana Costa ', telefone: '+351 923 456 789', morada: 'Rua das Flores 24, Lisboa' } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.deepEqual({ nome: r.json.nome, telefone: r.json.telefone, morada: r.json.morada },
    { nome: 'Ana Costa', telefone: '+351 923 456 789', morada: 'Rua das Flores 24, Lisboa' });

  assert.equal((await api('PATCH', '/perfil', { token: ana, body: { nome: '', telefone: '' } })).status, 400);
  assert.equal((await api('PATCH', '/perfil', { token: ana, body: { nome: 'Ana', telefone: 'abc' } })).status, 400);
  // telefone vazio apaga o telefone; sem "morada" no corpo não mexe na morada
  const limpo = (await api('PATCH', '/perfil', { token: ana, body: { nome: 'Ana Costa', telefone: '' } })).json;
  assert.equal(limpo.telefone, null);
  assert.equal(limpo.morada, 'Rua das Flores 24, Lisboa');
  // o prestador não tem morada: é ignorada
  const t = (await api('PATCH', '/perfil', { token: rui, body: { nome: 'Rui', telefone: '965111222', morada: 'x' } })).json;
  assert.equal(t.morada, null);
  assert.equal(t.especialidade, 'Canalização');
  assert.equal((await api('GET', '/perfil')).status, 401);
});

test('alterar palavra-passe: valida a atual e passa a valer a nova', async () => {
  const pp = (corpo) => api('POST', '/perfil/palavra-passe', { token: bia, body: corpo });
  assert.equal((await pp({ atual: 'errada', nova: 'novapass1' })).status, 400);   // nunca 401: a app trata 401 como sessão expirada
  assert.equal((await pp({ atual: '123456', nova: '123' })).status, 400);
  assert.equal((await pp({ atual: '123456', nova: '123456' })).status, 400);
  assert.equal((await pp({ atual: '123456', nova: 'novapass1' })).status, 200);
  assert.equal((await api('POST', '/auth/login', { body: { email: 'bia@t.pt', password: '123456', tipo: 'Cliente' } })).status, 401);
  assert.equal((await api('POST', '/auth/login', { body: { email: 'bia@t.pt', password: 'novapass1', tipo: 'Cliente' } })).status, 200);
});

test('a localização do técnico fica guardada em utilizador', async () => {
  const [[u]] = await db.query("SELECT uti_latitude AS lat, uti_longitude AS lng FROM utilizador WHERE uti_email = 'rui@t.pt'");
  assert.deepEqual({ lat: Number(u.lat), lng: Number(u.lng) }, { lat: 38.73, lng: -9.14 });
  const [[t]] = await db.query('SELECT tec_localizacao_em AS quando FROM tecnico');
  assert.ok(t.quando);
});

test('registo valida o telefone e as categorias são públicas (o registo do prestador precisa delas)', async () => {
  const base = { nome: 'Zé', email: 'ze@t.pt', password: '123456', tipo: 'Cliente' };
  assert.equal((await api('POST', '/auth/register', { body: { ...base, telefone: 'abc123' } })).status, 400);
  assert.equal((await api('POST', '/auth/register', { body: { ...base, telefone: '12' } })).status, 400);
  assert.equal((await api('POST', '/auth/register', { body: { ...base, telefone: '   ' } })).status, 201);   // vazio = sem telefone
  const [[u]] = await db.query("SELECT uti_telefone AS t FROM utilizador WHERE uti_email = 'ze@t.pt'");
  assert.equal(u.t, null);
  const cats = await api('GET', '/categorias');                  // sem token
  assert.equal(cats.status, 200);
  assert.ok(cats.json.length >= 1 && cats.json[0].nome);
});

test('tempo restante: rota protegida, valida a distância e desce com a distância', async () => {
  assert.equal((await api('GET', '/pedidos/chegada?distancia_km=1')).status, 401);
  assert.equal((await api('GET', '/pedidos/chegada?distancia_km=abc', { token: ana })).status, 400);
  assert.equal((await api('GET', '/pedidos/chegada?distancia_km=-2', { token: ana })).status, 400);
  assert.equal((await api('GET', '/pedidos/chegada', { token: ana })).status, 400);
  const longe = (await api('GET', '/pedidos/chegada?distancia_km=5', { token: ana })).json.tempo_min;
  const perto = (await api('GET', '/pedidos/chegada?distancia_km=0.3', { token: ana })).json.tempo_min;
  assert.ok(longe > perto, `${longe} deveria ser maior que ${perto}`);
  assert.equal((await api('GET', '/pedidos/chegada?distancia_km=0', { token: ana })).json.tempo_min, 1);
  // não se confunde com GET /pedidos/:id
  assert.equal((await api('GET', `/pedidos/${pedidoId}`, { token: ana })).status, 200);
});

test('estatísticas do prestador: avaliações, serviços, ganhos e aceitação', async () => {
  const e = (await api('GET', '/prestadores/me/estatisticas', { token: rui })).json;
  assert.deepEqual(e, {
    avaliacao_media: 4, num_avaliacoes: 1, servicos_concluidos: 1, servicos_hoje: 1,
    recebido_total: 55, recebido_mes: 55, recebido_hoje: 55, taxa_aceitacao: 100,
  });
  // um técnico novo, sem atividade
  const tania = await registar('Tania', 'Prestador', 'Canalização');
  assert.deepEqual((await api('GET', '/prestadores/me/estatisticas', { token: tania })).json, {
    avaliacao_media: null, num_avaliacoes: 0, servicos_concluidos: 0, servicos_hoje: 0,
    recebido_total: 0, recebido_mes: 0, recebido_hoje: 0, taxa_aceitacao: null,
  });
  assert.equal((await api('GET', '/prestadores/me/estatisticas', { token: ana })).status, 403);
});

test('a taxa de aceitação conta recusas e ofertas expiradas', async () => {
  const ofertaModel = require('../src/models/oferta.model');
  const [[t]] = await db.query("SELECT tec_id AS id FROM tecnico t JOIN utilizador u ON u.uti_id = t.tec_uti_id WHERE u.uti_email = 'rui@t.pt'");
  // o pedido da Bia está pendente com o Rui: recusa → 1 aceite em 2 respondidas = 50 %
  const [[p]] = await db.query("SELECT ped_id AS id FROM pedido WHERE ped_estado = 'atribuido' AND ped_tec_id = ?", [t.id]);
  assert.equal(await ofertaModel.libertar(p.id, t.id, 'recusada'), true);
  assert.equal((await api('GET', '/prestadores/me/estatisticas', { token: rui })).json.taxa_aceitacao, 50);
});

// ── Foto de perfil ──────────────────────────────────────────────────────────
const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(64)]);
const ficheirosNoDisco = () => fs.readdirSync(path.join(process.env.UPLOADS_DIR, 'pedidos')).length;
const auth = (t) => ({ headers: { Authorization: `Bearer ${t}` } });

async function enviarPerfil(token, buf, nome = 'eu.jpg') {
  const f = new FormData();
  if (buf) f.append('foto', new Blob([buf]), nome);
  const r = await fetch(`${base}/perfil/foto`, { method: 'PUT', headers: { Authorization: `Bearer ${token}` }, body: f });
  return { status: r.status, json: await r.json().catch(() => null) };
}
const fotosDe = async (email) => (await db.query(
  `SELECT COUNT(*) AS n FROM foto f JOIN utilizador u ON u.uti_id = f.fot_uti_id
    WHERE u.uti_email = ? AND NOT EXISTS (SELECT 1 FROM foto_pedido fp WHERE fp.fop_fot_id = f.fot_id)`, [email]))[0][0].n;

test('foto de perfil: as fotos dos pedidos não contam, e só se aceitam imagens', async () => {
  // A Ana tem 2 fotos de pedido na base, mas ainda não tem foto de perfil
  assert.equal((await api('GET', '/perfil', { token: ana })).json.foto, null);
  assert.equal((await fetch(`${base}/perfil/foto`, auth(ana))).status, 404);

  assert.equal((await enviarPerfil(ana, Buffer.from('isto não é uma imagem, apesar do nome .jpg'))).status, 415);
  assert.equal((await enviarPerfil(ana, null)).status, 400);
  const sem = await fetch(`${base}/perfil/foto`, { method: 'PUT' });
  assert.equal(sem.status, 401);
  assert.equal(await fotosDe('ana@t.pt'), 0);
});

test('foto de perfil: enviar, ver e substituir (fica só a mais recente)', async () => {
  const r1 = await enviarPerfil(ana, JPEG);
  assert.equal(r1.status, 200, JSON.stringify(r1.json));
  assert.match(r1.json.foto, /^\/perfil\/foto\?v=\d+$/);
  const ver = await fetch(base + r1.json.foto, auth(ana));
  assert.equal(ver.status, 200);
  assert.equal(ver.headers.get('content-type'), 'image/jpeg');
  assert.equal((await api('GET', '/perfil', { token: ana })).json.foto, r1.json.foto);
  assert.equal(await fotosDe('ana@t.pt'), 1);
  const [[dono]] = await db.query("SELECT COUNT(*) AS n FROM foto f JOIN utilizador u ON u.uti_id = f.fot_uti_id WHERE u.uti_email = 'ana@t.pt'");
  assert.equal(dono.n, 3);                                  // 2 de pedido + 1 de perfil, todas dela

  const antes = ficheirosNoDisco();
  const r2 = await enviarPerfil(ana, PNG, 'nova.png');
  assert.equal(r2.status, 200);
  assert.notEqual(r2.json.foto, r1.json.foto);              // ?v= diferente: a app não usa a imagem em cache
  assert.equal((await fetch(base + r2.json.foto, auth(ana))).headers.get('content-type'), 'image/png');
  assert.equal(await fotosDe('ana@t.pt'), 1);               // a antiga foi apagada da base...
  assert.equal(ficheirosNoDisco(), antes);                  // ...e do disco (entra 1, sai 1)
  const [[pedidoFotos]] = await db.query('SELECT COUNT(*) AS n FROM foto_pedido');
  assert.equal(pedidoFotos.n, 2);                           // as fotos dos pedidos não foram tocadas
});

test('foto de perfil: o cliente e o prestador veem-se um ao outro, só no pedido em comum', async () => {
  assert.equal((await enviarPerfil(rui, JPEG)).status, 200);

  const vistaAna = (await api('GET', `/pedidos/${pedidoId}`, { token: ana })).json;
  assert.match(vistaAna.prestador_foto, new RegExp(`^/pedidos/${pedidoId}/prestador/foto\\?v=\\d+$`));
  assert.equal((await fetch(base + vistaAna.prestador_foto, auth(ana))).status, 200);

  const vistaRui = (await api('GET', `/pedidos/${pedidoId}`, { token: rui })).json;
  assert.match(vistaRui.cliente_foto, new RegExp(`^/pedidos/${pedidoId}/cliente/foto\\?v=\\d+$`));
  assert.equal((await fetch(base + vistaRui.cliente_foto, auth(rui))).status, 200);
  const hist = (await api('GET', '/prestadores/me/historico', { token: rui })).json;
  assert.ok(hist[0].cliente_foto);

  // quem não participa no pedido não vê nada; e cada um só pede a foto do outro lado
  assert.equal((await fetch(`${base}/pedidos/${pedidoId}/prestador/foto`, auth(bia))).status, 403);
  assert.equal((await fetch(`${base}/pedidos/${pedidoId}/cliente/foto`, auth(ana))).status, 403);
  assert.equal((await fetch(`${base}/pedidos/${pedidoId}/prestador/foto`, auth(rui))).status, 403);
  assert.equal((await fetch(`${base}/pedidos/${pedidoId}/prestador/foto`)).status, 401);
});

test('foto de perfil: remover apaga a foto (base e disco) e deixa as dos pedidos', async () => {
  const antes = ficheirosNoDisco();
  const r = await api('DELETE', '/perfil/foto', { token: ana });
  assert.equal(r.status, 200);
  assert.equal(r.json.foto, null);
  assert.equal(await fotosDe('ana@t.pt'), 0);
  assert.equal(ficheirosNoDisco(), antes - 1);
  assert.equal((await fetch(`${base}/perfil/foto`, auth(ana))).status, 404);
  const [[pedidoFotos]] = await db.query('SELECT COUNT(*) AS n FROM foto_pedido');
  assert.equal(pedidoFotos.n, 2);
  assert.equal((await api('DELETE', '/perfil/foto', { token: ana })).status, 200);   // repetir não dá erro

  // o prestador deixa de ver a foto da Ana
  const vistaRui = (await api('GET', `/pedidos/${pedidoId}`, { token: rui })).json;
  assert.equal(vistaRui.cliente_foto, null);
  assert.equal((await fetch(`${base}/pedidos/${pedidoId}/cliente/foto`, auth(rui))).status, 404);
});
