# Hardpoint: spec de UI/UX

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/A97VQcgMz2Bgc4wsECbGBD). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

La UI tiene dos registros con un mismo sistema de tokens: señalética industrial a pie en la base (bahías, Taller, Hangar) y pantalla de cabina dentro del Armazón. Todo se construye con el sistema de Styling nativo de Roblox, componentes probados en UI Labs y adaptación por tipo de entrada, no por dispositivo.

## Decisiones

Cuatro decisiones definen el resto del documento. RAccess17 las decidió el 14 de diciembre de 2026: U1 = C, U2 = C, U3 = A y U4 = B.

### U1. Dirección visual

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Cabina en todo | Todo el juego usa pantalla de fósforo ámbar sobre negro, con líneas finas | Identidad muy fuerte y fácil de mantener | Cansa en menús largos como el Taller; la base parece una terminal |
| B. Táctico limpio | Blanco y cian, líneas finas, estilo militar moderno | Muy legible | Es el look más cercano al HUD de Titanfall y a cientos de juegos sci-fi: el más genérico y el de más riesgo de parecer copia |
| C. Dos registros | A pie en la base: señalética de hangar industrial (bahías numeradas, placas de acero, franjas amarillo y negro, texto estarcido, etiquetas de inventario). En el Armazón: pantalla de cabina en luz naranja | La UI separa los dos momentos del loop: la base es el taller donde preparas la máquina, el combate es dentro de ella | Algunos componentes necesitan dos variantes de estilo |

**Decidido: C.** Con el sistema de Styling nativo, un registro es solo un tema de tokens distinto, así que el costo extra es bajo. Además nace de la paleta ya decidida (acero, amarillo de obra y luz de cabina) en vez de imitar otro juego.

**Luz de cabina (detalle de RAccess17).** La luz naranja de cabina solo está encendida al subir al Armazón. Cuando la pantalla principal termina de inicializarse, esa luz se apaga y la cabina queda iluminada solo por la pantalla. En Roblox se hace con una SurfaceLight en la cara del monitor que toma el color y el brillo de lo que se ve, y que también parpadea cuando hay estática por daño.

### U2. Dónde vive el HUD de combate

La cámara de combate es en primera persona desde la cabina, y la cabina no tiene ventanas: el Operador ve el exterior en pantallas que muestran lo que captan los sensores (decidido en los threads de combate y arte). La tercera persona solo aparece en la llegada, la killcam, la destrucción y el Hangar.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Una sola pantalla plana | Toda la vista es un ScreenGui limpio; la cabina casi no se ve | Legible y simple | Pierde la idea de "miro por sensores" que define al Armazón |
| B. Todo en pantallas 3D | Vista e información en pantallas físicas de la cabina (SurfaceGui) | Máxima inmersión | Ilegible en móvil, una cabina con pantallas por torso, peor rendimiento |
| C. Pantalla principal más pantallas auxiliares | La vista del mundo es la pantalla principal de sensores: un ScreenGui con lo crítico (Integridad, munición o calor del arma, retícula, cargas de dash), enmarcado por los biseles 3D del monitor. Lo secundario (minimapa, marcador, racha) va en pantallas auxiliares físicas. El daño se ve como estática en la pantalla del sensor afectado | Legible donde importa, y la cabina sin ventanas se siente real | Hay que diseñar 2 o 3 pantallas auxiliares por clase de chasis |

**Decidido: C.** Sin ventanas, el HUD ya no finge estar "en el cristal": es la interfaz de un monitor de sensores, y eso justifica cada línea, ruido y fallo que muestre. El HUD no se balancea por su cuenta: el balanceo lo pone la cámara de la cabina, y sumar los dos marea.

### U3. Framework de UI

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. React (react-lua por Wally) | Componentes con estado, igual que React web | El más documentado; UI Labs lo soporta; Claude Code lo escribe con menos errores | Más verboso |
| B. Fusion | Estado reactivo con objetos de valor | Popular y conciso | Su API cambió mucho entre versiones y Claude tiende a mezclar sintaxis vieja y nueva |
| C. Vide | Reactivo y muy ligero | Rápido y limpio | Pocos ejemplos públicos: más errores al generar código |
| D. Sin framework | Instancias hechas en Studio más scripts | Simple al inicio | Inventario, Hangar y tienda con mucho estado terminan en código espagueti |

**Decidido: A, con el Styling nativo para colores, fuentes y estados.** React se encarga de la estructura y el estado; las hojas de estilo se encargan del look, así cambiar de registro no toca componentes. Confirmado por RAccess17 en el thread de arquitectura técnica: react-lua con Charm para el estado.

### U4. Tipografía

Solo se pueden usar las fuentes del catálogo de Roblox.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Una condensada | Roboto Condensed para todo | Sobria y segura | Poca personalidad |
| B. Trío técnico | Sarpanch para títulos cortos, Roboto Condensed para texto, Roboto Mono para números | Títulos con carácter y números que no "bailan" al cambiar | Tres fuentes que disciplinar |
| C. Ancha sci-fi | Michroma para todo | Se lee "futurista" al instante | Es el cliché sci-fi y ocupa mucho ancho en móvil |

**Decidido: B.** La fuente monoespaciada en contadores de Créditos, munición y temporizadores es lo que más se nota en un HUD que se siente profesional.

## Señales de UI genérica prohibidas

Una UI se ve "vibecodeada" cuando acepta los valores por defecto de Roblox y de las plantillas de IA. Cada fila es una señal concreta y lo que la sustituye; Claude Code debe revisar esta tabla antes de entregar cualquier pantalla.

