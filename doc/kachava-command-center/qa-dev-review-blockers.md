# Matriz de prueba manual: bloqueantes de la revisión + sincronización con Cloudbeds

PR #3 (`bugfix/rebuild-nightly-entitlements-on-date-change`), en dev desde el 2026-12-12.

## 1. Preparación
- Command Center: https://kachava-lux-admin.web.app (staff HOST_ADMIN). Portal huésped: https://kachava-lux-guest-experience.web.app.
- Cloudbeds: acceso a la propiedad conectada para crear, editar y cancelar reservas.
- Settings › Cloudbeds › **Regla VPO**: plan "KACHAVA LUX VACATION PACKAGE", código "KACHAVAVPO" (ya cargada).
- Paquetes Standard y VPO con servicios configurados en Services (desayuno diario, etc.); sin eso el renglón "Paquete" no aparece.
- Después de cada cambio en Cloudbeds: Reservations › **Sync with Cloudbeds** y, si hace falta, el botón Refresh.
- Para cada caso anota: fecha, ID de reserva de Cloudbeds, resultado (PASS/FAIL) y captura si falla.

## 2. Casos
| ID | Área | Objetivo | Pasos | Resultado esperado | Estado |
|---|---|---|---|---|---|
| QA-01 | Noches | Al alargar la estancia se recalculan los beneficios por noche | 1. Reserva VPO de 4 noches en Cloudbeds, sync y asígnala a una villa. 2. Anota "Paquete: X de Y usados" en el Resumen. 3. En Cloudbeds cambia la salida a 5 noches. 4. Sync | Fechas nuevas en la estancia; Y sube según los servicios diarios (p. ej. +1 desayuno); X no cambia | |
| QA-02 | Noches | Al acortar se conservan los usos ya hechos | 1. En la estancia de QA-01 registra 1 desayuno usado. 2. En Cloudbeds baja a 3 noches. 3. Sync | Y baja; el desayuno usado sigue contado (X igual) | |
| QA-03 | Noches | Fechas que chocan con otra estancia no se aplican | 1. Mueve en Cloudbeds la reserva a fechas ocupadas en la misma villa. 2. Sync | Aviso "Las fechas cambiadas en Cloudbeds se cruzan con otra estancia"; fechas y paquete sin cambios; alerta en Notificaciones | |
| QA-04 | Fotos | Cada huésped guarda su propia foto de pasaporte (iPhone) | 1. Estancia de 2 huéspedes. 2. En el portal, desde un iPhone, check-in digital: sube foto de pasaporte para cada huésped (iOS las llama "image.jpg"). 3. En el Command Center, "Ver pasaporte" de cada huésped | Dos fotos distintas; ninguna reemplaza a la otra | |
| QA-05 | Fotos | La misma foto no sirve para dos huéspedes | 1. Intenta enviar el check-in con la misma foto ya subida asignada a dos huéspedes (vía API o si la app lo permite) | Rechazo: "Each guest needs their own passport photo" | |
| QA-06 | Plan | Standard → VPO desde Cloudbeds | 1. Estancia ligada con plan Standard. 2. En Cloudbeds cambia el plan a "KACHAVA LUX VACATION PACKAGE". 3. Sync | Plan "Paquete VPO"; "Paquete" muestra los servicios VPO; los usos de servicios que también están en VPO se mantienen | |
| QA-07 | Plan | VPO → Standard desde Cloudbeds | 1. Revierte en Cloudbeds a la tarifa estándar. 2. Sync | Plan Standard; las inclusiones solo VPO salen del paquete (también sus usos); los servicios comunes conservan sus usos | |
| QA-08 | Plan | Reserva con código KACHAVAVPO | 1. Reserva nueva con el link promocional (#promo=KACHAVAVPO). 2. Sync. 3. Por asignar › asígnala | La estancia nace como VPO | |
| QA-09 | Plan | En estancias de Cloudbeds el plan no se edita a mano | 1. Abre una estancia ligada (etiqueta "Cloudbeds #…") › Resumen | Plan de tarifa sin selector; el ícono (i) dice "Definido en Cloudbeds". En una reserva manual el selector sí aparece | |
| QA-10 | Regla VPO | La regla se guarda y se limpia | 1. Settings › Cloudbeds. 2. Escribe " kachavavpo " y una línea repetida o vacía. 3. Guardar regla. 4. Recarga | "Guardado"; tras recargar: KACHAVAVPO en mayúsculas, sin espacios, repetidos ni vacíos | |
| QA-11 | Regla VPO | Límite de 20 por lista | 1. Pega 21 líneas en una lista. 2. Guardar regla | Error "Máximo 20"; no se guarda | |
| QA-12 | Regla VPO | Sin regla no se infiere VPO | 1. Vacía ambas listas y guarda. 2. Sync de una reserva VPO | La reserva queda Standard. **Vuelve a cargar la regla al terminar** | |
| QA-13 | Niños | Los niños de Cloudbeds no se dan por menores de 3 | 1. Reserva en Cloudbeds de 2 adultos + 1 niño. 2. Sync. 3. Por asignar | Columna de huéspedes "2 / 1*" y nota "* Edad de los niños por confirmar"; el panel dice "2 / 1 niño (edad por confirmar)" | |
| QA-14 | Niños | Aviso y alerta al asignar | 1. Asigna la reserva de QA-13. 2. Abre la estancia y Notificaciones | Aviso "Confirma la edad de 1 niño (solo menores de 3 son gratis)"; adultos 2, menores de 3 en 0; una alerta "…confirm the children's ages" | |
| QA-15 | Niños | El Resort Host confirma y el aviso se va | 1. En la estancia edita adultos / menores de 3 y guarda. 2. Sync de nuevo | Aviso desaparece y no vuelve mientras Cloudbeds no cambie el número de niños | |
| QA-16 | Niños | Las 8 villas tienen la misma capacidad | 1. En cualquier villa (p. ej. Villa 101) intenta 7 adultos. 2. Intenta 6 adultos + 3 menores de 3. 3. Intenta 6 adultos + 2 menores de 3 | 1: "Máximo 6 adultos". 2: "Máximo 2 menores de 3". 3: se acepta | |
| QA-17 | Niños | Check-in con niños por confirmar | 1. Antes de QA-15, check-in digital con 3 personas (2 adultos + el niño) | Acepta hasta adultos + niños por confirmar | |
| QA-18 | Sync | Cancelación en Cloudbeds llega con Sync manual | 1. Cancela en Cloudbeds una reserva ligada. 2. Sync | Estancia "Cancelada"; el contador del resumen de sync sube | |
| QA-19 | Sync | Cancelación llega sola al día siguiente | 1. Cancela en Cloudbeds otra reserva ligada por la tarde. **No** pulses Sync. 2. Al día siguiente después de las 06:00 (Cancún) abre la estancia | Estancia "Cancelada" sin intervención | |
| QA-20 | Sync | Un Sync manual de noche no salta la corrida de las 06:00 | 1. Pulsa Sync por la noche. 2. Al día siguiente: Settings › Cloudbeds | "Última sincronización" ≈ 06:00 de ese día; Estado OK; sin "Último error" | |
| QA-21 | Sync | La sincronización diaria no falla por estancias ya iniciadas | 1. Con huéspedes in-house (llegada en el pasado), revisa Settings › Cloudbeds tras la corrida de 06:00 | Estado OK (antes daba "No rate found") | |

## 3. Fuera de alcance / pendientes
- Fotos de pasaporte que se pisaron antes del 2026-12-12 no se recuperan; hay que volver a subirlas.
- Fase 2 (orígenes de Cloudbeds e inclusiones por origen) y contraseñas Wi-Fi fuera del código: siguiente PR.

## 4. Automatizado (referencia)
Backend `npm test` 1297 pasan (`test/e2e/pms-sync.e2e.spec.ts`, `test/unit/pms-stay-sync.spec.ts`, `test/unit/storage-signer.adapter.spec.ts`, `test/unit/check-in-party.spec.ts`); Command Center `flutter test` 601 pasan (`test/cloudbeds/*`).
