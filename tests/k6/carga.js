import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = (
    __ENV.BASE_URL || 'http://sannacitas-app:8080'
).replace(/\/+$/, '');

const PERFIL = __ENV.PERFIL || 'carga';

if (!['smoke', 'carga'].includes(PERFIL)) {
    throw new Error('Perfil de prueba no reconocido');
}

const smoke = PERFIL === 'smoke';

export const options = {
    scenarios: {
        catalogo: smoke
            ? {
                executor: 'constant-vus',
                vus: 1,
                duration: '15s'
            }
            : {
                executor: 'ramping-vus',
                startVUs: 0,
                stages: [
                    { duration: '10s', target: 5 },
                    { duration: '20s', target: 10 },
                    { duration: '20s', target: 20 },
                    { duration: '20s', target: 40 },
                    { duration: '30s', target: 40 },
                    { duration: '20s', target: 0 }
                ],
                gracefulRampDown: '10s'
            }
    },

    thresholds: {
        http_req_failed: ['rate<0.01'],
        http_req_duration: ['p(95)<500'],
        checks: ['rate>0.99'],
        http_reqs: ['count>0']
    },

    summaryTrendStats: [
        'avg',
        'min',
        'med',
        'max',
        'p(90)',
        'p(95)',
        'p(99)'
    ]
};

function obtenerLista(respuesta) {
    try {
        const datos = respuesta.json();

        return Array.isArray(datos)
            ? datos
            : null;

    } catch (_) {
        return null;
    }
}

function consultar(ruta, nombre) {
    const respuesta = http.get(
        `${BASE_URL}${ruta}`,
        {
            timeout: '10s',
            tags: {
                name: nombre
            }
        }
    );

    const datos = obtenerLista(respuesta);

    check(respuesta, {
        [`${nombre}: HTTP 200`]:
            (r) => r.status === 200,

        [`${nombre}: respuesta JSON valida`]:
            () => datos !== null
    });

    return {
        respuesta,
        datos
    };
}

export function setup() {
    console.log(
        `Servidor bajo prueba: ${BASE_URL}`
    );

    console.log(
        `Perfil de rendimiento: ${PERFIL}`
    );

    const medicos = consultar(
        '/api/medicos',
        'medicos'
    );

    if (
        medicos.respuesta.status !== 200 ||
        medicos.datos === null ||
        medicos.datos.length === 0
    ) {
        throw new Error(
            'No existen medicos disponibles para la prueba'
        );
    }

    const medicoId = medicos.datos[0].id;

    const rutas = [
        {
            ruta: '/api/sedes',
            nombre: 'sedes'
        },
        {
            ruta: '/api/especialidades',
            nombre: 'especialidades'
        },
        {
            ruta: '/api/medicos',
            nombre: 'medicos'
        },
        {
            ruta: `/api/horarios/${medicoId}`,
            nombre: 'horarios'
        }
    ];

    for (const endpoint of rutas) {
        const resultado = consultar(
            endpoint.ruta,
            endpoint.nombre
        );

        if (
            resultado.respuesta.status !== 200 ||
            resultado.datos === null
        ) {
            throw new Error(
                `Endpoint no disponible: ${endpoint.ruta}`
            );
        }
    }

    console.log(
        'Validacion inicial completada correctamente'
    );

    return { rutas };
}

export default function (datos) {
    for (const endpoint of datos.rutas) {
        consultar(
            endpoint.ruta,
            endpoint.nombre
        );
    }

    // Pausa para representar el tiempo de
    // interaccion de un usuario con el sistema.
    sleep(1);
}