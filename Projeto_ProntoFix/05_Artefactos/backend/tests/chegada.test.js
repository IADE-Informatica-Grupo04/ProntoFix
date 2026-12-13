
const test = require('node:test');
const assert = require('node:assert/strict');
const { chegadaRestante, simularChegada } = require('../src/utils/montecarlo');

test('desce sempre que o prestador se aproxima (nunca sobe quando a distância desce)', () => {
  let anterior = Infinity;
  for (let km = 10; km >= 0; km -= 0.05) {
    const min = chegadaRestante(km);
    assert.ok(min <= anterior, `a ${km.toFixed(2)} km deu ${min} min, mais do que ${anterior} min a distância maior`);
    anterior = min;
  }
});

test('mínimo de 1 minuto, mesmo à porta', () => {
  assert.equal(chegadaRestante(0), 1);
  assert.equal(chegadaRestante(0.02), 1);
});

test('é menor do que a estimativa inicial, porque já não inclui o arranque', () => {
  for (const km of [1, 2, 5]) assert.ok(chegadaRestante(km) < simularChegada(km).mediana, `${km} km`);
});

test('é determinístico e rejeita distâncias inválidas', () => {
  assert.equal(chegadaRestante(3.2), chegadaRestante(3.2));
  assert.throws(() => chegadaRestante(-1), RangeError);
  assert.throws(() => chegadaRestante(NaN), RangeError);
});
