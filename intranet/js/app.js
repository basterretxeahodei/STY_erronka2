let sesionActiva = false;
let rolUsuario = '';
let ultimoJsonSensores = '';
let ultimoJsonComentarios = '';

async function comprobarSesion() {
    const res = await fetch('PHP/login.php?accion=estado');
    const data = await res.json();
    if (data.logueado) {
        sesionActiva = true;
        document.getElementById('vista-login').classList.add('oculto');
        document.getElementById('app').classList.remove('oculto');
        document.getElementById('nombre-usuario').textContent = data.usuario;
        rolUsuario = data.rol || 'usuario';
        const esAdmin = rolUsuario === 'admin';
        if (document.getElementById('nav-gestion')) document.getElementById('nav-gestion').classList.toggle('oculto', !esAdmin);
        if (document.getElementById('nav-usuarios')) document.getElementById('nav-usuarios').classList.toggle('oculto', !esAdmin);
        cargarComentarios();
        cargarSensores();
    }
}

async function hacerLogin() {
    const msg = document.getElementById('msg-login');
    msg.textContent = 'Conectando...';
    try {
        const usuario = document.getElementById('login-user').value.trim();
        const password = document.getElementById('login-pass').value;
        const res = await fetch('PHP/login.php', {
            method: 'POST',
            credentials: 'same-origin',
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: "param=" + encodeURIComponent(JSON.stringify({usuario, password}))
        });
        const texto = await res.text();
        let data;
        try { data = JSON.parse(texto); } catch (e) { msg.textContent = 'Error servidor: ' + texto.slice(0, 120); return; }
        if (data.ok) {
            msg.textContent = '';
            comprobarSesion();
        } else {
            msg.textContent = data.error || 'Credenciales incorrectas';
        }
    } catch (err) {
        msg.textContent = 'Error de red: ' + err.message;
    }
}

async function hacerLogout() {
    await fetch('PHP/login.php?accion=logout');
    location.reload();
}

function mostrar(seccion) {
  if ((seccion === 'gestion' || seccion === 'usuarios') && rolUsuario !== 'admin') return;
  ['inicio', 'comentarios', 'gestion', 'usuarios'].forEach(s => {
    document.getElementById('sec-' + s).classList.add('oculto');
  });
  document.getElementById('sec-' + seccion).classList.remove('oculto');
  if (seccion === 'comentarios' || seccion === 'gestion') cargarComentarios();
  if (seccion === 'usuarios') cargarUsuarios();
}

async function cargarComentarios() {
    if (!sesionActiva) return;
    try {
        const res = await fetch('PHP/getALL/index.php?_=' + Date.now());
        const response = await res.json();
        if (response.msg == 'fail') return;
        const datos = response.data;
        const jsonActual = JSON.stringify(datos);
        if (jsonActual === ultimoJsonComentarios) return;
        ultimoJsonComentarios = jsonActual;

        const lista = document.getElementById('lista-comentarios');
        const tabla = document.getElementById('tabla-gestion');
        lista.innerHTML = '';
        tabla.innerHTML = '';

        datos.forEach(c => {
            lista.innerHTML += `<p><b>${c.autor}</b> (${c.fecha}):<br>${c.mensaje}</p><hr>`;
            tabla.innerHTML += `<tr>
                <td>${c.id}</td><td>${c.autor}</td><td>${c.mensaje}</td><td>${c.fecha}</td>
                <td><button onclick="borrarComentario(${c.id})">Eliminar</button></td>
            </tr>`;
        });
    } catch (e) {}
}

async function insertarComentario() {
    const mensaje = document.getElementById('nuevo-comentario').value;
    if (!mensaje.trim()) return;
    await fetch('PHP/getALL/insert/index.php', {
        method: 'POST',
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: "param=" + encodeURIComponent(JSON.stringify({mensaje}))
    });
    document.getElementById('nuevo-comentario').value = '';
    cargarComentarios();
}

async function borrarComentario(id) {
    await fetch('PHP/getALL/deleted/index.php', {
        method: 'POST',
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: "param=" + encodeURIComponent(JSON.stringify({id}))
    });
    cargarComentarios();
}

function crearSubtablaHoras(texto, titulo = 'Hora activación') {
    if (!texto || texto === 'Ninguna') {
        return 'Ninguna';
    }
    const filas = texto.split(',').slice(0, 3).map(h => `<tr><td>${h.trim()}</td></tr>`).join('');
    return `<table class="subtabla"><thead><tr><th>${titulo}</th></tr></thead><tbody>${filas}</tbody></table>`;
}

