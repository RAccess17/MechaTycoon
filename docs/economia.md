# Hardpoint: economía y progresión

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/JG52wLjJQJxAUvabGKAuuP). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

Todo se desbloquea peleando. La base es un hangar seguro donde fabricas, personalizas y te despliegas; no hay droppers ni producción pasiva. RAccess17 lo decidió el 13 de diciembre de 2026 (Tycoon mínimo) para que el tiempo del jugador vaya al combate, que es lo divertido del juego.

## Decisiones

| Decisión | Estado |
| --- | --- |
| Papel del Tycoon | Decidido: mínimo. La base es hangar, taller y vitrina; toda la progresión sale del combate |
| Monedas | Decidido: Créditos para progreso e Isótopos solo para cosméticos (ganados, nunca vendidos). Se elimina la Aleación |
| E6. Nombre del material raro | Decidido: A, Isótopos ("Núcleo" es la habilidad cargada) |
| Racha de combate y Puntos de Liga | Decidido (ver su sección) |
| Apostar Isótopos | Descartado: crea perdedores netos, castiga a quien no paga y tiene riesgo de políticas de Roblox |
| E1 a E5 | Ya no aplican: no hay fábrica y la Aleación desaparece |
| E7. Monetización | Decidido: plan por fases; 2x Créditos descartado |

## La base

Cada servidor es una base común con 6 bahías de hangar; el Operador recibe una al entrar. Es zona segura: no hay daño ni colisión entre jugadores. La meta es que entre misión y misión se pasen menos de 2 minutos en la base.

| Zona | Qué se hace |
| --- | --- |
| Bahía de hangar (propia) | En su consola: fabricar partes con Créditos y planos, montarlas, elegir Ajustes, pintar y guardar configuraciones. Otros jugadores pueden visitarla y ver tu Armazón y tus trofeos |
| Campo de tiro | Probar una build contra blancos y drones de práctica |
| Plataforma de despliegue | Subir al Armazón y elegir misión o partida |
| Tienda de cosméticos | Pinturas, calcomanías, brazos, cabinas y accesorios |

## Recursos

Hay tres recursos y todos salen del combate. Cada uno tiene un trabajo distinto, para que ninguno pierda valor cuando ya desbloqueaste todo.

| Recurso | De dónde sale | En qué se gasta |
| --- | --- | --- |
| Créditos (Créd.) | Cada misión y partida | Fabricar partes, desbloquear Ajustes, ranuras de configuración, cosméticos básicos |
| Isótopos | Élites y jefes en PvE, partidas PvP (multiplicados por la racha), recompensas de racha rival, Rango de Operador, planos duplicados | Solo cosméticos exclusivos. Nunca se venden por Robux |
| Planos | Misiones PvE, según el nivel de amenaza | Desbloquean una parte para siempre |

Los cosméticos tienen tres catálogos que no se cruzan: básicos por Créditos, exclusivos por Isótopos y premium por Robux. Pagar nunca da lo que otros ganaron peleando.

"Créd." es la abreviatura de Créditos; "CR" queda reservado para la Capacidad de Reactor.

## Botín por actividad

Valores de partida para afinar en playtest.

| Actividad | Créditos | Isótopos | Planos |
| --- | --- | --- | --- |
| Misión PvE de Defensa, 10 oleadas (8 a 12 min) | 1.500 + 250 por oleada superada | 20 % de ganar 3 por élite derrotado; 3 seguros por jefe (Fase 3) | 30 % al terminar, del grupo de su nivel de amenaza |
| Partida PvP | 1.500, +500 si ganas | 2 si ganas, 1 si pierdes con participación, × multiplicador de racha | No da planos |

- La primera misión da un plano Especial seguro (es parte del tutorial). Decidido por RAccess17 el 21 de diciembre de 2026, para que la primera parte esté fabricada antes del minuto 10:
  - **Corta:** 5 oleadas en vez de 10, solo si todo el escuadrón está en su primera misión.
  - **Garantizada:** ganes o pierdas, si participaste recibes el plano y tus Créditos suben hasta los 3.000 que cuesta fabricarlo.
  - **Plano:** el Lanzacohetes. La Escopeta de doble cañón llega al final de la Fase 1, con el Ligero.
