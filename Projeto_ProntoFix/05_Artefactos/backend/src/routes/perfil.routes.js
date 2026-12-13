const router = require('express').Router();
const auth = require('../middlewares/auth');
const asyncHandler = require('../utils/asyncHandler');
const perfil = require('../services/perfil.service');
const uploadFoto = require('../middlewares/uploadFoto');
const enviarFicheiro = require('../utils/enviarFicheiro');

router.use(auth);

router.get('/', asyncHandler(async (req, res) => res.json(await perfil.obter(req.user))));
router.patch('/', asyncHandler(async (req, res) => res.json(await perfil.atualizar(req.user, req.body || {}))));
router.get('/foto', asyncHandler(async (req, res) => enviarFicheiro(res, await perfil.caminhoFoto(req.user))));
router.put('/foto', uploadFoto, asyncHandler(async (req, res) => res.json(await perfil.definirFoto(req.user, req.file))));
router.delete('/foto', asyncHandler(async (req, res) => res.json(await perfil.removerFoto(req.user))));
router.post('/palavra-passe', asyncHandler(async (req, res) =>
  res.json(await perfil.alterarPalavraPasse(req.user, req.body || {}))));

module.exports = router;
