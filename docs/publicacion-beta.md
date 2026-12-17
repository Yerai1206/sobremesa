# Lanzamiento de Sobremesa

**Descripción corta:** Planifica tus comidas, aprovecha la nevera y prepara la compra del hogar.

**Descripción larga:** Decide qué cocinar a partir de los alimentos que tienes y del tiempo disponible. Organiza el menú semanal, ajusta las raciones y reúne los productos pendientes en la lista de compra. Consulta el gasto estimado antes de salir al supermercado. La beta se puede probar como invitado y guarda la actividad en el dispositivo.

**Invitación para participantes:** «¿Te gustaría probar Sobremesa con tu próxima compra? Entra como invitado, organiza tres comidas y cuéntanos qué paso te ahorró tiempo o te resultó confuso. Puedes elegir seguir gratis. Participar no implica contratar un plan».

| Material preparado | Uso |
| --- | --- |
| [Presentación oficial](../app-actual/web/conoce/index.html) | Entrada a la beta y comparación de planes |
| [Menú semanal](../app-actual/web/conoce/media/menu.jpg), [lista de compra](../app-actual/web/conoce/media/lista.jpg), [presupuesto](../app-actual/web/conoce/media/presupuesto.jpg) | Capturas reales con perfil temporal y datos de ejemplo |
| [Vídeo de presentación](../app-actual/web/conoce/media/presentacion.webm) | Tres pantallas comentadas con texto, sin audio |
| [Encuesta](../.github/ISSUE_TEMPLATE/planes-beta.yml) y [soporte](../.github/ISSUE_TEMPLATE/soporte-beta.yml) | Opiniones voluntarias e incidencias públicas |

## Distribución y actualizaciones

- **Web de escritorio y móvil.** Pages publica la presentación en la ruta `/sobremesa/conoce/`. Comprobar el acceso como invitado, precios mensual/anual, reproducción del vídeo y enlaces legales. El material promocional queda fuera de la descarga para uso sin conexión.
- **Beta Android.** El flujo de GitHub Actions conserva el APK de depuración durante 14 días. Los probadores con acceso a los artefactos pueden descargar el ZIP desde la ejecución. Las firmas de depuración de distintos ejecutores pueden variar. Para distribuir por Google Play, usar un AAB con clave de subida estable fuera del repositorio. El proyecto aún usa firma de depuración.
- **Google Play.** Preparar ficha en español, capturas desde el Android objetivo, clasificación de contenido, seguridad de datos, enlace de privacidad y soporte privado. Confirmar en Play Console los requisitos de prueba de la cuenta concreta. Para las cuentas personales nuevas sujetas al requisito, Google describe 12 participantes inscritos durante 14 días continuos antes de solicitar producción. [Requisitos de prueba](https://support.google.com/googleplay/android-developer/answer/14151465) · [Firma de aplicaciones](https://developer.android.com/studio/publish/app-signing)
- **iOS posterior.** Crear y revisar el objetivo iOS en macOS, permisos de cámara y fotos, identificador, firma y declaraciones de privacidad. Preparar capturas nativas y distribuir por TestFlight antes de solicitar revisión de tienda. [TestFlight](https://developer.apple.com/testflight/)
- **Soporte.** Clasificar incidencias por versión, plataforma, impacto y pasos reproducibles. Para un fallo que afecte a datos, detener la distribución de esa versión y corregir antes de reanudarla. El repositorio público sirve para casos ficticios. El titular debe facilitar un canal privado para incidencias personales.
- **Actualizaciones.** Mantener versión y número de compilación en `pubspec.yaml`. Antes de una distribución de tienda, incrementarlos, verificar migraciones con una copia de la versión anterior y documentar cambios observables. Identificar las betas web/CI con el commit y el número de ejecución.
- **Antes de cobrar.** Confirmar identidad del titular, correo privado, política y condiciones finales, base jurídica por tratamiento, países, derechos, renovación, cancelación, impuestos, comisiones y licencias pendientes. Para la venta, elegir un alojamiento compatible con la actividad comercial prevista. [Límites de GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) · [Orientación de la AEPD](https://www.aepd.es/derechos-y-deberes/cumple-tus-deberes/deber-de-informar)

## Revisión de procedencia

| Material del proyecto | Evidencia y decisión |
| --- | --- |
| Capturas y vídeo de presentación | Generados a partir de la propia beta. El menú contiene nombres y valores de ejemplo. Las creatividades muestran la interfaz. |
| Roboto y Young Serif | Los avisos OFL constan en `assets/fonts/*-OFL.txt`. Conservarlos con las fuentes. |
| Precios de tuTándem | CSV empaquetado. El proveedor permite reutilización comercial con atribución CC BY 4.0. Ya hay crédito en el catálogo. Identificar transformaciones y fecha en cada distribución de datos. [Fuente y licencia](https://tutandem.es/datos) |
| Open Food Facts | Base identificada como ODbL en la app. Revisar por separado las obligaciones de la base derivada y de las imágenes antes de redistribuir un catálogo o creatividades. [Condiciones](https://world.openfoodfacts.org/terms-of-use) |
| Ciqual | ANSES exige indicar fuente y versión bajo Licence Ouverte. El JSON local es un subconjunto sin versión visible en el archivo. Verificar el origen exacto del extracto antes de asignarle una edición. [Condiciones de Ciqual](https://ciqual.anses.fr/cms/fr/mentions-legales) |
| Recetas adaptadas, p. ej. `lib/imported_recipes.dart` | El comentario de adaptación de raciones no identifica autor ni licencia del texto. Inventariar origen por receta, verificar permiso o sustituir instrucciones por redacción propia antes de distribuir un recetario comercial. |
| Fotos y vídeos de recetas, atlas de productos, imágenes de tiendas y marcas | La presencia de un archivo o una URL no acredita derechos de explotación. Conservar evidencia de creación propia o permiso por recurso, incluyendo logotipos y material de fabricantes. La revisión de estos derechos queda abierta. |
| Dependencias y lectores descargados | Revisar los avisos del binario Flutter y las versiones de ZXing y Tesseract que carga la web. Conservar atribuciones aplicables antes de empaquetarlos para tiendas. |
