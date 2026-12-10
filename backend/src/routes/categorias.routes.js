const router = require('express').Router();
const asyncHandler = require('../utils/asyncHandler');
const categoriaModel = require('../models/categoria.model');

// Pública: o registo do prestador precisa de escolher a especialidade antes de ter sessão.
router.get('/', asyncHandler(async (req, res) => res.json(await categoriaModel.listar())));

module.exports = router;