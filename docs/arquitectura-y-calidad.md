# Arquitectura y calidad de Sobremesa

La aplicación mantenida es `app-actual/`. La compilación que publica GitHub Pages parte de ese directorio. Para trabajar en VS Code, abre esa carpeta y usa la extensión de Flutter. El manual visual existente está en `manual-identidad.html`.

## Dónde cambiar cada cosa

| Área | Código y responsabilidad |
| --- | --- |
| Presentación | Las pantallas y la navegación viven en `lib/`. Los componentes que utilizan varias pantallas se agrupan en `lib/widgets/`. |
| Dominio | `lib/domain/pantry_balance.dart` reúne lotes por alimento y descuenta existencias pesables antes de estimar el coste. Las recetas conservan las cantidades originales por número de raciones. |
| Datos | `lib/data/product_catalog.dart` agrupa solicitudes concurrentes y limita la caché en memoria. `lib/data/account_sync.dart` gestiona sesiones y revisiones de documentos. |
| Estado y persistencia | `FoodJournal` notifica cambios y serializa las escrituras. La despensa, la planificación y el diario conservan sus formatos locales versionados en SharedPreferences. La separación en módulos es incremental. |
| Datos compartidos | La migración de `supabase/migrations/` define hogares, miembros y documentos. La interfaz de autenticación sigue aplazada. |

La web puede volver a arrancar sin red después de una primera visita completa. El trabajador de servicio guarda los recursos estáticos de cada versión, incluido el motor de Flutter. Las consultas de usuarios, las respuestas de autenticación y los vídeos quedan fuera de esa caché. Los datos del invitado permanecen en el almacenamiento de la aplicación. Las fichas externas de producto requieren red para su primera consulta. El catálogo incluido con la aplicación está disponible localmente.

El diario conserva una revisión anterior tras un guardado correcto, cuando hay espacio disponible. Si falla la lectura, la pantalla de apertura permite recuperar esa revisión. La exportación JSON de Ajustes permite al usuario conservar una copia externa. El borrado local incluye la copia del diario.

## Backend y herramientas

Para el prototipo se conserva el adaptador Supabase y la base PostgreSQL existente. Su modelo relacional permite comprobar la pertenencia al hogar en la misma operación que modifica el documento. El plan gratuito debe revisarse con mediciones de espacio, usuarios activos y transferencia antes de activar la sincronización en producción. [Límites de Supabase](https://supabase.com/docs/guides/platform/billing-on-supabase)

Firestore es una alternativa viable si se rediseñan las reglas y revisiones por documento. Su cuota gratuita incluye 1 GiB de datos, 50.000 lecturas y 20.000 escrituras diarias. Para comparar costes en Sobremesa habría que medir cuántas lecturas provoca abrir y sincronizar un hogar. [Cuotas de Firestore](https://firebase.google.com/docs/firestore/quotas)

La aplicación consulta Open Food Facts para productos por código de barras y utiliza también referencias empaquetadas. El cliente utiliza una clave pública para el servicio de cuentas. Las credenciales de administración y de firma Android pertenecen al entorno de despliegue. Una migración local a SQLite queda sujeta al crecimiento observado de los datos y al coste de mantener una migración compatible en web.

## Verificación reproducible

Desde `app-actual/`, ejecuta `flutter test`, `flutter build web --release --base-href /sobremesa/` y `node tool/build_offline.mjs`. Para probar el arranque en desconexión, configura `BROWSER_PATH` con Chrome o Edge y ejecuta `node tool/test_offline.mjs`. Esta prueba necesita Node con WebSocket integrado y utiliza un perfil temporal vacío. Para los permisos, `psql -f supabase/test/permissions.sql` desde la raíz prepara dos usuarios ficticios en una base PostgreSQL de pruebas vacía. El flujo de Pages ejecuta las pruebas antes de desplegar.

Las pruebas de widgets recorren las secciones principales con letra grande a 320, 430, 820 y 1440 píxeles de ancho. Las pruebas funcionales cubren compras, planificación, objetivos, restricciones, perfil, actividad y conversación. Las regresiones técnicas comprueban lotes grandes, importes desconocidos, raciones, demoras, reintentos y recuperación de datos. Una prueba de widgets comprueba el diseño y las interacciones programadas. La legibilidad al cocinar y la facilidad para entender los pasos requieren observación con participantes.

## Sesiones con personas mayores y familias

Con consentimiento, utiliza un hogar ficticio y pide completar tres tareas sin indicar qué botón pulsar.

1. Encontrar una comida para tres personas con los alimentos de la despensa.
2. Cambiar una comida del menú y comprobar la lista de compra.
3. Activar letra grande, localizar el historial y regresar a Inicio.

Anota para cada tarea si se completó sin ayuda, en qué paso hubo dudas y qué palabra o control resultó confuso. Pregunta qué paso eliminaría la persona. Para compartir observaciones desde Perfil → Ajustes → Enviar comentarios, utiliza la plantilla «Observación de uso» en GitHub. Evita publicar identificadores o datos nutricionales personales. Las sesiones con personas reales y las pruebas sobre un dispositivo Android físico quedan pendientes.
