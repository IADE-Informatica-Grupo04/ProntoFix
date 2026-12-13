const bcrypt = require('bcrypt');
const utilizadorModel = require('../models/utilizador.model');
const AppError = require('../utils/AppError');
const fotos = require('./fotos.service');

// foto = rota autenticada da foto de perfil (?v= muda quando a foto muda), ou null
exports.obter = async (user) => {
  const { foto_id, ...perfil } = (await utilizadorModel.perfil(user.id)) || {};
  if (!perfil.id) throw new AppError('Utilizador não encontrado', 404);
  return { ...perfil, foto: foto_id ? `/perfil/foto?v=${foto_id}` : null };
};

// Foto de perfil: fica só a mais recente (as anteriores são apagadas, base de dados e disco)
exports.definirFoto = async (user, ficheiro) => {
  const ref = await fotos.guardar(ficheiro);
  try {
    const antigas = await utilizadorModel.definirFotoPerfil(user.id, ref);
    await Promise.all(antigas.map(fotos.apagar));
  } catch (err) {
    await fotos.apagar(ref);
    throw err;
  }
  return exports.obter(user);
};

// Remove a foto de perfil por completo (RGPD: direito ao apagamento)
exports.removerFoto = async (user) => {
  const antigas = await utilizadorModel.removerFotosPerfil(user.id);
  await Promise.all(antigas.map(fotos.apagar));
  return exports.obter(user);
};

exports.caminhoFoto = async (user) => {
  const foto = await utilizadorModel.fotoPerfil(user.id);
  const ficheiro = foto && (await fotos.caminho(foto.url));
  if (!ficheiro) throw new AppError('Sem foto de perfil', 404);
  return ficheiro;
};

// Nome, telefone (opcional) e, só para clientes, a morada habitual (opcional)
exports.atualizar = async (user, d) => {
  const nome = String(d.nome ?? '').trim();
  if (!nome || nome.length > 120) throw new AppError('Indique o nome (até 120 caracteres)', 400);

  const tel = String(d.telefone ?? '').trim();
  if (tel && !/^\+?[0-9 ]{6,19}$/.test(tel)) throw new AppError('Telefone inválido', 400);

  let morada;                                   // undefined = não mexer
  if (user.role === 'cliente' && d.morada !== undefined) {
    morada = String(d.morada ?? '').trim();
    if (morada.length > 255) throw new AppError('A morada é demasiado longa (máximo 255 caracteres)', 400);
    morada = morada || null;
  }

  await utilizadorModel.atualizarPerfil(user.id, { nome, telefone: tel || null, morada });
  return exports.obter(user);
};

// Atenção: erros desta rota nunca usam 401, porque a app interpreta 401 como "sessão expirada".
exports.alterarPalavraPasse = async (user, { atual, nova }) => {
  if (!atual || !nova) throw new AppError('Indique a palavra-passe atual e a nova', 400);
  if (String(nova).length < 6) throw new AppError('A nova palavra-passe deve ter pelo menos 6 caracteres', 400);
  if (atual === nova) throw new AppError('A nova palavra-passe tem de ser diferente da atual', 400);

  const hash = await utilizadorModel.hashDaPalavraPasse(user.id);
  if (!hash || !(await bcrypt.compare(String(atual), hash)))
    throw new AppError('A palavra-passe atual está errada', 400);

  await utilizadorModel.definirPalavraPasse(user.id, await bcrypt.hash(String(nova), 10));
  return { mensagem: 'Palavra-passe alterada' };
};
