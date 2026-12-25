# Fases de implementación

No hay fecha límite: cada fase termina cuando su **criterio de salida** se cumple y RAccess17 la juega. No se empieza una fase sin cerrar la anterior. Cada tarea enlaza la spec que la define; si una tarea y una spec no coinciden, manda la spec (y se avisa a RAccess17).

## Fase 0: base técnica y "¿se siente bien el Armazón?" (cerrada el 21 de diciembre de 2026)

Objetivo: un Armazón gris que camina, corre, hace dash y dispara con Server Authority en un mapa vacío. Si el mecha no se siente bien aquí, nada más importa.

**Repo y toolchain** ([arquitectura](arquitectura-tecnica.md))

- [x] Añadir Blink a `rokit.toml`, crear `network/game.blink` y el paso de generación a `src/shared/Net` en `scripts/check.ps1`.
- [x] Crear `scripts/test.ps1` (Lune sobre `tests/**/*.spec.luau`) y un GitHub Action que corra `check.ps1` y `test.ps1`.
- [x] Wally: `jsdotlua/react`, `jsdotlua/react-roblox`, Charm, ProfileStore (verificar nombres y versiones actuales en el índice de Wally antes de añadirlos).
- [x] `.gitignore`: excepción `!assets/**` para los `.rbxm` de syncback; `syncback.project.json`; mapear `ReplicatedStorage/Assets` a `assets/` en `default.project.json`.
- [x] Cargadores `src/server/init.server.luau` y `src/client/init.client.luau` (Init/Start, require explícitos).
- [x] `DataService` con ProfileStore, perfil v1 y store de pruebas separado en Studio.

**Armazón** ([combate](combate-controles.md), [mechas](mechas-y-partes.md))

- [x] `Workspace.AuthorityMode = Server`, StreamingEnabled, Input Action System con contextos Combate / Menú / Base y bindings de PC, mando y táctil. Hecho el 15 de diciembre de 2026:
  - Server Authority y el contexto `Combat` con PC, mando y táctil.
  - L3 alterna la carrera.
  - Los contextos Menú y Base existen, listos para sus pantallas de la Fase 1.
  - L3 probado por RAccess17 con un mando de Xbox el 21 de diciembre de 2026: funciona. Táctil probado en su tablet el mismo día: funciona; pidió más ergonomía, y los controles táctiles ahora tienen un tamaño real fijo (el de un celular) en cualquier pantalla, en vez de crecer con la tablet. Falta confirmarlo en la tablet y probar en un celular.
- [x] Armazón como `Character` del jugador al desplegar; módulo de movimiento en `src/shared/Simulation` con `BindToSimulation`: caminar, correr, dash, dash en carrera + estabilización (C7), salto corto, escalones de 4 studs. Probado en Studio sin latencia; la prueba de 150 ms va con el criterio de salida.
- [x] Decidir `Humanoid` + `ControllerManager` o controlador propio, con una prueba de cada uno y nota en `docs/`. Decidido sin prueba comparativa: `ControllerManager` (ver arquitectura, T2).
- [x] Hitboxes de 6 zonas por chasis con etiqueta `AimTarget`; historial de posiciones de 1 s. Las cajas viven en la carpeta `Hitbox` del modelo del chasis.
- [x] Rifle de Asalto hitscan: cliente reporta, servidor rebobina (máx. 250 ms) y valida; multiplicadores de zona; contador de sospecha. Probado con 2 clientes a 150 ms. Falta para el combate completo: escudo/blindaje. La destrucción a 0 (versión de la Fase 0) y el marcador de acierto ya están hechos.
  - **Destrucción probada en Studio el 15 de diciembre de 2026:**
    - Con 1 cliente: Reset, autodaño y caída del mapa acaban en destrucción y reaparición; apagado, no se mueve ni dispara.
    - Con 2 clientes: el Armazón que explota quita 400 al vecino que tiene el brazo encima del centro, y el destruido reaparece a los 6 s.
    - El tinte de zona sale en la pantalla del tirador 216 ms antes de que el servidor confirme el impacto. También sale sobre un Armazón que acaba de reaparecer. Antes no salía, porque el Highlight seguía dentro del Armazón destruido.
