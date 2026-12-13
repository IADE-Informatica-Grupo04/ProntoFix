const router = require('express').Router();
const auth = require('../middlewares/auth');
const asyncHandler = require('../utils/asyncHandler');
const pedidos = require('../services/pedidos.service');

// Cliente: pagamentos que fez. Prestador: pagamentos que recebeu. Inclui o total.
router.get('/', auth, asyncHandler(async (req, res) => {
  if (!['cliente', 'tecnico'].includes(req.user.role)) return res.status(403).json({ erro: 'Sem permissão' });
  res.json(await pedidos.pagamentos(req.user));
}));

module.exports = router;
