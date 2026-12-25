# Hardpoint: arquitectura técnica

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/4rYHVDRX7WArJ1zGTurb8L). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

Este documento fija cómo se construye el juego por dentro: dónde vive cada cosa, quién manda en cada dato y cómo trabaja Claude Code con Rojo y el MCP de Studio. Parte de la toolchain ya instalada (Rokit con Rojo 7.7.1, Wally, Selene, StyLua, luau-lsp, Lune y `scripts/check.ps1`) y de las decisiones de visión D1 = C, D2 = C y D3 = A + B.

## Resumen de decisiones

Las 8 decisiones técnicas están tomadas. RAccess17 eligió T1 C, T3 B, T4 B, T5 A, T6 B, T7 A y T8 B el 13 de diciembre de 2026, y T2 B quedó aprobada en la spec de combate y controles.

| Decisión | Opción elegida | En una línea |
| --- | --- | --- |
| T1. Places | C. Un place ahora, arena aparte en Fase 2 | Iterar rápido en Studio hoy sin cerrar la puerta a un PvP separado |
| T2. Autoridad del mecha | B. Server Authority de Roblox | El servidor manda en el movimiento; speedhacks y fly quedan fuera por diseño |
| T3. Organización del código | B. Módulos propios con Init/Start | Sin framework externo; 60 líneas que Claude entiende entero |
| T4. Red | B. Blink | Remotes tipados y validados, generados desde un archivo |
| T5. UI y estado | A. React-lua + Charm | La API que Claude mejor conoce; UI Labs la soporta |
| T6. Modelos | B. Rojo syncback a `assets/` | Los modelos quedan en Git sin sacarlos a mano de Studio |
| T7. Datos | A. ProfileStore | Bloqueo de sesión y guardado probado en miles de juegos |
| T8. Pruebas | B. Lune para lógica pura + playtests por MCP | Pruebas rápidas donde se puede, playtest real donde no |

## T1. Topología de places

Un "place" es un mapa con sus propios servidores dentro del mismo juego; pasar de uno a otro es un teleport con pantalla de carga. La pregunta es si el combate vive en el mismo servidor que la base común (6 bahías de hangar, Taller, campo de tiro, plataforma de despliegue y tienda) o en otro.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Un solo place siempre | Base, misiones y arena PvP en el mismo servidor | Lo más simple; todo se prueba con un playtest de Studio | La arena PvP queda limitada a los 6 jugadores del servidor; sin matchmaking real |
| B. Varios places desde el día 1 | Place Base (bahías, Taller, tienda), place Misión y place Arena, con teleport a servidores reservados | Cada place se ajusta a lo suyo; matchmaking real para PvP | Los teleports no funcionan en playtests de Studio, solo publicando; más lento de iterar justo cuando el mecha todavía no se siente bien |
| C. Híbrido por fases | Fases 0 y 1 en un solo place (la misión PvE es una zona lejana del mismo mapa). En Fase 2 se añade el place Arena con matchmaking. El código de combate no sabe en qué place corre | Iteras rápido ahora y el PvP llega con su propio place cuando hace falta | Hay que respetar desde el inicio la regla de que el combate no dependa del código de la base |

**Decidido: C.** El hangar necesita el mecha en el place Base de todos modos (campo de tiro y despliegue), así que el controlador del mecha tiene que funcionar ahí desde el día 1. Separar la misión PvE antes de tiempo solo añade teleports que no puedes probar en Studio. Con el Tycoon mínimo la base es ligera (sin droppers ni producción), así que compartir servidor con una misión PvE no pesa.

Cómo se ve en el repo: `default.project.json` es el place Base; en Fase 2 se añade `arena.project.json`, que reutiliza `src/shared` y el código de combate.

## T2. Autoridad del mecha

Esta es la decisión más importante del documento. Define quién decide dónde está el mecha y si un disparo pegó. Desde julio de 2026 Roblox tiene **Server Authority** en versión final: el servidor simula todo, el cliente solo manda sus inputs y predice unos cuadros adelante para que no se sienta lento; si el servidor no coincide, el cliente rebobina y corrige.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Modelo clásico | El cliente es dueño de la física de su mecha; el servidor revisa velocidad y posición y valida los impactos que el cliente reporta | Hay miles de ejemplos y Claude lo conoce bien; se siente instantáneo | Todo el anti-cheat de movimiento es código tuyo, y siempre queda un hueco; choca con el pilar "justo en la arena" |
| B. Server Authority de Roblox | `Workspace.AuthorityMode = Server`. Inputs con el Input Action System; la lógica del mecha vive en módulos compartidos con `RunService:BindToSimulation()` | Speedhack, fly, fling y atravesar paredes quedan bloqueados por diseño; Roblox lo hizo justo para juegos competitivos | Tecnología nueva: pocos ejemplos y Claude tiene que trabajar leyendo la documentación. Reglas estrictas dentro de la simulación (sin `Destroy`, usar `time()`, 64 atributos máximo). Exige StreamingEnabled |
| C. Servidor sin predicción | El servidor mueve el mecha y el cliente solo espera | Seguro y simple | Con 100 ms de ping se siente horrible; descartada para un juego de movimiento rápido |

**Decidido: B, validada en Fase 0 (aprobado en la spec de combate y controles).** El pilar "justo en la arena" pide que el servidor mande, y hacer a mano lo que Server Authority ya resuelve es meses de trabajo para un dev solo. El riesgo real es que es nuevo, así que la Fase 0 sirve de prueba: el mecha gris debe caminar, hacer dash y disparar con Server Authority y sentirse bien en móvil con 150 ms de latencia simulada. Si no pasa esa prueba, se cambia a A antes de construir nada encima.

