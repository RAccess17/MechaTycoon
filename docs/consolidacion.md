# Consolidación de specs (14 de diciembre de 2026)

Las ocho specs se escribieron en threads separados y algunas quedaron con datos viejos después de decisiones posteriores (sobre todo el recorte del Tycoon y la eliminación de la Aleación). Este documento registra cada contradicción encontrada y cómo se resolvió. Las correcciones ya están aplicadas en los docs.

**Regla de precedencia** cuando dos docs no coinciden: gana la decisión más reciente de RAccess17; si no hay una, gana el doc dueño del tema (mechas = piezas y ensamblaje, combate = números de combate, economía = costos y recompensas, arquitectura = código y datos, UI/UX = HUD y pantallas, arte = modelos). Si aun así hay duda, se pregunta a RAccess17 antes de implementar.

## Decididas por RAccess17 en la consolidación

| # | Contradicción | Decisión |
| --- | --- | --- |
| K1 | Mechas y PvE/PvP decían "3 loadouts gratis, no se venden más"; economía decía "la primera gratis, luego 10.000, 30.000 y 80.000 Créd." | **3 ranuras gratis; la 4.ª, 5.ª y 6.ª se compran con Créditos (10.000 / 30.000 / 80.000). Nunca con Robux.** |
| K2 | UI/UX dejó abierto cuándo se muestra el número de "confianza" en el objetivo apuntado | **Solo si llevas algo con fijación de blanco** (en el MVP, los Microcohetes guiados). Muestra el progreso real de fijación de 0,00 a 1,00. |

## Resueltas con lo ya decidido

