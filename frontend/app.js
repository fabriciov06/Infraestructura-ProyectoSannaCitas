
const $ = id => document.getElementById(id);

let pacienteActual = null;
let medicoActual = null;
let versionHorarios = 0;
let versionBusqueda = 0;

// Comunicacion con la API

async function api(ruta, metodo = "GET", datos = null) {
    const opciones = {
        method: metodo,
        credentials: "same-origin",
        cache: "no-store"
    };

    if (datos !== null) {
        opciones.headers = {
            "Content-Type": "application/json"
        };
        opciones.body = JSON.stringify(datos);
    }

    const respuesta = await fetch(ruta, opciones);

    const contenido = await respuesta.json().catch(() => ({
        mensaje: "No se pudo procesar la respuesta"
    }));

    if (!respuesta.ok) {
        if (respuesta.status === 401 && pacienteActual) {
            mostrarAcceso();
            mensaje("Tu sesión ha expirado. Ingresa nuevamente.", true, true);
        }

        const error = new Error(
            contenido.mensaje || "Error en la solicitud"
        );

        error.status = respuesta.status;
        throw error;
    }

    return contenido;
}


function mensaje(texto, error = false, acceso = false) {
    const elemento = $(acceso ? "mensaje-acceso" : "mensaje-portal");

    elemento.textContent = texto;
    elemento.className = "mensaje " + (error ? "error" : "exito");
    elemento.hidden = !texto;
}


function mostrarError(error) {
    if (!pacienteActual) {
        mensaje(error.message, true, true);
    } else {
        mensaje(error.message, true);
    }
}


function crearElemento(etiqueta, texto, clase = "") {
    const elemento = document.createElement(etiqueta);

    elemento.textContent = texto;

    if (clase) {
        elemento.className = clase;
    }

    return elemento;
}


function formatoFecha(fecha) {
    return new Intl.DateTimeFormat("es-PE", {
        dateStyle: "medium",
        timeStyle: "short",
        timeZone: "America/Lima"
    }).format(new Date(fecha));
}


async function ejecutar(boton, accion) {
    boton.disabled = true;

    try {
        await accion();
    } catch (error) {
        mostrarError(error);
    } finally {
        boton.disabled = false;
    }
}


// Acceso y registro

function mostrarAcceso() {
    pacienteActual = null;

    $("vista-portal").hidden = true;
    $("vista-acceso").hidden = false;

    $("form-login").reset();
    $("form-registro").reset();

    $("form-login").hidden = false;
    $("form-registro").hidden = true;

    $("mensaje-acceso").hidden = true;
    $("mensaje-portal").hidden = true;

    limpiarHorarios();
    versionBusqueda++;

    $("lista-citas").replaceChildren();
    $("proximas-citas").replaceChildren();
    $("lista-medicos").replaceChildren();

    $("perfil-nombre").textContent = "";
    $("perfil-email").textContent = "";
    $("perfil-telefono").textContent = "";
}


$("mostrar-registro").addEventListener("click", () => {
    $("form-login").hidden = true;
    $("form-registro").hidden = false;
    $("mensaje-acceso").hidden = true;
});


$("mostrar-login").addEventListener("click", () => {
    $("form-login").hidden = false;
    $("form-registro").hidden = true;
    $("mensaje-acceso").hidden = true;
});


$("form-registro").addEventListener("submit", async evento => {
    evento.preventDefault();

    await ejecutar(evento.submitter, async () => {
        const email = $("registro-email").value.trim();

        const respuesta = await api("/api/registro", "POST", {
            nombre: $("registro-nombre").value,
            email: email,
            telefono: $("registro-telefono").value,
            password: $("registro-password").value
        });

        $("form-registro").reset();
        $("form-registro").hidden = true;
        $("form-login").hidden = false;

        $("login-email").value = email;

        mensaje(
            respuesta.mensaje + ". Ya puedes iniciar sesión.",
            false,
            true
        );
    });
});


$("form-login").addEventListener("submit", async evento => {
    evento.preventDefault();

    await ejecutar(evento.submitter, async () => {
        await api("/api/login", "POST", {
            email: $("login-email").value,
            password: $("login-password").value
        });

        const perfil = await api("/api/perfil");

        $("form-login").reset();

        await abrirPortal(perfil);
    });
});


$("btn-logout").addEventListener("click", async evento => {
    await ejecutar(evento.currentTarget, async () => {
        await api("/api/logout", "POST");

        mostrarAcceso();
        mensaje("Sesión cerrada correctamente.", false, true);
    });
});


// Navegacion del portal

async function abrirPortal(paciente) {
    pacienteActual = paciente;

    $("vista-acceso").hidden = true;
    $("vista-portal").hidden = false;

    $("saludo-paciente").textContent =
        "Hola, " + paciente.nombre.split(" ")[0];

    $("avatar-paciente").textContent =
        paciente.nombre.charAt(0).toUpperCase();

    $("perfil-nombre").textContent = paciente.nombre;
    $("perfil-email").textContent = paciente.email;

    $("perfil-telefono").textContent =
        paciente.telefono || "No registrado";

    await cargarFiltros();
    await cambiarVista("inicio");
}