Reglas que salen de esta decisión:

- Durante el despliegue, el mecha **es** el `Character` del jugador. Así Roblox lo predice automáticamente. Al volver a la base, el personaje vuelve a ser el avatar.
- Todo input que afecta la simulación (mover, dash, disparar) va por `InputActions`, nunca por `UserInputService` ni por remotes. Esto además da soporte de teclado, táctil y mando con el mismo código.
- La cámara es en primera persona desde la cabina. Efectos (sonido, partículas, sacudida de cámara) se dibujan en `RenderStepped` a partir del estado simulado, para poder deshacerlos si hubo error de predicción.
- **A pie y en el Armazón (Fase 1, hito 1).**
  - **A pie.** El jugador entra con su propio avatar de Roblox (RAccess17, 21 de diciembre de 2026). `DeployService` lo carga con `LoadCharacterAsync` cuando `Player.Presence` es `Connected` y lo pone en su bahía.
  - **Al desplegar.** El Armazón pasa a ser el `Character`; al volver a la base, otra vez el avatar.
  - **Qué es un Armazón.** `FrameBuilder` le pone la etiqueta `Frame`, y todo el código de combate pregunta por `Shared/Frames` (`Frames.of(player)`) en vez de leer `Player.Character`. Así un avatar nunca se simula, se golpea ni se dibuja como Armazón.
  - **Controles.** El contexto `Combat` solo está activo dentro del Armazón. A pie mandan los controles y la cámara de Roblox, y también sus controles táctiles (`FrameController`).
  - **Volver a la base.** La misión devuelve al escuadrón al terminar (hito 2). El comando de desarrollo `/base` sigue disponible.
- **Enemigos (Fase 1, hito 2).**
  - **IA.** Toda corre en `EnemyService`, en el servidor. Los enemigos son modelos anclados que el servidor mueve cada frame con `BulkMoveTo`, sin simulación ni predicción.
  - **Cómo los juzga el combate.** `CombatService` no sabe qué es un enemigo: `EnemyService` le da una interfaz `EnemyTargets` (rebobinar, lanzar un rayo, buscar cerca, dañar).
  - **Impactos.** Un disparo instantáneo a un enemigo se valida como a un Armazón: deriva del rayo, origen, rebobinado sobre un historial de 1 s (tolerancia de 4 studs, porque es pequeño y rápido), alcance y línea de vista.
  - **Red.** `ShotReport` lleva `Target` o `Enemy`. Para el resto, la red tiene `EnemyHit`, `EnemyStrike`, `EnemyExploded` y `MissionLine`.
  - **Regla.** El daño a un enemigo se puede decidir dentro de un paso de simulación (cuando el reporte del cliente llega antes que el disparo). Ahí Roblox no deja disparar remotes ni usar `Destroy` (lo vimos en el playtest), así que `EnemyService` lo encola y lo aplica en el siguiente Heartbeat.
  - **Escudo y casco.** Son los atributos `Shield` e `Integrity` del Player. `CombatService` regenera el escudo.
