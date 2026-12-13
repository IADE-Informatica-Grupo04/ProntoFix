module.exports = (res, ficheiro) => {
  res.set('Cross-Origin-Resource-Policy', 'cross-origin');   // helmet bloqueia por omissão (Flutter web)
  res.set('Cache-Control', 'private, max-age=86400');        // o ?v=<id> do URL muda quando a foto muda
  return new Promise((resolve, reject) =>
    res.sendFile(ficheiro, (err) => (err && !res.headersSent ? reject(err) : resolve())));
};
