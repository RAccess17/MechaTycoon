# Hardpoint: combate y controles

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/ScViMvZW5Y4o63hWn3bmMa). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

El Armazón se controla en primera persona desde la cabina. Dispara el Arma con un gatillo y el Táctico con el otro, y se mueve con paso pesado, carrera y dashes por cargas, sin planeo. El servidor decide cada impacto. Este documento es la spec que Claude Code seguirá en la Fase 0. RAccess17 cerró las siete decisiones (C1 a C7) el 13 de diciembre de 2026.

## Decisiones

Siete decisiones definen el combate. RAccess17 las cerró todas el 13 de diciembre de 2026.

### C1. Cámara

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Primera persona (cabina) | Ves desde dentro del Armazón, como en Titanfall | Inmersión máxima, HUD de cabina natural | No ves tu propia build; en móvil marea y tapa la pantalla |
| B. Tercera persona sobre el hombro | Cámara detrás y a la derecha del Armazón | Ves tu build todo el tiempo; más legible en móvil y TV; menos parecido a Titanfall | Hay que corregir el paralaje del disparo (ver Cámara) |
| C. Ambas alternables | El jugador elige | Gusta a todos | Doble trabajo en animación, HUD y balance (ver por las esquinas) |

**Decidido: A, primera persona desde la cabina.** Yo había recomendado B. Para compensar lo que se pierde, el jugador ve su build en tercera persona en la llegada, en el hangar, en el campo de tiro, en la killcam y en la destrucción. Dentro de la cabina siempre ve sus dos brazos (Arma y Táctico). Detalles en Cámara y punto de mira.

### C2. Armas por brazo

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Disparo independiente | Cada brazo es un arma; clic izquierdo y gatillo izquierdo disparan el brazo izquierdo, y lo mismo con el derecho | Las dos ranuras de brazo importan siempre; combinaciones visibles (escopeta + misiles); muy propio de mechas | Se pierde el clic derecho para apuntar con zoom; el zoom va a otra tecla |
| B. Arma activa alternable | Un gatillo dispara el arma activa y otro botón cambia de brazo | Controles de shooter clásico con zoom en el clic derecho | Un brazo está siempre ocioso; la build se nota menos |
| C. Brazo arma + brazo utilidad | Un brazo dispara, el otro lleva escudo, garfio o puño | Más variedad de roles | Duplica el tipo de partes que hay que diseñar en el MVP |

**Decidido: una variante de C**, propuesta por RAccess17.

**Cerrado el 14 de diciembre con el thread de Mechas y partes, por decisión de RAccess17.** Todo parte del **chasis** (Ligero, Medio o Pesado), que fija la hitbox, la Integridad y el peso, y filtra qué Tácticos, Hombros y Núcleos puedes equipar. La mano derecha lleva el **Arma**. El antebrazo izquierdo lleva el **Táctico**, con recarga. El **Hombro** es una ranura de artillería con recarga. La ranura Sistema da una mejora con desventaja. Los brazos son cosméticos y las piernas son las del chasis (actualizado el 22 de diciembre de 2026). Los botones de combate quedan así: Disparo, Táctico, Hombro, Dash, Salto y Núcleo (este solo aparece cuando está cargado).

- **Tácticos:** son exclusivos de cada chasis, tres por chasis. Los valores están en la tabla de abajo.
- **Hombros del MVP:** Microcohetes (Ligero y Medio), Cañón de Pulso (Medio y Pesado) y Mortero (Pesado).
  - **Mortero** (RAccess17, 22 de diciembre de 2026; un solo cañón y termita desde el 24): 3 proyectiles curvos, uno cada 0,45 s, y cada uno cae donde apunta la mira al salir, hasta 240 studs. Con la mira fija golpean el mismo punto; moviéndola se espacian para cubrir una línea. Suben unos 70 a 150 studs y vuelan entre 2 y 2,9 s, así que pasan sobre cualquier cobertura. 550 de daño cada uno en un radio de 15 studs (40 % en el borde; eran 700 antes de la termita); 12 s de recarga. La zona de caída se marca en el suelo para todos: naranja si es aliada, roja si es rival. El Repulsor los devuelve en línea recta.
    - **Termita** (`Weapons.Pool`, `ThermiteService`). Cada proyectil deja en el suelo un charco de 16 studs de radio que arde 7 s y hace 160 de daño por segundo, en golpes de 0,5 s (eran 11 studs y 100; RAccess17 pidió más el mismo día), a quien lo pisa; saltar por encima lo evita. Quien recibe el proyectil de lleno sigue ardiendo 3 s aunque salga del charco; el Escudo de Energía lo evita. Los charcos y las quemaduras no se acumulan: cada Armazón arde con uno solo. No daña a los aliados; a quien lo disparó, el 25 %. También quema a los enemigos que estén a ras de suelo. Los bots intentan salir con un dash.
    - **Se ve en quien arde** (RAccess17, 24 de diciembre de 2026). La pantalla del piloto se mancha de termita fundida por los bordes, que escurre y nunca tapa el centro ni las barras (`ThermiteGlass`), y quedan manchas encendidas sobre sus brazos y su arma. En los demás Armazones las manchas salen por todo el cuerpo (`client/Stains`). Al dejar de arder se enfrían y se caen en 1,6 s.
    - **Daño total.** Los tres de lleno hacen 1.650. A quien se queda en el charco le suma unos 1.300 más, y a quien sale enseguida, unos 600.
    - **Estela.** Una línea incandescente dentro de una columna de humo que se abre y dura 1,6 s, para poder seguir el proyectil hasta donde cae.
    - **Aviso.** A quien esté a 35 studs o menos de donde va a caer un proyectil rival le sale "ALERTA · MORTERO EN CAMINO", con un pitido hasta que cae el último. Usa la misma zona de caída que ya ven todos, así que no revela nada más.
    - **Dispara desde la espalda** (RAccess17, 24 de diciembre de 2026). El Mortero no se despliega: el cañón ya mira al cielo y el proyectil sale de ahí. En la cabina, el brazo baja en su lugar un puntero láser (`client/Designator`), y un holograma ámbar marca en el suelo dónde caerá el próximo proyectil, tan ancho como su explosión. Solo lo ve su piloto y desaparece al salir el último. El punto sale del mismo cálculo que usa el servidor (`Simulation/LobAim`). Se probó antes dejar solo el cañón en la esquina: tenía que apuntar al frente o hacia abajo para verse, al revés de un mortero.
    - **Luces.** El puntero repite las tres luces en la cara que da al piloto. Tres luces como abrazaderas sobre los cilindros de retroceso, una por disparo: las ve su piloto y, plegado, quien esté detrás. Se apagan al disparar y se vuelven a encender una a una con la recarga.
- **Vórtice:** sigue fuera del MVP; si vuelve, tendrá nombre y aspecto propios.

| Chasis | Táctico | Fase | Efecto y valores iniciales | Recarga |
| --- | --- | --- | --- | --- |
| Ligero | Camuflaje | MVP | Activación de 0,5 s (la animación de oleada de paneles): durante ese medio segundo el Armazón sigue visible y la asistencia de apuntado sí lo apunta. Después, distorsión durante 4 s; se rompe al presionar disparo o usar el Hombro. Lo ignoran la asistencia, las fijaciones, los cohetes guiados que ya venían, los bots y los drones, a cualquier distancia (RAccess17, 24 de diciembre de 2026; antes, de cerca no escondía nada, y eso solo ayudaba a los bots, porque una persona nota el vidrio). Con el gatillo apretado no se activa. El Arma sigue en la mano y se puede correr y hacer dash | 12 s |
| Ligero | Pulso de escaneo | F2 | Revela enemigos en 120 studs durante 3 s para todo el equipo | 12 s |
| Ligero | Blink | F3 | Teletransporte de hasta 40 studs en línea de vista. Deja una estela del color del equipo, visible 4 s para todos. Sin invulnerabilidad. El servidor valida el destino (línea de vista y sin atravesar geometría) | 12 s |
| Medio | Repulsor | MVP | Cono de 25 studs: empuja y desvía proyectiles del servidor durante 0,7 s, con un impulso propio hacia atrás | 8 s |
| Medio | Pulso EMP | F2 | Radio de 30 studs: ralentiza un 30 % y bloquea el Táctico enemigo durante 3 s | 12 s |
| Medio | Dron dirigido | F3 | Apuntas a un aliado (cono de 10°, hasta 80 studs) y pulsas; el dron vuela hasta él y repara el 20 % de su Integridad en 6 s. Sin objetivo, o con doble pulsación, vuelve y te repara a ti. Se puede derribar (vida igual al 15 % de la Integridad del Medio) | 12 s desde que termina o lo derriban |
| Pesado | Escudo de Energía | MVP | Escudo frontal mientras lo mantienes, 6 s como máximo; absorbe hasta el 28 % de la Integridad del Pesado (1624) y se rompe. Es una caja real de 26 × 21 studs delante del Armazón, más ancha que sus hombros: lo que la cruza se detiene, pero los pies y los costados quedan libres, y un cohete al piso daña por debajo. Mientras está arriba no se dispara el Arma ni se corre; sí se camina y se hace dash | 7 s desde que se agota o se suelta |
| Pesado | Barrera | F2 | Muro de 20 × 12 studs que dura 8 s o hasta que lo destruyen | 12 s |
| Pesado | Embestida | F2 | Carga de 25 studs en 0,6 s; empuja 15 studs y derriba 0,8 s a quien golpea; se detiene contra paredes | 16 s |