- No usamos `Tool` de Roblox para armas: no está soportado del todo en Server Authority, y las armas del mecha son partes soldadas de todos modos.
- **Movimiento: `Humanoid` + `ControllerManager` (decidido por RAccess17, 14 de diciembre de 2026).** `GroundController` y `AirController` resuelven suelo, pendientes y escalones; nuestra lógica (velocidad con inercia, carrera, dash por cargas, estabilización) vive en `src/shared/Simulation` y escribe en el `ControllerManager`, cuyas propiedades tienen acceso a simulación. Se descartaron: la Character Controller Library (beta, con teclas fijas por ActionSlot que todavía no se pueden reasignar y chocan con los controles de la spec, y pensada para avatares) y un controlador propio (más código y riesgo; queda como plan B si ControllerManager no da la sensación buscada). La prueba comparativa de `fases.md` se sustituyó por esta decisión.
- **Armazón en Fase 0.** El estado de movimiento vive en atributos del part `Root` (velocidad planeada, cargas y recarga del dash, carrera, estabilización), escritos solo dentro de `BindToSimulation`. La dirección de la cámara entra a la simulación con `Player:GetCameraState()`, que viaja con los inputs; la cámara en sí es local. El `Root` ocupa de 4 a 14 studs sobre el suelo y las piernas no colisionan, así que los escalones de hasta 4 studs pasan por debajo. La cámara de cabina usa un Attachment `Vista` en el `Root` (nombre nuevo, no estaba en las specs). El InputContext `Combat` (prioridad 2000, Sink) se crea por código y se clona bajo cada Player; los bindings táctiles y el alternar de L3 llegan con el HUD en la Fase 1.
- **Prueba de red del Armazón (14 de diciembre de 2026, 1 cliente, 150 ms de ping medido):** caminar, dash, dash en carrera, frenado y salto sin correcciones visibles; dash de 23 studs y dash en carrera de 41. Dos reglas salieron de la prueba: la velocidad planeada depende solo de los inputs (nunca de la física) y se escribe directa en el `Root`, para que la física de cliente y servidor no se separe. La cámara extrapola entre pasos de simulación de 60 Hz y lee el ratón con `GetMouseDelta()` (entrada de cámara, no de simulación). Prueba con 2 clientes a 150 ms (RAccess17 jugando uno, Claude moviendo el otro): el otro Armazón se ve fluido durante dashes simultáneos, el servidor simula a 60 Hz y las tres vistas coinciden en reposo con menos de 0,02 studs de diferencia. En esa prueba los Armazones se tumbaron: el par de equilibrio por defecto no sostiene un `Root` tan alto y pesado, y el `AirController` no equilibraba. Ahora `BalanceRigidityEnabled` está activo en los dos controladores; derribar un Armazón (Embestida, Fase 2) será un estado deliberado.
- **Prueba de salida con el Armazón completo (14 de diciembre de 2026, 2 clientes en Studio).** Armazón con modelos de Parts (134 visibles), IK de brazos, poses del arma e inclinación del chasis. Latencia simulada con `Incoming Replication Lag` = 0,15: 160 a 165 ms del cliente al servidor y unos 5 ms de vuelta (medido con marcas de hora, porque `GetNetworkPing` no ve la latencia simulada). RAccess17 jugó Player1 con su ventana al frente y Claude hizo dash cada 1,3 s con Player2 durante 36 s, con 0,43 s de dash simultáneo. Resultado: servidor a 60,0 Hz sin pasos de más de 25 ms; cliente a 60 FPS; error de cada fotograma frente a seguir en línea recta, en el 99 % de los fotogramas, de 0,68 studs en el Armazón propio y 0,53 en el otro, sin saltos de corrección; RAccess17: sin tirones. Las ventanas de Studio sin foco se frenan (pasos cada 34 ms, 15 FPS), así que en Studio solo valen las medidas de la ventana con foco; los 59 Hz definitivos y el móvil se miden en un place publicado. Con 8 Armazones en Play solo (7 anclados, sin simular), el cliente gasta 0,1 ms en scripts y 2,2 ms en render de CPU por fotograma.
- **Rifle de Asalto (Fase 0).** Decidido por RAccess17 el 14 de diciembre de 2026:
  - **El gatillo va dentro de la simulación.** `Fire` es un InputAction, y munición, cadencia, recarga y contador de disparos (`Ammo`, `FireCd`, `Reload`, `Shots`) son atributos del `Root`. El servidor dispara en los mismos frames que el cliente, así que cadencia y munición no se pueden falsear.
  - **Números del Rifle:** 60 de daño, 10 disparos/s, 40 balas, recarga de 2 s, caída de daño de 120 a 300 studs hasta el 60 %, alcance validado de 300 studs y dispersión de 0,6°. El TTK contra el torso frontal de un Medio es de 8,5 s.
  - **Dispersión:** sale de un hash del número de disparo, igual en cliente y servidor.
  - **Reporte por Blink (`ShotReport`):** el cliente envía el número de disparo, el rayo que disparó su pantalla, el objetivo, dónde lo vio y la zona.
  - **Validación en el servidor (`CombatService`):**
    - El rayo reportado puede separarse como mucho 3° del disparo de la simulación y salir a menos de 4 studs de la cabina. La simulación lee la cámara a 60 Hz y la pantalla dispara con la cámara de su propio frame; en la prueba la desviación llegó a 2,2°.
    - El objetivo se rebobina sobre el historial (1 s, interpolado) hasta el punto más cercano a donde el tirador lo vio, como mucho 250 ms atrás y a menos de 1,5 studs de su trayectoria.
    - Después comprueba hitboxes, alcance y línea de visión. La línea de visión se detiene 0,5 studs antes del impacto para no tocar el suelo bajo los pies.
    - Si algo no cuadra, descarta el disparo en silencio y suma al contador de sospecha.
  - **Colisiones:** grupos `Frame`, `Hitbox`, `Shot` y `Sight`. Las piezas visuales tienen `CanQuery` apagado.
  - **Integridad:** es un atributo del `Player`, no del `Root`, porque el `Root` es predicho y solo se escribe dentro de la simulación.
  - **Tipos de Blink:** `src/shared/Net` no pasa por el análisis de tipos, porque Blink 0.18.9 genera código con errores de tipos del solver nuevo.
  - **Prueba con 2 clientes a 150 ms** (RAccess17 dispara y Claude mueve el objetivo con dashes): 58 impactos aceptados y 1 rechazado, con una desviación de 3,6° en un giro brusco. 30 impactos fueron con el objetivo en movimiento y la reducción del dash se aplicó. La primera versión validaba solo con el rayo del servidor y rechazaba el 23 % de los aciertos legítimos.
- **Ajustes del place (Workspace):** `AuthorityMode = Server` puesto a mano en Propiedades (activa NextGenerationReplication, PlayerScriptsUseInputActionSystem, SignalBehavior Deferred, UseFixedSimulation y StreamingEnabled; un script no puede escribirlos).
- **Proyectiles (15 de diciembre de 2026):**
  - **Pilotos y bots** (RAccess17, 21 de diciembre de 2026). El combate no pregunta por jugadores, sino por pilotos (`Shared/Pilots`): un `Player` o una carpeta en `ReplicatedStorage/Bots`. `BotService` les da Armazón y controles virtuales (`CombatInputs.Virtual`) que lee la misma simulación. El servidor juzga sus tiros, porque ningún cliente los reporta. `ZoneService` lleva la Arena y la sala de pruebas, y valida cada petición del panel de desarrollo.
  - `RocketService` vuela cada cohete en el servidor sin Instances (posición, dirección y velocidad) tras cada paso de simulación.
  - Cada paso lanza un rayo contra el mundo (grupo `Sight`) y otro contra las hitboxes actuales de los Armazones (`CombatService.castFrames`, sin rebobinado).
  - `CombatService.explode` reparte el daño. Blink lleva `RocketLaunched` (no fiable, visual) y `RocketExploded` (fiable).
  - Los disparos del Lanzacohetes no generan `ShotReport` ni `ShotFx`.
  - El `.rbxm` del Lanzacohetes se escribió con Lune desde las propiedades leídas en Studio, porque el MCP no puede guardar el place en `snapshots/`. La referencia `PrimaryPart` va en los atributos `Rojo_Id` y `Rojo_Target_PrimaryPart` con un id hexadecimal de 32 caracteres, como los escribe syncback; con otro formato, Rojo no la resuelve.
