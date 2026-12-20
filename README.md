# Agenda Académica en la Nube — Actividad Formativa #1

Aplicación móvil desarrollada en **Flutter** con **Firebase Authentication** y **Cloud Firestore** para gestionar tareas académicas con soporte *offline-first*, aislamiento estricto por usuario mediante reglas de seguridad y pruebas automatizadas.

## Estructura del repositorio

- `agenda_academica/`: Aplicación Flutter (Android / Web).
  - `lib/models/tarea.dart`: Modelo de dominio `Tarea` y validaciones.
  - `lib/services/auth_service.dart`: Autenticación con Firebase Auth + modo demo local.
  - `lib/services/task_repository.dart`: Repositorio CRUD con Cloud Firestore (persistencia offline habilitada) + modo demo local.
  - `lib/services/connectivity_service.dart`: Detección de conectividad con `connectivity_plus`.
  - `lib/screens/login_screen.dart`: Pantalla 1 — Inicio de sesión y registro.
  - `lib/screens/tasks_screen.dart`: Pantalla 2 — Listado de tareas, filtros y banner offline.
  - `lib/screens/task_form_screen.dart`: Pantalla 3 — Formulario de creación/edición.
  - `test/agenda_academica_test.dart`: Pruebas automatizadas de los 6 escenarios obligatorios.
- `firestore.rules`: Reglas de seguridad de Cloud Firestore (`usuarios/{uid}/tareas/{tareaId}`).
- `Agenda_Academica_Nube_Presentacion.pptx`: Presentación de exposición con justificación, modelo de datos, bocetos, evidencias de pruebas y reflexión técnica.

## Modelo de datos (Cloud Firestore)

Colección: `usuarios/{uid}/tareas/{tareaId}`

| Campo | Tipo | Propósito |
| --- | --- | --- |
| `id` (ID del documento) | `string` | Distinguir cada tarea |
| `propietario` | `string` (`uid`) | Vincular la tarea con su usuario |
| `titulo` | `string` (1–200 chars) | Describir la actividad pendiente |
| `estado` | `string` (`pendiente` \| `completa`) | Indicar si está pendiente o completa |
| `fechaLimite` | `timestamp` | Registrar cuándo debe entregarse |
| `actualizadoEn` | `timestamp` | Auditoría y control de sincronización |

## Seguridad (sin credenciales secretas)

- Este repositorio **no contiene credenciales secretas ni llaves privadas** (`firebase_options.dart` usa valores de plantilla).
- Para conectar con tu propio proyecto Firebase:
  1. Instala FlutterFire CLI: `dart pub global activate flutterfire_cli`
  2. Ejecuta `flutterfire configure` dentro de `agenda_academica/`.
  3. Cambia `DefaultFirebaseOptions.isConfigured => true` en `lib/firebase_options.dart`.
  4. Despliega las reglas de seguridad: `firebase deploy --only firestore:rules`.

## Ejecución y pruebas

```bash
cd agenda_academica
flutter pub get
flutter analyze
flutter test
flutter run
```
