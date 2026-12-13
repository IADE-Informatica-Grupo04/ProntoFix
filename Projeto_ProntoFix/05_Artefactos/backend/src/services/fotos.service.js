// Guarda e localiza as fotos dos pedidos (ficheiros em <uploadsDir>/pedidos).
const fs = require('fs/promises');
const path = require('path');
const crypto = require('crypto');
const { uploadsDir } = require('../config/env');
const AppError = require('../utils/AppError');

const PASTA = path.join(uploadsDir, 'pedidos');
const NOME_VALIDO = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$/;

// Não confiamos no Content-Type nem no nome enviados: lemos os primeiros bytes.
function detetarExtensao(b) {
  if (b.length < 12) return null;
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'jpg';
  if (b.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'png';
  if (b.toString('ascii', 0, 4) === 'RIFF' && b.toString('ascii', 8, 12) === 'WEBP') return 'webp';
  return null;
}

// Devolve o identificador da foto (nome do ficheiro, gerado pelo servidor).
exports.guardar = async (ficheiro) => {
  if (!ficheiro) throw new AppError('Foto em falta (campo "foto")', 400);
  const ext = detetarExtensao(ficheiro.buffer);
  if (!ext) throw new AppError('Formato inválido: use JPEG, PNG ou WebP', 415);
  await fs.mkdir(PASTA, { recursive: true });
  const nome = `${crypto.randomUUID()}.${ext}`;
  await fs.writeFile(path.join(PASTA, nome), ficheiro.buffer, { flag: 'wx' });
  return nome;
};

// Apaga o ficheiro de uma foto (ignora se já não existir).
exports.apagar = async (nome) => {
  if (typeof nome !== 'string' || !NOME_VALIDO.test(nome)) return;
  try { await fs.unlink(path.join(PASTA, nome)); } catch { /* já não existe */ }
};

// Caminho absoluto, ou null se o identificador for inválido ou o ficheiro não existir.
// A regex impede qualquer "../" ou nome inventado (path traversal).
exports.caminho = async (nome) => {
  if (typeof nome !== 'string' || !NOME_VALIDO.test(nome)) return null;
  const ficheiro = path.join(PASTA, nome);
  try { await fs.access(ficheiro); return ficheiro; } catch { return null; }
};