- [x] Un proyectil simulado en el servidor (Lanzacohetes) para probar el esquema C. Lanzacohetes con modelo de bloques, vuelo y explosión en el servidor, autodaño del 25 % y comando `/arma`. Probado en Studio el 15 de diciembre de 2026:
  - **Con 1 cliente:** vuelo, explosión, autodaño, cadencia y recarga.
  - **Con 2 clientes:** el impacto directo quita 750. Pegado a la pared, el rival recibe 566 a 4,2 studs, y una placa en medio bloquea el daño.
- [x] Cámara en primera persona desde la cabina, campo de visión, zoom, `LocalTransparencyModifier` del modelo propio salvo brazos. Cámara en `Vista`, FOV 80, giro al 50 % en estabilización, zoom a 50° con sensibilidad al 60 % (mantener con ratón, alternar con mando y táctil), brazos, Arma y Táctico visibles en un viewmodel con la pose de Disparo en cabina (siempre lista; baja al correr, en el dash en carrera y en su estabilización, cuando no se puede disparar). Falta el ajuste de FOV de 70° a 100°, que llega con Ajustes (Fase 2); el encuadre del viewmodel se midió a 80° y con otro FOV habrá que compensarlo.
- [x] Sensación: pasos con IKControl, retroceso, búfer de 150 ms (hecho), marcador de acierto, indicador direccional de daño (lista en combate). Hecho: retroceso del arma y la cámara, pasos y aterrizaje en la cámara (pausados durante el dash), vaivén del arma al correr, marcador de acierto con tinte de zona e indicador de daño. Pies con solver propio y límites mecánicos hechos, y el tinte de brazos y piernas marca solo el tramo golpeado. Sonidos de pasos (propios y de los demás, en 3D) y del marcador de acierto hechos el 21 de diciembre de 2026 con audios gratuitos del Creator Store como placeholders (permitido por RAccess17 para las fases tempranas; `Data/Sounds`), a reemplazar por sonidos propios más adelante. RAccess17 notó que la rampa de carrera de 1 s se siente poco: para otra fase, más señales de velocidad (el marco de la cabina moviéndose más brusco, sonidos, efectos de pantalla).
- [x] Kit de prueba PvP (pedido por RAccess17 el 17 de diciembre de 2026 para probar con amigos dentro de la Fase 0; no adelanta la Arena ni el HUD completo de la Fase 1):
  - **HUD mínimo:** las piezas del mock-up que ya tienen datos reales, con react-lua y los tokens, para reutilizarlas en la Fase 1. Son la Integridad (silueta que se vacía y parpadea en la zona golpeada, y barra segmentada con marca de daño reciente; sin escudo, porque aún no existe), las cargas de dash con la recarga, y el Armamento (nombre, cargador por balas con la última como bloque alto, recarga, contador grande). Con táctil suben por encima del joystick y del arco de botones. Falta: el icono del arma, la curvatura de los paneles y los cuadros de habilidad, que no tienen datos todavía.
  - **Recinto de prueba** (`Workspace/ArenaPrueba`, en el place, fuera de Rojo): ver [dirección de arte](direccion-arte.md#arena-pvp-escala-de-armazón). El Armazón aparece en el `SpawnLocation` más lejano de los demás Armazones, mirando hacia donde mira el punto.
  - **2PT de RAccess17 el 17 de diciembre de 2026.** Pendientes:
    - ~~**Bug importante:** muy pegado a una pared (por ejemplo, los pilares que tapan todo el Armazón), la vista de la cabina la atraviesa y se puede ver y disparar a través de ella.~~ Corregido el 17 de diciembre de 2026: el ojo de cabina se queda 1 stud antes de la pared, y el servidor comprueba la línea de vista desde su propio ojo (ver [combate](combate-controles.md)).
    - ~~Casi toda la cobertura no sirve porque el Armazón no se agacha: tiene que ser más alta y más grande.~~ Hecho el 17 de diciembre de 2026: coberturas de 30 studs de alto, que tapan al Armazón entero (ver [dirección de arte](direccion-arte.md#arena-pvp-escala-de-armazón)).
    - ~~Hay que dejar más claro cuándo muere un jugador, tanto para el que murió como para el que lo mató.~~ Hecho el 17 de diciembre de 2026: cámara de destrucción, líneas ALERTA/SYS y marcador de derribo (`docs/combate-controles.md`, "Despliegue y destrucción"). En su 2PT a RAccess17 le gustó mucho la killcam.
    - ~~Para después (2PT del 17 de diciembre de 2026): para el que mata, el derribo aún no se nota mucho al ver el Armazón destruido en tercera persona.~~ Hecho el 17 de diciembre de 2026: el Armazón derribado se desploma y queda como chatarra oscura y humeante, con una explosión en dos tiempos (ver [combate](combate-controles.md), "Despliegue y destrucción").
  - **Más hallazgos del 2PT de RAccess17 (17 de diciembre de 2026):**
    - ~~En el dash, la pierna trasera se queda pegada al suelo atrás en vez de arrastrar los dos pies.~~ Hecho el 17 de diciembre de 2026: en el dash los dos pies se deslizan juntos un poco detrás de la cadera (`GameFeel.DASH_FOOT_BACK`). Además, si el Armazón salta más de 20 studs en un frame (un teletransporte), los pasos empiezan de cero en vez de doblarle el cuerpo.
    - ~~Agrandar la caja de colisión para no atravesar a un enemigo al chocar con él.~~ Hecho el 17 de diciembre de 2026: caja `Body` de 18×18×10 que solo choca entre Armazones (ver [arquitectura](arquitectura-tecnica.md)).
    - ~~Las balas atraviesan la unión entre el hombro y el torso.~~ Hecho el 17 de diciembre de 2026: la cintura escapular no tenía caja; ahora `ArmR_Hombro`/`ArmL_Hombro` la cubren como brazo.
    - ~~Al correr, la animación vista desde la cabina tiene algo de jitter.~~ Hecho el 17 de diciembre de 2026: el cliente mueve el Root en pasos de física de 1/240 s y cada frame trae cero, uno o dos, así que la cámara pegada al Root saltaba a cualquier FPS. Ahora el ojo avanza con la velocidad medida en cada frame y se corrige suave hacia el Root (`CockpitCamera.EYE_FOLLOW`). A 240 FPS seguía el temblor en brazos y arma, por dos causas medidas: Roblox recolocaba las piezas del viewmodel (no simuladas) solo unas 60 veces por segundo aunque sus articulaciones cambiaran cada frame, y el balanceo de los pasos leía `AssemblyLinearVelocity`, que en el cliente con predicción da un diente de sierra a 60 Hz (32 → 22,5 → 32). Ahora el viewmodel está anclado y `ViewmodelController.place` coloca cada pieza cada frame, y el balanceo usa la velocidad planeada de la simulación limitada por la medida.
    - ~~La silueta del HUD a veces se pone roja en una zona distinta de donde se disparó.~~ Hecho el 17 de diciembre de 2026: la silueta dibujaba la cabina como una cabeza, pero la caja `Cockpit` está al centro del pecho. Ahora se dibuja con las cajas del chasis Medio (cabina dentro del torso y hombros como brazo).
    - ~~La silueta del HUD no coincide con el diseño actual del Armazón.~~ Hecho el 17 de diciembre de 2026: silueta nueva según el boceto de RAccess17 (sin cabeza, cabina como ventana en el pecho, faja, pelvis, y brazos y piernas por segmentos). Para otra fase: cada Armazón con su propia silueta en el HUD.
    - ~~A veces un tiro al antebrazo marca piernas y uno al muslo marca brazo.~~ Hecho el 17 de diciembre de 2026: la caja única de las piernas sobresalía delante de las caderas; ahora son tres cajas ajustadas (ver [combate](combate-controles.md)).
- [x] Lógica pura en `src/shared/Logic` con pruebas Lune: CR, peso/velocidad, daño por zona, validación de build. Hecho: CR, peso/velocidad, movimiento, validación de build (`Build.spec`), armas (cadencia, cargador, recarga, caída de daño, multiplicadores de zona, dispersión; `Weapon.spec`) y geometría de impactos.

**Arte** ([dirección de arte](direccion-arte.md))

- [x] Validador de modelos (nombres, `Root`, `Montaje`, `PaintZone`, colisiones, conteo de Parts por pieza).
- [x] Blockout del chasis Medio + piernas Bípedas + Rifle por MCP en `Workspace/_Taller`, primer ciclo completo de syncback.

**Criterio de salida**

- Dos clientes con 150 ms de ping simulado haciendo dash a la vez sin tirones visibles, y simulación del servidor a 59 Hz o más. Si falla: pasar a C3 = A (cliente mueve, servidor valida) antes de construir nada encima, y avisar a RAccess17. **Pasado:** en Studio el 14 de diciembre de 2026 con el Armazón completo (60 Hz, sin tirones, ver arquitectura), y el servidor publicado a 58-60 Hz con 8 Armazones (ver arquitectura, T8).
- 8 Armazones de 250 Parts en pantalla en el móvil de referencia a 45 FPS o más. Referencia: Galaxy Tab S9 FE (gama media), el móvil más débil que tiene RAccess17, aceptada por él el 14 de diciembre de 2026 en lugar de un móvil de gama baja. **Pasado:** 56-59 FPS con gráficos manuales al máximo y el servidor publicado a 58-60 Hz (ver arquitectura, T8). Si aparece un móvil más débil, repetir con `/prueba 7`. **Regresión del 17 de diciembre de 2026:** con los brazos de 7 articulaciones la misma prueba dio 19-25 FPS (CPU 50-60 ms, de ellos 36 ms en scripts del cliente; GPU 25-45 ms). Causa: cada brazo de cada Armazón repetía la búsqueda completa de su IK en cada frame (unas 300 evaluaciones por Armazón). Arreglo: búsqueda cercana a la solución anterior con búsqueda completa cada 15 resoluciones, sin resolver si la pose no cambió, y a 20 Hz más allá de 120 studs (`GameFeel.ARM_SOLVE_RANGE`). En PC, MechaFx pasó de 10,5 a 1,1 ms por frame. `/prueba` ahora también escribe una línea `SYS CPU` con el costo de cada Controller, y cada uno sale con su nombre (`Hp.<nombre>`) en el MicroProfiler. Medido de nuevo por RAccess17 en la Tab S9 FE el mismo día, con gráficos al máximo: 50-58 FPS, scripts del cliente unos 6,7 ms (MechaFx 4,2, Legs 1,3, Camera 0,3). **Pasado otra vez.**
- RAccess17 juega el Armazón gris y dice que se siente pesado pero ágil. **Pasado** el 21 de diciembre de 2026: RAccess17 lo dio por bueno. Dijo que todavía se siente un poco raro, pero que lo que falta queda fuera del alcance de la Fase 0. Para fases posteriores: más señales de velocidad y peso (el marco de la cabina moviéndose más brusco, sonidos propios, efectos de pantalla), la silueta del HUD por Armazón, el arma del viewmodel que se mete en las paredes, el antebrazo que roza el bisel de la escotilla y la compensación del encuadre con otro FOV (Fase 2). Falta probar el táctil en un celular.

## Fase 1: MVP (PC y móvil)

Objetivo: el loop completo (hangar → despliegue → defensa → botín → Taller) con las 16 piezas.

- [ ] Base común: 6 bahías (un modelo de `assets/` clonado 6 veces, en lugar de un Package; RAccess17, 21 de diciembre de 2026), patio con Taller, campo de tiro, plataforma de despliegue y tienda (vacía); asignación de bahía al entrar. **Hito 1** (rama `phase1/base-and-deploy`): blockout del mapa y de la bahía, asignación de bahía, Armazón de vitrina, avatar a pie, HUD de base y plataforma de despliegue con su aviso propio. Faltan el Taller y el campo de tiro con función. ([arte](direccion-arte.md#entornos), [economía](economia.md#la-base))
- [ ] Services: `BayService`, `HangarService` (antes `WorkshopService`), `LoadoutService`, `DeployService`, `MissionService`, `LootService`, `CombatService`, y `EnemyService` para la IA de los enemigos (añadido en el hito 2). ([arquitectura](arquitectura-tecnica.md))
- [ ] Las 16 piezas en `src/shared/Data/MechaParts.luau` y sus modelos (blockout de Claude, detalle de RAccess17); 3 cabinas interiores. ([mechas](mechas-y-partes.md#partes-del-mvp))
- [ ] Tácticos MVP: Camuflaje (Ligero), Repulsor (Medio), Escudo de Energía (Pesado). Hombros MVP: Microcohetes (con fijación), Cañón de Pulso, Mortero. Lanzacohetes (primer plano) y Escopeta de doble cañón (al final de la fase; RAccess17, 21 de diciembre de 2026). **Hito 4a** (rama `phase1/medium-abilities`): Repulsor, Microcohetes con fijación y Cañón de Pulso, con sus modelos en blockout, cuadros de habilidad en el HUD y sus datos en el Hangar. El Cañón de Pulso es el segundo plano que se puede ganar en amenaza I. Faltan los del Ligero y el Pesado (hito 4b) y los sonidos.
  - **Añadido al hito 4a** (RAccess17, 21 de diciembre de 2026): bots de Armazón con cuatro comportamientos, sala de pruebas para desarrollo y terminal de la Arena PvP en el patio. Detalle en [PvE y PvP](pve-pvp.md#bots-y-zonas-de-prueba). Los bots aún no salen en las oleadas: eso va con el hito 5.
  - **Hito 4b** (rama `phase1/light-heavy-chassis`), en curso: la ranura Sistema reemplaza a la de piernas (RAccess17, 22 de diciembre de 2026), con Supercapacitores, Motor Turbo y Refrigeración. Los cuerpos de los tres chasis están aprobados en 3D Builds; ya están en Roblox, con sus huesos, anclajes y cajas de impacto. Cada Arma es exclusiva de su chasis y cada chasis trae su equipo básico; la Minigun del Pesado ya funciona. El Pesado ya tiene su Escudo de Energía y el Ligero su Camuflaje. Los dos solo se usan en la sala de pruebas. El Mortero ya funciona. La Escopeta de doble cañón del Ligero ya funciona. Todas las Armas y habilidades suenan, con audios provisionales (el giro de la Minigun incluido).
- [ ] Hangar: ensamblaje por sockets, validación de CR y catálogo de chasis, 3 loadouts gratis (+3 con Créditos), pintura por índice de paleta. **Hito 3b** (rama `phase1/hangar`): consola en cada bahía frente al Armazón; una sola pantalla para fabricar, montar, pintar (12 colores gratis) y guardar configuraciones (3 gratis; la 4.ª a la 6.ª con Créditos); el Armazón se ve entero y lleva puesta la pieza elegida. Falta: vaciar Táctico y Hombro al cambiar de chasis y avisar cuáles (con el segundo chasis, hito 4b), y la Estabilidad en las estadísticas, que aún no existe en el combate.
- [ ] Taller: fabricar al instante, una vez para siempre, transacción atómica. **Hito 3a** (rama `phase1/loot-workshop`): estación en el patio, fabricar y montar en la build activa. **Hito 3b:** el Taller se une al Hangar en la consola de la bahía; el del patio queda de decorado (RAccess17, 21 de diciembre de 2026).
- [ ] Misión de Defensa del Relé: 10 oleadas, amenazas I a III, drones, torretas, mecha ligero hostil, estaciones de reparación, 2 reapariciones, escuadrón de hasta 4, Módulos de misión. ([PvE](pve-pvp.md#pve)) **Hito 2** (rama `phase1/relay-defense`): misión completa con 3 oleadas de drones en amenaza I, escuadrón de hasta 4 desde la plataforma, 2 reapariciones, Relé, final y vuelta a la base, escudo y casco (30/70), y los comandos de desarrollo `/mision` y `/oleada N`. **Hito 5a** (rama `phase1/relay-waves`): las 10 oleadas con torretas y mecha hostil, amenazas I a III con sus tarjetas en la plataforma, estaciones de reparación, entrar a mitad de misión, Isótopos de élite y la arena de refinería. **Hito 5b:** los 10 Módulos de misión que sirven en el MVP. **Hito 6:** cajas de los sensores, señales de enemigos cercanos y minimapa; Ajustes guardados en el perfil (v4); menú global; campo de tiro abierto; las 3 cabinas interiores en blockout.
- [ ] Botín en servidor: Créditos, Isótopos, planos por amenaza, lástima (a la 5.ª), duplicado = 5 Isótopos, participación mínima, plano Especial seguro en la primera misión. ([economía](economia.md#botín-por-actividad)) **Hito 3a:** hecho para amenaza I; los Isótopos de élites llegan con los élites (hito 5). **Desde el 24 de diciembre de 2026** los planos salen de los niveles, sin azar ni lástima (abajo).
- [ ] UI con react-lua + Charm + Styling: tokens, temas Base y Cabina, catálogo de componentes con stories, HUD de cabina según el mock-up final, Informe de misión, HUD de base, Taller, Hangar, Despliegue, Ajustes. ([UI/UX](ui-ux.md)) **Hito 3a:** hojas de estilo nativas (`Styles/Themes`), Informe de misión y Taller, probados con teclado y ratón y en un celular simulado de 800×360. Falta probarlos con un mando real.
- [ ] Más peso en el arma (pedido por RAccess17 el 21 de diciembre de 2026; es una de las señales de velocidad y peso que quedaron de la Fase 0): al girar la cámara, los brazos y el arma de la cabina se quedan atrás y se inclinan. Se quedan 0,025 rad por cada rad/s de giro, hasta 5°, y vuelven al parar (`Logic/LookSway`, `GameFeel.LOOK_SWAY`). Medido en Studio: hasta unos 5° atrás y ±3° de inclinación al girar rápido. Sin efecto en la puntería. Probado y aprobado por RAccess17.
- [ ] Arreglos de la revisión de los hitos 1 y 2 (rama `phase1/review-fixes`, 21 de diciembre de 2026):
  - los drones ya no atacan chatarra ni Armazones que aún caen;
  - la misión falla si se va el último que podía pelear;
  - el daño de cada jugador se registra, para exigir participación en el botín (hito 3);
  - el servidor rechaza reportes de disparo con números no finitos (`NaN`);
  - sin reapariciones, el HUD ya no promete un redespliegue;
  - los paneles de base y misión se leen en un celular.
  - Medido por RAccess17 en la Tab S9 FE con 30 drones (`/mision` y `/oleada 30`): empieza en 36 FPS y se estabiliza en 58. Cumple los 45 FPS una vez estable; falta ver de dónde sale la caída del principio.
- [ ] Llegada del Armazón (caída) y destrucción en tercera persona. **Hito 1:** la caída está hecha (estado `Arriving` en la simulación, golpe al aterrizar, estela y polvo; ver [combate](combate-controles.md)). Caer encima de otro Armazón lo destruye al instante; no hay daño de área ni empuje (RAccess17, 21 de diciembre de 2026).
- [x] Presets de iluminación por zona (hito 7: `Data/LightingPresets`); AnalyticsService para la economía (hecho en el hito 3a: cada transacción de Créditos o Isótopos se registra en el juego publicado) y, desde el hito 7, embudo de los primeros pasos, final de cada misión y segundos en la base (`TelemetryService`).
- [x] Tutorial: primer despliegue antes del minuto 2. **Hito 7:** dentro de la primera misión (`Logic/Tutorial`): flechas en el suelo hasta la plataforma y avisos cortos que se van al hacer cada cosa, incluido el golpe cuerpo a cuerpo.

- [ ] Niveles y arena PvP por partidas (RAccess17, 24 de diciembre de 2026; rama `phase1/levels-and-matches`). Cambia la fuente de los planos y **adelanta de la Fase 2** una versión corta de Todos contra todos, para probar el balance con jugadores reales:
  - niveles con experiencia de PvE y PvP, un plano fijo por nivel ([economía](economia.md#niveles));
  - partidas de 6 minutos con bots de relleno, informe y pago ([PvP](pve-pvp.md#todos-contra-todos-fase-2));
  - dos plataformas en el patio, cada una con su letrero.
  - Probado en Studio con un jugador y bots. Faltan un 2PT (puestos, derribos entre Operadores, entrar tarde), el móvil y un mando.

**Criterio de salida:** se cumple el ritmo de [economía](economia.md#ritmo) (primer plano antes del minuto 10), 45 FPS en móvil en combate, y RAccess17 juega varias misiones seguidas sin pasar más de 2 minutos en la base.

**Estado el 23 de diciembre de 2026:** todo el contenido está implementado en la rama `phase1/relay-waves`; las decisiones que tomó Claude están en [decisiones-noche-fase1.md](decisiones-noche-fase1.md). Medido en Studio con un piloto automático y un solo jugador: primera misión de 5 oleadas ganada en 2 min 33 s con su plano y Créditos para fabricarlo; 10 oleadas en amenaza I ganadas en 6 min 29 s, con el Relé al 40 % y las dos reapariciones gastadas. **Faltan para cerrar la fase:** los 45 FPS en un móvil real, un 2PT (escuadrón y entrar a mitad), y la prueba de RAccess17.

**Revisión del 23 de diciembre de 2026** (rama `phase1/decisions`): RAccess17 aprobó las decisiones de la noche salvo los números de dificultad, que verá después de jugar. Pidió además tres cambios, ya hechos: distancias en metros, 3 Isótopos por élite y volver a la misión tras perder la conexión. **Se amplió la Fase 1** (rama `phase1/broken-builds`): 8 Módulos que se potencian entre sí, amenaza IV y drones que disparan plasma en vez de estrellarse. Detalle en [PvE](pve-pvp.md#pve). Falta que RAccess17 los juegue y ajustar los números.

## Fase 2: PvP y profundidad de builds

- [ ] Place Arena (`arena.project.json`), cola en MemoryStore por MMR, servidores reservados, bots a los 30 s, revalidación de build al entrar.
- [ ] Modos: Desgaste (principal), Todos contra todos (solo en solitario), duelos 1v1.
- [ ] MMR oculto, Puntos de Liga con piso, Warm-Up y abandono de aliado; racha individual y de party, Objetivo de alto valor, Escolta, dominación y venganza.
- [ ] Reglas de visión a través de paredes de PvP. ([PvE/PvP](pve-pvp.md#qué-muestra-el-hud-a-través-de-paredes))
- [ ] Ajustes (revisar con RAccess17 el origen, ver consolidación R14), segunda ranura de Sistema por revisar, cosméticos por nivel.
- [ ] Tácticos de Fase 2: Pulso de escaneo, Pulso EMP, Barrera, Embestida. Primera arma de calor y sistema de calor.
- [ ] Cosméticos: brazos, cabinas, accesorios; tres catálogos (Créditos, Isótopos, Robux).
- [ ] Mando y consola probados; reasignar teclas; editor de botones táctiles.
- [ ] Monetización F2: Licencia de Operador, servidores privados, anuncios con recompensa, perk Premium, tienda (decoración de cabina, efectos de llegada).

## Fase 3: profundidad

- Núcleos por chasis, Blink, Dron dirigido, Artillero pesado y jefe de contrato, contratos con tablón diario, modo Incursión, Maestría de parte, monetización F3 (voces de IA de cabina, kits de fabricante, regalos, ejecuciones).

## Fase 4: servicio en vivo

- Temporadas con reinicio parcial de liga y recompensas, pase de temporada solo cosmético, camuflaje de escuadrón, eventos.