- **Quien entra a mitad de misión** cobra solo las oleadas que peleó; la victoria le cuenta (plano, lástima, amenaza nueva) si peleó al menos la mitad. Cada mecha hostil derribado da a cada participante un 20 % de probabilidad de 3 Isótopos, ganes o pierdas (era 1; RAccess17 lo subió el 23 de diciembre de 2026, porque una misión daba 0,6 de media y el cosmético más barato cuesta 20).
- **Amenaza IV:** paga ×1,5 Créditos (`Economy.THREAT_PAY`) y no tiene planos propios: puede soltar cualquiera que falte.
- Sistema de lástima: si llevas 4 misiones seguidas sin plano, la siguiente lo garantiza.
- Cada nivel de amenaza tiene su grupo de planos (I: Especiales, II: chasis, III: Prototipos). El plano se elige entre los que aún no tienes de ese grupo. Con el grupo completo, cada duplicado vale 5 Isótopos, así ninguna misión se siente vacía al final.
- Para cobrar el botín hay que participar, así nadie se queda AFK. Cuenta el daño: al menos el 10 % de la parte que te toca de la vida total de los enemigos (`Logic/MissionRules`; jugando solo en amenaza I, 5 drones en la primera misión y 15 en la de 10 oleadas). El tiempo vivo no cuenta: en la prueba del 21 de diciembre de 2026, un Armazón quieto aguantó hasta el final.
- **Reglas exactas del hito 3a** (21 de diciembre de 2026; `Data/Economy`, `Logic/Loot`):
  - **Derrota:** paga el 30 % de lo que ganaron las oleadas superadas (sus 250 y su parte de los 1.500 base). Perder sin superar ninguna no paga nada, para que no convenga desplegarse y autodestruirse.
  - **Planos y lástima:** solo cuentan las misiones ganadas. Una derrota ni sortea plano ni suma a la lástima.
  - **Sorteo:** solo salen planos de piezas que ya existen en el juego (`Data/MechaParts`). Mientras el Lanzacohetes sea la única Especial, los siguientes planos se pagan en Isótopos.
  - **Sin participar:** no se cobra y la misión no cuenta, así que el bono de la primera misión se conserva.
- No hay tope diario de Isótopos en PvP: solo compran cosméticos, así que no protegen ningún balance.
- La pantalla de botín aparece al terminar la misión, no al volver a la base. No hay que recoger nada.

## Racha de combate y Puntos de Liga

La racha premia seguir jugando bien en PvP sin quitarle nada a nadie: arriesgas lo que podrías ganar, nunca lo que ya tienes.

**Racha individual**

- Cada victoria seguida sube un nivel: x1, x1.5, x2, x2.5, x3 (máximo). Multiplica los Isótopos de la partida.
- En todos contra todos, la racha avanza por quedar en el top 3.
- **Caída suave:** si pierdes pero quedas en el top 3 de daño o eliminaciones, la racha baja un nivel en lugar de reiniciarse. Si no, vuelve a x1.
- **Degradación:** baja un nivel cada 15 minutos sin jugar PvP, en tiempo real, también sin conexión. Una racha máxima tarda una hora en perderse.
- Abandonar una partida cuenta como derrota completa.

**Racha de grupo (party)**

- Una party (2 o más jugadores) siempre empieza en x1 y comparte una sola racha. Así el amigo nuevo no carga con la presión del bueno, y la tensión crece sola: el grupo empieza relajado y en x3 todos van en serio.
- Al entrar a la party, tu racha individual se congela, como máximo 2 horas; después se degrada de forma normal. Al salir la retomas donde la dejaste.
- La racha de la party se pierde al disolverse.
- Caída suave en party: cuenta el miembro que quedó mejor.
- Un grupo siempre juega en el mismo equipo.

**Recompensas alrededor de la racha**

- **Objetivo de alto valor:** desde x2, el jugador o la party en racha aparece marcado para el rival. Quien lo derriba, o el equipo que gana, cobra Isótopos según el nivel de la racha. Paga el juego, no el que estaba en racha. Se paga una vez por party.
- **Escolta:** los aliados que no están en la party del que va en racha ganan +25 % de Isótopos por nivel de la racha más alta del equipo, sin sumar varias rachas.
- **Dominación y venganza:** derribar varias veces seguidas a un jugador lo marca como tu víctima; si él te derriba, cobra una venganza ("NÉMESIS ELIMINADO" en la cabina). Ambas dan Isótopos y Puntos de Liga.
- No se pagan recompensas entre jugadores que estuvieron en grupo en las últimas 24 horas.

**MMR y Puntos de Liga son dos números distintos**

|  | MMR | Puntos de Liga |
| --- | --- | --- |
| Visible | No | Sí, como los trofeos de Clash Royale |
| Para qué sirve | Emparejar partidas parejas | Liga, recompensas de temporada y presumir |
| Qué lo mueve | Solo ganar o perder y el rendimiento contra el nivel del rival | Victorias, multiplicador de racha, dominación y venganza |
| Protecciones | Ninguna: registra toda derrota | Sí, según la liga (tabla abajo) |
| Fase | 2 | 2 (reinicio parcial y recompensas de temporada en Fase 4) |