- Pendiente de la Fase 0: probar el esquema de impactos que propone la spec de combate (hitscan reportado por el cliente y validado por el servidor rebobinando hasta 250 ms; proyectiles simulados en el servidor), porque la documentación de Roblox todavía no cubre proyectiles ni compensación de lag.

## T3. Organización del código

La pregunta es cómo arrancan y se comunican los sistemas (bahías, Taller, botín, combate) dentro del servidor y del cliente.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Knit | Framework de Services y Controllers con remotes automáticos | Muy usado en tutoriales | Su documentación no se actualiza desde 2024; sus remotes automáticos chocan con Blink (T4) y con Server Authority (T2); añade "magia" que hay que aprender |
| B. Módulos propios con ciclo de vida | Un solo Script por lado carga cada Service (servidor) o Controller (cliente), llama `Init()` en todos y luego `Start()`. Las dependencias son `require` explícitos | Cero dependencias; el cargador son unas 60 líneas que Claude lee completas; el tipado estricto funciona sin trucos | Hay que escribir y mantener ese cargador, aunque es mínimo |
| C. ECS con Jecs | Todo el juego como entidades y componentes | Rinde muy bien con cientos de entidades (drones, proyectiles) | Curva alta, poco natural para menús y economía; sin ejemplos de cómo convive con Server Authority |

**Decidido: B.** Es lo más fácil de leer y modificar para Claude Code, y no ata el proyecto a un framework de terceros. Si en Fase 3 los enjambres de drones PvE pesan demasiado, se puede usar Jecs solo para ellos sin cambiar el resto.

Convenciones: cada Service expone funciones tipadas; un Service nunca toca los datos de otro directamente sino por sus funciones; la lógica de reglas (precios, Capacidad de Reactor, daño) vive en `src/shared/Logic` como funciones puras.

## T4. Red

Con T2 = B, el movimiento y los disparos viajan como inputs de Server Authority, no por remotes. Los remotes quedan para acciones de menú: fabricar una parte, guardar una build, desbloquear un Ajuste, comprar un cosmético, elegir misión.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. RemoteEvents a mano | Un remote por acción, validación escrita en cada handler | Sin herramientas extra | Sin tipos entre cliente y servidor; cada handler debe revisar a mano que los datos tengan la forma correcta, y es fácil olvidar uno |
| B. Blink | Describes cada mensaje en un archivo `.blink`; Blink genera el código Luau tipado para cliente y servidor, serializado en buffers | Los tipos se comparten solos; rechaza datos con forma incorrecta antes de llegar a tu código; menos ancho de banda, útil en móvil | Una herramienta más en `rokit.toml` y un paso de generación en `check.ps1` |
| C. Zap | Igual idea que Blink, otro autor | Muy parecido en capacidades | Sin ventaja clara sobre Blink para este juego; lo importante es elegir uno y no mezclar |

**Decidido: B.** El beneficio principal aquí no es la velocidad sino que cada mensaje del cliente llega ya validado en forma y tipado. Blink no reemplaza validar el contenido: el servidor sigue revisando que el jugador tenga los Créditos, que el plano exista y que no esté enviando 50 compras por segundo.

Regla: el código que genera Blink vive en `src/shared/Net` y nunca se edita a mano; se cambia el `.blink` y se regenera.

## T5. UI y estado

Esta decisión es solo la tecnología. El aspecto del HUD de cabina y los menús se decide en el thread de UI/UX. Las tres opciones funcionan con UI Labs para ver componentes sin hacer playtest.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. React-lua + Charm | Port de React a Luau creado por Roblox y mantenido por la comunidad (paquete `jsdotlua/react` por Wally). Charm guarda el estado en "átomos" y su módulo de sync replica datos del servidor al cliente | Claude conoce React a fondo y la API es estable; componentes, hooks y stories de UI Labs siguen patrones conocidos | Más código de base que Fusion para una UI pequeña |
| B. Fusion 0.3 | Librería reactiva nativa de Roblox | Menos código y muy idiomática | La API cambió mucho entre 0.2 y 0.3, y los modelos de IA mezclan las dos versiones; eso produce errores sutiles |
| C. Vide | Librería reactiva ligera | Muy rápida y pequeña | Pocos ejemplos; Claude la conoce poco |

**Decidido: A.** Con Claude Code escribiendo la mayor parte de la UI, lo que más pesa es que el código generado sea correcto a la primera, y React es donde eso más pasa.

Reglas: la UI nunca decide nada del juego, solo muestra estado y envía intenciones por Blink. El estado del jugador (Créditos, inventario, builds) vive en átomos de Charm que el servidor actualiza; la UI los lee. **Cómo llega el perfil (hito 3a):** `DataService` envía a su dueño el evento de Blink `ProfileState` al cargar y tras cada cambio, y `MenuController` lo guarda en un átomo de Charm. No se usa CharmSync: el perfil es de un solo jugador y cambia pocas veces, así que un envío completo y tipado es más simple. Los estilos usan el sistema Styling nativo de Roblox (StyleSheet con tokens), como propone la spec de UI/UX. Cada componente nuevo lleva su story de UI Labs junto al archivo (`Button.story.luau`).

## T6. Modelos y assets

