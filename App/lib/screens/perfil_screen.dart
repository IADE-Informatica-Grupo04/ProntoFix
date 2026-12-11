import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_routes.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_avatar.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_card.dart';
import '../widgets/pf_chip.dart';
import '../widgets/pf_feedback.dart';
import '../widgets/pf_top_bar.dart';

/// Perfil: dados da conta, pagamentos/recebimentos, ajuda e terminar sessão.
class PerfilScreen extends StatefulWidget {
  final bool prestador;

  const PerfilScreen({super.key, required this.prestador});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  bool _aEnviarFoto = false;

  /// Limite do servidor: 5 MB (o image_picker já reduz a imagem).
  static const int _tamanhoMaxFoto = 5 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _atualizar();
  }

  /// GET /perfil — traz telefone, morada e especialidade.
  Future<void> _atualizar() async {
    try {
      await Api.perfil();
      if (mounted) setState(() {});
    } on ApiException {
      // fica com o que já se sabe da sessão
    }
  }

  /// Escolher a origem da foto (ou removê-la).
  Future<void> _mudarFoto() async {
    final bool temFoto = (Api.utilizador?.foto ?? '').isNotEmpty;
    final String? escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: PFColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(PFIcons.camara, color: PFColors.primaryPressed),
              title: Text('Tirar foto', style: PFText.corpoForte),
              onTap: () => Navigator.of(ctx).pop('camara'),
            ),
            ListTile(
              leading: const Icon(PFIcons.imagem, color: PFColors.primaryPressed),
              title: Text('Escolher da galeria', style: PFText.corpoForte),
              onTap: () => Navigator.of(ctx).pop('galeria'),
            ),
            if (temFoto)
              ListTile(
                leading: const Icon(PFIcons.lixo, color: PFColors.error),
                title: Text('Remover foto',
                    style: PFText.corpoForte.copyWith(color: PFColors.error)),
                onTap: () => Navigator.of(ctx).pop('remover'),
              ),
          ],
        ),
      ),
    );
    if (escolha == null || !mounted) return;
    if (escolha == 'remover') {
      await _removerFoto();
    } else {
      await _escolherFoto(
          escolha == 'camara' ? ImageSource.camera : ImageSource.gallery);
    }
  }

  Future<void> _escolherFoto(ImageSource origem) async {
    try {
      final XFile? ficheiro = await ImagePicker().pickImage(
        source: origem,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
      if (ficheiro == null || !mounted) return; // cancelou
      final Uint8List bytes = await ficheiro.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _tamanhoMaxFoto) {
        PFFeedback.mostrar(context, PFTipoFeedback.erro,
            'A foto é demasiado grande (máximo 5 MB).');
        return;
      }
      setState(() => _aEnviarFoto = true);
      await Api.definirFotoPerfil(
          bytes, ficheiro.name.isEmpty ? 'perfil.jpg' : ficheiro.name);
      if (!mounted) return;
      setState(() => _aEnviarFoto = false);
      PFFeedback.mostrar(
          context, PFTipoFeedback.sucesso, 'Foto de perfil atualizada.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aEnviarFoto = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    } catch (_) {
      // Permissão recusada, sem câmara, etc.
      if (!mounted) return;
      PFFeedback.mostrar(
        context,
        PFTipoFeedback.erro,
        origem == ImageSource.camera
            ? 'Não foi possível abrir a câmara. Verifique as permissões.'
            : 'Não foi possível abrir a galeria. Verifique as permissões.',
      );
    }
  }

  Future<void> _removerFoto() async {
    final bool ok = await PFDialogo.confirmar(
      context,
      icone: PFIcons.lixo,
      titulo: 'Remover a foto de perfil?',
      texto: 'A foto é apagada do servidor.',
      textoSeguro: 'Manter',
      textoAcao: 'Remover',
      destrutivo: true,
    );
    if (!ok || !mounted) return;
    setState(() => _aEnviarFoto = true);
    try {
      await Api.removerFotoPerfil();
      if (!mounted) return;
      setState(() => _aEnviarFoto = false);
      PFFeedback.mostrar(context, PFTipoFeedback.sucesso, 'Foto removida.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _aEnviarFoto = false);
      PFFeedback.mostrar(context, PFTipoFeedback.erro, e.mensagem);
    }
  }

  /// Avatar com um pequeno ícone de câmara: toque para mudar a foto.
  Widget _avatar(String nome, String? foto) {
    return Semantics(
      button: true,
      label: 'Alterar foto de perfil',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _aEnviarFoto ? null : _mudarFoto,
        child: SizedBox(
          width: 72,
          height: 72,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PFAvatar(foto: foto, nome: nome, raio: 36),
              if (_aEnviarFoto)
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 3, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: PFColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: PFColors.surface, width: 2),
                  ),
                  child: const Icon(PFIcons.camara,
                      size: 14, color: PFColors.surface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrir(String rota) async {
    await Navigator.of(context).pushNamed(rota);
    if (mounted) setState(() {});
  }

  Future<void> _terminarSessao() async {
    final bool sair = await PFDialogo.confirmar(
      context,
      icone: PFIcons.sair,
      titulo: 'Terminar sessão?',
      texto: 'Vai voltar ao ecrã inicial.',
      textoSeguro: 'Ficar',
      textoAcao: 'Terminar sessão',
      destrutivo: true,
    );
    if (sair && mounted) {
      Api.terminarSessao(); // apaga o token da sessão
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.splash, (rota) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = Api.utilizador;
    final String nome = u?.nome ?? '—';
    final String email = u?.email ?? '';
    final String? telefone =
        (u?.telefone ?? '').isEmpty ? null : u!.telefone;
    final String? especialidade = u?.especialidade;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const PFTopBar(titulo: 'Perfil'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  PFSpacing.margem,
                  PFSpacing.s,
                  PFSpacing.margem,
                  PFSpacing.l,
                ),
                children: [
                  PFCard(
                    child: Row(
                      children: [
                        _avatar(nome, u?.foto),
                        const SizedBox(width: PFSpacing.l),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(nome, style: PFText.h3),
                              const SizedBox(height: 2),
                              Text(email, style: PFText.secundario),
                              if (telefone != null)
                                Text(telefone, style: PFText.secundario),
                              const SizedBox(height: PFSpacing.s),
                              PFTag(
                                texto: widget.prestador
                                    ? (especialidade == null
                                        ? 'Prestador'
                                        : 'Prestador · $especialidade')
                                    : 'Cliente',
                                tipo: widget.prestador
                                    ? PFTagTipo.sucesso
                                    : PFTagTipo.info,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PFSpacing.l),
                  PFCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _Linha(
                          icone: PFIcons.utilizador,
                          texto: 'Dados pessoais',
                          onTap: () => _abrir(AppRoutes.dadosPessoais),
                        ),
                        const _Divisor(),
                        _Linha(
                          icone: PFIcons.cartao,
                          texto:
                              widget.prestador ? 'Recebimentos' : 'Pagamentos',
                          onTap: () => _abrir(AppRoutes.pagamentos),
                        ),
                        const _Divisor(),
                        _Linha(
                          icone: PFIcons.ajuda,
                          texto: 'Ajuda',
                          onTap: () => _abrir(AppRoutes.ajuda),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PFSpacing.xxl),
                  PFButton(
                    texto: 'Terminar sessão',
                    icone: PFIcons.sair,
                    variante: PFVariante.contornoDestrutivo,
                    onPressed: _terminarSessao,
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

class _Divisor extends StatelessWidget {
  const _Divisor();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: PFColors.border);
  }
}

class _Linha extends StatelessWidget {
  final IconData icone;
  final String texto;
  final VoidCallback onTap;

  const _Linha({
    required this.icone,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PFSpacing.l),
          child: Row(
            children: [
              Icon(icone, size: 24, color: PFColors.primaryPressed),
              const SizedBox(width: PFSpacing.l),
              Expanded(child: Text(texto, style: PFText.corpoForte)),
              const Icon(PFIcons.direita, size: 20, color: PFColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