PvP siempre cuenta para la liga, así que las protecciones son generosas al inicio y se reducen al subir:

| Liga | Warm-Up | Piso de liga | Abandono de un aliado |
| --- | --- | --- | --- |
| Bronce / Plata | 3 partidas | Sí, no bajas de liga | No pierdes puntos |
| Oro | 2 partidas | Sí | No pierdes puntos |
| Platino / Diamante | 1 partida | No | No pierdes puntos |
| Élite | Ninguna | No | No pierdes puntos |

**Warm-Up Protection:** las primeras partidas del día (según la tabla) no restan Puntos de Liga si las pierdes. Ganar una quita la protección por ese día. La racha se comporta normal durante el calentamiento. Para compensar la inflación de puntos, cada temporada hace un reinicio parcial (por ejemplo, todos bajan a la mitad de su distancia desde Oro).

**Todos contra todos (Fase 2, de 4 a 8 jugadores, solo en solitario):** el top 3 cuenta como victoria para la racha.

| Puesto (partida de 8) | Puntos de Liga | Isótopos (antes de la racha) |
| --- | --- | --- |
| 1.º | +30 | 3 |
| 2.º | +20 | 2 |
| 3.º | +10 | 2 |
| 4.º | 0 | 1 |
| 5.º | -5 | 1 |
| 6.º | -10 | 1 |
| 7.º | -15 | 1 |
| 8.º | -20 | 1 |

Con menos de 8 jugadores, los Puntos de Liga, positivos y negativos, se multiplican por jugadores/8, y la parte baja de la tabla se toma desde el último. Por ejemplo, con 4 jugadores: +15, +10, +5 y -10. Los Isótopos por puesto no cambian. Desde el 4.º puesto se necesita participación mínima para cobrar.

## Fabricación

Fabricar es instantáneo y cada parte se fabrica una sola vez: es tuya para siempre. No hay temporizadores ni costo de reparación. Los brazos son cosméticos y no se fabrican.