| Señal genérica | Qué se usa en su lugar |
| --- | --- |
| UICorner con radio grande en todo | Esquinas rectas o cortadas en diagonal (chaflán); UICorner solo de 2 px en chips pequeños |
| Gotham o Builder Sans en negrita como única fuente | El trío tipográfico de U4 |
| TextScaled en todos los textos | Tamaños fijos de la escala tipográfica, ajustados por StyleQuery |
| Botones verdes "COMPRAR" y rojos "CERRAR" con degradado | Botón primario amarillo de obra sin degradado; cerrar es un icono discreto con atajo visible |
| Emojis o iconos del catálogo gratuito | Un set propio de iconos de línea de 2 px en una sola rejilla de 24 px |
| Sombras difusas y brillos sobre todo | Separación por bordes de 1 px y cambios de tono; un solo brillo para lo que exige atención |
| Animaciones elásticas ("bounce") al abrir menús | Movimiento corto y mecánico: deslizar con Quad o Linear de 120 a 180 ms, más un parpadeo de encendido |
| Pop-ups centrados que tapan todo | Paneles laterales que dejan ver el mundo; modal solo para confirmar gastos grandes |
| Notificaciones con colores arcoíris | Una línea de registro de sistema con prefijo ("SYS", "FAB", "ALERTA") y un único color por gravedad |
| Barras de vida redondeadas con degradado verde a rojo | Barras segmentadas por bloques, con marca de daño reciente que se vacía con retraso |
| Textos genéricos ("¡Increíble!", "Cargando...") | Microcopy de máquina: "CALIBRANDO SERVOS", "PLANO REGISTRADO: MOTOR TURBO MK1" |
| Mezclar unidades a ojo (Scale y Offset sin regla) | Rejilla de 4 px en Offset dentro de contenedores con UIScale, ver Multiplataforma |

## Sistema visual

Todo valor visual sale de un token del Styling nativo; ningún componente escribe un color, fuente o tamaño directo. Los acentos salen de la paleta del spec de dirección de arte, para que UI y modelos hablen el mismo idioma; si esa paleta cambia, cambian estos tokens.

### Estructura de hojas de estilo

1. **Tokens** (StyleSheet global): colores base, escala de espaciado, escala tipográfica, duraciones.
2. **Tema Base** y **Tema Cabina** (StyleDerive de Tokens): asignan los tokens de rol (fondo, texto, acento, borde) para cada registro.
3. **Componentes** (StyleDerive del tema): reglas por etiqueta, como `.BotonPrimario` o `.Panel`, con estados Hover y Press y transiciones.

Roblox aplica una sola hoja por árbol, así que el ScreenGui del HUD se enlaza al tema Cabina y los menús a pie al tema Base.

### Color

| Token | Hex | Uso |
| --- | --- | --- |
| `acero900` | #14171A | Fondo de paneles |
| `acero700` | #2A3036 | Superficie elevada, filas alternas |
| `acero500` | #4A4F55 | Bordes de 1 px, texto deshabilitado; mismo acero que los modelos |
| `acero200` | #C9CED2 | Texto principal en Base |
| `amarilloObra` | #D9A43A | Acento y acción primaria en Base; mismo amarillo que la maquinaria |
| `luzCabina` | #FF8A3D | Texto e indicadores del HUD; misma luz que la cabina de los modelos |
| `luzCabinaTenue` | #8A5530 | Información secundaria del HUD |
| `alarma` | #E5484D | Daño crítico, enemigo |
| `aliado` | #3FA7D6 | Compañeros de equipo |
| `estable` | #7FB069 | Confirmaciones; verde oliva, nunca verde lima |

El acento se usa en un solo elemento por pantalla: la acción principal. Si todo es amarillo, nada destaca.

### Tipografía

Escala a la resolución de referencia de 1920 × 1080; UIScale la ajusta en otras pantallas.

| Token | Fuente | Tamaño (px) | Uso |
| --- | --- | --- | --- |
| `tDisplay` | Sarpanch | 32 | Títulos de pantalla, siempre en mayúsculas y cortos |
| `tTitulo` | Sarpanch | 22 | Títulos de panel |
| `tCuerpo` | Roboto Condensed | 16 | Texto general |
| `tEtiqueta` | Roboto Condensed Medium | 13 | Etiquetas en mayúsculas con espaciado amplio |
| `tNumero` | Roboto Mono | 18 | Precios, estadísticas |
| `tNumeroGrande` | Roboto Mono | 28 | Créditos, munición, temporizadores |

### Espaciado, bordes y formas

- Rejilla de 4 px: solo se usan 4, 8, 12, 16, 24, 32 y 48.
- Bordes con UIStroke de 1 px; el foco de mando usa 2 px en el color de acento.
- Forma firma: rectángulo con dos esquinas opuestas cortadas a 45° (8 px). Se dibuja con imágenes de 9 cortes (ImageLabel con ScaleType Slice), porque Roblox no recorta formas. Hace falta un set pequeño: panel, botón, chip y esquineras de encuadre.
- Franja de seguridad amarilla y negra en mosaico (ScaleType Tile) solo en el pie de paneles de Base y en zonas de peligro.
- Los PNG de 9 cortes se generan con un script y se suben como assets; no requieren Blender ni programas de dibujo.

### Movimiento

| Token | Duración | Uso |
| --- | --- | --- |
| `mRapido` | 90 ms | Hover y pulsado (transiciones del Styling) |
| `mBase` | 150 ms | Abrir o cerrar paneles: deslizar 12 px y aparecer con CanvasGroup |
| `mLento` | 240 ms | Cambio de pantalla completa |

Las curvas son Quad Out o Linear, nunca Back ni Elastic. Al abrir un panel hay un parpadeo de encendido de dos fotogramas, que se desactiva con Movimiento reducido.

### Estética mercenaria

Los Operadores son mercenarios sin apoyo de gobiernos ni megacorporaciones, y sus Armazones son máquinas reutilizadas y reparadas con impresión 3D (SLS de metal, FDM de polímero) y maquinado CNC. La UI cuenta lo mismo: equipo funcional, remendado y sin lujo.