Reglas de control en PvP: ningún aturdimiento dura más de 1 s, ninguna ralentización pasa del 30 %, y tras un efecto de control el objetivo queda inmune a ese mismo efecto durante 3 s, para que no se encadenen.

**Hombros del Medio y detalle del Repulsor (decididos por RAccess17 el 21 de diciembre de 2026; números en `Data/Abilities`, por afinar en playtests):**

- **Repulsor.** Cono de 25 studs y 50° a cada lado durante 0,7 s (eran 0,5; ampliada por RAccess17 el 22 de diciembre de 2026 para que devolver una salva pida menos precisión). Empuja 34 studs en 0,5 s (eran 20 en 0,4; RAccess17, 24 de diciembre de 2026: un golpe a tiempo recuperaba la distancia) a cada Armazón rival y a cada enemigo que entra, una vez por uso, sin daño; a un dron le corta la picada. Un cohete rival que cruza la onda sale hacia donde mira quien la usó y pasa a ser suyo, así que puede dañar a quien lo disparó. El usuario retrocede 10 studs. No se puede usar en la estabilización tras el dash en carrera.
- **Microcohetes.** 6 cohetes de 120 de daño, radio de 6 studs, 130 studs/s al salir y 400 desde los 55 studs, 300 studs de vuelo y 10 s de recarga. **No son guiados** (RAccess17, 24 de diciembre de 2026: con la recarga corta, seis que nunca fallan eran demasiado).
  - **Vuelo** (`Logic/RocketPath`, `Weapons.Wander`). Cada cohete sale hasta 3,2° fuera de la mira y serpentea hasta 3,2 studs alrededor de su línea, cada uno a su ritmo, con una estela de humo. A los 45 studs la salva deja de abrirse, y entre los 35 y los 55 el motor sube de 130 a 400 studs/s (RAccess17, 24 de diciembre de 2026: a media distancia costaba mucho atinar; de cerca queda igual). El camino sale del número del disparo, así que el servidor y todas las pantallas lo calculan igual. Un Repulsor lo devuelve recto.
  - **Tiempo para reaccionar.** Cohetes que tocan a un Medio, de media por salva. "Bien anticipado" y "a medias" son cuánto del adelanto necesario pone quien dispara a un rival que camina de lado; en "con dash" sigue al rival con la mira y este reacciona a los 0,3 s:

    | Distancia | Vuelo | Quieto | Caminando, bien anticipado | Caminando, a medias | Con dash |
    | --- | --- | --- | --- | --- | --- |
    | 30 studs | 0,23 s | 6 | 5,5 | 2,8 | 2,3 |
    | 50 studs | 0,34 s | 6 | 5,1 | 1,5 | 0,7 |
    | 70 studs | 0,39 s | 6 | 5,2 | 1,1 | 0,2 |
    | 100 studs | 0,47 s | 6 | 5,3 | 0,6 | 0 |
    | 140 studs | 0,57 s | 6 | 5,2 | 0,1 | 0 |

    Es una simulación que cuenta solo contactos: un cohete que pasa junto a un Armazón sigue de largo sin explotar. La tabla anterior contaba también los que pasaban cerca y salía demasiado alta. Medido en Studio contra un Pesado que va de lado, 6 salvas por caso y con la mitad del adelanto, el daño medio pasó de 367 a 460 a 70 studs y de 380 a 500 a 100. `tests/RocketPath.spec.luau` cuida la curva.
  - **Espoleta contra drones** (RAccess17, 24 de diciembre de 2026). Los cohetes de un jugador explotan al pasar a 6,5 studs o menos del centro de un dron, donde más cerca están; tres en el límite derriban uno. Los Armazones y las torretas no la activan, así que el tiempo para esquivar no cambia. Medido en el área de debug, 8 salvas por caso con un piloto automático que anticipa: derriban 8 de 8 drones quietos a 60 y a 100 studs, 8 de 8 atacando, 8 de 8 en ronda a 60 y 3 de 8 en ronda a 100.
  - **Trayectoria en pantalla** (RAccess17, 22 de diciembre de 2026). Cada cohete sale de su propio tubo, en orden (arriba de izquierda a derecha y luego abajo), y sigue la regla de composición de las armas: una sola línea que lleva a la mira. Se junta con la línea real, la del servidor, donde apunta el piloto o en el blanco. Lo mismo vale para el Cañón de Pulso.
  - Un brazo articulado sostiene el lanzador en la vista de cabina, y un mástil lo une al hombro por fuera, para que no flote (RAccess17, 21 de diciembre de 2026). Al levantar el brazo, el emisor del Repulsor gira y apunta al frente.
- **Proyectiles guiados (sin usar por ahora).** El sistema sigue entero, con los números que tenían los Microcohetes en `Data/Guided` y sus pruebas, para la próxima pieza guiada. Fijación automática: mantener la mira a menos de 6° de un enemigo a la vista, hasta 250 studs, la llena en 0,8 s; se conserva hasta 11° y, si no llegó a completarse, se vacía en 0,3 s. La calcula el servidor y solo la recibe su piloto.
  - **Curvar la salva** (RAccess17, 22 de diciembre de 2026). Una fijación completa dura 0,3 s más aunque apartes la mira o el rival se cubra (eran 1,5 s; RAccess17 lo vio injusto): da para un giro rápido de la mira, no para esconderse antes. Se comprueba cuando sale el primer cohete, 0,2 s después de pulsar, así que lo natural es pulsar y girar. Volver a mirarlo la renueva. Los cohetes salen hacia donde miras y siguen el arco de círculo que pasa por el blanco, así que llegan desde el mismo lado, con el mismo ángulo con que apartaste la mira. Más de 50° rodea el cono de un Repulsor que te mira a ti; apuntando hacia arriba pasan sobre una cobertura. Giran a 150°/s, o hasta 270°/s si el arco lo pide. Al agotarse el tiempo la fijación se pierde de golpe. Mientras dura, el HUD no marca al rival, sino la mira, con los segundos que quedan: así nadie lo sigue a través de la pared.
  - **Esquivar con dash** (RAccess17, 22 de diciembre de 2026). Un cohete a 0,35 s o menos de un rival en dash pierde agarre: desde ahí gira 60°/s como máximo. Un dash 0,1 a 0,2 s antes del impacto evita casi toda la salva; uno temprano no sirve, porque los cohetes aún corrigen. Una salva curvada sigue siendo más difícil de evitar.
- **Cañón de Pulso.** Una pulsación carga 0,8 s, con una luz que crece en el cañón y que el rival ve, y dispara solo hacia donde apuntes en ese momento: 1.200 de daño, radio de 8 studs, 260 studs/s y 11 s de recarga. No se mantiene pulsado: esa pulsación larga en táctil está reservada para el Núcleo.
- **Mientras una habilidad actúa no se dispara** (RAccess17, 21 de diciembre de 2026): el Arma sale de la vista al usar el Táctico o el Hombro y vuelve al terminar. Sin poder disparar, desde que pulsas: Repulsor 1,0 s, Microcohetes 1,2 s y Cañón de Pulso 1,45 s, contando los 0,3 s de volver a apuntar. Los Microcohetes salen 0,35 s después de pulsar, cuando el lanzador ya giró. El brazo levantado del Repulsor mueve también sus cajas de impacto, en el servidor y en cada cliente.
- **El Hombro se guarda en la espalda** (RAccess17, 24 de diciembre de 2026), para que se note cuándo va a atacar. Sin usar, apunta al cielo; al pulsar, gira hasta su posición de disparo durante la carga y llega justo antes del tiro: 0,32 s los Microcohetes y 0,45 s el Cañón de Pulso. El Mortero no gira: dispara desde la espalda. La carga de los Microcohetes subió de 0,2 a 0,35 s para que el giro se alcance a leer. Guardada, apenas asoma sobre los hombros. No cambia las cajas de impacto. Los números están en `Data/ShoulderStow`. En las bahías y el Hangar también se ve plegado.
- El Hombro se puede usar en la estabilización. Tras un empuje, un Armazón es inmune a otro durante 3 s.

El Repulsor desvía solo proyectiles simulados en el servidor (cohetes), no balas instantáneas. Así el validador de impactos no tiene que comprobar su estado en cada disparo. El tipo vórtice de la Fase 3 sí lo necesitará.

### C3. Red del movimiento

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Cliente mueve, servidor valida | El modelo clásico de Roblox: el cliente es dueño de la física de su Armazón y el servidor revisa velocidad y posiciones | Simple, documentado por años, fácil de depurar | Speedhacks y teleports solo se detectan a posteriori; en PvP es una debilidad real |
| B. Server Authority de Roblox | El servidor simula el movimiento; el cliente predice y corrige con rollback | Anti-trampas de serie para movimiento y física; ideal para PvP | Tecnología reciente (2026): exige Input Action System, simulación fija, código en BindToSimulation y límites de atributos |
| C. A ahora, B antes del PvP | Empezar con A y migrar en la Fase 2 | Arranque rápido | Reescribir el movimiento justo cuando ya está afinado |

**Decidido: B.** Se prueba en la Fase 0 con una prueba de aceptación concreta (ver Red y registro de impactos). Si falla, se pasa a A antes de construir encima. Hay que confirmarlo con el thread de Arquitectura técnica.

### C4. Registro de impactos

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Cliente reporta, servidor valida con rebobinado | El cliente dice "le di a X"; el servidor rebobina posiciones al momento del disparo y comprueba distancia, línea de visión y cadencia | Se siente instantáneo hasta con 150 ms de ping | Hay que guardar historial de posiciones y escribir el validador |
| B. Solo el servidor dispara | El servidor lanza el rayo con lo que él ve | Imposible de falsear | Con ping alto fallas tiros que en tu pantalla eran acierto |
| C. Proyectiles simulados en el servidor | El servidor mueve cohetes y granadas; el cliente dibuja una copia | Justo para armas lentas, donde el ping importa menos | No sirve para armas instantáneas |

