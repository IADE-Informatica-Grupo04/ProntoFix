const path = require('path');
require('dotenv').config();

const required = ['DB_HOST', 'DB_USER', 'DB_NAME', 'JWT_SECRET'];
const missing = required.filter((k) => !process.env[k]);
if (missing.length) {
  throw new Error(`Missing variables in .env: ${missing.join(', ')}`);
}

module.exports = {
  port: Number(process.env.PORT) || 3000,
  jwtSecret: process.env.JWT_SECRET,
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '1d',
  // Pasta das fotos enviadas (por omissão backend/uploads)
  // Atribuição de técnicos
  ofertaSegundos: Number(process.env.OFERTA_TIMEOUT_S) || 60,        // tempo para o técnico aceitar
  procuraMaxMin: Number(process.env.PROCURA_MAX_MIN ?? 15),          // 0 = procurar sem limite
  atribuicaoIntervaloS: Number(process.env.ATRIBUICAO_INTERVALO_S) || 5,
  maxFotosPedido: Number(process.env.MAX_FOTOS_PEDIDO) || 5,   // fotos por pedido
  uploadsDir: process.env.UPLOADS_DIR || path.join(__dirname, '..', '..', 'uploads'),
  db: {
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT) || 3306,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_NAME,
  },
};