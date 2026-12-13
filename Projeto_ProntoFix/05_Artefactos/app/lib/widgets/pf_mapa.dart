import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/gps_config.dart';
import '../services/api_service.dart' show latitudeDemo, longitudeDemo;
import '../theme/app_theme.dart';
import '../theme/pf_icons.dart';

/// Mapa real (OpenStreetMap) com a morada do serviço e, opcionalmente, o
/// prestador a deslocar-se. Substitui o MapaPlaceholder. Não é arrastável, para
/// não atrapalhar o scroll do ecrã: a câmara ajusta-se sozinha.
class PFMapa extends StatefulWidget {
  final double altura;

  /// Local do serviço (null enquanto não se sabe).
  final LatLng? destino;

  /// Posição do prestador, atualizada ao longo do tempo.
  final ValueListenable<LatLng?>? prestador;
  final bool mostrarPrestador;

  const PFMapa({
    super.key,
    this.altura = 240,
    this.destino,
    this.prestador,
    this.mostrarPrestador = false,
  });

  @override
  State<PFMapa> createState() => _PFMapaState();
}

class _PFMapaState extends State<PFMapa> {
  static const double _marcador = 44;
  static const LatLng _centroPorOmissao = LatLng(latitudeDemo, longitudeDemo);

  final MapController _controlo = MapController();
  bool _pronto = false;

  @override
  void initState() {
    super.initState();
    widget.prestador?.addListener(_ajustar);
  }

  @override
  void didUpdateWidget(covariant PFMapa antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.prestador != widget.prestador) {
      antigo.prestador?.removeListener(_ajustar);
      widget.prestador?.addListener(_ajustar);
    }
    if (antigo.destino != widget.destino ||
        antigo.mostrarPrestador != widget.mostrarPrestador) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ajustar());
    }
  }

  @override
  void dispose() {
    widget.prestador?.removeListener(_ajustar);
    _controlo.dispose();
    super.dispose();
  }

  LatLng? get _posicaoPrestador =>
      widget.mostrarPrestador ? widget.prestador?.value : null;

  /// Enquadra a morada e o prestador (ou só a morada).
  void _ajustar() {
    if (!_pronto || !mounted) return;
    final LatLng? d = widget.destino;
    final LatLng? p = _posicaoPrestador;
    if (d != null && p != null) {
      _controlo.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds(d, p),
        padding: const EdgeInsets.all(56),
        maxZoom: 17,
      ));
    } else if (d != null) {
      _controlo.move(d, 16);
    }
  }

  Widget _pino(IconData icone, Color fundo, Color corIcone) => Container(
        width: _marcador,
        height: _marcador,
        decoration: BoxDecoration(
          color: fundo,
          shape: BoxShape.circle,
          border: Border.all(color: PFColors.surface, width: 3),
        ),
        child: Icon(icone, size: 22, color: corIcone),
      );

  String _textoDistancia(double metros) => metros < 1000
      ? 'A ${metros.round()} m'
      : 'A ${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  @override
  Widget build(BuildContext context) {
    final LatLng? destino = widget.destino;
    final Duration animacao = simularDeslocamentoTecnico
        ? intervaloSimulacao
        : const Duration(seconds: 3);

    return Semantics(
      label: widget.mostrarPrestador
          ? 'Mapa com a sua morada e o prestador a caminho'
          : 'Mapa com a sua morada',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PFRadius.cartao),
        child: SizedBox(
          height: widget.altura,
          width: double.infinity,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _controlo,
                options: MapOptions(
                  initialCenter: destino ?? _centroPorOmissao,
                  initialZoom: 15,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                  onMapReady: () {
                    _pronto = true;
                    _ajustar();
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'pt.prontofix.app',
                  ),
                  if (destino != null)
                    MarkerLayer(markers: [
                      Marker(
                        point: destino,
                        width: _marcador,
                        height: _marcador,
                        child: _pino(PFIcons.localizacao, PFColors.primary,
                            PFColors.surface),
                      ),
                    ]),
                  if (widget.prestador != null && widget.mostrarPrestador)
                    ValueListenableBuilder<LatLng?>(
                      valueListenable: widget.prestador!,
                      builder: (context, pos, _) {
                        if (pos == null) return const SizedBox.shrink();
                        // Desliza suavemente entre duas posições consecutivas
                        return TweenAnimationBuilder<LatLng>(
                          tween: _LatLngTween(begin: pos, end: pos),
                          duration: animacao,
                          builder: (context, p, _) => MarkerLayer(markers: [
                            Marker(
                              point: p,
                              width: _marcador,
                              height: _marcador,
                              child: _pino(PFIcons.chaveInglesa,
                                  PFColors.warning, PFColors.navy),
                            ),
                          ]),
                        );
                      },
                    ),
                  // Crédito obrigatório dos mapas do OpenStreetMap
                  SimpleAttributionLayer.singleLink(
                    text: '© OpenStreetMap',
                    alignment: Alignment.bottomRight,
                  ),
                ],
              ),
              // Distância restante (modo real e simulado)
              if (widget.prestador != null && widget.mostrarPrestador && destino != null)
                Positioned(
                  left: PFSpacing.s,
                  bottom: PFSpacing.s,
                  child: ValueListenableBuilder<LatLng?>(
                    valueListenable: widget.prestador!,
                    builder: (context, pos, _) => pos == null
                        ? const SizedBox.shrink()
                        : _Etiqueta(_textoDistancia(
                            const Distance()(pos, destino))),
                  ),
                ),
              if (simularDeslocamentoTecnico && widget.mostrarPrestador)
                const Positioned(
                  left: PFSpacing.s,
                  top: PFSpacing.s,
                  child: _Etiqueta('GPS simulado'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final String texto;
  const _Etiqueta(this.texto);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: PFColors.surface,
          borderRadius: BorderRadius.circular(PFRadius.botao),
          border: Border.all(color: PFColors.border),
        ),
        child: Text(texto, style: PFText.legenda),
      );
}

class _LatLngTween extends Tween<LatLng> {
  _LatLngTween({required LatLng super.begin, required LatLng super.end});

  @override
  LatLng lerp(double t) => LatLng(
        begin!.latitude + (end!.latitude - begin!.latitude) * t,
        begin!.longitude + (end!.longitude - begin!.longitude) * t,
      );
}
