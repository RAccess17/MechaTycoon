# CLAUDE.md: Hardpoint

Hardpoint es un juego de Roblox de combate de mechas (Armazones) en PvE y PvP, inspirado en Titanfall (principios y silueta humanoide sin cabeza) sin copias 1:1 de sus diseños. A pie solo existes en una base común y segura; todo el combate es dentro del Armazón, en primera persona. Todo se gana peleando. Desarrollador solo (RAccess17), para PC, móvil y consola. El repo se llama MechaTycoon por historia; el juego ya no es un Tycoon.

Las specs aprobadas están en `docs/` (índice: `docs/README.md`). Este archivo es el resumen operativo; si algo aquí y una spec no coinciden, manda la spec y avisa a RAccess17.

## Cómo trabajar con RAccess17

- Respóndele a RAccess17 en español. El código, los comentarios y los commits van en inglés.
- Cuando haya una decisión de diseño o de implementación que no esté en `docs/`, dale 2 a 4 opciones con qué hace cada una, por qué valdría la pena y tu recomendación con el motivo. No decidas en silencio.
- Sé realista: si una idea suya es mala o hay algo mejor, díselo.
- Si una tarea contradice una spec, para y pregunta antes de implementar.

## Pilares (deciden cualquier duda)

1. **Tu mecha es tu firma.** Cada parte cambia silueta y forma de jugar, no solo números.
2. **Peso con agilidad.** Máquina de guerra pesada, no mecha de anime: inercia, pasos, retroceso; dash por cargas; sin planeo.
3. **Todo se gana peleando.** Sin droppers, producción pasiva ni rebirth. La base solo prepara el siguiente despliegue (menos de 2 min entre misiones).
4. **Justo en la arena.** CR 100 igual para todos en PvE y PvP; partes sidegrade, sin niveles. Nunca se vende poder, planos, partes ni Isótopos.

## Reglas de oro

- **El servidor decide.** El cliente pide y dibuja. Créditos, Isótopos, planos, partes, builds, daño, botín y resultados solo los cambia el servidor. Cualquier número del cliente se ignora o se recalcula.
- **Server Authority** (`Workspace.AuthorityMode = Server`): el Armazón desplegado es el `Character`; la lógica de movimiento vive en `src/shared/Simulation` con `RunService:BindToSimulation()`; todo input de simulación va por `InputAction`, nunca por `UserInputService` ni remotes. Sin `Tool` de Roblox. Dentro de la simulación: nada de `Destroy`, usa `time()`, máximo 64 atributos.
- **Impactos:** armas instantáneas = cliente reporta, servidor rebobina (máx. 250 ms) y valida cadencia, munición, distancia, origen y línea de visión; cohetes, mortero y microcohetes = proyectiles simulados en el servidor. El servidor decide la zona de impacto.
- **Toda ganancia o gasto de recursos pasa por una sola función de `DataService`.** Transacciones atómicas: si algo falla, no se cobra.
- **Todos los números en datos:** piezas, costos, botín, armas y tasas viven en tablas tipadas de `src/shared/Data`. La lógica de reglas (CR, peso, daño, costos, botín) son funciones puras en `src/shared/Logic` con pruebas Lune.
- **La UI nunca decide nada del juego:** muestra estado (átomos de Charm que el servidor actualiza) y envía intenciones por Blink.
- **En PvP nada sigue a un rival a través de paredes de forma continua.** El cliente solo dibuja lo que el servidor le envía (tabla en `docs/pve-pvp.md`).
- **Sin free models ni assets del catálogo.** Todo modelo se construye con Parts para este juego. Excepción (RAccess17, 21 de diciembre de 2026): en las fases tempranas se permiten sonidos gratuitos del Creator Store como placeholders, todos en `src/shared/Data/Sounds.luau`; se reemplazan por sonidos propios en fases posteriores.

## Arquitectura (decisiones T1–T8)

| Tema | Decisión |
| --- | --- |
| Places | Un place (base + PvE) en Fases 0–1; place Arena en Fase 2. El código de combate no depende del código de la base |
| Organización | Módulos propios con `Init()`/`Start()`, un cargador por lado, `require` explícitos. Sin Knit |
| Red | Blink: `network/game.blink` genera `src/shared/Net` (nunca editar a mano). Blink valida forma; el handler valida contenido y frecuencia |
| UI | react-lua + Charm + Styling nativo (StyleSheet, tokens, StyleQuery) |
| Datos | ProfileStore; perfil versionado con migraciones (esquema en `docs/arquitectura-tecnica.md`). Store distinto en Studio |
| Modelos | Rojo syncback a `assets/` |
| Pruebas | Lune para `src/shared/Logic` + playtests por MCP de Studio |

```
src/shared/   Data/ (tablas fijas) · Logic/ (funciones puras) · Simulation/ (BindToSimulation) · Net/ (generado) · Types.luau
src/server/   init.server.luau · Services/ (Data, Bay, Workshop, Loadout, Deploy, Mission, Loot, Combat, Monetization)
src/client/   init.client.luau · Controllers/ (Input, Camera, MechaFx, ...) · UI/ (Styles, Components + .story, Screens, Icons, State)
network/      game.blink
assets/       modelos .rbxm de syncback (ReplicatedStorage/Assets/MechaParts/<Slot>/<partId>)
tests/        *.spec.luau (Lune)
scripts/      check.ps1 (formato, lint, tipos) · test.ps1 (Lune)
snapshots/    copias del place para syncback (ignorado)
```

## Convenciones

