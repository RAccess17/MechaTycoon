# Hardpoint: visión y loop principal

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/4TTiAkwFsscJq1yxmsYW3b). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).


## Resumen y pilares

Hardpoint (antes "Mecha Tycoon") es un juego de Roblox de combate de mechas: peleas en PvE y PvP para conseguir planos y Créditos, y con ellos armas y personalizas tu propio mecha. A pie solo existes en la base, un hangar común y zona segura; todo el combate es dentro del mecha. El estilo visual se construye con Parts de Roblox, sin meshes externos, y el juego apunta a PC, móvil y consola.

Cuatro pilares deciden cualquier duda de diseño:

1. **Tu mecha es tu firma.** Cada parte cambia la silueta y la forma de jugar, no solo un número. Otro jugador debe reconocer tu build de lejos.
2. **Peso con agilidad.** El mecha se siente pesado (pasos, inercia, retroceso) pero se mueve rápido con dashes y propulsores, al estilo del combate cinético de Titanfall.
3. **Todo se gana peleando.** Créditos, Isótopos y planos salen del combate. La base solo prepara el siguiente despliegue: menos de 2 minutos entre misiones.
4. **Justo en la arena.** En PvP gana la habilidad y la build, nunca las horas jugadas ni el dinero real.

## Loop principal

Todo el progreso sale del combate. La base es una parada corta para convertir el botín en partes y volver a salir.

1. **Hangar (a pie, zona segura).** En tu bahía del hangar común eliges build, instalas partes, Ajustes y pintura, y la pruebas en el campo de tiro.
2. **Despliegue.** Subes al Armazón en la plataforma y eliges misión PvE o partida PvP.
3. **Combate.** Misiones de oleadas o partidas PvP de pocos minutos.
4. **Botín.** Al terminar aparece la pantalla de botín: Créditos, Isótopos y experiencia; subir de nivel abre planos, en PvE y en PvP.
5. **De vuelta al Hangar.** En la consola de tu bahía fabricas al instante las partes cuyos planos tienes y las montas ahí mismo.

*Diagram: Todo se gana peleando; la base solo prepara el siguiente despliegue (loop principal · 5 pasos en 2 zonas)*

La meta es pasar menos de 2 minutos en la base entre una misión y otra. El botín y los costos están en la [spec de economía](economia.md).

## Decisiones de visión

Tres decisiones de visión afectan a todos los demás sistemas. RAccess17 las decidió el 13 de diciembre de 2026: D1 = C, D2 = C y D3 = A + B. Ese mismo día recortó el Tycoon al mínimo (sin droppers ni producción pasiva), lo que cambia D3 y abre D4, el nombre del juego.

### D1. Progresión del Tycoon frente a un PvP justo

El riesgo: si más horas dan un mecha más fuerte, el PvP se vuelve "time-to-win".

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Stats igualados en PvP | En PvP todas las partes rinden igual; solo cambian estilo y habilidades | Justicia total, fácil de balancear | La progresión pierde sentido en PvP |
| B. Ligas por poder | El matchmaking agrupa por poder total del mecha | Mantiene la sensación de mejorar | Requiere muchos jugadores para llenar ligas |
| C. Sidegrades + presupuesto | Las partes nuevas son distintas, no mejores; cada mecha tiene un límite de Capacidad de Reactor igual para todos | La variedad es la recompensa; no se puede apilar lo mejor | Exige balancear con cuidado cada parte |

**Decidido: C.** Encaja con el pilar "tu mecha es tu firma" y funciona con pocos jugadores, que es lo normal en un juego nuevo. El poder bruto puede crecer en PvE sin tocar el PvP.

### D2. De dónde salen las partes

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Todo con Créditos | La fábrica paga todas las partes | Simple, Tycoon puro | Pelear se vuelve opcional |
| B. Todo por combate | Las partes solo caen en misiones y partidas | El combate es el centro | La fábrica queda decorativa |
| C. Mixto | Los Créditos fabrican; el combate da planos y materiales raros | Cada mitad del juego necesita a la otra | Dos economías que balancear |

**Decidido: C.** Con el Tycoon mínimo, los Créditos también salen del combate: todo se gana peleando y el Taller solo convierte el botín en partes.

### D3. Monetización sin P2W

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Cosméticos | Pinturas, calcomanias, estilos de hangar, emotes del mecha | Cero impacto en el juego; luce el pilar de identidad | Requiere producir mucho arte |
| B. Comodidad del Tycoon | Gamepasses como 2x Créditos o auto-recolección | Es lo que el jugador de Tycoon espera comprar | Acelera la progresión; solo es aceptable si D1 = C |
| C. Pase de temporada | Recompensas por jugar, con pista gratis y de pago | Retención e ingreso recurrente | Necesita contenido constante, difícil en solitario |

**Decidido: cosméticos y servicios, nunca progreso.** La opción B quedó sin efecto al eliminar la fábrica, y RAccess17 aprobó el plan E7 de la [spec de economía](economia.md), donde también están las ideas descartadas. No hay 2x Créditos genérico ni comodidades de Tycoon. Nunca se venden planos, materiales raros ni partes. Única excepción al "nunca progreso": el +25 % de experiencia de la Licencia de Operador, que acelera los niveles (RAccess17, 24 de diciembre de 2026).

