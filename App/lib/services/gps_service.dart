import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../config/gps_config.dart';

/// Falha do GPS, já com mensagem pronta a mostrar.
class GpsException implements Exception {
  final String mensagem;
  const GpsException(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Acesso ao GPS do telemóvel e conversão morada ⇄ coordenadas.
class Gps {
  Gps._();

  static Future<void> _garantirPermissao() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const GpsException(
          'O GPS está desligado. Ative a localização do telemóvel.');
    }
    LocationPermission permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }
    if (permissao == LocationPermission.denied) {
      throw const GpsException('Permissão de localização recusada.');
    }
    if (permissao == LocationPermission.deniedForever) {
      throw const GpsException(
          'A localização está bloqueada para esta app. Ative-a nas definições do telemóvel.');
    }
  }

  /// Posição atual (pede permissão se for preciso).
  static Future<LatLng> posicaoAtual() async {
    await _garantirPermissao();
    try {
      final Position p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LatLng(p.latitude, p.longitude);
    } catch (_) {
      throw const GpsException(
          'Não foi possível obter a localização. Tente de novo.');
    }
  }

  /// Posições à medida que o utilizador se desloca (modo real do prestador).
  static Stream<LatLng> acompanhar() async* {
    await _garantirPermissao();
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanciaMinimaGpsMetros,
      ),
    ).map((Position p) => LatLng(p.latitude, p.longitude));
  }

  /// Coordenadas → "Rua das Flores 24, Lisboa". null se não for possível.
  static Future<String?> moradaDe(LatLng pos) async {
    try {
      final List<geo.Placemark> lista =
          await geo.Geocoding().placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (lista.isEmpty) return null;
      final geo.Placemark p = lista.first;
      final String rua = (p.thoroughfare ?? '').isNotEmpty
          ? '${p.thoroughfare}${(p.subThoroughfare ?? '').isNotEmpty ? ' ${p.subThoroughfare}' : ''}'
          : (p.street ?? '');
      final String cidade = p.locality ?? '';
      final String texto = [rua, cidade].where((s) => s.isNotEmpty).join(', ');
      return texto.isEmpty ? null : texto;
    } catch (_) {
      return null;
    }
  }

  /// Morada escrita → coordenadas. null se não for encontrada.
  static Future<LatLng?> coordenadasDe(String morada) async {
    try {
      final List<geo.Location> lista = await geo.Geocoding().locationFromAddress(morada);
      if (lista.isEmpty) return null;
      return LatLng(lista.first.latitude, lista.first.longitude);
    } catch (_) {
      return null;
    }
  }
}