Rojo lleva el código del repo a Studio, pero los modelos se construyen en Studio (con el MCP y tus plugins). La pregunta es cómo llegan al repo para tener historial y para que el place Arena de Fase 2 pueda reusarlos.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Solo en el place | Los modelos viven en el archivo del place publicado; Git no los ve | Cero pasos extra | Sin historial: si rompes un modelo no hay vuelta atrás; Claude Code no puede leerlos desde el repo; difícil compartirlos con otro place |
| B. Rojo syncback | Guardas una copia del place en `snapshots/` (ignorada por Git) y corres `rojo syncback`, que escribe los modelos como `.rbxm` en `assets/`. Rojo los sirve de vuelta a Studio | Historial en Git, un comando, y ya viene en tu Rojo 7.7.1. Ambos places leen la misma carpeta, sin Packages | Los `.rbxm` son binarios, así que los cambios se revisan en Studio, no en el diff. Hay que seguir el orden de pasos para no pisar cambios |
| C. Packages de Roblox | Cada modelo es un Package en la nube con versiones propias | Se actualiza en todos los places a la vez | Versionado fuera de Git; más clics; Claude Code no ve su contenido |

**Decidido: B.** Es el único flujo que deja todo en el repo sin exportar modelos a mano.

Flujo fijo para construir:

1. Construir o editar en `Workspace/_Taller`, una carpeta que Rojo no administra, para que un resync no borre trabajo sin guardar.
2. Mover el modelo terminado a su sitio administrado (por ejemplo `ReplicatedStorage/Assets/MechaParts/<Ranura>/<IdPieza>`).
3. File → Save to File As en `snapshots/` y correr `rojo syncback syncback.project.json --input snapshots/<archivo>.rbxl`, primero con `--dry-run --list`.
4. Revisar en Studio y hacer commit.

Estructura de cada pieza (blockout de Fase 0):

- **`Root`:** `PrimaryPart` invisible, la caja que cuenta para el validador. Al ensamblar no choca ni pesa: el Armazón se mueve con un `Root` de movimiento aparte (8×18×7, de 4 a 22 studs sobre el suelo) que crea `FrameBuilder`. Junto a él va una caja `Body` (18×18×10, sin masa ni consultas, grupo de colisión `Body`) que solo choca con la `Body` de otros Armazones: así dos Armazones se detienen hombro con hombro en vez de meterse uno en otro, y contra paredes, coberturas y escalones manda el `Root` estrecho (pedido por RAccess17 el 17 de diciembre de 2026). La spec permite 1 o 2 colisiones por mecha.
- **`Visual`:** el detalle, soldado y `Massless`, con `CanCollide`, `CanTouch` y `CanQuery` apagados.
- **Sockets:** el chasis lleva `Anclaje_Piernas`, `Anclaje_BrazoD`, `Anclaje_BrazoI`, `Anclaje_Hombro`, `Anclaje_Nucleo`, `Anclaje_Sistema` y `Vista`. Las demás piezas llevan `Montaje`; el brazo derecho lleva `Agarre`, el izquierdo `Montaje_Tactico` y el arma `Agarre_Apoyo` (agarre delantero para la mano izquierda) y `Boca`. Cada brazo tiene tres cajas de impacto ajustadas a sus Parts, `ArmR_Hombro` en la unión con el torso y la hombrera, `ArmR_Superior` alineada con el torso e `ArmR_Inferior` a lo largo del antebrazo (igual para `ArmL`), para no tapar la cabina cuando los brazos sostienen el arma delante del pecho. Los attachments van sin rotación respecto a su Part, así que encajar una pieza solo junta posiciones; el arma sí gira con la mano, porque `Agarre` vive en el hueso `Hand`, que toma la orientación de la pose del arma (`src/shared/Data/WeaponPoses.luau`).
- **Brazos:** dos modelos aparte en `MechaParts/Arms` (`arm_r_osric`, `arm_l_osric`). El chasis nombra los suyos en `MechaParts.luau` (`arms`).
- **Tamaño por chasis** (RAccess17, 22 de diciembre de 2026). Las poses de arma, la cabina y los brazos se midieron con el primer Medio. Cada chasis guarda `armScale`, el largo de sus brazos respecto a aquel (Ligero 0,87, Medio 0,918, Pesado 1,07), y `ArmPose`, el viewmodel y `FrameBuilder` dibujan poses, Arma, Táctico y Sistema a ese tamaño. El daño, el alcance y la puntería no cambian. Ninguna pieza visual puede llamarse como una articulación (`Elbow`, `KneeR`...): el código busca las articulaciones por nombre.
- **Huesos:** carpeta `Rig` con partes invisibles y Motor6D (`HipL/R`, `KneeL/R`, `AnkleL/R` en piernas; `Elbow` y `Wrist` en brazos). `FrameBuilder` añade `ShoulderR` y `ShoulderL`.
- **Hitbox:** solo el chasis tiene la carpeta `Hitbox` con las 6 zonas (`Cockpit`, `Front`, `Core`, `ArmR`, `ArmL`, `Legs`), cajas invisibles con etiqueta `AimTarget`. `CombatService` lee sus posiciones respecto al `Root` de movimiento al desplegar.
- **Táctico y Hombro:** su `Montaje` va en `Montaje_Tactico` (antebrazo izquierdo, en la cara que mira al rival con el brazo levantado; el modelo se extiende hacia -X, apunta hacia ahí y no gira; RAccess17, 22 de diciembre de 2026) y en `Anclaje_Hombro` (el modelo sube desde ahí y apunta a -Z). El Hombro lleva además `Boca`, de donde salen sus proyectiles. Una pieza sin modelo todavía es una caja provisional.
- **Modelos escritos con Lune** (como la bahía `assets/Base/Bay.rbxm`):
  - Las posiciones de los Attachments se guardan con `CFrame`, porque Lune no guarda `Position`.
  - `PrimaryPart` va en los atributos `Rojo_Id` y `Rojo_Target_PrimaryPart`. Aun así, Rojo solo lo resuelve en una sincronización completa, así que `BayService` lo pone él mismo en cada copia.