- **Pantallas desparejadas.** Cada pantalla auxiliar de la cabina tiene un tinte un poco distinto de `luzCabina` y una etiqueta de reparación, como si viniera de otra máquina.
- **Estática por daño.** Cuando una ranura recibe daño, la zona del HUD ligada a ese sensor muestra estática 0,3 s. En estado crítico queda un ruido leve permanente. Se hace con una textura de ruido que se desplaza, y con Movimiento reducido pasa a un oscurecimiento sin parpadeo.
- **Firmware de segunda mano.** El microcopy mezcla códigos y versiones ("FW 2.3 PARCHE", "SENSOR B REEMPLAZADO") en el registro y en el encendido.
- **Base de taller.** Paneles atornillados, cinta de marcar, texto estarcido y marcos con líneas de capa de impresión FDM en las imágenes de 9 cortes.
- **Límite.** El desgaste va solo en marcos, bordes y fondos, nunca encima de texto, números ni retícula. La legibilidad no se negocia.

## HUD del Armazón

El HUD de combate es la pantalla principal de sensores de una cabina sin ventanas. Deja el centro limpio para apuntar, pone lo crítico en las esquinas de esa pantalla con el tema Cabina (luz naranja sobre acero oscuro) y manda lo secundario a pantallas auxiliares físicas.

Mock-up aprobado como final: [docs/mockups/hud-cabina.html](mockups/hud-cabina.html) (copia del canvas de diseño; ábrelo en un navegador).

- **Integridad**: una sola Integridad con 6 zonas de impacto que multiplican el daño (Cabina ×1,25, Torso frontal ×1, Núcleo trasero ×1,5, cada brazo y piernas ×0,8; las explosiones ignoran zonas), según la spec de combate. Dentro del panel de Integridad, abajo a la izquierda, va la silueta del Armazón: se vacía de abajo arriba al perder Integridad y hace parpadear en rojo la zona golpeada (decisión de RAccess17). La silueta vive en el panel de Integridad, no en una pantalla aparte. La silueta dice *dónde* te golpearon; *de dónde vino* el disparo lo dicen dos cosas (RAccess17, 24 de diciembre de 2026, a partir de un dibujo suyo):
  - **Un solo aro** alrededor de la retícula, partido en cuadrantes, para todo el daño. Cada dirección enciende un arco, más largo y más grueso cuanto más daño llega por ella, con un triángulo que apunta a la fuente. Dos direcciones cercanas forman un solo arco. Dura 3 s desde el último impacto y gira con la cámara (`Logic/DamageRing`, `GameFeel.DAMAGE_*`).
  - **Una flecha 3D** bajo la retícula, hacia la dirección que más daña, también hacia arriba o hacia abajo. Solo un impacto que llega desde fuera de la vista la alarma: entonces tiene prioridad, es más grande y da estocadas hacia ese lado hasta que el piloto se gira. Si el daño llegó de frente y el piloto se da la vuelta, la flecha solo apunta. No hay brillo en el borde de la pantalla.
- **Barras segmentadas** con marca de daño reciente que se vacía con retraso, para leer cuánto daño entró de un vistazo.
- **Mira y dispersión** (RAccess17, 22 de diciembre de 2026): las marcas de la mira se abren hasta la dispersión real del Arma, y siguen abriéndose y cerrándose con cada disparo (24 de diciembre de 2026). Con una escopeta se dibuja el cono completo en cuatro arcos y, tras cada tiro, un punto por perdigón donde salió: encendido si dio, rojo si dio en un punto débil y apagado si falló o lo frenó un escudo. Se borran en 0,8 s. Los puntos salen al instante en la pantalla del tirador; el marcador de acierto sigue esperando al servidor.
- **Correr y dash**: al correr el Arma baja y la retícula se atenúa, así el jugador ve que no puede disparar. El dash en carrera llega más lejos y deja 0,6 s de estabilización sin disparar ni usar el Táctico. Durante ese tiempo la retícula muestra un arco que se llena, y los iconos de Arma y Táctico se ven bloqueados.
- **Encendido al subir**: unas líneas breves sobre el monitor principal ("REACTOR EN LÍNEA", "SERVOS CALIBRADOS") mientras la cámara pasa de tercera a primera persona. Dura menos de 1 s y no tapa la pantalla.
- **Termita y escudo roto en la pantalla** (RAccess17, 24 de diciembre de 2026): se dibujan en el cristal detrás de la cabina, como la Integridad crítica. Las gotas de termita son las únicas formas redondas del HUD.
- **Avisos críticos** (arma de calor sobrecalentada, escudo roto) se muestran con un borde de color alrededor de la zona afectada y un sonido, nunca con texto gigante en el centro. El Núcleo listo se ve en su cuadro de habilidad. En combate no hay pantalla de registro.
- **NÉMESIS ELIMINADO** y avisos de dominación aparecen 2 s en la pantalla AUX-3 (racha).
- **Pantalla pequeña**: en `@Compacta` el marco de la cabina se reduce para no robar vista; también se puede ajustar en Ajustes.

**Disposición del monitor (decidida con RAccess17 en el mock-up).** Abajo a la izquierda va la Integridad, flotando sobre la vista sin fondo ni recuadro, sin título ni números: la silueta del Armazón y, a su derecha, barras grandes de escudo (azul) y casco (naranja). El último segmento del escudo es un bloque alto al final de las barras que solo se ilumina con el escudo al 100 %. La silueta se vacía con el casco y su contorno azul representa el escudo: baja al recibir daño y sube al recargarse, con lo que falta en azul oscuro, y rodea las dos piernas juntas, sin meterse entre ellas (RAccess17, 24 de diciembre de 2026). Abajo al centro van solo los segmentos de carga del dash (de 1 a 3, según las piernas), sin recuadro ni texto, y, justo encima, tres cuadros de habilidad: Táctico, Núcleo y Hombro. El Núcleo va al centro y es más grande porque es la habilidad definitiva. Cada cuadro muestra solo el icono, sin texto, y se llena de abajo arriba con la recarga (o con la carga, en el caso del Núcleo). La tecla o el botón va debajo del cuadro y cambia según el control. Si una habilidad está bloqueada, como en la estabilización tras el dash, el cuadro lleva un rayado rojo. No hay calor de movilidad. Abajo a la derecha va el Armamento, también flotando y sin fondo: la silueta del arma en vertical y pequeña (cañón hacia arriba, empuñadura a la izquierda), semitransparente, a la derecha de la munición y alineada con la base del medidor; el nombre; un medidor visual del cargador que se vacía de derecha a izquierda, cuyo último segmento (la última bala) es un bloque alto pegado al inicio de la barra; los medidores de Integridad y munición se apoyan en la misma línea inferior; y la munición del cargador en grande, sin reserva ni índice. Para que lo flotante se lea sobre cualquier fondo, lleva una sombra oscura suave. Curvatura: lo que se dibuja en el monitor de sensores sigue la curva de la pantalla (los paneles laterales se inclinan hacia el borde, la brújula es un arco); las pantallas aparte son planas. Un ScreenGui de Roblox solo rota en 2D, así que los paneles curvos se hacen con SurfaceGui sobre Parts inclinadas fijadas a la cámara, y la brújula con una imagen en arco. El calor existe solo para las armas de tipo calor y se muestra en el panel de Armamento en lugar de la munición.

