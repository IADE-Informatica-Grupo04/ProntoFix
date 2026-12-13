import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';
import '../widgets/pf_button.dart';
import '../widgets/pf_top_bar.dart';

/// O que o ecrã de leitura devolve ao fechar.
class ResultadoQr {
  /// Código lido da câmara (null se o utilizador pediu para o escrever).
  final String? codigo;

  /// true se o utilizador quer introduzir o código à mão.
  final bool manual;

  const ResultadoQr.lido(this.codigo) : manual = false;
  const ResultadoQr.manual()
      : codigo = null,
        manual = true;
}

final RegExp _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Interpreta o texto de um QR Code. Aceita:
///   1. só o código do pedido (UUID), que é o que a API compara;
///   2. prontofix://chegada?pedido=7&codigo=<uuid> (confirma também o pedido).
/// Devolve o código, ou uma mensagem de erro pronta a mostrar.
/// Se o QR do prestador tiver outro formato, é só aqui que é preciso mexer.
({String? codigo, String? erro}) interpretarQr(String? texto, int pedidoId) {
  final String? t = texto?.trim();
  if (t == null || t.isEmpty) {
    return (codigo: null, erro: 'Não foi possível ler o QR Code.');
  }
  if (_uuid.hasMatch(t)) return (codigo: t, erro: null);

  final Uri? uri = Uri.tryParse(t);
  if (uri != null && uri.scheme == 'prontofix' && uri.host == 'chegada') {
    final int? pedido = int.tryParse(uri.queryParameters['pedido'] ?? '');
    final String? codigo = uri.queryParameters['codigo'];
    if (codigo == null || !_uuid.hasMatch(codigo)) {
      return (codigo: null, erro: 'QR Code inválido.');
    }
    if (pedido != null && pedido != pedidoId) {
      return (codigo: null, erro: 'Este QR Code é de outro pedido.');
    }
    return (codigo: codigo, erro: null);
  }
  return (codigo: null, erro: 'Este QR Code não é do ProntoFix.');
}

/// Lê o QR Code que o prestador mostra no ecrã (RF07).
/// Fecha com um [ResultadoQr]; quem o abriu chama POST /pedidos/:id/chegada.
class LerQrScreen extends StatefulWidget {
  /// Pedido que está a ser acompanhado (para recusar QR de outros pedidos).
  final int pedidoId;

  const LerQrScreen({super.key, required this.pedidoId});

  @override
  State<LerQrScreen> createState() => _LerQrScreenState();
}

class _LerQrScreenState extends State<LerQrScreen> {
  final MobileScannerController _camara = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  String? _erro;
  bool _terminado = false; // evita fechar duas vezes se vierem dois QR seguidos

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  void _aoDetetar(BarcodeCapture captura) {
    if (_terminado) return;
    for (final Barcode b in captura.barcodes) {
      final ({String? codigo, String? erro}) r =
          interpretarQr(b.rawValue, widget.pedidoId);
      if (r.codigo != null) {
        _terminado = true;
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(ResultadoQr.lido(r.codigo));
        return;
      }
      setState(() => _erro = r.erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PFTopBar(
              titulo: 'Confirmar chegada',
              subtitulo: 'Leia o QR Code do prestador',
              onVoltar: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(controller: _camara, onDetect: _aoDetetar),
                  // Moldura de pontaria
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  // Lanterna, para escadas e entradas escuras
                  Positioned(
                    top: 12,
                    right: 12,
                    child: IconButton.filledTonal(
                      onPressed: () => _camara.toggleTorch(),
                      icon: const Icon(Icons.flashlight_on_outlined),
                      tooltip: 'Lanterna',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PFSpacing.margem,
                PFSpacing.l,
                PFSpacing.margem,
                PFSpacing.m,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _erro ??
                        'Aponte a câmara para o QR Code que o prestador mostra no ecrã.',
                    textAlign: TextAlign.center,
                    style: _erro == null
                        ? PFText.secundario
                        : PFText.secundario.copyWith(color: PFColors.warningText),
                  ),
                  const SizedBox(height: PFSpacing.l),
                  // Alternativa se a câmara falhar ou não houver permissão
                  PFButton(
                    texto: 'Introduzir o código à mão',
                    icone: PFIcons.qr,
                    variante: PFVariante.contorno,
                    onPressed: () =>
                        Navigator.of(context).pop(const ResultadoQr.manual()),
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