| Fase | Qué se vende |
| --- | --- |
| Fase 2 | Suscripción Licencia de Operador (+25 % de Créditos y Experiencia), servidores privados, anuncios con recompensa opcionales, beneficio para Roblox Premium, tienda de cosméticos (decoración de cabina, efectos de llegada) |
| Fase 3 | Paquetes de voz de la IA del mecha, kits de fabricante, regalos entre jugadores |
| Fase 4 | Pase de temporada solo cosmético |

### D4. Nombre del juego

"Mecha Tycoon" promete un Tycoon que ya no existe, y en Roblox el nombre es lo primero que decide si alguien entra. Los nombres se proponen en inglés porque la mayoría de los jugadores de Roblox busca en inglés; falta verificar que no estén ocupados.

| Opción | Por qué vale la pena | Costo |
| --- | --- | --- |
| A. Mantener "Mecha Tycoon" | Ya es el nombre de trabajo | Atrae a quien busca un Tycoon y decepciona |
| B. "Hardpoint" | Un hardpoint es el punto donde se monta un arma: habla de partes y builds | Palabra común; puede competir en búsquedas |
| C. "Frame Breakers" | Usa el término propio Armazón (Frame) y suena a combate | Dos palabras, menos memorable |
| D. "Steelborne" | Corto, propio, fácil de marcar como logo | No dice de inmediato que hay mechas |

**Decidido: B, Hardpoint (14 de diciembre de 2026).** Conecta con el pilar "tu mecha es tu firma" y con el sistema de partes. Se puede acompañar de un subtítulo como "Hardpoint: Mech Combat" para que se entienda en la búsqueda.

## Alcance del MVP y fases

Sin fecha límite, el MVP se define por contenido: lo mínimo para probar que el loop completo es divertido. Cada fase se juega sola antes de empezar la siguiente.

1. **Fase 0, base técnica.** Toolchain, estructura del repo, guardado de datos y un mecha gris que camina, hace dash y dispara en un mapa vacío. Si el mecha no se siente bien aquí, nada más importa.
2. **Fase 1, MVP.** La base común con hangar, Taller y campo de tiro; las partes del MVP según la spec de mechas; una misión PvE de oleadas contra drones; botín con Créditos, Isótopos y planos. Solo PC y móvil probados.
3. **Fase 2, PvP.** Place Arena con cola y bots: Desgaste (modo principal), Todos contra todos y duelos 1v1; Capacidad de Reactor activa, soporte de mando para consola, Ajustes y Rango de Operador. Primeros cosméticos y gamepasses.
4. **Fase 3, profundidad.** Habilidades de núcleo, más partes, Maestría de parte y misiones PvE cooperativas con jefe.
5. **Fase 4, servicio en vivo.** Eventos, temporadas y pase de temporada.

Fuera del MVP: PvP, consola, clanes, intercambio entre jugadores y cualquier monetización.

## Identidad visual y cómo evitar el look genérico

El look "vibecodeado" viene de usar lo que Roblox da por defecto. Estas reglas lo evitan sin salir del estilo de Parts:

- **Silueta por clase de parte.** Chasis Ligero, Medio y Pesado, cada uno con sus piernas. Cada uno se distingue a 100 studs.
- **Kitbash con Parts.** Pistones, cables (Beams y RopeConstraints), placas con bisel, luces Neon pequeñas como acento, nunca superficies enteras de Neon.
- **Materiales propios.** MaterialVariants en MaterialService (metal gastado, placa industrial, pintura descascarada) en lugar de los materiales de serie.
- **Paleta propia.** Gris acero, naranja de seguridad y un color de equipo; nada de verde lima ni azul brillante de serie.
- **Peso en la animación.** IK procedural (solver propio con límites mecánicos) para que las piernas pisen el terreno, balanceo del torso, retroceso al disparar y sacudida de cámara en cada paso fuerte.
- **UI de cabina.** El HUD imita la pantalla de un mecha: tipografía condensada, líneas finas, esquinas cortadas y avisos de sistema. Nada de botones redondeados de colores.
- **Base con historia.** El hangar común se siente como una instalación en uso: grúas, marcas de bahía y mecánicos NPC, no plataformas flotando con botones verdes.
- **Sin free models.** Todo modelo se construye para el juego.

### Inspiración sin copiar

De Titanfall se toman principios: movimiento fluido, dash con cargas, habilidades de núcleo que se llenan peleando y la llegada del mecha como momento épico. También se inspira en la silueta de sus Titanes (humanoides sin cabeza, con la cabina en el pecho), sin copiar 1:1 ningún diseño concreto. No se usan sus nombres (Titan, Pilot, Titanfall), logos ni su HUD. La terminología propia está en [direccion-arte.md](direccion-arte.md#terminología): "Armazón" para el mecha y "Operador" para el jugador.
