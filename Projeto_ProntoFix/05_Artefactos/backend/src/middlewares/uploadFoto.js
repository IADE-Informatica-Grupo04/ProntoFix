// Recebe UMA foto no campo "foto" (multipart/form-data), em memória, até 5 MB.
// O tipo real do ficheiro é validado depois, em services/fotos.service.js.
const multer = require('multer');
const AppError = require('../utils/AppError');

const TAMANHO_MAX = 5 * 1024 * 1024;

const receber = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: TAMANHO_MAX, files: 1, fields: 0 },
}).single('foto');

module.exports = (req, res, next) =>
  receber(req, res, (err) => {
    if (!err) return next();
    if (err instanceof multer.MulterError) {
      if (err.code === 'LIMIT_FILE_SIZE') return next(new AppError('A foto excede o máximo de 5 MB', 413));
      return next(new AppError('Envie uma única foto no campo "foto"', 400));
    }
    next(err);
  });