**Decidido: A + C.** Las armas instantáneas usan A; los cohetes, el mortero y los microcohetes usan C.

### C5. Asistencia de apuntado

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Ninguna | Todos apuntan a mano | Cero trabajo | Mando y táctil pierden siempre contra ratón |
| B. AimAssistController oficial | Módulo de Roblox con fricción, seguimiento y centrado; solo para mando y táctil | Ya existe y está probado; solo se configura | Hay que afinar fuerzas para que no sea abusiva |
| C. Propia | Escribir la asistencia desde cero | Control total | Semanas de trabajo para reinventar B |

**Decidido: B**, con más fuerza en PvE que en PvP y apagada para ratón.

### C6. Disparo en móvil

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Botones de disparo que giran la cámara | Mantener un botón dispara y arrastrarlo apunta a la vez | Estándar de los shooters móviles; justo contra PC | Curva de aprendizaje para niños pequeños |
| B. Auto-disparo | El brazo dispara solo cuando la mira toca un enemigo | Muy accesible | En PvP es ventaja o desventaja según el caso; difícil de balancear |
| C. A siempre, B opcional solo en PvE | Auto-disparo como ajuste, desactivado en la arena | Accesible en PvE sin romper el PvP | Un ajuste más que mantener |

**Decidido: C.** El auto-disparo es un ajuste solo para PvE; en la arena todos usan A.

### C7. Costo del dash en carrera

Al hacer dash mientras corres, el Armazón se impulsa 1,7 veces más lejos. Para que sea una decisión y no un reflejo, debe costar algo.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Gasta 2 cargas | El dash en carrera consume dos cargas de dash | Muy simple de entender | Las piernas Reforzadas (1 carga) no podrían usarlo; castiga distinto a cada pierna |
| B. Estabilización | Al terminar, 0,6 s sin disparar ni usar el Táctico, y la cámara gira al 50 % | Vende el peso de la máquina; da una ventana de castigo que el rival puede leer; igual para todas las piernas | Hay que dejarlo claro con animación y sonido |
| C. Calor del reactor | El dash en carrera suma calor al Arma | Une movimiento y combate | Solo afecta a las armas de calor; las de cargador no pagan nada |
| D. Recarga lenta | La carga usada tarda el doble en volver | Sin cambios en el combate inmediato | Castigo invisible: el jugador no lo siente en el momento |

**Decidido: B.** Cada impulso largo deja al Armazón expuesto 0,6 s, como una máquina que tiene que asentarse.

## Movimiento del Armazón

El chasis decide cómo te mueves (RAccess17, 22 de diciembre de 2026): cada uno trae sus propias piernas, que ya no se eligen aparte. Los valores son puntos de partida para afinar en playtests y viven en `Data/Locomotion`.

| Chasis | Caminar (studs/s) | Correr (studs/s) | Dash | Salto | Carga | Identidad |
| --- | --- | --- | --- | --- | --- | --- |
| Ligero | 29 | 38 | 3 cargas, 18 studs, recarga 3 s por carga | 12 studs | 59 | Movilidad y flanqueo |
| Medio | 24 (referencia) | 32 | 2 cargas, 24 studs, recarga 4 s | 8 studs | 70 | Equilibrio |
| Pesado | 20 | 26 | 1 carga, 24 studs, recarga 5 s | 5 studs | 100 | Aguantar |