- `--!strict` en todo archivo. StyLua y Selene sin advertencias.
- Módulos, funciones, variables, carpetas e ids de datos en inglés (`chassis_medium_osric`, `Frame`, `Operator`, `Credits`, `Isotopes`, `Blueprint`, `ReactorCapacity`, `Core`, `Deploy`, `Workshop`). Tabla de términos en `docs/direccion-arte.md`.
- Nombres de Instances y atributos de modelos exactamente como en las specs: `Root`, `Visual`, `Hitbox`, `Montaje`, `Agarre`, `Montaje_Tactico`, `Calco_1`, `PaintZone` = `Primario`/`Secundario`/`Acento`/`Luz`, `PanelFoto`, `CamoChunk`, etiqueta `AimTarget`.
- Texto visible al jugador: "Créd." es Créditos; "CR" es Capacidad de Reactor. Nunca "Titan", "Pilot" ni "Titanfall".
- Un Service nunca toca los datos de otro: usa sus funciones.

## Flujo Rojo + MCP de Studio

- El repo es la fuente de verdad del código. **Nunca crees ni edites Scripts por el MCP.**
- Modelos: construir en `Workspace/_Taller` (no administrado por Rojo), pasar el validador de modelos, moverlos a `ReplicatedStorage/Assets/...`, guardar en `snapshots/` y correr `rojo syncback` (primero `--dry-run --list`).
- Arte: Claude hace el blockout técnico por MCP (Root, Hitbox, sockets, formas grandes, atributos); RAccess17 pone el detalle con sus plugins. Revisa siempre con capturas desde 4 ángulos y a 100 studs; las Armas, también desde la cabina, porque el jugador las ve casi siempre en primera persona.
- Terrain, Lighting y el mapa base viven en el place publicado; anota sus ajustes en `docs/`. Publica desde Studio con Rojo conectado, nunca con `rojo build` sobre el place.

## Antes de dar algo por terminado

1. `./scripts/check.ps1` y `./scripts/test.ps1` en verde.
2. Cambios de gameplay: playtest por MCP con `rojo serve` conectado; copia el error exacto de la consola si lo hay; una captura por cambio visible.
3. Pantallas de UI: story en UI Labs en todos sus estados y en los dos temas; capturas con teclado, táctil y mando; pasa la lista de señales prohibidas de abajo.
4. Modelos: validador sin errores y dentro del presupuesto de Parts.

## Contra el look genérico ("vibecodeado")

**UI: señales prohibidas** (tabla completa en `docs/ui-ux.md`):

- UICorner de radio grande → esquinas rectas o chaflán de 45° (UICorner 2 px solo en chips).
- Gotham o Builder Sans como única fuente → Sarpanch (títulos), Roboto Condensed (texto), Roboto Mono (números).
- `TextScaled` → tamaños fijos de la escala tipográfica + StyleQuery.
- Botones verdes "COMPRAR" / rojos "CERRAR" con degradado → primario amarillo de obra sin degradado; cerrar = icono con atajo.
- Emojis o iconos del catálogo gratuito → set propio de iconos de línea de 2 px en rejilla de 24 px.
- Sombras difusas y brillos en todo → bordes de 1 px y cambios de tono; un solo brillo para lo urgente.
- Animaciones Back/Elastic/bounce → Quad o Linear de 90 a 240 ms, parpadeo de encendido.
- Pop-ups centrados que tapan todo → paneles laterales; modal solo para gastos grandes.
- Notificaciones arcoíris → línea de sistema con prefijo (SYS, FAB, ALERTA) y un color por gravedad.
- Barras de vida redondeadas verde→rojo → barras segmentadas con marca de daño reciente.
- Microcopy genérico ("¡Increíble!", "Cargando...") → microcopy de máquina ("CALIBRANDO SERVOS").
- Scale y Offset mezclados a ojo → rejilla de 4 px en Offset dentro de un UIScale raíz.
- Ramas `if isMobile` → adaptación por `PreferredInput` y StyleQuery.
- Colores, fuentes o tamaños escritos en un componente → solo tokens de `src/client/UI/Styles`.

**HUD de cabina:** sigue el mock-up final (`docs/mockups/hud-cabina.html`). Visión de máquina: cada caja, número o etiqueta corresponde a un dato real; lo que no comunica nada se quita. Poca carga visual: RAccess17 prefiere quitar lo que sobra. Nada de hologramas cian ni de IA compañera hablando.

**Modelos y mundo:** tono "maquinaria de obra militar"; paleta propia (`#4A4F55`, `#D9A43A`, `#FF8A3D`), nunca colores de serie (Bright blue, Lime green, Really red); MaterialVariants propias; Neon ≤ 5 % de la superficie; transparencia solo 0 o 1; asimetría controlada; cada pieza visible "hace algo"; sin copias 1:1 de un mecha conocido.

## Fases

Detalle y criterios de salida en `docs/fases.md`. Trabaja solo en la fase actual.

- **Fase 0 (cerrada el 21 de diciembre de 2026):** toolchain completa, cargadores, DataService, Armazón gris con Server Authority (caminar, correr, dash, dash en carrera, salto, Rifle validado con rebobinado), cámara en cabina, game feel. Salida: dash simultáneo a 150 ms sin tirones, 8 Armazones a 45 FPS en móvil, RAccess17 dice que se siente bien. Si Server Authority falla, se pasa al modelo clásico y se avisa a RAccess17.
- **Fase 1 (MVP, actual):** base con 6 bahías, Hangar, Taller, 15 piezas, Defensa del Relé de 10 oleadas, botín y planos, HUD y UI. PC y móvil.
- **Fase 2:** place Arena, Desgaste / Todos contra todos / duelos, MMR y Puntos de Liga, racha, Ajustes, cosméticos, mando y consola, monetización inicial.
- **Fase 3:** Núcleos, contratos, Incursión, jefes. **Fase 4:** temporadas y pase.
