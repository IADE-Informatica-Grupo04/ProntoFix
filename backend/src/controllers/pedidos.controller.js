// Controlador dos Pedidos
const asyncHandler = require('../utils/asyncHandler');
const service = require('../services/pedidos.service');

exports.estimar = asyncHandler(async (req, res) => res.json(await service.estimar(req.body)));

exports.criar = asyncHandler(async (req, res) => res.status(201).json(await service.criar(req.user, req.body)));

exports.carregarFoto = asyncHandler(async (req, res) => res.status(201).json(await service.carregarFoto(req.file)));

exports.foto = asyncHandler(async (req, res) => {
  const ficheiro = await service.caminhoFoto(req.user, +req.params.id, +req.params.fotoId);
  res.set('Cross-Origin-Resource-Policy', 'cross-origin');   // helmet bloqueia por omissão (Flutter web)
  res.set('Cache-Control', 'private, max-age=86400');
  await new Promise((resolve, reject) => res.sendFile(ficheiro, (err) => (err && !res.headersSent ? reject(err) : resolve())));
});

exports.pagar = asyncHandler(async (req, res) => res.status(201).json(await service.pagar(req.user, +req.params.id, req.body)));

exports.recusar = asyncHandler(async (req, res) => res.json(await service.recusar(req.user, +req.params.id)));

exports.listarDoCliente  = asyncHandler(async (req, res) => res.json(await service.listarDoCliente(req.user)));

exports.obter = asyncHandler(async (req, res) => res.json(await service.obter(req.user, +req.params.id)));

exports.aceitar = asyncHandler(async (req, res) => res.json(await service.aceitar(req.user, +req.params.id)));

exports.cancelar = asyncHandler(async (req, res) => res.json(await service.cancelar(req.user, +req.params.id)));

exports.chegada = asyncHandler(async (req, res) => res.json(await service.chegada(req.user, +req.params.id, req.body)));

exports.atualizarEstado = asyncHandler(async (req, res) => res.json(await service.atualizarEstado(req.user, +req.params.id, req.body)));

exports.avaliar = asyncHandler(async (req, res) => res.status(201).json(await service.avaliar(req.user, +req.params.id, req.body)));