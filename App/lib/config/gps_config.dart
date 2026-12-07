/// Configuração do GPS e da simulação do deslocamento do técnico.
///
/// ▶ INTERRUPTOR PRINCIPAL: [simularDeslocamentoTecnico]
///
///   true  → o técnico "anda" sozinho, em linha reta, da posição inicial até à
///           morada do cliente (ver [duracaoSimulacao]). Serve para testar o mapa
///           sem sair de casa nem precisar de dois telemóveis. O prestador NÃO
///           envia GPS real e o cliente ignora a posição que vem do servidor.
///   false → tempo real: o prestador envia o seu GPS ao servidor
///           (PATCH /prestadores/me/localizacao) e o cliente mostra a posição
///           que lê do servidor (GET /pedidos/:id).
///
/// Para mudar sem editar o código:
///   flutter run --dart-define=SIMULAR_GPS=false
///   flutter run --dart-define=SIMULAR_GPS=true --dart-define=SIMULAR_GPS_SEGUNDOS=20
const bool simularDeslocamentoTecnico =
    bool.fromEnvironment('SIMULAR_GPS', defaultValue: true);

/// Duração da viagem simulada, seja qual for a distância.
const Duration duracaoSimulacao = Duration(
  seconds: int.fromEnvironment('SIMULAR_GPS_SEGUNDOS', defaultValue: 40),
);

/// De quanto em quanto tempo a posição simulada avança.
const Duration intervaloSimulacao = Duration(seconds: 1);

/// Modo real: o prestador envia a posição no máximo de N em N segundos...
const Duration intervaloEnvioGps = Duration(seconds: 5);

/// ...e só quando se desloca pelo menos tantos metros.
const int distanciaMinimaGpsMetros = 10;