- **Validador:** `src/server/Frame/ModelValidator.luau`; corre al iniciar en Studio y escribe cada problema en la consola. Presupuesto de Parts visuales: chasis 90, piernas 60, brazo 25, arma 25, táctico 10, hombro 15, sistema 10.

Fuera de syncback: Terrain (syncback no lo puede leer), Lighting y el mapa base. Esos viven en el place publicado y sus ajustes se anotan en `docs/`. Nombres de hermanos repetidos están prohibidos dentro de `Assets`, porque syncback convierte esa carpeta entera en un solo binario.

## T7. Guardado de datos

Un error de guardado borra el progreso de un jugador, y eso mata un juego nuevo más rápido que cualquier bug de combate.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. ProfileStore | Módulo de loleris, sucesor de ProfileService. Bloquea la sesión para que dos servidores no escriban el mismo perfil, guarda solo y reintenta | Resuelve la duplicación de objetos y la pérdida al cambiar de servidor, justo lo que pasará con los teleports de Fase 2 | Una dependencia externa, sin costo real |
| B. DataStoreService a mano | Llamadas directas a la API de Roblox | Control total | Bloqueo de sesión, reintentos y cola de guardado son código propio y delicado |
| C. DataStore2 | Módulo antiguo y popular | Muchos tutoriales viejos | Sin bloqueo de sesión; superado por ProfileStore |

**Decidido: A.**

Esquema del perfil (versión 5), alineado con la spec de mechas y partes: el chasis (Ligero, Medio o Pesado) va primero y filtra Táctico, Hombro y Núcleo; las partes no tienen niveles ni copias:

```lua
-- Perfil v5 (ProfileStore). La v3 cambió la ranura Legs por System; la v4 guarda los Ajustes de pantalla; la v5 cambia la lástima por los niveles. Claves en inglés; ver docs/consolidacion.md.
version        -- número de esquema, para migraciones
credits        -- número
isotopes       -- número (solo cosméticos)
blueprints     -- { [partId] = true }
parts          -- { [partId] = true }  fabricadas una vez, para siempre
adjustmentSlots-- { [partId] = true }  ranura de Ajuste desbloqueada (Fase 2)
adjustments    -- { [adjustmentId] = true }  Ajustes genéricos fabricados (Fase 2)
loadouts       -- lista de builds (formato en mechas-y-partes.md, "Guardado de builds")
activeLoadout  -- índice
loadoutSlots   -- 3 gratis; hasta 6 comprando con Créditos
missions       -- misiones y partidas cobradas; 0 = la próxima es la primera (v2)
threat         -- nivel de amenaza más alto desbloqueado, 1 a 3 (v2)
rank           -- { xp }  experiencia total; el nivel sale de ella (Logic/Levels, v5)
pvp            -- { mmr, leaguePoints, league, warmupDay, warmupLeft,
               --   streak = { level, updatedAt }, frozenStreak = { level, frozenAt } }  Fase 2
cosmetics      -- { paints, decals, arms, cockpits, accessories }
purchases      -- { [purchaseId] = true }  recibos procesados
settings       -- las opciones de Data/Settings, todas números (v4), más controls y autoFirePvE
```

Reglas: cada cambio de esquema sube `version` y añade una migración en `DataService`; nunca se borra un campo sin migrarlo. Las definiciones fijas del juego (estadísticas de partes, costos de fabricación, tablas de botín, armas) no se guardan en el perfil: viven como tablas Luau tipadas en `src/shared/Data`. Las compras con Robux se procesan en `ProcessReceipt` y se registran en `compras` para no darlas dos veces. En Studio se usa un perfil de prueba con un nombre de store distinto, para no tocar datos reales.

## T8. Pruebas

Claude Code necesita una forma de comprobar su propio trabajo sin que tú pruebes cada cambio a mano.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Solo playtests | Claude prueba todo con playtests por el MCP de Studio | Prueba el juego real | Lento; no detecta errores de fórmulas que solo aparecen en casos raros |
| B. Lune + playtests | La lógica pura de `src/shared/Logic` (precios, Capacidad de Reactor, daño, migraciones de datos) se prueba en segundos con Lune, fuera de Roblox. Lo que necesita el motor se prueba con un playtest por MCP siguiendo un guion | Rápido donde se puede y real donde hace falta; Lune ya está instalado | Obliga a separar las reglas del código que toca Instances, algo que conviene de todos modos |
| C. Jest-lua dentro de Roblox | Pruebas que corren dentro del motor, en CI con Open Cloud | Cobertura completa automatizada | Mucha configuración para un dev solo; desproporcionado ahora |

**Decidido: B.**

Compuerta antes de cada commit: `scripts/check.ps1` (formato, lint y tipos) y `scripts/test.ps1` (pruebas de Lune) deben pasar. GitHub Actions corre lo mismo en cada push. Para cambios de gameplay, Claude además hace un playtest por MCP, lee la consola y toma una captura como evidencia.

**Prueba de carga para el criterio de salida de la Fase 0** (decidido por RAccess17 el 14 de diciembre de 2026). Mide los 8 Armazones en un móvil de gama baja y los Hz de un servidor real, cosas que Studio no puede medir.