| # | Contradicción | Resolución | Por qué |
| --- | --- | --- | --- |
| R1 | Armas del MVP: mechas lista Rifle de Asalto, Escopeta Pesada y Lanzacohetes; combate lista 4 familias (Ametralladora de calor, Escopeta de placas, Cañón de riel, Lanzacohetes) | Manda la lista de mechas (15 piezas). Rifle = instantáneo con cargador. Ametralladora de calor y Cañón de riel pasan a Fase 2+, y con ellas el sistema de calor | Mechas es la fuente de verdad de piezas y el mock-up final del HUD muestra cargador |
| R2 | Módulos de misión de Fase 1 "Ventilación rápida" y "Sobrecalentador" requieren calor | El sorteo de módulos solo ofrece los que aplican a la build; en el MVP esos dos no salen | Consecuencia de R1 sin tocar la lista aprobada |
| R3 | Combate hablaba de dos brazos armados ("TTK con un brazo / con los dos", "un brazo de calor junto a uno de cargador") | Restos del esquema viejo. TTK objetivo: 7 a 9 s con el Arma al torso frontal | C2 se cerró como Arma en mano derecha + Táctico en antebrazo |
| R4 | Aleación aparece en visión (loop y Fase 1), arquitectura (perfil, seguridad) y Taller | Eliminada en todos lados. Recursos: Créditos, Isótopos y planos | Economía la eliminó |
| R5 | Perfil de arquitectura tenía `topesDiarios` de Aleación e Isótopos en PvP | Eliminado | Economía: sin tope diario de Isótopos en PvP |
| R6 | Perfil de arquitectura usaba claves en español (`creditos`, `planos`) y el formato de build de mechas usa inglés (`blueprints`, `loadouts`) | Claves en inglés; perfil reescrito en arquitectura con campos de racha, MMR y Puntos de Liga | Regla de código en inglés (terminología de arte) |
| R7 | Puntos de Liga: economía decía Fase 4, PvE/PvP decía Fase 2 | Fase 2 los Puntos de Liga con protecciones; el reinicio parcial y las recompensas de temporada llegan con las temporadas en Fase 4 | Todos contra todos (Fase 2) ya reparte Puntos de Liga en la propia spec de economía |
| R8 | Plano duplicado: PvE/PvP decía "se convierte en materiales"; economía, "5 Isótopos" | 5 Isótopos | Economía es dueña de recompensas |
| R9 | Enemigos con "5 cajas" de hitbox | 6 cajas, una por zona de impacto | Zonas de impacto de combate (14 dic) |
| R10 | Presupuesto de Parts: mechas y arquitectura decían 150 por Armazón | 250 + 150 de cabina interior solo local | A6 = B en arte |
| R11 | "Dron de reparación" (mechas) vs "Dron dirigido" (combate) | Dron dirigido, con los números de combate | Nombre cerrado por RAccess17 |
| R12 | Pulso de escaneo: 5 s (mechas) vs 3 s en 120 studs (combate, PvE/PvP, UI) | 3 s en 120 studs | Combate fija los números |
| R13 | Pasivos de torso "2 o 3 por chasis" | 2 por chasis | Mechas T1 |
| R14 | Origen de los Ajustes: mechas "planos del combate"; economía "desbloquear con 8.000 / 20.000 Créd. por parte"; arquitectura `ajustesDesbloq` por parte | Cada parte tiene una ranura de Ajuste que se desbloquea con Créditos (precio según rareza); los Ajustes genéricos por ranura salen como planos de PvE, se fabrican una vez y se asignan en el loadout. **Revisar con RAccess17 al empezar la Fase 2** | Une las tres specs sin cambiar precios ni reglas |
| R15 | Rutas: `Shared/Config/Economy.luau`, `ReplicatedStorage/Assets/Partes` | `src/shared/Data/Economy.luau` y `ReplicatedStorage/Assets/MechaParts/<Ranura>/<IdPieza>` | Arquitectura y mechas |
| R16 | Carpetas de UI: arquitectura `Apps/Components/Stories/State`; UI/UX `Estilos/Componentes/Pantallas/Iconos` con story junto al componente | `src/client/UI/Styles, Components (story al lado), Screens, Icons, State`, en inglés | Stories junto al componente (UI/UX) + código en inglés |
| R17 | UI/UX mencionaba un "registro de cabina" para encendido, avisos críticos y "eres objetivo", pero RAccess17 quitó la pantalla de registro | Encendido = líneas breves sobre el monitor principal; avisos críticos = borde de color + sonido; Núcleo listo = su cuadro; "eres objetivo" = nada; NÉMESIS ELIMINADO = 2 s en AUX-3 | Decisión de RAccess17 en el mock-up |
| R18 | UI/UX: "Ya no hay pantalla AUX-3" y más abajo "AUX-3 = racha" | AUX-3 es la pantalla de racha; la silueta de daño vive en el panel de Integridad | Mock-up final |
| R19 | Integridad del objetivo "con porcentaje" vs etiqueta "sin porcentaje" | Sin porcentaje | RAccess17 prefiere menos carga visual |
| R20 | "3 segmentos de carga del dash" en el HUD | De 1 a 3 segmentos según las piernas | Reforzadas 1, Bípedas 2, Digitígradas 3 |
| R21 | Combate: "el HUD vive sobre el cristal"; cámara "en la parcela" | Monitor de sensores (sin ventanas); "en la base" | Arte (cabinas sin ventanas) y Tycoon mínimo |
| R22 | Escudo + blindaje vs "una sola Integridad" | La Integridad del chasis se reparte en escudo (regenera) y casco/blindaje (no regenera en PvP); la proporción se fija en Fase 0 | Coincide con el HUD final (barras azul y naranja) |
| R23 | Arena PvP: arte "dos o tres alturas"; PvE/PvP "sin pisos superiores" | Desniveles de cobertura con rampas o salto corto, sin pisos superiores ni caminos verticales | RAccess17: sin planeo ni diseño vertical |
| R24 | Arte describía solo piernas Bípedas e "Invertidas" | Bípedas, Digitígradas y Reforzadas | Mechas T3 |
| R25 | PvE/PvP regla "sin 2x Créditos" | La Licencia de Operador, los anuncios y cualquier compra no afectan la arena | E7 eliminó el 2x Créditos |
| R26 | Licencia de Operador "más una bahía" en un hangar de 6 bahías compartidas | Un estilo de bahía exclusivo | No hay bahías extra en la base común |
| R27 | Visión: Fase 2 "equipos de 3", orugas, Aleación | Desgaste + Todos contra todos + duelos; piernas Reforzadas; sin Aleación | PvE/PvP y mechas |
| R28 | Tab abre el menú global (UI) y el marcador (combate) | Contextos de entrada distintos: a pie = menú global; en el Armazón = marcador | Input Action System con un contexto por estado |

## Pendientes conocidos (no bloquean la Fase 0)

- Nombres finales de la facción hostil, de los Núcleos y de los modos (arte / PvE).
- Verificar que "Hardpoint" esté libre en Roblox y decidir el subtítulo ("Mech Combat").
- `.gitignore` ignora `*.rbxm`, pero el flujo de syncback (T6) guarda modelos `.rbxm` en `assets/`: en Fase 0 añadir la excepción `!assets/**`.
- Blink todavía no está en `rokit.toml` ni existe `scripts/test.ps1`; se añaden en Fase 0.
- `default.project.json` todavía no mapea `ReplicatedStorage/Assets` a `assets/`; se añade en Fase 0 junto con `syncback.project.json`.