| Rareza | Partes del MVP | Plano | Costo de fabricar |
| --- | --- | --- | --- |
| Estándar | Chasis Medio, Rifle de Asalto, Repulsor, Microcohetes, Supercapacitores | Vienen con el Armazón inicial | Gratis |
| Especial | Motor Turbo, Refrigeración, Lanzacohetes, Cañón de Pulso | Amenaza I | 3.000 Créd. |
| Chasis | Chasis Ligero y Pesado, cada uno con su [equipo básico](mechas-y-partes.md#armas-por-chasis) | Amenaza II | 15.000 Créd. |
| Prototipo | Mortero | Amenaza III | 20.000 Créd. |

La rareza no da más poder: todas las partes compiten dentro del límite de 100 de Capacidad de Reactor. Las Armas y los Tácticos son exclusivos de su chasis.

## Ritmo

Con el equipo básico quedan 7 planos por ganar en lugar de 10, así que la meta de unas 35 misiones y cerca de 6 horas está **por revisar**: con la probabilidad actual tomaría unas 25. Los planos son el límite real; los Créditos deben alcanzar para fabricar cada plano en cuanto cae.

| Momento | Qué debe haber pasado |
| --- | --- |
| Minuto 2 | Primer despliegue, guiado por el tutorial |
| Minuto 10 | Primer plano y primera parte fabricada e instalada |
| Hora 1 | Una parte nueva en cada ranura del MVP |
| Unas 6 horas (por revisar) | Los 7 planos del MVP; empiezan los Ajustes (Fase 2) |

Regla: ninguna misión debe sentirse vacía. Cada una deja Créditos hacia la siguiente parte, y la lástima garantiza algo nuevo al menos cada 5 misiones.

## Gastos y progresión a largo plazo

| Gasto o meta | Qué da | Moneda | Fase |
| --- | --- | --- | --- |
| Fabricar partes | Las partes del MVP y las de temporadas | Créditos | MVP |
| Ranuras de configuración | Guardar más builds (3 gratis; la 4.ª, 5.ª y 6.ª cuestan 10.000, 30.000 y 80.000 Créd.) | Créditos | MVP |
| Desbloquear Ajustes | Abre la ranura de Ajuste de una parte (los Ajustes genéricos salen como planos de PvE): 8.000 Créd. en partes Estándar y Especiales, 20.000 en chasis y Prototipos. Ponerlo o quitarlo es gratis | Créditos | Fase 2 |
| Cosméticos básicos | Pinturas y calcomanías sencillas | Créditos | Fase 2 |
| Cosméticos exclusivos | Brazos, cabinas, accesorios, pinturas animadas, trofeos de bahía (de 20 a 300 Isótopos) | Isótopos | Fase 2 |
| Rango de Operador | Experiencia por misión y partida; cada rango da Isótopos o cosméticos, nunca poder | — | Fase 2 |
| Maestría de parte | Usar una parte desbloquea pinturas y efectos solo para esa parte | — | Fase 3 |

Cuando ya tienes todas las partes, los Créditos siguen sirviendo para Ajustes y partes de temporada, y los Isótopos mantienen su valor porque los cosméticos nunca se acaban. Rango, Maestría y Puntos de Liga reemplazan al rebirth como meta a largo plazo.

## Monetización

RAccess17 aprobó el plan el 14 de diciembre de 2026. Regla fija: nunca se vende poder, planos ni Isótopos, y todo lo que se compra con Robux es cosmético o comodidad que no afecta el combate.

| Producto | Qué es | Por qué vale la pena | Fase |
| --- | --- | --- | --- |
| Licencia de Operador (suscripción mensual) | +25 % de Créditos y experiencia, más un estilo de bahía y un color exclusivos | Ingreso recurrente; los planos siguen siendo el límite real, así que casi no acelera nada | 2 |
| Servidores privados | Partidas entre amigos y práctica | Barato, esperado en Roblox, casi sin código | 2 |
| Anuncios con recompensa (opcionales) | Ver un video al terminar una misión da +50 % de Créditos de esa misión, con tiempo de espera entre usos | Monetiza al jugador que nunca paga | 2 |
| Pagos por participación Premium | Insignia o color de cabina para usuarios Premium | Roblox paga por el tiempo de juego Premium | 2 |
| Decoración de cabina | Muñecos cabezones, placas, luces y pantallas | El combate es en primera persona: es el cosmético que más se ve | 2 |
| Efectos de llegada | Cápsulas, estelas y sonidos de impacto al caer al campo | Es el momento épico del juego | 2 |
| Paquetes de voz de la IA de cabina | Voces que anuncian racha, némesis y avisos | Barato de producir y muy notorio | 3 |
| Kits de fabricante | Sets de pintura, brazos y cabina con el estilo de un fabricante | Compra grande con identidad | 3 |
| Regalos | Comprar un cosmético para un amigo | Ventas sociales | 3 |
| Pase de temporada | Pista gratis y de pago, solo cosméticos | Retención e ingreso por temporada | 4 |
| Camuflaje de escuadrón | Uno lo compra y toda su party lo luce esa sesión | Compra social que presume al comprador | 4 |
| Ejecuciones, poses de hangar y efectos de destrucción | Cosméticos de combate y hangar | Lucen el pilar "tu mecha es tu firma" | 3 |

La tienda vende piezas que rotan cada semana, siempre con compra directa.

**Descartado:**

| Idea | Por qué no |
| --- | --- |
| Gamepass 2x Créditos | Sin fábrica, acelera desbloqueos que cuentan en PvP (partes y Ajustes): es time-to-win pagado. Lo reemplaza la Licencia de Operador |
| Gamepass de auto-recolección | Ya no hay fábrica ni Almacén |
| Cajas de botín pagadas con azar | Roblox exige mostrar probabilidades, están restringidas en varios países y chocan con la filosofía del juego |
| Pase de temporada que dé Isótopos | Sería vender Isótopos por la puerta de atrás |
| Vender planos, partes o Isótopos | Rompe el PvP justo; regla fija desde la visión |
| Apostar Isótopos | Crea perdedores netos, castiga a quien no paga y tiene riesgo con las políticas de Roblox |

Fuentes: [Monetización en Roblox](https://create.roblox.com/docs/en-us/get-started/monetization), [Anuncios con recompensa para creadores elegibles](https://devforum.roblox.com/t/rewarded-video-ads-are-now-available-to-all-ads-eligible-creators/4063278).

## Reglas para la implementación

1. **Todos los números en configuración.** Costos, botín y tasas viven en módulos de datos (`src/shared/Data/Economy.luau`), nunca dentro de la lógica.
2. **El servidor es la autoridad.** El cliente solo pide ("fabricar Lanzacohetes"); el servidor valida y aplica. El cliente nunca envía cantidades ni resultados de botín.
3. **El botín se calcula en el servidor al terminar la actividad**, con el contador de lástima guardado en el perfil.
4. **Transacciones atómicas.** Cada fabricación descuenta y entrega en un solo paso; si algo falla, no se cobra.
5. **Registro de economía** con AnalyticsService (botín, fabricaciones, gastos) para afinar el ritmo con datos reales.