- **Comando:** `/prueba N` en el chat pone N maniquíes (0 a 7) en un círculo de 34 studs, 60 studs delante de tu Armazón; `/prueba 0` los quita. Cada maniquí camina, hace dash 0,3 s de cada 3 s y dispara ráfagas de 1,5 s cada 6 s, con su pose de arma e inclinación (opción A, maniquíes cinemáticos: el servidor mueve su `Root` anclado; no pasan por la simulación ni se les puede dar).
- **Quién y dónde:** el comando solo se crea en Studio o en un place de pruebas listado en `src/shared/Data/DevAccess.luau` (`testPlaces`); en el juego real no existe. En un place de pruebas solo lo usan las cuentas de `users`.
- **Medidas:** cada 5 s el servidor manda su ritmo de simulación (`DevStats`, solo a las cuentas autorizadas) y el cliente escribe en el chat una línea como `SYS PRUEBA 8 ARM · SRV 60 Hz 18 ms · CLI 47 FPS 31 ms`: Armazones en pantalla, Hz del servidor y su peor paso, FPS del cliente y su peor fotograma.
- **Código:** `Logic/StressTest` (reglas y ruta, con pruebas Lune), `Services/StressService` y `Controllers/StressController`; `MechaFxController` anima también los modelos con la etiqueta `FrameDummy`.
- **Primera medida (14 de diciembre de 2026):** RAccess17 en una Galaxy Tab S9 FE (gama media) con gráficos manuales al máximo, en el place de pruebas "TEST HP" (servidor real de Roblox), con 8 Armazones en pantalla durante varios minutos. Servidor a 58-60 Hz, peor paso de 18 a 34 ms; cliente a 56-59 FPS, peor fotograma de 30 a 49 ms, con un tirón aislado de 141 ms. Pasa con margen. RAccess17 aceptó la Tab S9 FE como móvil de referencia del criterio, porque es el más débil que tiene; un teléfono de gama baja puede rendir la mitad.

## Estructura del repo

Asume las recomendaciones de arriba. Respeta lo que ya creó la toolchain (`src/server`, `src/client`, `src/shared`, `Packages`) y solo añade carpetas dentro.

```
MechaTycoon/
  CLAUDE.md                  reglas para Claude Code (se escribe al final del plan)
  docs/                      un spec por área (este documento incluido)
  rokit.toml  wally.toml  selene.toml  stylua.toml  .luaurc
  default.project.json       place Base
  arena.project.json         place Arena (Fase 2)
  syncback.project.json      solo mapea assets/
  network/
    juego.blink              definición de mensajes (T4)
  assets/                    modelos .rbxm escritos por syncback (T6)
  src/
    shared/
      Data/                  definiciones fijas: partes, armas, materiales, cosméticos
        Economy.luau         costos y botín de las misiones (spec de economía)
      Logic/                 funciones puras: costos, Reactor, botín, daño (probadas con Lune)
      Simulation/            módulos de BindToSimulation, corren en cliente y servidor (T2)
      Net/                   generado por Blink, no editar
      Types.luau             tipos compartidos
    server/
      init.server.luau       cargador: Init() y Start() de cada Service
      Services/              DataService, BayService, HangarService, LoadoutService,
                             DeployService, MissionService, LootService, CombatService,
                             AbilityService, RocketService, EnemyService,
                             BotService, ZoneService, RepairService, ModuleService, TelemetryService,
                             MonetizationService
    client/
      init.client.luau       cargador de Controllers
      Controllers/           InputController, CameraController, MechaFxController, ...
      UI/
        Styles/              StyleSheets: tokens, tema Base, tema Cabina
        Components/          piezas reutilizables, cada una con su .story.luau al lado
        Screens/             pantallas completas (FrameHud, Hangar, MissionReport, Shop, ...)
        Icons/               ids de iconos y 9 cortes
        State/               átomos de Charm
  tests/                     pruebas de Lune (*.spec.luau)
  scripts/
    check.ps1                formato, lint, tipos (ya existe)
    test.ps1                 pruebas de Lune
  snapshots/                 copias del place para syncback (ignorado por Git)
  Packages/                  dependencias de Wally (ignorado por Git)
```

`CLAUDE.md` repite este mapa con una línea por carpeta, para que Claude Code sepa dónde va cada archivo sin adivinar.

## Reglas del flujo Rojo + MCP de Studio

El repo es la fuente de verdad del código (decisión de flujo C). El MCP de Studio es para todo lo que necesita el motor.

| Tarea | Herramienta | Regla |
| --- | --- | --- |
| Escribir o editar código | Archivos del repo + Rojo | Nunca crear ni editar Scripts por el MCP: Rojo los sobrescribe o se pierden |
| Construir modelos | MCP y plugins, en `Workspace/_Taller` | Después, flujo de syncback (T6) |
| Probar gameplay | Playtest por MCP | `rojo serve` conectado y `check.ps1` en verde antes de empezar |
| Leer errores | Consola por MCP | Copiar el error exacto al reporte, no parafrasearlo |
| Evidencia visual | Captura por MCP | Una captura por cambio visible |
| Inspeccionar el árbol | MCP | Solo lectura; para cambiar algo administrado por Rojo, cambiar el archivo |
| Terrain, Lighting, mapa base | Studio, en el place publicado | Anotar los ajustes en `docs/` |

Publicar: se publica desde Studio con Rojo conectado, nunca con `rojo build` sobre el place, porque eso borraría Terrain y el mapa base.

## Seguridad y anti-exploit

Regla base: el cliente pide, el servidor decide. Cualquier número que venga del cliente (precio, daño, cantidad, posición) se ignora o se recalcula.

| Quién manda | Datos |
| --- | --- |
| Solo el servidor | Créditos, Isótopos, planos, partes, Ajustes, builds, compras, daño, vida, botín y niveles (calculados al terminar la actividad), participación mínima, resultado de partidas |
| Servidor con predicción del cliente (Server Authority) | Posición y movimiento del mecha, disparos |
| Solo el cliente | Cámara, efectos, UI |

Reglas para cada mensaje de Blink que llega al servidor:

1. Blink valida la forma; el handler valida el contenido: que el id exista en `src/shared/Data`, que el jugador tenga el plano y los recursos.
2. Límite de frecuencia por jugador y por mensaje (por ejemplo, 5 compras por segundo), con `src/server/Throttle.luau`. Pasarse no hace nada en el juego (el Hangar recibe un rechazo, para que su pantalla no se quede esperando) y suma un aviso en el registro del servidor.
3. Cada jugador solo puede modificar su propia bahía; las acciones del Hangar (fabricar, montar, pintar, configuraciones) exigen estar a pie junto a la consola de la propia bahía, no en misión.
4. La Capacidad de Reactor (100 en todos los modos) y la compatibilidad con el chasis se validan en el servidor al guardar una build y otra vez al desplegar, para que una build modificada no entre a PvP.
5. Toda operación que da o quita recursos pasa por una sola función de `DataService`, para que no haya dos caminos que se puedan explotar.

Con Server Authority no hace falta escribir detección de speedhack ni de vuelo. Lo que sí queda pendiente para Fase 0 es cómo validar un impacto de hitscan contra un objetivo que el tirador ve con retraso.

## Rendimiento en PC, móvil y consola

El móvil de gama media es el límite que manda. Estos presupuestos son un punto de partida, a ajustar con MicroProfiler en la Fase 0.

| Recurso | Presupuesto inicial | Cómo se cumple |
| --- | --- | --- |
| FPS en móvil medio | 60 en la base, 45 mínimo en combate | Probar en un teléfono real al cerrar cada fase |
| Simulación del servidor | 59 Hz o más | El visualizador de Server Authority (Ctrl+Shift+F6) muestra la tasa real; debajo de 59 se degrada la predicción |
| Parts por mecha | 265 visibles más 150 de cabina interior que solo ve su piloto (A6 = B); 1 o 2 colisiones | Detalle con `CanCollide`, `CanQuery` y `CanTouch` apagados; las hitboxes son simples, las fija el chasis y van separadas del modelo de Parts |
| Armazones en la base | 6, uno por bahía | En la base los Armazones están anclados como vitrina; solo el que se despliega se vuelve físico |
| Streaming | StreamingEnabled activo | Ya lo exige Server Authority; la zona de misión se descarga sola para quien está en la base, y al revés |
| Ancho de banda | Mensajes de menú en buffers | Blink (T4) |

Para consola y móvil: todo control nace como `InputAction`, así teclado, táctil y mando comparten el mismo código. La UI se diseña para la pantalla más chica (teléfono en horizontal) y para leerse a 3 metros en TV; los detalles van en el thread de UI/UX.

### Peleas grandes (medido el 24 de diciembre de 2026)

En la laptop de RAccess17 (Radeon 680M integrada, modo silencioso, ventana de 2090×1104, gráficos al máximo), en Play de Studio, con bots Medios y Pesados en modo combate:

| Escenario | Antes: FPS · peor 1 % | Después: FPS · peor 1 % |
| --- | --- | --- |
| Sin bots | 95 · 12 ms | 105 · 13 ms |
| 2 bots | 67 · 81 ms | 98 · 12 ms |
| 6 bots | 27 · 394 ms | 82 · 14 ms |
| Relé, amenaza IV, oleada 8, 24 enemigos | sin medir | 88 · 14 ms |

Studio dibujando solo cielo, sin nada del juego, da 132 FPS en esa laptop: es el techo ahí dentro, porque el servidor y el editor corren en la misma máquina. Los FPS de un jugador se miden en el juego publicado.

Lo que costaba y cómo quedó:

- **Hitboxes en el servidor:** cada proyectil y cada bala de bot volvía a resolver los brazos de todos los Armazones. Ahora `CombatService` descarta los que quedan a más de 40 studs de la trayectoria y calcula las cajas de cada momento una sola vez (`boxesAt`).
- **IK de los brazos:** ver [dirección de arte](direccion-arte.md). De unos 0,8 ms por Armazón y frame a 0,03.
- **HUD:** un número que cambia redibuja solo su panel (`Components/FramePanels`). Lo que se mueve en cada frame se escribe directo en sus instancias, y solo si cambió (`Hooks/usePainter`), en un ScreenGui aparte (`CockpitMoving`): un elemento que se mueve obliga a Roblox a dibujar de nuevo todo su ScreenGui.
- **Bordes de los medidores:** `Components/Segment` los hace con un Frame detrás; cada `UIStroke` es una llamada de dibujo.
- **Cabina y viewmodel:** se mueve una sola pieza anclada y el resto va soldado a ella, cuatro veces más barato que `BulkMoveTo` con todas.

Regla: nada que cueste por Armazón se multiplica por proyectil, y ningún componente grande del HUD se suscribe a un dato que cambia en cada frame.

## Fuentes

Consultadas el 14 de diciembre de 2026.

- [Server authority model](https://create.roblox.com/docs/projects/server-authority) y [Server authority techniques](https://create.roblox.com/docs/projects/server-authority/techniques), documentación de Roblox
- [Anuncio de Server Authority](https://about.roblox.com/newsroom/2026/07/creating-responsive-cheat-resistant-games-roblox-server-authority), Roblox, 9 de julio de 2026
- [Rojo Syncback](https://create.roblox.com/docs/projects/rojo/syncback), documentación de Roblox
- [Blink](https://devforum.roblox.com/t/blink-an-idl-compiler-written-in-luau-for-roblox-buffer-networking-0185/2959671), DevForum, versión 0.18.5
- [ProfileStore](https://devforum.roblox.com/t/profilestore/3190543), DevForum
- [Charm](https://github.com/littensy/charm), GitHub
- [Knit](https://sleitnick.github.io/Knit/docs/intro), documentación oficial
