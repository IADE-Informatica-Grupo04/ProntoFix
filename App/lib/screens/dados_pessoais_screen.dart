import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/contactos.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_text_field.dart';
import '../widgets/pf_titulo_seccao.dart';
import '../widgets/pf_top_bar.dart';

/// Dados da conta (nome, telefone e, nos clientes, a morada habitual) e
/// alteração da palavra-passe. GET/PATCH /perfil e POST /perfil/palavra-passe.
class DadosPessoaisScreen extends StatefulWidget {
  const DadosPessoaisScreen({super.key});

  @override
  State<DadosPessoaisScreen> createState() => _DadosPessoaisScreenState();
}

class _DadosPessoaisScreenState extends State<DadosPessoaisScreen> {
  final TextEditingController _nome = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _telefone = TextEditingController();
  final TextEditingController _morada = TextEditingController();
  final TextEditingController _atual = TextEditingController();
  final TextEditingController _nova = TextEditingController();
  final TextEditingController _confirmar = TextEditingController();

  bool _aCarregar = true;
  bool _aGuardar = false;
  bool _aAlterar = false;
  bool _tentouGuardar = false;

  /// Valores carregados do servidor, para saber se algo mudou.
  String _nomeOriginal = '';
  String _telefoneOriginal = '';
  String _moradaOriginal = '';

  bool get _prestador => Api.utilizador?.prestador ?? false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    for (final c in [_nome, _email, _telefone, _morada, _atual, _nova, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final u = await Api.perfil();
      if (!mounted) return;
      setState(() {
        _nome.text = _nomeOriginal = u.nome;
        _email.text = u.email;
        _telefone.text = _telefoneOriginal = u.telefone ?? '';
        _morada.text = _moradaOriginal = u.morada ?? '';
        _aCarregar = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aCarregar = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  String? get _erroNome =>
      _tentouGuardar && _nome.text.trim().isEmpty ? 'Indique o seu nome.' : null;

  String? get _erroTelefone => _tentouGuardar && !telefoneValido(_telefone.text)
      ? 'Use só números, espaços e um + inicial (6 a 19 dígitos).'
      : null;

  bool get _alterado =>
      _nome.text.trim() != _nomeOriginal ||
      _telefone.text.trim() != _telefoneOriginal ||
      (!_prestador && _morada.text.trim() != _moradaOriginal);

  Future<void> _guardar() async {
    setState(() => _tentouGuardar = true);
    if (_nome.text.trim().isEmpty || !telefoneValido(_telefone.text)) return;
    setState(() => _aGuardar = true);
    try {
      final u = await Api.atualizarPerfil(
        nome: _nome.text.trim(),
        telefone: _telefone.text.trim(),
        morada: _prestador ? null : _morada.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _nome.text = _nomeOriginal = u.nome;
        _telefone.text = _telefoneOriginal = u.telefone ?? '';
        _morada.text = _moradaOriginal = u.morada ?? '';
        _aGuardar = false;
        _tentouGuardar = false;
      });
      PFFeedback.mostrar(context, PFTipoFeedback.sucesso, 'Dados guardados.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aGuardar = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  bool get _podeAlterarPasse =>
      _atual.text.isNotEmpty &&
      _nova.text.length >= 6 &&
      _nova.text == _confirmar.text;

  String? get _erroConfirmar =>
      _confirmar.text.isNotEmpty && _nova.text != _confirmar.text
          ? 'As palavras-passe não coincidem.'
          : null;

  Future<void> _alterarPasse() async {
    setState(() => _aAlterar = true);
    try {
      await Api.alterarPalavraPasse(_atual.text, _nova.text);
      if (!mounted) return;
      setState(() {
        _aAlterar = false;
        _atual.clear();
        _nova.clear();
        _confirmar.clear();
      });
      PFFeedback.mostrar(context, PFTipoFeedback.sucesso, 'Palavra-passe alterada.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aAlterar = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: 'Dados pessoais',
              onVoltar: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _aCarregar
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        PFSpacing.margem,
                        PFSpacing.s,
                        PFSpacing.margem,
                        PFSpacing.xl,
                      ),
                      children: [
                        PFTextField(
                          etiqueta: 'Nome',
                          dica: 'O seu nome',
                          controlador: _nome,
                          iconePrefixo: PFIcons.utilizador,
                          erro: _erroNome,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: PFSpacing.l),
                        PFTextField(
                          etiqueta: 'Email',
                          dica: '',
                          controlador: _email,
                          iconePrefixo: PFIcons.mail,
                          ativo: false,
                          ajuda: 'O email não pode ser alterado.',
                        ),
                        const SizedBox(height: PFSpacing.l),
                        PFTextField(
                          etiqueta: 'Telemóvel',
                          dica: '912 345 678',
                          controlador: _telefone,
                          iconePrefixo: PFIcons.telemovel,
                          opcional: true,
                          teclado: TextInputType.phone,
                          erro: _erroTelefone,
                          ajuda: _prestador
                              ? 'Os clientes veem-no quando a caminho.'
                              : 'O prestador vê-o quando está a caminho.',
                          onChanged: (_) => setState(() {}),
                        ),
                        if (!_prestador) ...[
                          const SizedBox(height: PFSpacing.l),
                          PFTextField(
                            etiqueta: 'Morada habitual',
                            dica: 'Rua, número e localidade',
                            controlador: _morada,
                            iconePrefixo: PFIcons.localizacao,
                            opcional: true,
                            linhas: 2,
                            ajuda: 'Vem preenchida nos novos pedidos.',
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                        const SizedBox(height: PFSpacing.xl),
                        PFButton(
                          texto: 'Guardar alterações',
                          carregando: _aGuardar,
                          onPressed: _alterado && !_aGuardar ? _guardar : null,
                        ),
                        const PFTituloSeccao('Alterar palavra-passe'),
                        PFTextField(
                          etiqueta: 'Palavra-passe atual',
                          dica: '',
                          controlador: _atual,
                          iconePrefixo: PFIcons.cadeado,
                          ocultar: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: PFSpacing.l),
                        PFTextField(
                          etiqueta: 'Nova palavra-passe',
                          dica: 'Pelo menos 6 caracteres',
                          controlador: _nova,
                          iconePrefixo: PFIcons.cadeado,
                          ocultar: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: PFSpacing.l),
                        PFTextField(
                          etiqueta: 'Repetir a nova palavra-passe',
                          dica: '',
                          controlador: _confirmar,
                          iconePrefixo: PFIcons.cadeado,
                          ocultar: true,
                          erro: _erroConfirmar,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: PFSpacing.xl),
                        PFButton(
                          texto: 'Alterar palavra-passe',
                          variante: PFVariante.contorno,
                          carregando: _aAlterar,
                          onPressed:
                              _podeAlterarPasse && !_aAlterar ? _alterarPasse : null,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
