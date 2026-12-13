const test = require('node:test');
const assert = require('node:assert/strict');
const { simularChegada, simularAmostras } = require('../src/utils/montecarlo');

test('é determinístico: a mesma distância dá sempre o mesmo resultado', () => {
  assert.deepEqual(simularChegada(4.2), simularChegada(4.2));
});

test('os percentis estão ordenados: P10 <= mediana <= P90', () => {
  for (const km of [0, 0.5, 3, 10, 40]) {
    const r = simularChegada(km);
    assert.ok(r.p10 <= r.mediana && r.mediana <= r.p90, `falhou a ${km} km: ${JSON.stringify(r)}`);
  }
});

test('a estimativa cresce com a distância', () => {
  const a = simularChegada(1).mediana;
  const b = simularChegada(5).mediana;
  const c = simularChegada(15).mediana;
  assert.ok(a < b && b < c, `${a}, ${b}, ${c}`);
});

test('nunca promete menos do que o mínimo (5 min), mesmo a 0 km', () => {
  assert.ok(simularChegada(0).p10 >= 5);
});

test('sem aleatoriedade, coincide com a fórmula analítica', () => {
  // arranque fixo 5 min, circuidade 1.3, velocidade fixa 30 km/h, sem atrasos
  const parametros = {
    arranque: { min: 5, max: 5 },
    circuidade: { min: 1.3, max: 1.3 },
    velocidade: { media: 30, desvio: 0, min: 10, max: 60 },
    atraso: { probabilidade: 0, media: 8 },
  };
  const r = simularChegada(10, { simulacoes: 100, parametros });
  // T = 5 + (10 × 1.3 / 30) × 60 = 31 min
  assert.equal(r.mediana, 31);
  assert.equal(r.p10, 31);
  assert.equal(r.p90, 31);
});

test('converge: com N grande, sementes diferentes dão médias muito próximas', () => {
  const media = (semente) => {
    const x = simularAmostras(8, { simulacoes: 200000, semente });
    return x.reduce((s, v) => s + v, 0) / x.length;
  };
  const m1 = media(1);
  const m2 = media(2);
  assert.ok(Math.abs(m1 - m2) / m1 < 0.01, `${m1} vs ${m2}`);
});

test('rejeita distâncias inválidas', () => {
  assert.throws(() => simularChegada(-1), RangeError);
  assert.throws(() => simularChegada(NaN), RangeError);
});
