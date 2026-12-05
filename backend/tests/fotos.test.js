const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('os');
const fs = require('fs');
const path = require('path');

process.env.UPLOADS_DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'pf-uploads-'));

// Pedido em memória: não precisa de MySQL
const pedidos = {};
const modelPath = require.resolve('../src/models/pedido.model');
require.cache[modelPath] = { id: modelPath, filename: modelPath, loaded: true, exports: {
  obter: async (id) => pedidos[id] || null,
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

test('aceita JPEG e devolve um foto_id', async () => {
  const r = await enviar(JPEG);
  assert.equal(r.status, 201);
  const { foto_id } = await r.json();
  assert.match(foto_id, /^[0-9a-f-]{36}\.jpg$/);
  assert.ok(fs.existsSync(path.join(process.env.UPLOADS_DIR, 'pedidos', foto_id)));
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

test('GET /pedidos/:id/foto: só o cliente dono e o prestador atribuído', async () => {
  const { foto_id } = await (await enviar(JPEG)).json();
  pedidos[10] = { id: 10, cliente_id: 7, tecnico_id: 3, foto_url: foto_id, estado: 'atribuido' };
  pedidos[11] = { id: 11, cliente_id: 7, tecnico_id: 3, foto_url: null, estado: 'atribuido' };
  const get = (id, tk) => fetch(`${base}/pedidos/${id}/foto`, { headers: { Authorization: `Bearer ${tk}` } });

  const dono = await get(10, token('cliente', 7));
  assert.equal(dono.status, 200);
  assert.equal(dono.headers.get('content-type'), 'image/jpeg');
  assert.equal((await get(10, token('tecnico', 3))).status, 200);
  assert.equal((await get(10, token('cliente', 8))).status, 403);   // outro cliente
  assert.equal((await get(10, token('tecnico', 4))).status, 403);   // outro prestador
  assert.equal((await get(11, token('cliente', 7))).status, 404);   // sem foto
});

test('nome de ficheiro adulterado não sai da pasta', async () => {
  pedidos[12] = { id: 12, cliente_id: 7, tecnico_id: null, foto_url: '../../../etc/passwd', estado: 'criado' };
  const r = await fetch(`${base}/pedidos/12/foto`, { headers: { Authorization: `Bearer ${token('cliente', 7)}` } });
  assert.equal(r.status, 404);
});
