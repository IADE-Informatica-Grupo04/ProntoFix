const router = require('express').Router();
const auth = require('../middlewares/auth');
const asyncHandler = require('../utils/asyncHandler');
const perfil = require('../services/perfil.service');

router.use(auth);

router.get('/', asyncHandler(async (req, res) => res.json(await perfil.obter(req.user))));
router.patch('/', asyncHandler(async (req, res) => res.json(await perfil.atualizar(req.user, req.body || {}))));
router.post('/palavra-passe', asyncHandler(async (req, res) =>
  res.json(await perfil.alterarPalavraPasse(req.user, req.body || {}))));

module.exports = router;