async function cargarSensores() {
    if (!sesionActiva) return;
    try {
        const res = await fetch('PHP/sensores.php?_=' + Date.now());
        const datos = await res.json();
        const jsonActual = JSON.stringify(datos);
        if (jsonActual === ultimoJsonSensores) return;
        ultimoJsonSensores = jsonActual;

        const tbodyUltimo = document.getElementById('tabla-sensores');
        if (datos.ultimo) {
            const d = datos.ultimo;
            tbodyUltimo.innerHTML = `<tr><td>${d.fecha}</td><td>${d.hora}</td><td>${d.puerta}</td><td>${d.temperatura_c}</td><td>${d.agua}</td><td>${d.fuego}</td></tr>`;
        } else {
            tbodyUltimo.innerHTML = '<tr><td colspan="6">Sin datos disponibles</td></tr>';
        }

        const tbodyMedias = document.getElementById('tabla-medias');
        tbodyMedias.innerHTML = '';
        if (datos.medias && datos.medias.length > 0) {
            datos.medias.forEach(m => {
                const subTemp = (m.temp_superada && m.temp_superada !== 'Ninguna')
                    ? `<div style="margin-top:6px;">${crearSubtablaHoras(m.temp_superada, 'Alerta > 32°C')}</div>`
                    : '';
                const lineaMax = (m.temp_max !== undefined && m.temp_max !== '-')
                    ? `<div style="margin-top:6px; font-size:13px;">Temp máx: <b>${m.temp_max}°C</b></div>`
                    : '';
                tbodyMedias.innerHTML += `<tr>
                    <td>${m.fecha}</td>
                    <td>${m.lecturas}</td>
                    <td>${m.temp_media}${subTemp}${lineaMax}</td>
                    <td>${m.puerta}</td>
                    <td>${crearSubtablaHoras(m.agua)}</td>
                    <td>${crearSubtablaHoras(m.fuego)}</td>
                </tr>`;
            });
        } else {
            tbodyMedias.innerHTML = '<tr><td colspan="6">Sin medias calculadas</td></tr>';
        }
    } catch (e) {}
}

comprobarSesion();
setInterval(() => {
    cargarSensores();
    cargarComentarios();
}, 3000);


// ==========================================
// FUNCIÓN PARA OBTENER TODOS LOS USUARIOS
// ==========================================
function cargarUsuarios() {
    if (!sesionActiva) return;

    fetch("./PHP/usuarios/index.php")
        .then(function (res) { return res.json(); })
        .then(function (response) {
            var tabla = document.getElementById('tabla-usuarios');
            tabla.innerHTML = '';
            if (response.msg == 'fail') return;
            for (var i = 0; i < response.data.length; i++) {
                var u = response.data[i];
                tabla.innerHTML += "<tr>" +
                    "<td>" + u.id + "</td>" +
                    "<td>" + u.usuario + "</td>" +
                    "<td><input type='password' id='pass-" + u.id + "' placeholder='Nueva contraseña'></td>" +
                    "<td>" +
                        "<button onclick='cambiarPassword(" + u.id + ")'>Cambiar contraseña</button> " +
                        "<button onclick='borrarUsuario(" + u.id + ")'>Eliminar cuenta</button>" +
                    "</td>" +
                "</tr>";
            }
        });
}

// ==========================================
// FUNCIÓN PARA INSERTAR UN NUEVO USUARIO
// ==========================================
function insertarUsuario() {
    var usuario = document.getElementById('nuevo-usuario').value;
    var password = document.getElementById('nueva-password').value;
    if (!usuario.trim() || !password.trim()) return;

    var paramData = {
        'usuario': usuario,
        'password': password
    };

    fetch("./PHP/usuarios/insert/index.php", {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: "param=" + encodeURIComponent(JSON.stringify(paramData))
    })
    .then(function (res) { return res.json(); })
    .then(function (response) {
        alert(response.msg);
        document.getElementById('nuevo-usuario').value = '';
        document.getElementById('nueva-password').value = '';
        cargarUsuarios();
    });
}

// ==========================================
// FUNCIÓN PARA CAMBIAR CONTRASEÑA POR ID
// ==========================================
function cambiarPassword(id) {
    var password = document.getElementById('pass-' + id).value;
    if (!password.trim()) return;

    var paramData = {
        'id': id,
        'password': password
    };

    fetch("./PHP/usuarios/update/index.php", {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: "param=" + encodeURIComponent(JSON.stringify(paramData))
    })
    .then(function (res) { return res.json(); })
    .then(function (response) {
        alert(response.msg);
        cargarUsuarios();
    });
}

// ==========================================
// FUNCIÓN PARA ELIMINAR UN USUARIO POR ID
// ==========================================
function borrarUsuario(id) {
    var paramData = {
        'id': id
    };

    fetch("./PHP/usuarios/deleted/index.php", {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: "param=" + encodeURIComponent(JSON.stringify(paramData))
    })
    .then(function (res) { return res.json(); })
    .then(function (response) {
        alert(response.msg);
        cargarUsuarios();
    });
}