async function cambiarVista(vista) {
    if (!pacienteActual) return;

    $("mensaje-portal").hidden = true;

    document.querySelectorAll(".seccion").forEach(seccion => {
        seccion.hidden = seccion.id !== "seccion-" + vista;
    });

    document.querySelectorAll(".nav-item").forEach(boton => {
        boton.classList.toggle(
            "activo",
            boton.dataset.vista === vista
        );
    });

    if (vista === "inicio") {
        await cargarInicio();
    }

    if (vista === "reservar") {
        await cargarMedicos();
    }

    if (vista === "citas") {
        await cargarCitas();
    }

    if (vista === "perfil") {
        const perfil = await api("/api/perfil");

        $("perfil-nombre").textContent = perfil.nombre;
        $("perfil-email").textContent = perfil.email;
        $("perfil-telefono").textContent =
            perfil.telefono || "No registrado";
    }
}


document.querySelectorAll(".nav-item").forEach(boton => {
    boton.addEventListener("click", async () => {
        try {
            await cambiarVista(boton.dataset.vista);
        } catch (error) {
            mostrarError(error);
        }
    });
});


$("btn-reservar-inicio").addEventListener("click", async () => {
    try {
        await cambiarVista("reservar");
    } catch (error) {
        mostrarError(error);
    }
});


// Pantalla de inicio

async function cargarInicio() {
    const usuario = pacienteActual;

    const [sedes, especialidades, medicos, citas] =
        await Promise.all([
            api("/api/sedes"),
            api("/api/especialidades"),
            api("/api/medicos"),
            api("/api/citas")
        ]);

    if (pacienteActual !== usuario) return;

    const proximas = citas.filter(cita =>
        cita.estado === "CONFIRMADA" &&
        new Date(cita.inicio) > new Date()
    ).sort((a, b) => new Date(a.inicio) - new Date(b.inicio));

    $("total-sedes").textContent = sedes.length;
    $("total-especialidades").textContent = especialidades.length;
    $("total-medicos").textContent = medicos.length;
    $("total-citas").textContent = proximas.length;

    renderizarCitas(
        proximas.slice(0, 3),
        $("proximas-citas")
    );
}


// Filtros y consulta de medicos

async function cargarFiltros() {
    const [sedes, especialidades] = await Promise.all([
        api("/api/sedes"),
        api("/api/especialidades")
    ]);

    $("filtro-sede").replaceChildren(
        new Option("Todas las sedes", "")
    );

    $("filtro-especialidad").replaceChildren(
        new Option("Todas las especialidades", "")
    );

    sedes.forEach(sede => {
        $("filtro-sede").add(new Option(sede.nombre, sede.id));
    });

    especialidades.forEach(especialidad => {
        $("filtro-especialidad").add(
            new Option(especialidad.nombre, especialidad.id)
        );
    });
}


function limpiarHorarios() {
    versionHorarios++;
    medicoActual = null;

    $("panel-horarios").hidden = true;
    $("lista-horarios").replaceChildren();
    $("form-reserva").reset();
    $("horario-seleccionado").value = "";
    $("btn-confirmar").disabled = true;
}


async function cargarMedicos() {
    const version = ++versionBusqueda;
    const usuario = pacienteActual;

    limpiarHorarios();

    const parametros = new URLSearchParams();

    if ($("filtro-sede").value) {
        parametros.set("sede_id", $("filtro-sede").value);
    }

    if ($("filtro-especialidad").value) {
        parametros.set(
            "especialidad_id",
            $("filtro-especialidad").value
        );
    }

    const contenedor = $("lista-medicos");

    contenedor.replaceChildren(
        crearElemento("p", "Buscando especialistas...", "vacio")
    );

    const medicos = await api(
        "/api/medicos?" + parametros.toString()
    );

    if (version !== versionBusqueda || pacienteActual !== usuario) {
        return;
    }

    contenedor.replaceChildren();

    if (!medicos.length) {
        contenedor.append(
            crearElemento("p", "No se encontraron médicos.", "vacio")
        );
        return;
    }

    medicos.forEach(medico => {
        const tarjeta = crearElemento("article", "", "medico-card");

        tarjeta.append(
            crearElemento("div", "✚", "avatar"),
            crearElemento("h3", medico.nombre),
            crearElemento("p", medico.especialidad),
            crearElemento("p", medico.sede)
        );

        const boton = crearElemento(
            "button", "Ver horarios", "btn-primary"
        );

        boton.type = "button";

        boton.addEventListener("click", async () => {
            await ejecutar(boton, () => cargarHorarios(medico));
        });

        tarjeta.append(boton);
        contenedor.append(tarjeta);
    });
}


