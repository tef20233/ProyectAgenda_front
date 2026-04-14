# Electiva Movil

Frontend Flutter para consumir el backend de eventos con JWT, permisos por rol y módulos administrativos.

## Ejecutar

1. Instala dependencias:

```bash
flutter pub get
```

Si `flutter` no existe en PATH, usa:

```bash
C:\Users\stefh\.puro\envs\stable\flutter\bin\flutter.bat pub get
```

2. Verifica que tu backend responda en tu PC:

```bash
http://localhost:3000/api-docs/
```

3. En LDPlayer, crea el puente ADB para backend local:

```bash
adb -s emulator-5554 reverse tcp:3000 tcp:3000
```

4. En desarrollo local, la app usa estas URLs por defecto:

- Android debug: `http://127.0.0.1:3000/api/v1`
- Web / Windows / otros debug: `http://127.0.0.1:3000/api/v1`

5. Si quieres forzar otra URL base del backend:

```bash
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
```

Notas para LDPlayer:
- Con `adb reverse`, usa `127.0.0.1`.
- El default Android debug del proyecto asume backend local accesible en `127.0.0.1`.
- Si no conecta, usa la IP LAN de tu maquina:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.25:3000/api/v1
```

## Módulos implementados

- Dashboard publico inicial (sin login obligatorio) con busqueda/exploracion.
- Login y registro como accesos secundarios desde dashboard publico.
- Login + estado de sesión persistente.
- Expiración de sesión (401) y pantalla de acceso denegado (403).
- Home con menú por permisos.
- Sites: listar, crear, editar, eliminar y detalle con eventos.
- Events: listar, crear, editar, eliminar y agenda por timeline.
- Agendas: crear, editar y eliminar por ID.
- Tickets: comprar, listar, mostrar QR y validar.
- Notifications: listar, filtrar no leídas, crear y marcar como leída.
- Surveys: crear, listar, responder y ver respuestas.
- Security: roles, permisos y asignación de permisos a roles.
- API Explorer para pruebas manuales.

## Notas de backend detectadas en pruebas reales

- `sites`, `events`, `agendas` responden correctamente.
- En este entorno, `tickets`, `notifications` y `surveys` devolvieron error de tabla inexistente en base de datos (`status 400`). El frontend ya maneja esos errores sin romper la app.

## Catalogo publico profesional (recomendado)

- `Inicio` y `Explorar` de invitado ahora intentan consumir endpoints publicos:
  - `GET /public/events` (o `GET /public/get-events`)
  - `GET /public/sites` (o `GET /public/get-sites`)
- Si el usuario ya esta autenticado, el frontend permite fallback a rutas protegidas (`/events/get-events`, `/sites/get-sites`) para facilitar migracion.
- Si no existen rutas publicas en backend, el dashboard invitado mostrara mensaje claro y no inventara datos.
