// src/routes/pedidos.routes.js
const router = require('express').Router();
const auth = require('../middlewares/auth');
const role = require('../middlewares/requireRole');
const controller = require('../controllers/pedidos.controller');
const uploadFoto = require('../middlewares/uploadFoto');

router.use(auth);

router.post('/estimativa', role('cliente'), controller.estimar);
router.get('/chegada', role('cliente'), controller.tempoRestante); // ?distancia_km= (antes de /:id)
router.post('/foto', role('cliente'), uploadFoto, controller.carregarFoto); // multipart, campo "foto"
router.post('/', role('cliente'), controller.criar);
router.get('/', role('cliente'), controller.listarDoCliente);
router.get('/:id', controller.obter); // cliente ou prestador do pedido
router.get('/:id/fotos/:fotoId', controller.foto); // cliente dono ou prestador atribuído
router.get('/:id/prestador/foto', role('cliente'), controller.fotoPrestador); // foto de perfil
router.get('/:id/cliente/foto', role('tecnico'), controller.fotoCliente);
router.patch('/:id/cancelar', role('cliente'), controller.cancelar);
router.post('/:id/chegada', role('cliente'), controller.chegada);
router.post('/:id/pagamento', role('cliente'), controller.pagar);
router.post('/:id/avaliacao', role('cliente'), controller.avaliar);
router.post('/:id/aceitar', role('tecnico'), controller.aceitar);
router.post('/:id/recusar', role('tecnico'), controller.recusar);
router.patch('/:id/estado', role('tecnico'), controller.atualizarEstado);

module.exports = router;