// k6: consultas de catálogo, sin escribir citas ni enviar correos.
import http from 'k6/http';
import { check, sleep } from 'k6';

const base = (__ENV.SANNA_TEST_URL || 'http://127.0.0.1:8080').replace(/\/$/, '');
const vus = Number(__ENV.SANNA_VUS || '5');
if (!Number.isInteger(vus) || vus < 1 || vus > 100) {
  throw new Error('SANNA_VUS debe ser un entero entre 1 y 100 para esta prueba preliminar');
}
if (!/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(base) && __ENV.SANNA_AUTORIZADO !== 'si') {
  throw new Error('Usa localhost o un ambiente de pruebas propio y autorizado');
}

export const options = {
  stages: [
    { duration: '15s', target: vus },
    { duration: '45s', target: vus },
    { duration: '15s', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<2000'],
  },
};

export default function () {
  const sedes = http.get(base + '/api/sedes', { tags: { endpoint: 'sedes' } });
  if (!check(sedes, { 'sedes HTTP 200': (r) => r.status === 200 })) {
    sleep(1);
    return;
  }
  const lista = sedes.json();
  if (!Array.isArray(lista) || !lista.length) {
    check(lista, { 'sedes disponibles': () => false });
    sleep(1);
    return;
  }
  const medicos = http.get(base + '/api/medicos?sede_id=' + lista[0].id,
    { tags: { endpoint: 'medicos' } });
  if (check(medicos, { 'medicos HTTP 200': (r) => r.status === 200 })) {
    const datos = medicos.json();
    if (Array.isArray(datos) && datos.length) {
      const horarios = http.get(base + '/api/horarios/' + datos[0].id,
        { tags: { endpoint: 'horarios' } });
      check(horarios, { 'horarios HTTP 200': (r) => r.status === 200 });
    }
  }
  sleep(1);
}