$("btn-buscar").addEventListener("click", async evento => {
    await ejecutar(evento.currentTarget, cargarMedicos);
});


// Seleccion de horarios

async function cargarHorarios(medico) {
    limpiarHorarios();

    medicoActual = medico;

    const version = versionHorarios;
    const usuario = pacienteActual;

    $("panel-horarios").hidden = false;
    $("titulo-horarios").textContent =
        "Horarios de " + medico.nombre;

    const contenedor = $("lista-horarios");

    contenedor.replaceChildren(
        crearElemento("p", "Consultando horarios...", "vacio")
    );

    const horarios = await api("/api/horarios/" + medico.id);

    if (version !== versionHorarios || pacienteActual !== usuario) {
        return;
    }

    contenedor.replaceChildren();

    if (!horarios.length) {
        contenedor.append(
            crearElemento("p", "No hay horarios disponibles.", "vacio")
        );
        return;
    }

    horarios.forEach(horario => {
        const boton = crearElemento(
            "button",
            formatoFecha(horario.inicio),
            "horario-item"
        );

        boton.type = "button";

        boton.addEventListener("click", () => {
            document.querySelectorAll(".horario-item").forEach(item => {
                item.classList.remove("seleccionado");
            });

            boton.classList.add("seleccionado");

            $("horario-seleccionado").value = horario.id;
            $("btn-confirmar").disabled = false;
        });

        contenedor.append(boton);
    });

    $("panel-horarios").scrollIntoView({
        behavior: "smooth",
        block: "start"
    });
}


// Reserva de citas

$("form-reserva").addEventListener("submit", async evento => {
    evento.preventDefault();

    const horarioId = Number($("horario-seleccionado").value);

    if (!horarioId) {
        mensaje("Selecciona un horario.", true);
        return;
    }

    const boton = $("btn-confirmar");
    const medico = medicoActual;

    boton.disabled = true;

    try {
        const respuesta = await api("/api/citas", "POST", {
            horario_id: horarioId,
            motivo: $("motivo").value.trim()
        });

        limpiarHorarios();

        await cambiarVista("citas");

        mensaje(respuesta.mensaje);

    } catch (error) {
        if (error.status === 409 && medico && pacienteActual) {
            try {
                await cargarHorarios(medico);
            } catch (errorConsulta) {
                mostrarError(errorConsulta);
            }
        }

        mostrarError(error);

    } finally {
        boton.disabled = !$("horario-seleccionado").value;
    }
});


// Historial y cancelacion de citas

function renderizarCitas(citas, contenedor) {
    contenedor.replaceChildren();

    if (!citas.length) {
        contenedor.append(
            crearElemento("p", "No tienes citas para mostrar.", "vacio")
        );
        return;
    }

    citas.forEach(cita => {
        const tarjeta = crearElemento("article", "", "cita-card");

        const estado = crearElemento(
            "span",
            cita.estado,
            "estado-cita " + cita.estado.toLowerCase()
        );

        tarjeta.append(
            estado,
            crearElemento("h3", cita.medico),
            crearElemento("p", "Especialidad: " + cita.especialidad),
            crearElemento("p", "Sede: " + cita.sede),
            crearElemento("p", "Fecha: " + formatoFecha(cita.inicio))
        );

        if (cita.motivo) {
            tarjeta.append(
                crearElemento("p", "Motivo: " + cita.motivo)
            );
        }

        if (
            cita.estado === "CONFIRMADA" &&
            new Date(cita.inicio) > new Date()
        ) {
            const boton = crearElemento(
                "button", "Cancelar cita", "btn-cancelar"
            );

            boton.type = "button";

            boton.addEventListener("click", async () => {
                const confirmar = window.confirm(
                    "¿Deseas cancelar esta cita médica?"
                );

                if (!confirmar) return;

                await ejecutar(boton, async () => {
                    const respuesta = await api(
                        "/api/citas/" + cita.id + "/cancelar",
                        "PATCH"
                    );

                    await cargarCitas();

                    if (!$("seccion-inicio").hidden) {
                        await cargarInicio();
                    }

                    mensaje(respuesta.mensaje);
                });
            });

            tarjeta.append(boton);
        }

        contenedor.append(tarjeta);
    });
}


async function cargarCitas() {
    const usuario = pacienteActual;
    const citas = await api("/api/citas");

    if (pacienteActual !== usuario) return;

    renderizarCitas(citas, $("lista-citas"));
}


// Recuperar sesion al recargar la pagina

async function iniciarAplicacion() {
    try {
        const perfil = await api("/api/perfil");
        await abrirPortal(perfil);

    } catch (error) {
        mostrarAcceso();

        if (error.status !== 401) {
            mensaje("No se pudo conectar con el sistema.", true, true);
        }
    }
}


iniciarAplicacion();