### Lenguaje del HUD: visión de máquina

El HUD es lo que "ve" un sistema de visión por computadora barato y remendado, presentado con el diseño gráfico fuerte de Marathon (2026). La idea: el Operador no mira el mundo, mira lo que los sensores detectan, clasifican y siguen. Esto justifica cada caja, etiqueta y fallo en pantalla, y se aleja del HUD de Titanfall.

**Qué se toma de cada referencia**

| Referencia | Se toma | No se toma |
| --- | --- | --- |
| Marathon (2026), "realismo gráfico" | Bloques planos de color sólido detrás de lo crítico (texto oscuro sobre naranja), números de índice grandes, microtexto de metadatos, marcas de registro, glitch como lenguaje | Sus fuentes, su paleta neón y la densidad de sus menús, que recibieron muchas críticas por confusos y por mezclar demasiadas fuentes |
| Visión por computadora | Cajas delimitadoras, etiquetas de clase con confianza, IDs de seguimiento, máscaras de segmentación, blobs de detección | Ruido que no comunica nada: cada elemento corresponde a un dato real del juego |
| Neill Blomkamp (Halo: Landfall, Distrito 9, Elysium, Chappie) | Tecnología utilitaria y sucia, interfaces de pocos colores y texto monoespaciado, señales de equipo militar y de fábrica | Logos, nombres o diseños de sus películas |
| Códigos de barras y AprilTags | Marcadores fiduciales y códigos como identidad de objetos | Códigos que no se puedan leer como ID del juego |

**Distancias en metros** (RAccess17, 23 de diciembre de 2026): todo lo que lee el jugador, en el HUD y en el Hangar, va en metros con la escala de Roblox, 1 stud = 0,28 m (`Format.meters`). Un Armazón Medio mide 6,7 m. Los datos, las reglas y estas specs siguen en studs.

**Elementos y qué dato representan**

| Elemento | Qué muestra | Implementación en Roblox |
| --- | --- | --- |
| Caja delimitadora | Cada Armazón o dron enemigo con línea de visión, con esquineras (la forma firma) | Se proyectan las esquinas de `GetBoundingBox()` con `Camera:WorldToViewportPoint` cada fotograma, con un máximo de 8 cajas |
| Etiqueta de clase | Solo en el objetivo apuntado, en una etiqueta compacta: el nombre de usuario del enemigo ("KRAKEN\_88"), debajo su ID de seguimiento y la distancia ("TRK-014 · 40 m"), y las barras de escudo e Integridad sin porcentaje | Texto en `tEtiqueta` sobre un bloque sólido; el ID de seguimiento sale del ID de la entidad |
| Confianza | Solo aparece si llevas algo con fijación de blanco (hoy ninguna pieza; los Microcohetes dejaron de ser guiados el 24 de diciembre de 2026): un número de 0,00 a 1,00 que muestra el progreso real de la fijación; en 1,00 el blanco está fijado | Sin arma de fijación no se dibuja: un número decorativo es ruido |
| Máscara de segmentación | La zona del enemigo que golpeaste se tiñe un instante, sin número de daño (RAccess17 lo quitó). El multiplicador de zona se sigue aplicando. Con armas instantáneas el tinte sale en cuanto el disparo toca la zona en pantalla, solo como imagen; el daño y el marcador esperan al servidor. Con proyectiles, la zona la confirma el servidor | Instancia `Highlight` sobre la parte. Roblox limita los Highlight simultáneos, así que se usan solo de forma breve |
| Aviso de mira | Alguien fuera de la vista te está fijando o te apunta con un arma de francotirador; nadie más aparece en el borde | Marca roja en el borde de la pantalla, sin distancia ni silueta (reglas abajo) |
| Objetivo de alto valor | Sin etiqueta grande: solo cambia a rojo (nombre y esquineras) y lleva un chip "HVT" a la derecha de la distancia, sin mostrar el nivel de racha. Si el enemigo no tiene racha, no hay chip ni rojo | Variante del componente de caja |
| Aliados | Sin caja: un chevrón pequeño con el nombre | Así las cajas significan siempre amenaza |
| Códigos de barras | ID de cada plano y parte en el Taller y en el Hangar | Generados desde el ID de la parte; decorativos, pero únicos |
| Marcadores tipo AprilTag | Estaciones de la base y bahías, como si los sensores las calibraran | Texturas en el mundo; en el HUD, una caja de "calibrado" al acercarse |

**Qué se ve a través de paredes** (reglas del thread de PvE y PvP)

