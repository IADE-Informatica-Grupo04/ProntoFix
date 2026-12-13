import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../config/gps_config.dart';
import '../models/pedido.dart';

/// Posição do prestador que o cliente vê no mapa.
///
/// O ecrã chama [atualizar] sempre que recebe o pedido do servidor
/// (GET /pedidos/:id, a cada 3 s) e escuta [posicao].
///  - [simularDeslocamentoTecnico] = false → usa a posição real que vem do servidor.
///  - [simularDeslocamentoTecnico] = true  → ignora-a e anda em linha reta até à
///    morada do cliente, enquanto o pedido está "a caminho".
class SeguimentoPrestador {
  // Guardados por pedido: se o ecrã for fechado e reaberto, a viagem continua de onde ia, em vez de recomeçar.
  static final Map<int, DateTime> _inicios = {};
  static final Map<int, LatLng> _origens = {};

  final ValueNotifier<LatLng?> posicao = ValueNotifier<LatLng?>(null);
  Timer? _timer;

  void atualizar(Pedido p) {
    final LatLng? destino = (p.latitude != null && p.longitude != null)
        ? LatLng(p.latitude!, p.longitude!)
        : null;
    final LatLng? servidor =
        (p.prestadorLatitude != null && p.prestadorLongitude != null)
            ? LatLng(p.prestadorLatitude!, p.prestadorLongitude!)
            : null;

    if (!simularDeslocamentoTecnico) {
      _parar();
      posicao.value = servidor; // tempo real
      return;
    }
    if (destino == null) {
      posicao.value = servidor;
      return;
    }

    switch (p.estadoApi) {
      case 'a_caminho':
        _origens.putIfAbsent(p.id, () => _origemSimulada(servidor, destino));
        _inicios.putIfAbsent(p.id, DateTime.now);
        _timer ??= Timer.periodic(intervaloSimulacao, (_) => _passo(p.id, destino));
        _passo(p.id, destino);
        break;
      case 'no_local':
      case 'em_curso':
      case 'concluido':
        _parar();
        posicao.value = destino; // já chegou
        break;
      default:
        _parar();
        posicao.value = servidor; // ainda não saiu
    }
  }

  /// Ponto de partida da viagem simulada. Se o técnico estiver (quase) em cima da morada, como acontece com a localização de exemplo, parte de ~1,5 km.
  LatLng _origemSimulada(LatLng? servidor, LatLng destino) {
    if (servidor != null && const Distance()(servidor, destino) > 300) {
      return servidor;
    }
    return LatLng(destino.latitude - 0.010, destino.longitude - 0.012);
  }

  void _passo(int id, LatLng destino) {
    final DateTime? inicio = _inicios[id];
    final LatLng? origem = _origens[id];
    if (inicio == null || origem == null) return;
    final double t = (DateTime.now().difference(inicio).inMilliseconds /
            duracaoSimulacao.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();
    posicao.value = LatLng(
      origem.latitude + (destino.latitude - origem.latitude) * t,
      origem.longitude + (destino.longitude - origem.longitude) * t,
    );
    if (t >= 1) _parar();
  }

  void _parar() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _parar();
    posicao.dispose();
  }
}
