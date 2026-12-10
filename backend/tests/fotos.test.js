// Rotas das fotos dos pedidos, sem base de dados (o modelo é substituído por um falso em memória).
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('os');
const fs = require('fs');
const path = require('path');

process.env.UPLOADS_DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'pf-uploads-'));

const pedidos = {};   // id → pedido (com foto_ids)
const ficheiros = {}; // fotoId → nome do ficheiro (tabela foto)
const modelPath = require.resolve('../src/models/pedido.model');
require.cache[modelPath] = { id: modelPath, filename: modelPath, loaded: true, exports: {
  obter: async (id) => pedidos[id] || null,
  fotoDoPedido: async (pid, fid) => (pedidos[pid]?.foto_ids.includes(fid) ? ficheiros[fid] : null),
  listarDoPrestador: async (tecnicoId) => Object.values(pedidos).filter((p) => p.tecnico_id === tecnicoId),
}};

const jwt = require('jsonwebtoken');
const { jwtSecret } = require('../src/config/env');
const app = require('../src/app');

const token = (role, perfilId) => jwt.sign({ id: 1, role, perfilId }, jwtSecret);
const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64)]);

let base, server;
test.before(() => new Promise((ok) => { server = app.listen(0, () => { base = `http://127.0.0.1:${server.address().port}`; ok(); }); }));
test.after(() => server.close());

function formData(buf, nome = 'x.jpg') {
  const f = new FormData();
  f.append('foto', new Blob([buf]), nome);
  return f;
}
const enviar = (buf, tk = token('cliente', 7), nome) =>
  fetch(`${base}/pedidos/foto`, { method: 'POST', headers: { Authorization: `Bearer ${tk}` }, body: formData(buf, nome) });
const get = (url, tk) => fetch(`${base}${url}`, { headers: { Authorization: `Bearer ${tk}` } });

test('aceita JPEG e devolve uma ref', async () => {
  const r = await enviar(JPEG);
  assert.equal(r.status, 201);
  const { ref } = await r.json();
  assert.match(ref, /^[0-9a-f-]{36}\.jpg$/);
  assert.ok(fs.existsSync(path.join(process.env.UPLOADS_DIR, 'pedidos', ref)));
});

test('rejeita ficheiro que não é imagem, mesmo com nome .jpg', async () => {
  const r = await enviar(Buffer.from('<?php echo 1; ?> isto não é uma imagem'), token('cliente', 7), 'x.jpg');
  assert.equal(r.status, 415);
});

test('rejeita fotos acima de 5 MB', async () => {
  const r = await enviar(Buffer.concat([JPEG, Buffer.alloc(5 * 1024 * 1024)]));
  assert.equal(r.status, 413);
});

test('rejeita pedido sem ficheiro e prestadores', async () => {
  const sem = await fetch(`${base}/pedidos/foto`, { method: 'POST', headers: { Authorization: `Bearer ${token('cliente', 7)}` } });
  assert.equal(sem.status, 400);
  assert.equal((await enviar(JPEG, token('tecnico', 3))).status, 403);
  assert.equal((await fetch(`${base}/pedidos/foto`, { method: 'POST' })).status, 401);
});

test('GET /pedidos/:id/fotos/:fotoId: só o cliente dono e o prestador atribuído, e só fotos desse pedido', async () => {
  const { ref } = await (await enviar(JPEG)).json();
  ficheiros[55] = ref;
  pedidos[10] = { id: 10, cliente_id: 7, tecnico_id: 3, foto_ids: [55], estado: 'atribuido' };
  pedidos[11] = { id: 11, cliente_id: 7, tecnico_id: 3, foto_ids: [], estado: 'atribuido' };

  const dono = await get('/pedidos/10/fotos/55', token('cliente', 7));
  assert.equal(dono.status, 200);
  assert.equal(dono.headers.get('content-type'), 'image/jpeg');
  assert.equal((await get('/pedidos/10/fotos/55', token('tecnico', 3))).status, 200);
  assert.equal((await get('/pedidos/10/fotos/55', token('cliente', 8))).status, 403);   // outro cliente
  assert.equal((await get('/pedidos/10/fotos/55', token('tecnico', 4))).status, 403);   // outro prestador
  assert.equal((await get('/pedidos/11/fotos/55', token('cliente', 7))).status, 404);   // foto de OUTRO pedido
  assert.equal((await get('/pedidos/10/fotos/abc', token('cliente', 7))).status, 404);  // id inválido
});

test('nome de ficheiro adulterado na base não sai da pasta', async () => {
  ficheiros[56] = '../../../etc/passwd';
  pedidos[12] = { id: 12, cliente_id: 7, tecnico_id: null, foto_ids: [56], estado: 'criado' };
  assert.equal((await get('/pedidos/12/fotos/56', token('cliente', 7))).status, 404);
});

test('a lista do prestador expõe as rotas das fotos, nunca os ficheiros', async () => {
  pedidos[20] = { id: 20, cliente_id: 7, tecnico_id: 9, foto_ids: [61, 62], estado: 'atribuido', codigo_qr: 'x', pago: 0 };
  const lista = await (await get('/prestadores/me/pedidos', token('tecnico', 9))).json();
  assert.deepEqual(lista[0].fotos, ['/pedidos/20/fotos/61', '/pedidos/20/fotos/62']);
  assert.equal(lista[0].pago, false);
  assert.equal(lista[0].foto_ids, undefined);
});