| Señal | PvP | PvE |
| --- | --- | --- |
| Cajas delimitadoras | Solo con línea de visión | Solo con línea de visión |
| Daño recibido | Aro y flecha 3D con la dirección, 3 s | Igual |
| Alguien te apunta: está fijando o ya fijó un arma guiada, o te tiene en la mira de un arma de francotirador | Marca roja en el borde hacia él: parpadea mientras fija y queda encendida al fijar. A la vista, las esquinas de su caja en rojo o el destello de la mira (RAccess17, 24 de diciembre de 2026) | Igual |
| Enemigos cercanos sin línea de visión | Nada | Solo en el minimapa: a menos de 100 studs, o a cualquier distancia con 3 enemigos o menos. El borde de la vista ya no los delata, para no castigar a quien flanquea (RAccess17, 24 de diciembre de 2026) |
| Marca de equipo | Fija la última posición vista durante 5 s | Sigue al objetivo |
| Objetivo de alto valor | Pulso de última posición cada 3 s, enviado por el servidor | No aplica |
| Pulso de escaneo | Revela a través de paredes en 120 studs durante 3 s | Igual |
| Camuflaje | Suprime cajas y señales y pausa el pulso | Igual |

En PvP nada sigue a un rival a través de paredes de forma continua. El cliente solo dibuja lo que el servidor le envía; la UI nunca calcula visibilidad por su cuenta.

**Reglas de densidad**

- Durante el combate solo hay etiqueta completa en el objetivo apuntado; el resto lleva solo esquineras.
- Las cajas se simplifican con la distancia: lejos son solo cuatro puntos.
- Ningún elemento de visión de máquina tapa la retícula ni el centro de la pantalla.
- En `@Compacta` se reducen a la mitad el número máximo de cajas y el microtexto.
- Un ajuste de "Densidad del HUD" (Completa, Reducida) permite apagar microtexto. El aviso de quien te apunta no se apaga.

**Escudo e Integridad del enemigo.** El objetivo apuntado lleva dos barras segmentadas pegadas a su caja: escudo arriba (delgada) e Integridad abajo (gruesa, sin porcentaje). Los demás enemigos con línea de visión llevan solo una barra delgada de Integridad en el borde superior de su caja.

**Interior de la cabina y marcador.** La vista de los sensores ocupa casi toda la pantalla. La cabina es solo un marco delgado y dinámico: una carcasa superior, puntales a los lados que se abren abajo, y cables. Vibra con cada paso, se ilumina con explosiones cercanas y acumula polvo o lluvia, como reacción al entorno.

| Pantalla | Contenido |
| --- | --- |
| Marcador (pantalla aparte, arriba al centro) | Puntos por equipo y tiempo |
| AUX-1 (pantalla aparte, esquina superior izquierda) | Minimapa a 50 m (180 studs), con el norte arriba y el cono de visión. Aliados en azul; enemigos solo mientras están detectados (en PvP, nada continuo a través de paredes); el HVT lleva un anillo rojo |
| Panel de Integridad (monitor principal) | Silueta del Armazón que se vacía al perder Integridad y parpadea en la zona golpeada |
| Monitor principal, al mantener Tab o View | Tabla completa: jugadores, bajas, racha y Puntos de Liga |

**Otras pantallas aparte.** El marcador compacto es su propia pantalla, arriba al centro, con puntos por equipo y tiempo (sin el aviso de Tab). AUX-3 es una pantalla en la esquina superior derecha solo con el medidor de racha. No hay pantalla de registro ni aviso de "eres HVT" (RAccess17 los quitó por sobrar). El AprilTag ya no está en el monitor: es una calcomanía de calibración en la carcasa superior, decorativa. Las pantallas aparte no llevan rótulos de texto ("AUX-1", "MAPA"): cada una tiene una fila de 3 cuadritos y se enciende el de su número, como los indicadores de jugador de un control (1 minimapa, 2 marcador, 3 racha). El indicador de 3 cuadritos va en la carcasa de cada monitor (barbilla inferior), no en la pantalla. Las carcasas llevan tornillos, rejillas de ventilación y el sello del fabricante (Osric, Kestrel, Vardek), reforzando el lore de piezas recicladas. AUX-1, AUX-2 (marcador) y AUX-3 son monitores físicos atornillados al marco: placa de montaje unida a la carcasa, bisel grueso, tornillos, cables hacia el puntal y una leve inclinación hacia el piloto. En Roblox son SurfaceGui sobre Parts del modelo de la cabina.

**En el juego** (RAccess17, 23 de diciembre de 2026; `CockpitScreens`, `ScreenGlass`): los tres monitores son físicos y están encendidos, con el dato dentro del cristal. En PvE, el marcador muestra el Relé, la oleada y las reapariciones, y AUX-3 muestra los Módulos instalados (`ModuleList`), porque la racha llega con el PvP de la Fase 2. Abajo no hay borde de cabina: Integridad, habilidades y munición van sobre la pantalla principal. En pantallas pequeñas los monitores crecen para que su texto no baje de 10 píxeles reales, y en celular el mapa y la misión vuelven a dibujarse sobre la vista.

