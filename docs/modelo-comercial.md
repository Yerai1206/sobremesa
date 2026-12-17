# Propuesta de negocio de Sobremesa

La beta permite usar la aplicación como invitado. El modelo propuesto financia funciones de planificación y análisis. Se mantienen gratuitas la gestión manual, las recetas básicas, el escáner de productos, el hogar básico y la gestión de datos. No hay anuncios, venta de datos, paywall inicial, cobros ni renovación de prueba en esta versión. La matriz y los cupos que verán los usuarios están en [la página de planes](../app-actual/web/conoce/index.html).

| Modalidad propuesta | Mes | Año por adelantado | Ahorro frente a 12 pagos mensuales |
| --- | ---: | ---: | ---: |
| Individual | 3,99 € | 39,90 € | 7,98 € (16,7 %) |
| Familiar, hasta seis miembros | 5,99 € | 59,90 € | 11,98 € (16,7 %) |

El abono mensual permite probar el valor del plan durante un periodo corto. El anual equivale a diez mensualidades. El familiar comparte una suscripción y los cupos de servicios con coste por hogar. La sincronización entre cuentas y el asistente generativo requieren pruebas antes de venderse. Los topes publicados son hipótesis. No se anuncian usos ilimitados. Como referencia de mercado, Samsung Food+ ofrece planes mensuales y anuales por 6,99 y 59,99 USD, sujetos a región. No son precios trasladables directamente a España. [Precios publicados por Samsung](https://support.samsungfood.com/hc/en-us/articles/32709269852052-What-s-Included-in-Your-Samsung-Food-Subscription)

## Coste mensual por usuario activo

Escenario ilustrativo en euros, sin facturas ni conversiones de divisa implícitas. Supone 25 € fijos de infraestructura, 0,02 € por usuario activo en almacenamiento y transferencia, y 0,12 € de soporte por usuario (1 consulta por cada 50 activos, 12 minutos por consulta a 30 €/hora). La lectura local de tickets y el asistente de reglas tienen 0 € de inferencia remota. Para simular IA futura se reservan 0,20 € por suscripción de pago. Esta provisión debe sustituirse por coste medido por petición y cupo. El modelo excluye desarrollo, adquisición y remuneración del fundador.

| Usuarios activos | Suscripciones de pago supuestas | Coste mensual | Coste por activo |
| ---: | ---: | ---: | ---: |
| 100 | 5 | 40,00 € | 0,400 € |
| 1.000 | 50 | 175,00 € | 0,175 € |
| 10.000 | 500 | 1.525,00 € | 0,153 € |

Fórmula: 25 + activos × 0,14 + suscripciones × 0,20. Con cuatro activos por familia y 1.000 activos en total, el coste asignado de un hogar premium sería 4 × (0,025 + 0,14) + 0,20 = 0,86 €/mes. El ingreso bruto mensual equivalente del plan familiar anual sería 59,90 / 12 = 4,99 €. Para obtener margen deben descontarse impuestos aplicables, comisiones reales del canal, reembolsos y costes de adquisición. Antes de activar pagos, revisar tarifas de infraestructura y condiciones del canal. [Supabase](https://supabase.com/pricing) · [Comisiones de Google Play](https://support.google.com/googleplay/android-developer/answer/112622)

## Validación de demanda

Invitar primero a 12 adultos que planifiquen o compren comida, con hogares individuales y compartidos. Pueden entrar directamente a la web y conservar los datos en su dispositivo. Tras siete días, pedir que elijan en la encuesta una modalidad, expliquen el motivo y señalen un límite molesto. Registrar por separado participantes invitados, quienes terminan la tarea y quienes responden. Las respuestas públicas son voluntarias y sesgadas hacia usuarios de GitHub. Ofrecer la misma encuesta en una sesión moderada a quienes prefieran responder sin cuenta, anotando solo recuentos anónimos con su permiso.

Revisar el diseño si una función básica impide probar la aplicación. Contrastar las elecciones de precio con entrevistas y, más adelante, con compras consentidas. Separar intención declarada y conversión real. Aún no se han recogido respuestas ni ingresos.

Canales concretos para la primera ronda: usuarios de la beta desde Ajustes, asociaciones de familias que acepten una sesión voluntaria y programas de alfabetización digital de [Somos Digital](https://somos-digital.org/). Para pruebas de Android e iOS, valorar [Beta Family](https://betafamily.com/) y revisar coste y condiciones antes de contratar. No se ha contactado a terceros.