El Sistema Motor Turbo suma una carga y alarga la recarga ([Sistemas](mechas-y-partes.md#sistemas)). Las orugas quedan descartadas por estética.

Reglas comunes:

- **Ritmo objetivo.** Es una máquina de guerra, no un mecha de anime. La habilidad está en elegir cuándo correr y cuándo usar el dash, no en encadenar movimientos sin parar. Si en los playtests se siente frenético, primero se bajan las cargas de dash y después la velocidad.
- **Peso.** Aceleración de 0 a velocidad de caminar en 0,35 s y frenado en 0,25 s; el Armazón nunca arranca ni para en seco.
- **Correr.** Mantienes el botón (en móvil, el joystick al borde) y el Armazón alcanza la velocidad de carrera en 1 s, en curva: arranca despacio, empuja a mitad y se asienta al llegar (pedido por RAccess17 el 21 de diciembre de 2026 para dar más peso; antes 0,5 s lineal; `Locomotion.RUN_ACCELERATION_TIME` y `RUN_RAMP_EDGE`). Como el dash en carrera pide 0,5 s a velocidad máxima, ahora está disponible 1,5 s después de empezar a correr desde el paso. Mientras corres, el Arma va baja y no dispara. Al soltar o disparar, volver a apuntar tarda 0,3 s. El Táctico y el Hombro sí se pueden usar. Implementado en la simulación (`Weapon.lowered` y `Weapon.aimIn`): correr, el dash en carrera y su estabilización bajan el Arma y el gatillo no hace nada; al terminar, el Arma tarda 0,3 s en poder disparar. Recargar sí se puede. En un dash normal el Arma sigue arriba y dispara. Apretar el gatillo corta la carrera (`Movement.runs`; decidido por RAccess17 el 14 de diciembre de 2026): el Armazón baja a velocidad de paso y dispara tras los 0,3 s de volver a apuntar; al soltar el gatillo con el botón de correr apretado, vuelve a correr.
- **Dash.** Dura 0,3 s, en cualquier dirección relativa a la cámara, en el suelo o en el aire. Da 0,1 s de reducción de daño del 50 % para premiar esquivar a tiempo.
- **Dash en carrera.** Si llevas al menos 0,5 s corriendo a toda velocidad, el dash recorre 1,7 veces más (unos 40 studs con el Medio) en 0,45 s y solo hacia delante o en diagonal. Al terminar llega la estabilización de C7: 0,6 s sin disparar ni usar el Táctico, con la cámara al 50 %.
- **Salto sin planeo.** Un salto corto que sirve para superar obstáculos, no para ganar altura en combate. Los mapas no necesitan diseño vertical. Al aterrizar desde alto hay sacudida de cámara y polvo, sin daño por caída. Un solo salto: solo se salta de pie sobre el suelo (a la altura de pie, sin caer ni subir; `Movement.canJump`). Antes el sensor de suelo veía el piso durante toda la caída y una segunda pulsación en el aire volvía a saltar (encontrado por RAccess17 el 17 de diciembre de 2026).
- **Giro.** Las piernas siguen a la cámara con retraso (360°/s, menos en el chasis Pesado); en primera persona se nota en el sonido y la vibración de la cabina.
- **Escalones.** Puede subir desniveles de hasta 4 studs sin saltar, para que el mapa no frene a un mecha.

## Cámara y punto de mira

La cámara va dentro de la cabina, a la altura de la cabeza del chasis. Cada chasis tiene su propia cabina; son tres interiores que hacer en el thread de Arte. Al Armazón propio solo se le dibujan los brazos y el marco de la cabina; el resto del modelo se oculta en local con LocalTransparencyModifier.

- **Marco de cabina mínimo.** Montantes finos que ocupan menos del 10 % de la pantalla, y menos aún en móvil. La cabina no tiene ventanas: el HUD vive en el monitor de sensores (ver [ui-ux.md](ui-ux.md)), no en paneles que tapen la vista. El diseño del HUD debe ser propio, no el de Titanfall (thread de UI/UX).
- **Brazos a la vista.** El Arma asoma abajo a la derecha y el Táctico abajo a la izquierda, con retroceso y animación propios (pose de Disparo en cabina sobre un viewmodel, una copia de los brazos y las armas pegada a la cámara; ver "Armas a dos manos" en [direccion-arte.md](direccion-arte.md)). Es la forma de ver la build desde dentro.
- **Convergencia de disparo.** La boca del Arma está desplazada respecto a los ojos, así que sigue haciendo falta: un rayo desde la cámara por el centro de la mira, y el Arma dispara hacia ese punto.
- **Boca tapada.** Si hay un obstáculo cercano entre la boca del Arma y el punto de mira, la mira muestra un aviso de "bloqueado".
- **Zoom.** Reduce el campo de visión de 80° a 50° y la sensibilidad al 60 %. Solo acerca lo que se ve en la pantalla: la cabina no cambia de sitio, tamaño ni forma (RAccess17, 23 de diciembre de 2026).
- **Campo de visión.** 80° por defecto; ajustable entre 70° y 100° en PC y mando; fijo en 80° en móvil.
- **Mareo.** La primera persona marea más, así que el balanceo de los pasos es solo vertical y de 0,3 studs como máximo. La sacudida de impactos y aterrizajes tiene un ajuste de intensidad con opción de apagarla (hoy `SHAKE_SCALE` en `Data/GameFeel`; el ajuste llega con Ajustes en la Fase 2). La sensación solo desplaza la cámara o la gira sobre su propia vista, nunca cambia hacia dónde apunta: la puntería, la dispersión y la validación del servidor no cambian.
- **Momentos en tercera persona.** La llegada, la destrucción, la killcam, el modo espectador, el hangar y el campo de tiro usan una cámara exterior. Ahí luce la build.
- **Fuera de combate.** En la base y el hangar se usa otra cámara (órbita libre alrededor del Armazón); este esquema solo se activa al desplegar.

## Armas, daño, habilidades y despliegue

Cada ranura aporta algo distinto al combate. La mano derecha lleva el Arma, el antebrazo izquierdo el Táctico, el torso el blindaje y el Núcleo, y las piernas el movimiento. Las estadísticas de cada parte las fija la [spec de Mechas y partes](mechas-y-partes.md).

### Familias de armas del MVP

| Familia | Registro | Munición | Papel |
| --- | --- | --- | --- |
| Ametralladora | Instantáneo | Calor: se sobrecalienta si no sueltas | Daño constante a media distancia |
| Minigun | Instantáneo, 0,7 s de giro antes de disparar | Cargador de 120, recarga 4,5 s | Fuego sostenido de cerca |
| Escopeta de doble cañón (antes Escopeta de placas) | Instantáneo, 10 perdigones | 2 tiros, recarga 2 s | Ráfaga brutal a corta distancia |
| Cañón de riel | Instantáneo, de carga; sin cargar, daño minúsculo. Presionar disparo rompe el Camuflaje | Cargador de menos de 5, recarga lenta (RAccess17, 22 de diciembre de 2026) | Precisión a larga distancia |
| Lanzacohetes | Proyectil en servidor | Cargador de 6 | Daño de área, castiga a quien no se mueve |

**Armas del MVP (consolidado):** la lista de piezas de [mechas-y-partes.md](mechas-y-partes.md) manda. Rifle de Asalto = instantáneo con cargador (daño constante a media distancia); la Escopeta Pesada pasó a ser la Escopeta de doble cañón del Ligero; Lanzacohetes = igual. La Ametralladora de calor y el Cañón de riel quedan para la Fase 2 o después, y con ellas llega el sistema de calor (un arma sobrecalentada se bloquea 2 s). En el MVP todas las armas usan cargador. Cada Arma es exclusiva de un chasis ([lista](mechas-y-partes.md#armas-por-chasis)).

### Daño

- **Escudo + Blindaje.** La Integridad del chasis se reparte en escudo (azul en el HUD) y casco o blindaje (naranja); la parte de escudo la fija el chasis (RAccess17, 23 de diciembre de 2026; antes era el 30 % en todos): Ligero 50 % (1500 y 1500), Medio 30 % (1200 y 2800), Pesado 18 % (1044 y 4756). El escudo absorbe primero y se regenera tras 4,5 s sin recibir daño; se llena entero en 1 s (`Data/Shield`; eran 5 y 4 s, RAccess17 lo pidió más rápido el 24 de diciembre de 2026). El blindaje no se regenera durante la partida en PvP; en PvE hay estaciones de reparación.
  - **Impactos en el escudo** (RAccess17, 24 de diciembre de 2026; `ShieldFxController`, `Logic/ShieldShell`). Cada golpe enciende los paneles de una cáscara alrededor del Armazón, solo donde le pegan. Su color dice lo que queda: azul entero, ámbar hacia el 40 % y rojo desde el 15 %; mientras baja, los paneles se tuercen y al final parpadean. Al romperse, se sueltan fragmentos pegados al Armazón que suben despacio y se disipan en el aire. Al recargarse, los anillos de la cáscara se encienden uno sobre otro y se quedan así hasta el 100 %, cuando toda destella y vuelve a ser invisible. El piloto está dentro de la suya, más ancha y tenue, y nunca se dibuja en el centro de la vista, donde va la mira (`MIDDLE_CLEAR`). Al romperse, los bordes de su pantalla dan un destello azul (`ShieldGlass`). Se probó dibujarla como un marco en la pantalla y no gustó: parecía parte del cristal y no algo que rodea al Armazón. La termita también la enciende. Con Camuflaje no se ve nada.
- **Punto débil.** Una sola Integridad, pero cada zona del Armazón multiplica el daño de forma distinta (ver Zonas de impacto). El núcleo trasero es el punto débil y premia el flanqueo.
- **Daño visible.** Al 50 % y 25 % de blindaje salen chispas y humo del Armazón, para que todos lean su estado sin barras.
- **Tiempo para destruir (TTK) objetivo en PvP.** Unos 8 s (entre 7 y 9) con el Arma disparando sin parar al torso frontal. Las peleas de mechas deben durar lo suficiente para que el dash y el posicionamiento cuenten.
- **Fuego amigo:** desactivado. En PvE, los del mismo escuadrón no se hacen daño entre sí con disparos, cohetes ni al caer encima, y tampoco ven marcador de impacto ni tinte (`Shared/Teams`; lo notó RAccess17 en el 2PT del hito 2, el 21 de diciembre de 2026). El cohete propio sí daña a quien lo dispara (su parte de autodaño). Fuera de una misión, como en `ArenaPrueba`, todos son enemigos.

### Zonas de impacto

Todo el daño va a una sola Integridad, pero la zona donde pega el tiro cambia cuánto quita. RAccess17 lo decidió el 14 de diciembre de 2026 para que el HUD muestre dónde te dieron. Los tres chasis tienen las mismas 6 zonas en la misma disposición; solo cambia el tamaño.

| Zona | Multiplicador | Tamaño relativo | Por qué |
| --- | --- | --- | --- |
| Cabina (frontal superior) | ×1,25 | Pequeña | Premia la puntería sin volverse un tiro a la cabeza que mata al instante |
| Torso frontal | ×1,0 | Grande | La referencia: el TTK se calcula con esta zona |
| Núcleo trasero | ×1,5 | Media | Premia el flanqueo |
| Brazo derecho (Arma) | ×0,8 | Media | Que tirar a las extremidades no compense |
| Brazo izquierdo (Táctico) | ×0,8 | Media | Ídem |
| Piernas | ×0,8 | Grande | Ídem |

Reglas:

- **Explosiones** (cohetes, mortero, microcohetes, Pulso) ignoran las zonas y aplican ×1,0. El HUD las marca en la zona más cercana al centro de la explosión.
- **El escudo** absorbe el daño ya multiplicado.
- **El servidor decide la zona.** Repite el rayo contra las hitboxes rebobinadas; la zona que envía el cliente solo sirve para mostrar el aviso de acierto al instante.
- **Feedback.** Al tirador le llega un marcador distinto en la cabina y en el núcleo. A la víctima le llega la zona golpeada, para que la silueta del HUD parpadee ahí mientras se vacía la Integridad.
- **Ajustes y armas** nunca modifican los multiplicadores de zona.

### Habilidades

- **Táctico (antebrazo izquierdo).** Habilidad activa con recarga de 7 a 12 s. Ninguna habilidad pasa de 12 s (RAccess17, 24 de diciembre de 2026). El chasis decide cuáles puedes equipar.
- **Hombro (artillería).** Segunda habilidad activa con recarga de 10 a 12 s: salva de misiles, mortero o humo. También la filtra el chasis. Los misiles y el mortero son proyectiles simulados en el servidor.
- **Núcleo (Fase 3).** Una barra que se llena al hacer y recibir daño. Al llenarse, activa una habilidad fuerte durante 8 a 10 s. Se elige entre los Núcleos de tu chasis. Toma el principio de Titanfall con nombre y efectos propios.
- **Torso.** Sin pasivos: los reemplaza la ranura Sistema, que no ocupa botón.
- **Camuflaje (Táctico del Ligero).** Mientras está activo, la asistencia de apuntado ignora al objetivo y el modelo se ve como una distorsión, no invisible del todo. Los impactos se validan igual. Hay un límite: un tramposo puede ver su posición real, porque el cliente la recibe para dibujar la distorsión. Por eso dura poco (unos 4 s) y se rompe al disparar. Su sonido y sus pasos solo se oyen hasta los 60 studs (RAccess17, 22 de diciembre de 2026); sin Camuflaje, los pasos se oyen hasta 260.

### Cuerpo a cuerpo

Pedido por RAccess17 el 23 de diciembre de 2026. Todo Armazón golpea con el puño izquierdo, sin ocupar ranura ni CR. Es un golpe con todo su peso: se anuncia, se puede responder y deja expuesto a quien lo lanza. Números de partida en `Data/Melee`:

| Chasis | Daño | Preparación | Golpe | Recuperación | Un golpe cada | Avance propio | Empuje al rival |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Ligero | 480 | 0,34 s | 0,13 s | 0,48 s | 0,95 s | 20 studs | 18 studs |
| Medio | 620 | 0,42 s | 0,14 s | 0,54 s | 1,10 s | 18 studs | 24 studs |
| Pesado | 820 | 0,56 s | 0,17 s | 0,69 s | 1,42 s | 16 studs | 32 studs |

- **Más lento desde el 24 de diciembre de 2026** (RAccess17): preparación, recuperación y espera entre golpes eran de 0,26, 0,40 y 0,79 s en el Ligero; 0,36, 0,50 y 1,00 s en el Medio; 0,50, 0,65 y 1,32 s en el Pesado. El Ligero no dejaba responder cuando se te ponía encima.
- **Sin recarga ni medidor.** Se puede encadenar, pero la espera entre golpes es la propia animación. Pulsar durante un golpe no guarda otro.
- **Manda sobre los demás controles.** Al empezar suelta el Escudo de Energía, corta la carga del Hombro y quita el zoom. Hasta que acaba no se puede disparar, correr, saltar, hacer dash ni usar habilidades. Solo la estabilización tras un dash en carrera lo impide. Un dash pulsado en los últimos 0,3 s no se pierde: sale al acabar el golpe.
- **Pausa la recarga del Arma** (RAccess17, 24 de diciembre de 2026): sigue donde iba al acabar el golpe. Antes los golpes rellenaban la recarga de la escopeta y el Ligero no dejaba respiro de cerca.
- **Compromete.** En la preparación camina al 70 % y gira a 110°/s como máximo; después, al 30 % y a 40°/s.
- **El puño golpea mientras está fuera** (unos 0,25 a 0,4 s), no en un solo instante: todo lo que encuentra en 25 studs al frente y 10 a cada lado, sin pared de por medio, y cada cosa una sola vez por golpe. En la preparación no hace daño.
- **Enganche suave.** Al empezar elige lo más cercano a la mira, a 48 studs y 32° como máximo y a la vista, y lleva la mirada hacia donde estará. Funciona con cualquier control. Un dash o el Camuflaje lo rompen, y nunca sigue a nadie a través de una pared.
- **Se puede responder.** El puño no alcanza a quien está en pleno dash. El Repulsor, u otro golpe que llegue antes, lo cortan: no hace daño y paga la recuperación entera.
- También golpea drones y torretas. A los drones los aparta.
- El Escudo de Energía para el golpe: absorbe el daño y deja el empuje en la mitad.
- Golpear rompe el Camuflaje.
- Los bots y el mecha hostil también lo usan (RAccess17, 24 de diciembre de 2026), sin enganche: golpean hacia donde miran. Cada cuánto, en [PvE y PvP](pve-pvp.md).

**Registro de impactos** (`MeleeService`, `MeleeController`). Reglas tomadas de cómo lo resuelven otros juegos de acción en línea:

- El enganche solo mueve la mirada, que viaja con los controles. Así el avance del cliente y el del servidor van al mismo sitio y nadie "atraviesa" al rival.
- Juzgan dos ojos: el servidor, en cada paso, con las posiciones actuales, y el atacante, que informa de lo que tocó en su pantalla. El servidor solo acepta el informe si el objetivo estuvo ahí en los últimos 250 ms, al alcance y a la vista.
- La esquiva manda: si el rival ya estaba en dash en el servidor, el informe se descarta, aunque el atacante aún no lo viera.
- Las chispas y el sonido propios salen al instante, sin esperar al servidor. Con mucho ping pueden verse en un golpe que el rival esquivó.
- Medido en Studio con una diana Ligera que camina de lado: 12 de 12 golpes sin latencia y 13 de 14 con 160 ms. Con un dash a los 0,28 s, 0 de 12 y 1 de 14.

### Despliegue y destrucción

- **Llegada.** El Armazón cae desde el cielo con una estela y aterriza con un impacto. Caer encima de otro Armazón lo destruye al instante; a los de alrededor no les hace nada (decidido por RAccess17 el 21 de diciembre de 2026). Es el momento épico del despliegue y también el respawn en PvP.
- **Destrucción.** Al llegar a 0 de blindaje el Armazón explota al instante en pedazos, sin daño de área (decidido por RAccess17 el 21 de diciembre de 2026; antes se apagaba y chisporroteaba 1,5 s). En PvP se reaparece con otra llegada a los 6 s; en PvE la misión puede permitir un número fijo de reapariciones.
  - **Versión de la Fase 0** (decidida por RAccess17 el 15 de diciembre de 2026). Números en `Data/Destruction`; el servidor la ejecuta en `CombatService`, y `DeployService` decide la reaparición (antes todo vivía en `FrameService`, que pasó a llamarse `DeployService` en la Fase 1).
    - Desde ese momento el Armazón ya no responde al input; el servidor lo deja quieto, sin colisión y sin recibir disparos, para que no quede un muro invisible.
    - Explosión: solo se ve, no hace daño. RAccess17 lo decidió el 21 de diciembre de 2026: no se castiga a nadie por estar cerca de un enemigo cuando lo abaten. Antes quitaba 400 en un radio de 10 studs.
    - Reaparición a los 6 s con una nueva caída en la zona de despliegue, con la Integridad llena y la misma build.
    - El botón Reset de Roblox autodestruye el Armazón por la misma vía. Antes solo vaciaba la salud del Humanoid y el Armazón seguía andando y disparando.
    - Aviso de derribo (decidido por RAccess17 el 17 de diciembre de 2026). El servidor envía `FrameDestroyed { Victim, By }` a todos.
      - El que muere: la cámara sale de la cabina y se aleja en 0,6 s a 44 studs detrás y 18 arriba del Armazón, mirándolo hasta que reaparece. El ratón la gira alrededor y se detiene antes de las paredes. El HUD se oculta salvo las líneas de sistema: "ALERTA · ARMAZÓN DESTRUIDO POR <nombre>" (o "ARMAZÓN DESTRUIDO" si fue autodestrucción o caída) y "SYS · REDESPLIEGUE EN <s>".
      - El que mata: un marcador de derribo en la retícula (cuatro marcas largas en diagonal, en `alarma`, 0,6 s) y "SYS · OBJETIVO DESTRUIDO: <nombre>".
      - Las líneas de sistema van bajo la retícula, máximo 3, y se desvanecen a los 4 s (`Data/GameFeel`).
    - Cómo se ve desde fuera (pedido por RAccess17 el 17 de diciembre de 2026: el Armazón seguía de pie e intacto hasta reaparecer). Primero fue "colapso + chatarra"; tras su 2PT del 21 de diciembre eligió que explote al instante en pedazos. Lo dibuja cada cliente; números en `Data/Destruction`.
      - Explosión en dos tiempos: el destello del tamaño de un cohete y, 0,12 s después, otro 1,7 veces más ancho que lanza 8 bloques de escombro.
      - El Armazón se oculta y lo reemplazan sus pedazos, copias de sus propias piezas: cada brazo, el arma, el hombro, el chasis y las piernas partidas en caderas y rodillas (cada muslo, cada espinilla con su pie, la pelvis). Salen disparados hacia arriba y hacia fuera a 40-65 studs/s (el chasis, más pesado, al 55 %), giran, rebotan dos veces contra el suelo por su punto más bajo y quedan tirados (ajustado tras el 2PT de RAccess17 del 21 de diciembre: el torso quedaba flotando, las piernas seguían unidas por la entrepierna y los pedazos solo caían).
      - Chatarra hasta reaparecer: los pedazos están oscurecidos, sin Neon, y del chasis sube humo en bloques opacos que se encogen. Al redesplegar se borran.
      - Derribado, el Armazón conserva su orientación: antes giraba siguiendo la cámara de destrucción de la víctima.
  - **Llegada, hito 1 de la Fase 1** (21 de diciembre de 2026; números en `Data/Deploy`):
    - **Caída.** El Armazón aparece 240 studs sobre su punto de aterrizaje y cae recto a 150 studs/s (unos 1,6 s). Es el estado `Arriving` del `Root`, dentro de la simulación, así que la caída se predice como cualquier otro movimiento.
    - **Sin control mientras cae.** No responde a moverse, disparar, dash ni salto, pero el piloto puede mirar alrededor.
    - **Aterrizaje.** Al tocar el suelo se frena de golpe y el servidor aplica el impacto:
      - Todo Armazón cuyo `Root` esté a 12 studs o menos del punto de aterrizaje (medido en horizontal) y a menos de 30 de altura queda destruido al instante. El derribo cuenta para el que aterrizó (`Logic/Landing`).
      - Nada más recibe daño: no hay golpe de área alrededor (RAccess17, 21 de diciembre de 2026). Tampoco daña al que aterriza.
    - **Cómo se ve.** Cada cliente dibuja una estela naranja mientras cae, un anillo de 10 bloques de polvo opacos que se abren y se encogen en 1,2 s, y una sacudida de cámara para el piloto y para quien esté a menos de 90 studs.
    - **Dónde aterriza.** Hasta que exista la arena del Relé, en `ArenaPrueba`: en el `SpawnLocation` más lejano de los demás Armazones. Esos puntos solo marcan aterrizajes, y Roblox nunca pone ahí un avatar.
- **Sin piloto a pie.** No hay eyección; el Operador nunca sale del Armazón en combate.

### Ajustes sidegrade: rangos seguros en PvP

Los Ajustes (Fase 2) cuentan en PvP, así que cada uno debe ser un intercambio: una estadística sube y otra baja. Estos son los límites por Ajuste, pensados para que el TTK de la arena siga entre 7 y 9 s con un Arma.

| Estadística | Rango máximo | Se compensa con | Nota |
| --- | --- | --- | --- |
| Alcance (inicio de la caída de daño) | ±15 % | Dispersión, cadencia o seguimiento del Arma | Nunca cambia el alcance máximo validado por el servidor |
| Cadencia | ±10 % | Daño por tiro o calor por tiro | Toca el DPS directo: es la más peligrosa |
| Cargador o capacidad de calor | ±25 % | Tiempo de recarga o ventilado | Cambia el ritmo, no el DPS en ráfaga |
| Recarga o ventilado | ±20 % | Cargador o capacidad de calor |  |
| Dispersión | ±20 % | Alcance o cadencia |  |
| Velocidad de proyectil | ±20 % | Radio de explosión | Solo armas de proyectil |
| Seguimiento del Arma | ±15 % (base 540°/s) | Alcance o dispersión | La cámara gira libre; el Arma sigue a la mira a esta velocidad y un círculo pequeño marca dónde apunta de verdad. Desventaja limpia para armas de largo alcance |
| Recarga del Táctico | ±15 % | Duración o fuerza del Táctico |  |
| Proyectiles del Hombro | ±1 proyectil, como máximo un 20 % del total | Recarga del Hombro (+15 % a +20 %) o daño por proyectil | El daño total por salva no sube más del 5 % |
| Recarga del Hombro | ±20 % | Proyectiles o radio |  |
| Velocidad de movimiento | ±8 % | Recarga del dash o Integridad | Las cargas de dash nunca cambian con Ajustes (sí con el Sistema Motor Turbo) |

Reglas que el balance comprueba automáticamente:

- El DPS sostenido de un Arma con todos sus Ajustes no varía más de ±5 % respecto a la base.
- El daño por tiro de las armas instantáneas no cambia más de ±10 %, porque altera cuántos tiros hacen falta para destruir.
- Máximo 1 Ajuste por parte (4 por build), como fija la spec de Mechas y partes.
- El servidor valida con los valores ya ajustados (cadencia, alcance, cargador). Los Ajustes viven en datos del servidor, nunca en el cliente.

## Red y registro de impactos

El servidor es la única fuente de verdad del daño; el cliente solo pide y dibuja. Lo que sigue asume C3 = B y C4 = A + C, y se confirma con el thread de Arquitectura técnica.

### Movimiento con Server Authority

- Workspace con AuthorityMode = Server, simulación fija, StreamingEnabled y el Input Action System en los PlayerScripts.
- La lógica de movimiento (velocidad, dash, propulsor) vive en un ModuleScript compartido, ligado con RunService:BindToSimulation(), que corre igual en cliente y servidor.
- Las entradas que afectan a la simulación llegan por InputActions, nunca por UserInputService.InputBegan.
- Cargas de dash, estado de carrera y estabilización van en atributos del Armazón para que se predigan y corrijan solos. Están todos en `Data/FrameState`, con nombres de dos letras. El motor admite como máximo 64 atributos y 1024 bytes entre todos: si se pasa, la escritura da error, el paso de simulación se corta y el Armazón queda clavado o con rubberbanding (ocurrió el 24 de diciembre de 2026 al añadir el golpe). `tests/FrameState.spec.luau` calcula el peor caso, 882 bytes hoy, y falla por encima de 940.
- Prueba de la Fase 0: dos clientes con 150 ms de ping simulado haciendo dash a la vez sin tirones visibles. Si falla, se pasa a C3 = A.

### Armas instantáneas (cliente reporta, servidor valida)

1. El cliente dispara: dibuja el trazo, el fogonazo y el sonido al instante, sin esperar al servidor.
2. El cliente envía al servidor: arma, origen, dirección, objetivo alcanzado, hitbox y el momento del disparo.
3. El servidor rebobina las posiciones de los Armazones a ese momento con un historial de 1 s (una muestra por frame de simulación). El rebobinado máximo es de 250 ms; con más ping, el jugador apunta adelantado.
4. El servidor comprueba cadencia, calor o munición, distancia máxima, que el origen esté cerca del Armazón del tirador, y línea de visión con un rayo propio. Ese rayo sale de su propio ojo de cabina, no del origen que reporta el cliente. El ojo (`FrameSimulation.eye`) nunca entra en una pared: el punto `Vista` está delante del cuerpo sólido del Armazón, así que, pegado a un muro, el ojo se detiene 1 stud antes (`CockpitCamera.EYE_CLEARANCE`). La cámara de cabina y el disparo salen de ese mismo ojo. Corregido el 17 de diciembre de 2026, después de que RAccess17 viera y disparara a través de un pilar en la prueba de 2 jugadores.
5. Si todo cuadra aplica el daño y avisa a todos; el tirador ve el marcador de acierto con la confirmación del servidor, no antes.
6. Si algo no cuadra, el disparo se descarta en silencio y se suma a un contador de sospecha por jugador.

### Proyectiles (servidor simula)

- El servidor crea y mueve cada cohete; el cliente que dispara muestra uno visual al instante y lo sustituye por el del servidor cuando llega.
- La explosión y su daño los decide solo el servidor.
- **Arma baja para la cámara** (easter egg pedido por RAccess17 el 24 de diciembre de 2026, para grabar machinimas, como referencia a Halo): con el cargador lleno, mantener Recargar 2 s (R, o X en el mando) baja el arma y quita la mira; repetirlo la sube. También la sube disparar, hacer dash, golpear o usar una habilidad, y entonces tarda los 0,3 s de siempre en poder disparar. Todos lo ven y las cajas de impacto lo siguen. No se anuncia en el juego. En táctil no hay botón de Recargar, así que no está (`WeaponPoses.EASE_HOLD`, `Weapon.ease`).
- **Dispersión al disparar** (RAccess17, 24 de diciembre de 2026): cada tiro abre el cono de los siguientes y una pausa lo cierra, así que disparar en ráfagas recupera la puntería. El primer tiro sale siempre con la dispersión base. La mira muestra el cono real, y ni la cámara ni el arma se mueven más por ello. Va en la simulación (`Weapon.step`, atributo `Bloom`) y el servidor valida con el mismo cono. Valores iniciales, en `Data/Weapons`:

  | Arma | Base | Por tiro | Máximo | Se cierra |
  | --- | --- | --- | --- | --- |
  | Rifle | 0,6° | +0,1° | 1,8° | 5°/s |
  | Minigun | 1,4° | +0,04° | 2,5° | 3°/s |
  | Lanzacohetes | 0° | +0,9° | 1,8° | 1,5°/s |
  | Escopeta | 5° | +1,5° | 6,5° | 3°/s |

- **Lanzacohetes (decidido por RAccess17 el 15 de diciembre de 2026):**
  - **Números:** 750 de daño en el centro, 1,2 cohetes/s, cargador de 6, recarga de 3 s, cohete a 180 studs/s y 400 studs de vuelo.
  - **TTK por debajo del Rifle:** un proyectil exige anticipar, así que debe matar antes que un arma instantánea cuando acierta. Con impactos directos, 6 cohetes (un cargador) destruyen un Medio en 4,2 s; con explosiones cercanas vuelve a unos 8 s.
  - **Explosión:** radio de 12 studs; el daño baja de forma lineal del 100 % en el centro al 30 % en el borde.
    - Cuenta la distancia al punto visible más cercano de las hitboxes de cada Armazón, y el HUD marca esa zona. De cada caja se prueban dos puntos: el más cercano y su centro.
    - Una pared bloquea el daño solo si tapa todo el Armazón. Probar un solo punto fallaba con un Armazón pegado a la pared donde explota el cohete: ese punto queda dentro del muro, y el muro lo tapaba a sí mismo.
  - **Autodaño reducido:** tu propia explosión te quita el 25 %.
  - **Espoleta** (RAccess17, 24 de diciembre de 2026): el cohete se arma en vuelo. Hasta los 20 studs hace el 35 % de su daño y desde los 60, todo (`rocket.arm`). A quemarropa destruía a un Ligero en 2,5 s, menos que cualquier arma de corto alcance, justo cuando el Ligero tiene que acercarse. Ahora a 30 studs tarda unos 8 s, con una recarga de por medio; de lejos nada cambia. Uno devuelto por un Repulsor ya está armado.
  - **Reducción del dash:** como en los disparos instantáneos, el dash reciente reduce el daño a la mitad.
- **Hombros:** `RocketService` vuela también los Microcohetes y el Pulso. `AbilityService` decide empujes, desvíos, salvas y fijación; la pulsación, la carga y la recarga van en la simulación (`Logic/Ability`).
- **Implementado** (`RocketService`, `RocketController`, `Logic/Blast`):
  - El cohete sale del punto de cabina por la línea de la mira. No crea Instances en el servidor: el servidor solo mueve números y lanza rayos contra el mundo y las hitboxes actuales.
  - El cliente lo dibuja desde la `Boca` del arma y en 0,12 s lo lleva a la línea real.
  - El cliente dibuja la explosión al instante donde su cohete toca algo. Es solo visual: el daño y el marcador esperan al servidor (`Hit`), y si el servidor la decide en otro sitio, se dibuja allí. Sin esto, en Studio la explosión llegaba 0,4 s tarde.
  - Para probar armas antes del Hangar: `/arma lanzacohetes`, `/arma rifle`, `/arma pulso` o `/arma micro`, solo en Studio o lugares de prueba. Reconstruye el Armazón sin tocar el perfil.

### Hitboxes

- Cada Armazón tiene 6 zonas de impacto (cabina, torso frontal, núcleo trasero, brazo derecho, brazo izquierdo, piernas) hechas con cajas invisibles y simples, separadas del modelo decorativo de Parts. Cada brazo usa dos cajas: `ArmR_Superior` para hombro y brazo superior, alineada con el torso, y `ArmR_Inferior` para antebrazo y mano, orientada a lo largo del antebrazo, porque al sostener el arma a dos manos forma una L y una sola caja taparía la cabina (decidido por RAccess17 el 2026-12-14). Una tercera caja, `ArmR_Hombro`, cubre la unión entre el torso y el brazo y la hombrera, y cuenta como brazo (decidido por RAccess17 el 2026-12-17: en un 2PT las balas pasaban por esa unión). Las piernas usan tres cajas ajustadas a sus columnas, `Legs_I`, `Legs_D` y `Legs_Pelvis`: una sola caja ancha sobresalía delante de las caderas, donde va el antebrazo del arma, y según el ángulo un tiro al antebrazo marcaba piernas o uno al muslo marcaba brazo (2PT del 2026-12-17). Las demás zonas usan una caja cada una. El kitbash nunca se usa para detectar impactos: sería injusto y caro.
- Las cajas de los brazos siguen la pose del arma (decidido por RAccess17 el 2026-12-14): `_Hombro` va con la cintura escapular (`Clavicle`), `_Superior` con el hueso `UpperArm` y `_Inferior` con el `Forearm` (`HitZones.ARM_BONE`). Así, un brazo levantado en la pose de disparo recibe daño de brazo y no de cabina. La pose solo depende del contador de disparos del Armazón (`src/shared/Logic/WeaponPose.luau`). El servidor la guarda en el historial del rebobinado y coloca las cajas con el mismo IK que dibuja el cliente (`src/shared/Simulation/ArmPose.luau`). En cada cliente, las cajas van soldadas a los huesos que se dibujan.
- La hitbox la define el chasis: mismo chasis, misma hitbox, sin importar brazos, piernas ni cosméticos. El Pesado es más grande y fácil de acertar a cambio de más Integridad.

### Remotes

- Un RemoteEvent por intención (disparar, habilidad), con validación de tipos y límite de frecuencia en el servidor.
- Efectos puramente visuales de otros jugadores pueden ir por UnreliableRemoteEvent.

## Controles en PC, mando y táctil

Todo control se define una vez como InputAction dentro de un InputContext de combate, con un binding para cada dispositivo. Así la misma acción funciona en los tres y el HUD muestra la tecla correcta con InputActionLabel.

| Acción | Tipo | PC | Mando | Táctil |
| --- | --- | --- | --- | --- |
| Moverse | Direction2D | WASD | Stick izquierdo | Joystick virtual izquierdo |
| Cámara | Direction2D | Ratón | Stick derecho | Arrastrar en la mitad derecha |
| Correr | Bool | Shift (mantener) | L3 (alternar; se corta al soltar el stick) | Joystick por encima del 90 %, con anillo visible |
| Disparo (Arma) | Bool | Clic izquierdo | RT / R2 | Botón de disparo (también gira la cámara) |
| Táctico | Bool | Q (pulsar o mantener, según el Táctico) | LT / L2 | Botón de Táctico |
| Hombro | Bool | F | LB / L1 | Botón de Hombro |
| Golpe | Bool | C | B / Círculo | Botón GOLPE |
| Dash | Bool | E | RB / R1 | Botón de dash |
| Salto | Bool | Espacio | A / Cruz | Botón de salto |
| Núcleo (Fase 3) | Bool | V | Y / Triángulo | Pulsación larga en el botón de Hombro, que brilla cuando está listo |
| Zoom | Bool | Clic derecho (mantener) | R3 (alternar) | Botón pequeño (alternar) |
| Recargar / ventilar | Bool | R | X / Cuadrado | Automático |
| Marcar enemigo | Bool | G | Cruceta arriba | Sin control en el MVP |
| Marcador | Bool | Tab | Botón Vista / Share | Icono en el HUD |

El dash va en E y no en Ctrl porque el dash en carrera exige mantener Shift: Shift y Ctrl usan el mismo meñique. El zoom va en el clic derecho, como en los shooters, porque disparar con la rueda presionada era incómodo; por eso el Táctico pasó a Q, el Hombro a F y el Núcleo a V (decidido por RAccess17 el 14 de diciembre de 2026). Todas las teclas se podrán reasignar en la Fase 2.

Notas por plataforma:

- **Mando.** El dash va en RB y no en B para no soltar el stick derecho mientras apuntas. Curva de respuesta del stick con zona muerta del 12 % y aceleración suave al llegar al borde. Sensibilidad horizontal y vertical separadas.
- **Consola.** La UI de combate se lee a 3 m de una TV: textos de al menos 24 px a 1080p y ningún aviso que mencione teclas. El MVP solo se prueba en PC y móvil, pero los bindings de mando existen desde la Fase 0 porque cuestan poco.
- **Táctil.** 7 botones fijos en pantalla (disparo, Táctico, Hombro, dash, salto, zoom y golpe), con recarga automática. El Núcleo (Fase 3) no tiene botón propio: cuando está cargado, el botón de Hombro brilla y una pulsación larga de 0,4 s lo activa. Correr se activa con el joystick por encima del 90 % de su recorrido, con un anillo visible en el borde, para que el Arma no baje por accidente. Los botones de disparo están donde reposa el pulgar derecho; al mantener y arrastrar, apuntan. Recarga automática al vaciar el cargador. En la Fase 2 se añade un editor para mover y escalar botones.
  - **Fase 0.** Botones cuadrados con etiqueta: los iconos propios llegan con el set de iconos. El mínimo de 48 px reales se cumple haciendo crecer toda la disposición en pantallas pequeñas, para que nada se solape.
  - **Cómo se conectan.** Cada botón se liga a su acción con un `InputBinding` cuyo `UIButton` es el botón. El joystick mueve y hace correr con bindings `Scriptable` y `Fire()`. Esos bindings solo existen en el cliente, pero el estado de la acción llega al servidor como cualquier otro input (probado en Studio). Los números están en `Data/InputTuning`.
- **Reasignar teclas.** El Input Action System expone los bindings como instancias, así que un menú puede cambiar su KeyCode; está previsto para la Fase 2 en PC y mando. La documentación no detalla una API específica de reasignación, así que hay que verificarlo en la Fase 0.
- **Contextos.** Un contexto de combate (prioridad normal) y uno de menús con Sink activado que lo anula mientras un menú está abierto. Fuera del Armazón, el contexto de la base a pie es otro distinto (ahí Tab abre el menú global).
  - **Implementación** (`Controllers/InputController`). `Combat` (prioridad 2000) lo crea el servidor bajo cada Player. El cliente crea tres contextos más:
    - `CombatClient` (2100): L3 alterna la carrera, y soltar el stick la corta.
    - `Menu` (3000, Sink, apagado hasta que se abra un menú): hunde todas las teclas de combate.
    - `Base` (1500, apagado dentro del Armazón): Tab o View abre el menú global.
  - **Límite encontrado en Studio.** Sink solo frena las pulsaciones nuevas: una tecla que ya estaba pulsada al abrir el menú sigue moviendo el Armazón hasta soltarla. Apagar el contexto de combate en el cliente tampoco sirve, porque el servidor conserva el último estado. Cuando haya menús dentro del combate (Fase 1), la simulación tendrá que ignorar el input con una marca del servidor, igual que ya hace con el Armazón destruido.

## Asistencia de apuntado y sensación del combate

### Asistencia de apuntado

Se usa el AimAssistController oficial de Roblox, activo solo con mando y táctil. Los objetivos llevan la etiqueta de CollectionService `AimTarget` en sus hitboxes, nunca en el modelo decorativo.

| Método | PvE | PvP | Qué hace |
| --- | --- | --- | --- |
| Fricción | 0,6 | 0,35 | Frena la cámara al pasar sobre un enemigo |
| Seguimiento | 0,5 | 0,2 | Acompaña a un objetivo que se mueve |
| Centrado | 0,2 | 0 | Atrae la mira al centro del objetivo; nada en PvP |

Alcance 300 studs, campo de visión de 20°, apagada a menos de 15 studs para no pegar la cámara en peleas cuerpo a cuerpo. Los valores son el punto de partida y se afinan en el campo de tiro del hangar.

### Sensación (game feel)

Esto separa un combate que se siente caro de uno genérico. Cada punto es una tarea concreta de la Fase 0:

- [x] Pasos en la cámara: balanceo vertical de hasta 0,3 studs con un tope en cada pisada, una sacudida por paso que crece con el chasis (Ligero, Medio, Pesado) y un largo de paso por tipo de pierna. Al aterrizar, la cámara se hunde según la caída (1,2 studs en un salto de un Medio, hasta 2,25 desde alto), toca fondo en 0,1 s, rebota un poco y se asienta en 0,6 s, con una sacudida. Los brazos y el Arma del viewmodel llegan tarde: bajan casi la mitad más que la cámara, con la boca hasta 4° abajo, tocan fondo a los 0,16 s y se asientan en 0,75 s, como un peso que sigue cayendo cuando el cuerpo ya paró (pedido por RAccess17 el 17 de diciembre de 2026; medido en Studio: cámara 1,2 studs a los 0,1 s, arma 1,17 más a los 0,15 s). Al despegar en un salto pasa lo contrario: brazos y Arma suben con el empuje de las piernas, 0,7 studs y la boca hasta 3° arriba, llegan arriba a los 0,12 s y se asientan en 0,55 s (medido en Studio: la boca sube 1,5 studs en pantalla), para que desde la cabina se lea el salto igual que la caída. El dash y el salto no son pasos: los pasos se pausan y su balanceo se desvanece hasta volver a caminar. Al correr, desde la cabina los brazos y el Arma se balancean hacia el lado de cada paso (se desplazan, giran y se inclinan alrededor de los ojos; la boca recorre un 4 % del ancho de la pantalla), y el vaivén se desvanece al dejar de correr o al hacer un dash. Al caminar se balancean igual al 45 % (pedido por RAccess17 el 21 de diciembre de 2026: caminando el arma se quedaba quieta). Al acelerar, brazos y Arma se quedan un poco atrás hacia los ojos, y al frenar se van hacia delante (hasta 0,5 studs, sin girar: la puntería no cambia)
- [x] Pies que pisan el terreno. Cada pie se queda apoyado donde cayó hasta que se atrasa demasiado de su cadera y entonces da un paso hacia adelante; nunca hay dos pies en el aire a la vez (`Logic/Gait`, `LegsController`). En vez de IKControl se usa un solver propio de dos huesos, como el de los brazos (`Logic/LegIK`): RAccess17 lo decidió el 15 de diciembre de 2026, porque IKControl necesita un Animator, y el Animator devolvía los brazos a la pose de descanso en cada fotograma, y porque así los límites mecánicos son exactos. Los límites: la rodilla es una bisagra que solo dobla hacia adelante y para a 130°, la cadera no gira la pierna sobre sí misma, el pie no pasa del 97 % del largo de la pierna, el tobillo mantiene el pie plano hasta 35° y los tobillos nunca se acercan a menos de 2,6 studs del centro, así que las piernas no se cruzan. Durante el dash ningún pie se levanta: los pies se arrastran al borde de su alcance. El pie se despega sin velocidad vertical, sube poco (1,4 studs en Bípedas, lo más alto al 35 % del paso) y baja cada vez más rápido para plantarse con peso; un arco de seno lo hacía brincar, como si el Armazón caminara alegre. Un paso más corto que 0,35 s (los de recuperación tras un dash) levanta el pie en proporción, y ningún paso dura menos de 0,25 s. Caminando, un pie que sigue por delante de su cadera no vuelve a despegar: en las curvas el pie delantero se salía de su alcance hacia el lado y daba un pisotón en el sitio mientras la otra pierna se arrastraba, que se veía como un saltito.
- [x] Peso del cuerpo al caminar (`Logic/BodySway`). La cadera camina 0,25 studs más baja que de pie; cada pisada la hunde de golpe (unos 0,15 studs) y se recupera despacio, sin pasarse nunca de su altura: si subía a mitad del paso o rebotaba, el Armazón parecía dar saltitos. El vaivén sobre el suelo sigue el péndulo invertido lineal (LIPM) que usan los robots humanoides para su centro de masa, en su órbita periódica calculada en forma cerrada (integrado, el péndulo se cae si los pies no se colocan para atraparlo): en cada paso la cadera sale sobre el pie que la carga, se frena encima y vuelve rápido al centro en la siguiente pisada, y adelante y atrás va más lenta sobre el pie y más rápida entre pies. Pies más abiertos o pasos más lentos dan más vaivén; se dibuja el 35 % (`swayShare`), unos 0,4 studs de lado en un Bípedo. RAccess17 lo eligió el 15 de diciembre de 2026 para que la cadera se mueva de verdad con los pies. El lado de la pierna en el aire baja 2,5°; si subía, la cadera parecía tirar de la pierna hacia arriba, como un brinco. Además gira hasta 8° con las piernas, con la cadera del pie adelantado hacia adelante, sin resorte, para que se mueva a la vez que los pies. El torso no hereda ese giro y se inclina al revés que la cadera, como los hombros al caminar. La altura del torso sigue a la cadera igual, sin rebote; su inclinación y su giro llegan tarde y se pasan un poco, que se lee como inercia. Se inclina hasta 4° hacia adelante al acelerar y hacia atrás al frenar, y se retrasa hasta 6° en los giros. Los resortes se integran en subpasos cortos, estables a cualquier fps: a 30 fps o menos (un móvil, o una ventana de Studio en segundo plano) el resorte de la cadera crecía un poco en cada cuadro hasta mandar las piernas lejísimos. La cadera es un hueso `Pelvis` del rig de piernas que lleva las caderas y la pelvis; el torso va en la `Waist`, sobre la inclinación de puntería. Solo en los Armazones de los demás: la cabina propia ya tiene su vaivén de cámara. Como el balanceo mueve en cada pantalla las cajas del chasis y los brazos, el servidor reproduce la inclinación al acelerar y el retraso en los giros con los mismos resortes (`BodySway.inertia`, desde su propio historial de la Root) e inclina con ellos sus cajas; el resto del balanceo (péndulo, roll y giro de carrera) lo cubre agrandando sus cajas 1,5 studs al revisar los disparos reportados (`GameFeel.BODY_HIT_MARGIN`). RAccess17 eligió esta opción el 16 de diciembre de 2026, para que un disparo al borde de una caja que se balancea no se pierda sin agrandar las cajas de más: medido en Studio, la mayor diferencia entre una esquina dibujada y la del servidor es de 1,44 studs caminando y 1,36 corriendo (2,04 y 2,72 sin la inclinación del servidor). Solo se dibuja en cada cliente: la caja de Piernas no se mueve con los pasos, así que el daño no depende de dónde se dibuje el pie. Para que el paso de 12 studs quepa, RAccess17 decidió el 15 de diciembre de 2026 alargar las piernas Bípedas: miden 15,6 studs, con la rodilla más doblada en reposo, y la caja de Piernas se alargó 3,2 studs hacia adelante para cubrir las rodillas.
- [x] Pose de carrera (`Logic/RunPose`), pedida por RAccess17 el 15 de diciembre de 2026: al correr, el Armazón entra en 0,35 s en una carrera de soldado sin perder el peso. El torso se inclina 12° hacia adelante sobre la cadera y todo el cuerpo baja 1,4 studs, así que las piernas alcanzan más lejos y los pasos crecen de 12 a 15 studs en Bípedas (11 en Digitígradas, 17 en Reforzadas) con casi el mismo ritmo, unos 2 pasos por segundo: corre más largo, no más agitado, y siempre con un pie en el suelo. En cada paso el torso y el Arma giran hasta 4° contra la cadera, con el hombro de la pierna atrasada hacia adelante. El Arma va cruzada al pecho, con la boca arriba a la izquierda (pose `Run` de `WeaponPoses`, elegida por RAccess17 el 16 de diciembre de 2026): baja a la cadera, los brazos chocaban con los muslos en cada paso. La inclinación y el descenso salen solo del atributo `Running`, con una mezcla a ritmo constante igual en cualquier máquina: el servidor la guarda en el historial de rebobinado e inclina con ella las cajas del chasis y los brazos (decidido por RAccess17 el 15 de diciembre de 2026), y cada pantalla dibuja lo mismo. El giro de lado a lado solo se dibuja.
- [ ] Sonido grave en cada pisada: espera los audios propios de RAccess17.
- [x] Aire, aterrizaje y fin del dash (`Logic/AirPose`), pedido por RAccess17 el 16 de diciembre de 2026: en el aire los pies pasan en 0,15 s de donde pisaban a un recogido, subidos mientras el Armazón sube y estirándose hacia el suelo al caer. Al aterrizar la cadera baja según la velocidad de caída, con los pies plantados, así que las rodillas se doblan, y un resorte la devuelve pasándose un poco. RAccess17 pidió el 17 de diciembre de 2026 que se note mucho más desde fuera: en un salto de un Medio la cadera baja 2,5 studs (medido en Studio; antes 0,8) y se levanta en unos 0,45 s, con los pies plantados. Al terminar un dash se asienta igual, menos y según la velocidad que llevaba, así que un dash en carrera se hunde más (0,5 studs medido). El torso sigue el 80 % de ese descenso, y el servidor baja sus cajas del chasis lo mismo: reproduce el aterrizaje y el fin del dash con `AirPose` desde su propio historial de la Root, como la inclinación del torso, así que un disparo al torso que baja no se pierde. Las transiciones entre quieto, caminar y correr ya se mezclan por los resortes de la cadera y la mezcla de `RunPose`; antes, en el aire las piernas saltaban de golpe a la pose de reposo. Las piernas solo se dibujan.
- [x] Retroceso visible en el brazo que dispara (el arma se desliza hacia atrás y sube la boca, y vuelve en 0,15 s con un pequeño rebote) y leve empuje de cámara por arma (hacia atrás y un giro sobre la vista que alterna de lado). Lo ven todos los clientes; las hitboxes del servidor no
- [x] Búfer de entrada de 150 ms: un dash pulsado justo antes de terminar otro se ejecuta
- [x] Marcador de acierto al recibir la confirmación del servidor: cuatro marcas diagonales en la retícula durante 0,12 s, más largas y en `alarma` en el punto débil (Cabina o Núcleo).
- [x] Tinte de 0,15 s en la zona golpeada del rival (máscara de segmentación de [ui-ux.md](ui-ux.md)). Con las armas instantáneas sale en cuanto el disparo toca la zona en tu pantalla; con los cohetes, cuando el servidor la confirma. RAccess17 lo decidió el 15 de diciembre de 2026, porque esperar al servidor lo retrasaba un viaje de ida y vuelta. En brazos y piernas se tiñe solo el tramo más cercano al impacto: hombro, brazo, antebrazo o mano; pelvis, muslo, espinilla o pie. La zona y el daño no cambian. El chasis se tiñe entero.
- [ ] Sonido metálico del marcador de acierto: espera los audios propios de RAccess17
- [x] Indicador direccional de daño recibido: un solo aro por cuadrantes junto a la retícula y una flecha 3D hacia lo que más daña (RAccess17, 24 de diciembre de 2026; antes, un arco y un brillo por atacante), con la dirección congelada al recibir el golpe; gira con la cámara y se apaga en 3 s. Como máximo 5 direcciones a la vez; los golpes que llegan por el mismo lado se suman
- [x] Sonido de Armas, recargas, explosiones, Tácticos y Hombros (`Data/Sounds`, `CombatSoundController`), con audios provisionales de Pro Sound Effects. Los propios suenan al instante y más bajos; los de los demás salen de donde están, y los disparos y avisos se oyen hasta 500 studs. El motor de la Minigun sube de tono con el giro. El Camuflaje solo se oye hasta los 60 studs de su alcance. Faltan los audios propios de RAccess17
- [ ] Pausa de impacto de 40 ms en golpes fuertes (cohete, riel cargado), solo visual
- [ ] Fogonazos y casquillos hechos con Parts y partículas propias, nada de efectos de serie
- [ ] Sonido del reactor que sube de tono con el calor de las armas

## Fuentes

- [Server authority model](https://create.roblox.com/docs/projects/server-authority), documentación de Roblox
- [Roblox: responsive, cheat-resistant games with server authority](https://about.roblox.com/newsroom/2026/07/creating-responsive-cheat-resistant-games-roblox-server-authority), julio de 2026
- [Input Action System](https://create.roblox.com/docs/en-us/input/input-action-system), documentación de Roblox
- [Get Aim Assist in Studio Templates](https://devforum.roblox.com/t/get-aim-assist-in-studio-templates-or-add-it-to-your-experience/4082644), DevForum, noviembre de 2025