Mock-up: [HUD de cabina](mockups/hud-cabina.html) (original en https://claude.ai/artifact/4Z5R2HhZMQtjHz2hHvvo39).

### Para no parecerse al HUD de Titanfall

- Nada de hologramas cian o azules: la luz de cabina es naranja y las pantallas se ven como paneles industriales con bisel.
- Sin voz ni texto de una IA compañera en el HUD: los avisos son líneas secas de sistema.
- El daño se lee en una silueta segmentada por zonas, además de una sola barra de Integridad.
- Forma firma de esquinas cortadas, fuentes del trío de U4 y barras segmentadas en todo el HUD.
- Tarea de Fase 1: comparar capturas del HUD implementado con Titanfall 2 lado a lado y cambiar lo que se parezca.

### Elementos de PvP

| Elemento | Dónde se ve | Cómo se ve |
| --- | --- | --- |
| Racha de combate (x1 a x3) | HUD de base, pantalla AUX-3 de la cabina, tarjeta PvP de Despliegue, lista del grupo | Chip "RACHA x2" con 3 segmentos; en combate vive en la pantalla AUX-3, esquina superior derecha. En la base muestra cuánto falta para bajar un nivel (15 min sin PvP). En grupo se ve una sola racha compartida |
| Objetivo de alto valor (enemigo en x2 o más) | Marcador sobre el Armazón enemigo | Esquineras de encuadre alrededor del enemigo en color `alarma`, con forma propia para que no dependa del color. Fuera de la vista solo aparece como pulso de última posición conocida cada 3 s, a cualquier distancia |
| Ser objetivo (tú en x2 o más) | Nada en combate | Sin aviso en el HUD (RAccess17 lo quitó); el jugador lo deduce de su racha en AUX-3 |
| Puntos de Liga | Tarjeta PvP de Despliegue e Informe de misión | Insignia de liga y barra segmentada hacia la siguiente; en el informe, el cambio en Roboto Mono ("+18 PL") |
| Protección de liga (Calentamiento) | Junto a la barra de Puntos de Liga | Placa "PROTECCIÓN: CALENTAMIENTO" con una línea que explica qué protege |

El MMR oculto nunca aparece en la UI, ni como número ni como pista.

## Pantallas de la base

La base es un servidor común con 6 bahías de hangar y la meta es pasar menos de 2 minutos ahí entre misiones. Por eso la UI de la base se diseña para la velocidad: volver, ajustar y redesplegar. El Hangar se abre en la consola de tu bahía, frente a tu Armazón; la plataforma de despliegue, el campo de tiro y la tienda están en el patio. Despliegue, Tienda y Ajustes también se abren desde el menú global (tecla Tab, botón de menú en móvil, botón View en mando).

| Pantalla | Dónde se abre | Contenido | Detalle que la hace propia |
| --- | --- | --- | --- |
| Informe de misión | Al terminar una misión o partida | Créd., Isótopos y experiencia ganados, barra del nivel, planos abiertos y qué da el siguiente. En PvP, además, la tabla de la partida (derribos y bajas); en la Fase 2, Puntos de Liga y racha | La acción primaria es "REDESPLEGAR" u "OTRA PARTIDA"; volver a la base es la secundaria. Los dos informes comparten `ReportPanel` |
| HUD de base | Siempre a pie | Créd. e Isótopos arriba a la izquierda, y debajo el nivel, su barra y el plano que abre el siguiente; en la Fase 2, la racha de combate al lado | Número de bahía estarcido en pantalla y en el suelo, por ejemplo "BAHÍA 03" |
| Avisos de interacción | Al acercarse a una estación | ProximityPrompt con estilo propio (Style = Custom) | Etiqueta de inventario con código de estación, por ejemplo "HGR-03 · HANGAR" |
| Hangar | Consola de tu bahía, frente a tu Armazón | Une Taller y Hangar en una pantalla (RAccess17, 21 de diciembre de 2026). El Armazón entero al centro, sin nada delante y con la pieza elegida puesta de verdad, la tengas o no. A la izquierda, las ranuras y la pintura; a la derecha, las piezas de la ranura, la comparación de estadísticas, la Capacidad de Reactor siempre visible y un solo botón: FABRICAR o MONTAR. Abajo, las configuraciones | La pieza de la ranura elegida lleva el borde marcado y una línea hasta su botón; la que está bajo el puntero, en el modelo o en la lista, se rellena en lugar de ese borde y se ve aunque otra pieza la tape, y un clic en el modelo la elige (RAccess17, 21 de diciembre de 2026). "FABRICAR" se mantiene pulsado 0,6 s en vez de abrir un modal de confirmación |
| Campo de tiro | Cartel CDT-01 del patio | Tres Armazones como dianas, que muestran daño por segundo y dispersión de la build actual | Números en Roboto Mono, sin colores de rareza |
| Panel de zona | Tecla G, cruceta abajo o el botón superior en táctil, dentro del Armazón en el campo de tiro o la sala de pruebas | Tema de cabina, a la izquierda, sin tapar el combate. Contenido en [PvE y PvP](pve-pvp.md#bots-y-zonas-de-prueba) | Lo activo se marca con borde naranja de 3 px |
| Despliegue | Plataforma o menú global | Tarjetas de misión por nivel de amenaza (I, II, III) con pago, experiencia y oleadas, en una franja abajo; con un escuadrón abierto o una misión en curso, el botón pasa a UNIRSE. La arena PvP no tiene tarjetas: se entra directo desde su plataforma o el menú global | Al confirmar, la lista de comprobación de sistemas aparece en el registro y se puede saltar |
| Bahías de otros | Al acercarse a otra bahía | Placa con el nombre del Operador y su Armazón; opción "Inspeccionar build" (propuesta) | Hace visible el pilar "tu mecha es tu firma" en el servidor común |
| Tienda | Menú global | Cosméticos y pases con precio claro en Robux o en Isótopos (los Isótopos solo compran cosméticos) | Muestra el cosmético puesto en tu propio Armazón antes de comprar |
| Ajustes | Menú global | Sensibilidad por control, volumen, sacudida de cámara, cabina (completa, reducida, oculta) y densidad del HUD (`Data/Settings`; se guardan en el perfil) | Panel a la izquierda, en el tema de donde estés, para ver el cambio al momento. Cuando haya más opciones, pestañas con LB y RB |
| Menú global | Tab, View o el botón MENÚ en táctil | A pie: Despliegue, Ajustes y Tienda (cerrada hasta la Fase 2). En una misión: Ajustes y ABANDONAR MISIÓN, que se mantiene 1 s y no paga | Roblox usaba Tab para su lista de jugadores: está desactivada |

Reglas de comportamiento:

- En el Hangar la cámara no orbita: queda fija al frente y gira el Armazón (arrastrar, o stick derecho), porque una cámara en órbita acabaría detrás de las paredes de la bahía. El encuadre se calcula para que quepa entero en el espacio que dejan los paneles (`Logic/HangarFraming`). Mientras está abierto, el jugador no ve la consola ni los avatares, y dos focos que solo existen en su pantalla iluminan el Armazón.
- Lo que se mantiene pulsado lo dice con una barra: vacía desde el principio en el borde inferior del botón o del aviso, se llena mientras se mantiene y, en los botones, se vacía si se suelta antes. Sin barra, basta una pulsación (pedido por RAccess17 el 21 de diciembre de 2026).
- De la misión a la siguiente en el menor número de pasos: desde el informe se redespliega en un paso, sin pasar por la base.
- Comparar antes de instalar: en el Hangar, cada estadística muestra el valor actual, el nuevo y la diferencia con ▲ o ▼, no solo con color.
- La Capacidad de Reactor es una barra segmentada con el límite marcado; una build que se pasa no se puede guardar y la barra lo dice en texto.
- La Tienda nunca interrumpe: no hay pop-ups de oferta al entrar ni al morir, y ningún producto aparece como si fuera botín.

## Multiplataforma

La UI se adapta al tipo de entrada que el jugador usa ahora (`UserInputService.PreferredInput`) y al tamaño de pantalla, nunca a "es móvil" o "es consola". Una laptop táctil con mando conectado debe mostrar la UI de mando. Las variantes se declaran con StyleQuery dentro de las hojas de estilo, así los componentes no tienen ramas por plataforma.

| Consulta (StyleQuery) | Condiciones | Qué cambia |
| --- | --- | --- |
| `@Tactil` | PreferredInput = Touch | Botones de combate visibles, objetivos táctiles más grandes, sin textos de atajo |
| `@Mando` | PreferredInput = Gamepad | Iconos de botones del mando, anillo de foco visible, sin hover |
| `@Teclado` | PreferredInput = KeyboardAndMouse | Teclas de atajo junto a cada acción, tooltips al pasar el ratón |
| `@Compacta` | ViewportDisplaySize = Small | Paneles a pantalla completa en vez de laterales, listas de una columna |
| `@Grande` | ViewportDisplaySize = Large | Márgenes de TV y textos un paso mayores |

### Escala y zonas seguras

- Tamaños en Offset con la rejilla de 4 px, dentro de un UIScale raíz que se calcula por altura de pantalla. El rango inicial propuesto es de 0,75 a 1,5 y se afina en pruebas reales. Los paneles de la base y de la misión no bajan de 0,8 (`Tokens.MIN_PANEL_SCALE`): en un celular, sus etiquetas de 13 px y el aviso de la estación quedaban demasiado pequeños.
- El HUD usa `ScreenInsets = CoreUISafeInsets` para no chocar con la barra superior de Roblox ni con el notch. Los fondos a pantalla completa usan `DeviceSafeInsets`.
- En pantalla grande, la información crítica queda dentro de un margen del 5 % por si el televisor recorta bordes.

### Táctil

- Ningún objetivo táctil mide menos de 48 px reales.
- Los controles táctiles de combate tienen un tamaño real fijo en cualquier pantalla: su botón más pequeño mide exactamente 48 px reales (puntos, casi el mismo tamaño físico en cualquier dispositivo). En una tablet no crecen con la pantalla, sino que se quedan del tamaño de un celular, junto a las esquinas y al alcance del pulgar (prueba de RAccess17 en su tablet, 21 de diciembre de 2026). Los controles táctiles propios de Roblox (su joystick y su botón de salto) están apagados (`GuiService.TouchControlsEnabled = false`): no hacían nada y su botón de salto tapaba los nuestros.
- Combate: joystick a la izquierda; se corre al empujar el joystick más allá del 90 %, y un anillo visible en el borde lo marca. A la derecha va un arco de 5 botones: Arma (el más grande), dash, salto, Táctico y Hombro. El Núcleo se activa manteniendo Hombro 0,4 s, y ese botón brilla cuando el Núcleo está listo. Arrastrar el dedo libre gira la cámara. Los botones de Táctico y Hombro se llenan de abajo arriba con su recarga, y los cuadros de habilidad no se dibujan.
- GOLPE (cuerpo a cuerpo) va entre el zoom y el Arma. No tiene cuadro de habilidad ni medidor, porque no tiene recarga.
- **Integridad crítica** (RAccess17, 23 de diciembre de 2026), por debajo del 25 % de blindaje: lo avisa la máquina, no los ojos del piloto. Los bordes de la pantalla grande de la cabina laten en rojo una vez por segundo, con líneas de barrido, por detrás de los postes y los monitores (`CriticalGlass`, dibujado en un cristal 3D, nunca encima de la cabina). Laten igual las barras y la silueta, suena un pitido y sale la línea "ALERTA · INTEGRIDAD CRÍTICA". El centro queda limpio para apuntar.
- Nada importante bajo los pulgares: vida y munición van arriba del arco, no debajo.
- Botones reubicables por el jugador quedan para la Fase 2.

### Mando

- Todo menú se recorre con cruceta y stick: `Selectable`, `NextSelection*` y `GuiService.SelectedObject` al abrir cada panel.
- El anillo de selección azul de Roblox se reemplaza con `SelectionImageObject`: esquineras de encuadre en color de acento.
- B siempre vuelve atrás; LB y RB cambian de pestaña.
- Los iconos de botones salen de `UserInputService:GetImageForKeyCode`, así son correctos en Xbox y PlayStation.

### Componente de atajo

Un único componente `Atajo` recibe una acción (por ejemplo "Fabricar") y muestra la tecla, el icono del mando o nada en táctil según PreferredInput. Ningún otro componente dibuja atajos por su cuenta.

## Componentes y flujo con UI Labs

Ninguna pantalla se arma con piezas sueltas: primero existe el componente con su story en UI Labs, después se usa en una pantalla. Así cada pieza se revisa sola, en todos sus estados, antes de que haya código de juego alrededor.

### Estructura de carpetas (Rojo)

```
src/client/UI/
  Styles/         Tokens, BaseTheme, CockpitTheme, Components (StyleSheets creadas por código)
  Components/     Button.luau + Button.story.luau, Panel.luau + Panel.story.luau, ...
  Screens/        BaseHud, MissionReport, Hangar, Range, Deploy, Shop, Settings, FrameHud
  Icons/          Tabla de ids de assets de iconos y 9 cortes
  State/          Átomos de Charm
  UI.storybook.luau
```

Las stories viven junto a su componente para que nadie olvide actualizarlas. El estado global (Créditos, inventario, build) vive en átomos de Charm, como decidió el thread de arquitectura técnica.

### Catálogo inicial

| Componente | Variantes y estados | Controles de la story |
| --- | --- | --- |
| `Boton` | Primario, secundario, fantasma; normal, hover, pulsado, deshabilitado, foco; modo mantener pulsado; brillo de listo (Hombro con Núcleo cargado en táctil) | Texto, variante, deshabilitado, mantener |
| `Panel` | Base y Cabina; con o sin franja de seguridad | Tema, título, franja |
| `BarraSegmentada` | Integridad, escudo, calor del arma, Capacidad de Reactor; con marca de daño reciente | Valor, máximo, segmentos, límite |
| `Contador` | Créditos, munición, temporizador (Roboto Mono) | Valor, animar cambio |
| `Chip` | Isótopos, ranura, racha, liga, rareza de plano | Texto, icono, tipo |
| `Atajo` | Tecla, icono de mando, oculto | Acción, entrada forzada |
| `FichaEstadistica` | Valor solo o comparación con ▲ ▼ | Actual, nuevo |
| `RegistroSistema` | Líneas SYS, FAB, ALERTA | Lista de mensajes |
| `TarjetaPlano` | Bloqueado, disponible, fabricable | Datos del plano |
| `Reticula` | Por tipo de arma; dispersión; indicador de impacto | Arma, dispersión |

El lenguaje de visión de máquina suma dos componentes: `CajaDeteccion` (enemigo, objetivo de alto valor, lejana con 4 puntos, con o sin etiqueta y confianza) y `CodigoBarras` (generado desde un ID). Sus stories tienen controles de tipo, distancia y etiqueta.

### Flujo de trabajo para Claude Code

1. Crear o editar el componente y su story, con un control por cada propiedad visible.
2. Revisar la story en UI Labs en cada estado y en los dos temas; tomar captura con el MCP de Studio.
3. Pasar la tabla de señales genéricas prohibidas.
4. Solo entonces usarlo en una pantalla.

Para ver las variantes de entrada en una story, el componente raíz acepta una etiqueta de forzado (por ejemplo `.ForzarMando`) que las reglas tratan igual que la consulta `@Mando`. La sintaxis exacta se verifica al implementar, porque la StyleQuery lee la entrada real del jugador.

## Accesibilidad

Roblox expone preferencias del sistema que el Styling puede leer directamente, así que la accesibilidad entra desde el inicio y no como parche.

- **Movimiento reducido** (`ReducedMotionEnabled`): sin parpadeo de encendido, sin balanceo del HUD, sin sacudida de UI; las transiciones pasan a fundidos de 90 ms.
- **Tamaño de texto preferido** (`PreferredTextSize`): la escala tipográfica sube un paso por nivel.
- **Daltonismo**: aliado y enemigo se distinguen por forma del marcador (rombo y triángulo), no solo por color. Las mejoras y empeoramientos llevan ▲ y ▼.
- **Contraste**: todo texto sobre `acero900` cumple al menos 4,5 a 1; la luz de cabina tenue solo se usa para texto de 16 px o más.
- **Avisos importantes** usan también sonido y vibración del mando, no solo un cambio en pantalla.

## Reglas de UI para el CLAUDE.md

Estas líneas van tal cual al CLAUDE.md del repo cuando se consolide el plan.

```markdown
## UI
- Spec completa: docs/ui-ux.md. Lee la tabla "Señales de UI genérica prohibidas" antes de entregar cualquier pantalla.
- Ningún componente escribe colores, fuentes, tamaños ni duraciones directos: usa tokens de las StyleSheets en src/client/UI/Styles.
- Dos temas: Base (a pie) y Cabina (HUD del Armazón). Un ScreenGui se enlaza a un solo tema.
- Componente nuevo = archivo + story de UI Labs con un control por propiedad visible. Sin story no se usa en pantallas.
- Adaptación por PreferredInput y StyleQuery; nunca ramas tipo "if isMobile".
- Todo menú debe recorrerse con mando (Selectable, NextSelection, SelectedObject) y respetar ReducedMotionEnabled.
- Atajos solo con el componente Atajo. Objetivos táctiles de 48 px mínimo.
- Curvas Quad o Linear; prohibido Back, Elastic y UICorner de radio grande.
- Al terminar una pantalla: captura con el MCP de Studio en teclado, táctil y mando.
```

## Fuentes

- [UI Styling, documentación de Roblox](https://create.roblox.com/docs/ui/styling)
- [StyleQuery, referencia de la API](https://create.roblox.com/docs/reference/engine/classes/StyleQuery)
- [Styling Transitions, lanzamiento completo (julio de 2026)](https://devforum.roblox.com/t/full-release-styling-transitions/4646870)
- [PreferredInput, lanzamiento completo](https://devforum.roblox.com/t/full-release-introducing-preferredinput-and-improved-touch-capabilities/3750890)
- [UI Labs, documentación](http://ui-labs.luau.page/docs/getstarted)
- [Visión y loop principal del proyecto](vision.md)
- [Marathon: el director de arte explica el "realismo gráfico" (Creative Bloq)](https://www.creativebloq.com/3d/video-game-design/bungies-art-director-explains-marathons-controversial-art-style)
- [Marathon: críticas a la UI de menús, febrero de 2026 (PC Gamer)](https://www.pcgamer.com/games/fps/an-absolute-eyesore-marathons-biggest-issue-seems-to-be-its-poor-ui-design-thats-confusing-players-i-have-no-idea-where-im-at-what-im-looking-at)
- [Marathon: tipografías usadas (Fonts In Use)](https://fontsinuse.com/uses/67879/marathon-2026-video-game-1)
