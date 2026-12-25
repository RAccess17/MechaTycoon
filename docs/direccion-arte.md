# Hardpoint: dirección de arte con Parts

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/71UQYwYDW4cASrPtrWxX4E). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

Todo el arte del juego se construye con Parts de Roblox, sin Blender ni free models, y debe correr bien en móvil. Este documento fija las reglas que Claude Code seguirá al construir modelos, entornos y efectos.

## Tono visual

Decidido (A1 = A): **"maquinaria de obra militar"**. Los Armazones son máquinas industriales reconvertidas para la guerra: chasis de grúa y excavadora, placas atornilladas, rayas de peligro, desgaste en los bordes. Es una dirección que se construye bien con bloques y cuñas, y se aleja de los mechas estilizados o de anime.

| Opción | Cómo se ve | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Maquinaria de obra militar | Bloques pesados, cilindros hidráulicos, amarillo y gris con rayas de peligro, mugre | Las Parts rectas son exactamente su vocabulario; conecta el hangar y la base con el mecha (todo es "equipo de obra") | Riesgo de verse tosco si no se cuida el detalle pequeño |
| B. Militar limpio | Paneles lisos, gris y verde oliva, marcas de unidad | Lectura clara, sobria | Es el look más común en juegos de mechas; cuesta destacar |
| C. Juguete premium | Formas redondeadas, colores saturados, estilo maqueta | Muy Roblox, atrae a jugadores jóvenes | Choca con la sensación de peso; se acerca al look genérico |

Por qué A: el pilar "peso con agilidad" pide que el mecha parezca pesado, y la maquinaria de obra lo comunica sin texto. Además, la misma estética sirve para hangares, grúas y el Taller, así que la base y el Armazón parecen del mismo mundo.

Reglas del tono:

- **Funcional antes que decorativo.** Toda pieza visible "hace algo": pistón, ventilación, blindaje, cable, sensor.
- **Asimetría controlada.** Un brazo distinto del otro, una antena de un solo lado. La simetría perfecta se ve de fábrica.
- **Escala de detalle en tres niveles.** Formas grandes (lectura a 100 studs), formas medias (paneles, juntas) y detalle pequeño (tornillos, luces), en proporción aproximada 60/30/10.

### Armazones de mercenario

Los Operadores son mercenarios sin respaldo de un gobierno ni de una megacorporación. Sus Armazones son máquinas reutilizadas, reparadas una y otra vez en Fabricadoras que combinan impresión 3D de metal y polímero con maquinado CNC. Cada Armazón es un parche de épocas de fabricación distintas, y eso se ve.

Cada método se usa donde un ingeniero de verdad lo usaría. Una pieza nunca se ve hecha con un método más caro o más débil de lo que pide su función: no hay blindaje impreso en FDM ni carcasas de monitor con celosía de diseño generativo.

| Método | Piezas donde tiene sentido | Cómo se construye con Parts |
| --- | --- | --- |
| Placa de blindaje (acero laminado o fundido) | Todo el blindaje exterior, como en un tanque: planchas inclinadas, placas añadidas atornilladas, faldones | Placas gruesas en ángulo, bordes biselados con cuñas, filas de tornillos. Lleva las `PaintZone` |
| Metal impreso (SLS) | Piezas estructurales complejas: nodos de unión, colectores de refrigeración, bastidores del Ligero | Gris mate granulado, nervaduras, celosía o formas de hueso. Sin pintar |
| Polímero impreso (SLS) | Conductos, carcasas de sensores, cubiertas con formas curvas | Negro o hueso mate, formas redondeadas con pocas Parts |
| Polímero FDM | Piezas de poca exigencia dentro de la cabina: carcasas de monitores, soportes de cables, perillas, tapas | Mate con líneas de capa (`Texture`); solo en interiores o zonas protegidas |
| Maquinado CNC | Piezas de precisión: articulaciones, bisagras, soportes de actuadores, montajes de armas | Aluminio claro, chaflanes limpios, patrones de tornillos |

### Rasgos por chasis

- **Pesado (Forja Vardek):** el más parecido a un tanque. Blindaje inclinado y por capas, placas añadidas atornilladas, faldones en las piernas y muy poco metal impreso a la vista.
- **Medio (Taller Osric):** mezcla equilibrada. Blindaje de tanque en el frente y en la cabina, estructura CNC y metal impreso visible en articulaciones y laterales.
- **Ligero (Kestrel Dinámica):** la estructura está hecha (o lo parece) con diseño generativo para la mejor relación entre peso y resistencia, con bastidores de formas de hueso y celosía a la vista. El blindaje se reduce a paneles delgados.

**Por qué solo el Ligero se hace invisible:** los paneles fotorreactivos del Camuflaje son muy caros y poco resistentes. En un chasis más pesado habría que cubrir mucha más superficie, y no compensa. Por eso el Camuflaje es exclusivo del Ligero. Los paneles fotorreactivos solo aparecen cuando el jugador equipa ese Táctico: las Parts de panel del Ligero llevan el atributo \`PanelFoto\`, y al equipar Camuflaje cambian al material PanelFotorreactivo (oscuro, con escamas hexagonales). Con otro Táctico se ven como blindaje normal. Esto además ayuda al rival, que puede saber de lejos qué Ligero lleva Camuflaje. Al activarse, esos paneles cambian a vidrio.

Una advertencia técnica: las formas orgánicas del diseño generativo son lo más difícil de imitar con Parts. Se resuelven con cilindros delgados que se ramifican y esferas en los nodos, y solo en 2 o 3 piezas destacadas por Ligero (muslos, bastidor del hombro, espalda) para no pasarse de las 250 Parts.

Reglas:

- Las reparaciones y las piezas impresas no se pintan: así se leen como parches aunque el jugador cambie la pintura.
- Nada de estética sci-fi brillante: la tecnología es futurista pero creíble, del tipo que hoy existe en un taller avanzado.
- La cabina no tiene ventanas. Es un casco blindado, y el Operador ve el exterior por pantallas conectadas a sensores.

## Lenguaje de formas de los Armazones

Todo Armazón parte de uno de 3 chasis: Ligero, Medio o Pesado. El chasis (torso con cabina) fija la silueta principal, la hitbox y la escala, y brazos y piernas se adaptan a él. Cada chasis se reconoce en silueta negra a 100 studs; las piezas que cambia el jugador modifican el detalle, nunca la forma base.

| Pieza | Variante | Forma base | Función |
| --- | --- | --- | --- |
| Chasis | Ligero | Cabina estrecha y alta en proa, hombros caídos sobre barras tipo hueso, mucho hueco visible, piernas digitígradas. **22 studs** de alto y unos 15 de ancho (antes 18 a 20) | Define hitbox, Integridad, movimiento y qué Tácticos, Hombros y Núcleos se pueden equipar |
| Chasis | Medio | Humanoide sin cabeza con torso en V: compuerta clara en proa entre dos mejillas con pernos, sensores en una franja bajo la visera, cintura marcada con pistones, hombreras inclinadas sobre barras a la vista, brazos de proporción humana con antebrazos en bloque y piernas plantígradas flexionadas. **24 studs** de alto y unos 18 de ancho. Rehecho en 3D Builds junto a los otros dos (RAccess17, 22 de diciembre de 2026) | Igual |
| Chasis | Pesado | Bloque ancho, cabina hundida entre blindaje, placas en capas, piernas de columna casi rectas con pie ancho. **26 studs** de alto y unos 24 de ancho; medía 28, pero así tapaba los mapas, atraía demasiadas balas y no alcanzaba el Arma con las dos manos (RAccess17, 22 de diciembre de 2026) | Igual |
| Piernas | Las de cada chasis | Ligero: digitígradas, con talón alto, dos garras y espolón. Medio: plantígradas, con puntera partida. Pesado: de columna, cortas y anchas, con faldones y pistones | No se eligen: van con el chasis |
| Sistema | Uno por build | Pieza en la espalda baja, de 5,4 × 2,6 studs como máximo: toberas (Turbo), celdas (Supercapacitores) o aletas (Refrigeración) | Mejora con ventaja y desventaja |
| Brazos | Cosméticos | Familias de brazos que respetan siempre dos puntos fijos: mano derecha que sostiene el arma y antebrazo izquierdo con el montaje del módulo Táctico | Solo estética, sin stats. En el MVP cada chasis trae sus brazos de serie; la ranura cosmética abre en Fase 2 |
| Hombro | Ordnance | Contenedor visible sobre el hombro (cohetes, mortero, cañón) | Habilidad con recarga |

Reglas que salen de esta estructura:

- Cada chasis tiene sus propias piernas, modeladas a su escala (RAccess17, 22 de diciembre de 2026). Los tres cuerpos se diseñaron juntos en 3D Builds para que se lean como una familia: collarines con filo de color, sensores a un lado, franjas en antebrazo y espinilla, y rejillas con luz atrás.
- Los brazos cosméticos son el escaparate de la personalización: aquí va el detalle fino y la variedad de estilos, como las piezas de armadura de un juego de héroes personalizables.
- No hay orugas: el papel de tanque lo cubre el Pesado, bípedo, con piernas cortas y anchas, blindaje y faldones.

Cada chasis lo hace un fabricante con su propio lenguaje visual, dentro del tono de maquinaria de obra militar: **Kestrel Dinámica** (Ligero) con estructura de diseño generativo, paneles delgados y luces frías; **Taller Osric** (Medio) industrial con paneles biselados y cables a la vista; **Forja Vardek** (Pesado) con blindaje de tanque inclinado y por capas, remaches, pistones expuestos y franjas naranjas. Los brazos cosméticos de un fabricante se pueden poner en cualquier chasis.

Proporciones de referencia, para que todos los Armazones compartan escala:

- Altura total del Armazón, sin antena: **22, 24 y 26 studs** (Ligero, Medio y Pesado; RAccess17, 22 de diciembre de 2026); el personaje de Roblox mide unos 5). Se eligió midiendo la silueta de frente contra la Integridad: a 19,7 studs el Ligero tenía un 67 % más de vida por área que el Medio, y a 22 tiene un 16 % más. A distancia se distinguen por el ancho y la forma, no por la altura. Esto deja ver al Operador entrar en la cabina sin que el mecha llene la pantalla en móvil.
- La cabina es un casco blindado sin ventanas. Su "rostro" es un grupo de sensores (cámaras, lidar, antenas) con un acento de luz, y cada fabricante los agrupa de forma distinta.
- El centro de masa visual va bajo: piernas y pies más anchos de lo realista.

Relación con Titanfall y otros mechas conocidos (decidido por RAccess17 el 2026-12-14):

- La silueta sigue de cerca a los Titanes: humanoide sin cabeza, torso en V con la compuerta de cabina en el centro del pecho, hombros altos, brazos gruesos de proporción humana (decidido por RAccess17 el 17 de diciembre de 2026: los brazos largos se veían de gorila en pose A), piernas flexionadas y postura encorvada.
- Lo único prohibido es la copia 1:1: ningún Armazón ni pieza reproduce un diseño concreto de otro juego (mismas formas, proporciones y detalles juntos).
- Los detalles salen de maquinaria real (excavadoras, grúas portuarias, montacargas, tractores agrícolas), y cada fabricante mantiene su propio lenguaje visual.

## Reglas de construcción con Parts

Cada parte de Armazón es un Model independiente que se encaja en el torso por puntos de anclaje con nombre fijo. Así el código ensambla cualquier combinación sin conocer el modelo por dentro.

### Estructura de un modelo de parte

Los nombres siguen el [doc de mechas y partes](mechas-y-partes.md), que es la fuente de verdad del ensamblaje:

- `Root`: Part invisible (Transparency 1) que es el PrimaryPart y el pivote. Tamaño = caja de colisión de la pieza.
- `Visual`: carpeta con todas las Parts decorativas, soldadas a `Root` con WeldConstraint, `Massless = true`, `CanCollide`, `CanTouch` y `CanQuery` en false.
- `Hitbox`: solo en el chasis, Parts invisibles de formas simples. Mismo chasis, misma hitbox, sin importar piernas ni cosméticos.
- Attachments: el chasis trae sockets para brazos, piernas, Hombro y Núcleo; cada pieza que se encaja lleva `Montaje`. El arma se suelda a `Agarre` en la mano derecha, la mano izquierda toma su `Agarre_Apoyo` y el Táctico va en `Montaje_Tactico` en el antebrazo izquierdo. Las articulaciones animadas (cadera, rodilla, hombro) usan Motor6D.
- Armas a dos manos (decidido por RAccess17 el 2026-12-14): toda Arma principal se sostiene con las dos manos, como un arma de infantería a escala de máquina.
  - Lleva una empuñadura (`Montaje`, que va a `Agarre`) y un agarre delantero (`Agarre_Apoyo`) entre 4 y 6 studs por delante de la empuñadura.
  - Mide al menos 18 studs de la culata a la boca, para que se lea como un arma de dos manos y no como una pistola. Las del Ligero son más cortas (RAccess17, 22 de diciembre de 2026): la Escopeta de doble cañón mide 15,5.
  - **Excepción, la Minigun** (RAccess17, 22 de diciembre de 2026): lleva el agarre característico de las películas y los videojuegos. Va colgada a la cadera, nunca al hombro, y se sostiene como una motosierra: la mano derecha detrás, en un asa de pala con el gatillo, y la izquierda en una barra perpendicular a los cañones que rodea la esquina superior izquierda del arma (RAccess17, 24 de diciembre de 2026; antes era un asa paralela, y luego una barra por encima que dejaba el codo a la altura del hombro). La barra va inclinada 55°, con su extremo izquierdo más bajo: así la muñeca la toma recta, el codo queda bajo y el antebrazo no tapa el pecho. Toda arma futura que se agarre así usa `across` en su `Hold`: la mano gira alrededor de la barra y no del cañón. Sus poses, su giro de torso (29°) y sus hombros de cabina son propios (`WeaponPoses.HOLDS`); cualquier arma puede traer los suyos. En la cabina la boca queda 12° a la derecha y 18° abajo, y el antebrazo izquierdo entra por debajo de la vista para no tapar el arma ni la mira. Los cañones giran con la articulación `BarrelSpin`, un cañón por disparo.
  - Se sostiene como un arma de infantería, nunca centrada bajo la cámara. **El arma va siempre levantada**, en Disparo, y solo baja para correr (RAccess17, 24 de diciembre de 2026; antes bajaba a Descanso 0,6 s después de cada ráfaga). Los Armazones en exhibición, en la bahía y el Hangar, siguen en Descanso. Poses:
    - **Descanso:** el arma cruza la panza en diagonal, con la boca hacia el frente izquierdo y un poco abajo, sin tapar la compuerta. Los modelos de partes se guardan en esta pose.
    - **Disparo:** el arma sube al lado derecho, a la altura del hombro y junto a la cabina, con el cañón recto al frente y los dos codos abiertos. El torso se perfila 30° (hombro izquierdo adelante, `WeaponPoses.FIRE_TWIST`), como un tirador, y el arma se compensa para que el cañón siga recto (decidido por RAccess17 el 16 de diciembre de 2026): de frente, el arma atravesaba el pecho después de acortar los antebrazos.
    - **Carrera:** el arma cruza el pecho con la boca arriba a la izquierda (pose `Run`), para que los brazos no choquen con los muslos.
    - Los brazos no entran al torso: `ArmPose` cuenta como costo cada stud que el brazo o el antebrazo se meten en las hitboxes del torso, y a mitad de cada cambio de pose el arma pasa un poco arriba y adelante (`WeaponPoses.BLEND_ARC`) para que las manos rodeen la compuerta. Medido en Studio con el Kestrel y el Shrike: en Descanso, Disparo y Carrera ninguna pieza del brazo toca el pecho ni las piernas, y entrar y salir de la carrera tampoco. De Descanso a Disparo el antebrazo derecho todavía roza el bisel de la compuerta a mitad del cambio.
    - Los anclajes de los brazos están a 6,3 studs del centro (antes 6). RAccess17 probó juntarlos un 15 % (5,1) el 17 de diciembre de 2026 y luego pidió separarlos un poco para que las hombreras no se metieran en el pecho al moverse: 6,3 es lo más cerca en que no lo tocan en ninguna pose ni cambio de pose (medido en Studio; a 6,0 todavía rozan).
    - **Cintura escapular** (decidida por RAccess17 el 17 de diciembre de 2026): entre el chasis y el hombro hay una junta más (`Girdle`, hueso `Clavicle`) que lleva la articulación del hombro y la hombrera, como la clavícula y el omóplato de una persona. No se controla sola: sigue al brazo (`ArmLimits.GIRDLE`, `ArmJoints.girdle`). Gira sobre un punto 3,6 studs hacia el centro del torso. Sube un tercio de lo que el brazo se levanta pasados 30° (hasta 25°) y adelanta el hombro un tercio de lo que el brazo cruza por delante pasados 45° de plano (hasta 20°; hacia atrás, hasta 15°), más cuanto más levantado está el brazo. Medido en Studio: en Descanso, Disparo y Carrera el hombro sube de 0,8 a 1,2 studs y se adelanta 1, y ni las hombreras ni los brazos tocan el pecho, con el Kestrel y con el Shrike.
    - La postura cómoda (el giro del codo y el de la mano en el guardamanos) se busca una sola vez por cada grado de puntería, chasis y arma, y se guarda (`ArmPose`, `choiceFor`); las manos se resuelven exactas en cada pose. Cliente y servidor usan la misma tabla. En pantalla el codo se desliza de una elección a la siguiente (`ArmPose.remember`), para que no salte entre dos posturas parecidas.
    - **Disparo en cabina** (decidido por RAccess17 el 14 de diciembre de 2026, encuadrada según su referencia): desde la cabina, la pose de Disparo cruza el brazo izquierdo delante de la cámara y tapa el 55 % de la pantalla. Por eso el cliente dibuja, solo para él, un **viewmodel** (el truco de los shooters, decidido por RAccess17 el 16 de diciembre de 2026): una copia de sus brazos, Arma y Táctico pegada a la cámara (`ViewmodelController`), mientras su Armazón real se dibuja en Disparo como lo ven los demás y queda oculto. La copia esconde el brazo superior y las hombreras y adelanta y baja sus articulaciones de hombro (`WeaponPoses.VIEW_SHOULDERS`: 4,8 studs hacia el centro, 3 abajo y 8 adelante desde que los brazos tienen proporción y límites humanos y el chasis tiene cintura escapular, para que la muñeca derecha sostenga el arma encuadrada sin pasar sus límites; antes 1,5, 4 y 6). Al correr, el agarre de Descanso de la copia se mueve con sus hombros (`ArmPose.shiftShoulders`), porque si no queda casi encima del hombro y la mano izquierda no lo alcanza, así las manos alcanzan un arma sostenida lejos de los ojos sin que el antebrazo cruce la vista. El arma se coloca con las reglas de composición de los shooters (decidido por RAccess17 el 16 de diciembre de 2026, con sus referencias de "combat corridor" y espiral áurea; `Logic/ViewmodelFraming`, datos en `WeaponPoses.VIEWMODEL`):
      - **Corredor de combate:** el centro de la pantalla queda libre. Nada entra en la zona de puntería, 10° alrededor de la mira (`WeaponPoses.AIMING_ZONE`).
      - **Zona segura:** el arma llena el tercio inferior derecho. La boca está en el borde de la zona de puntería, 12° a la derecha y 10° abajo, a 20 studs de los ojos.
      - **Líneas que llevan a la mira:** el ánima del cañón, prolongada, pasa por la mira. Una línea pasa por el centro de la pantalla solo si en 3D cruza el eje de la vista, así que el cañón apunta a un punto de ese eje 100 studs adelante. Inclinar el arma sobre su propio cañón no rompe la regla.
      - El lanzador del Hombro sigue la misma regla desde la esquina superior izquierda. Entra apuntando hacia arriba y gira hasta la mira. Se coloca justo al lado del monitor izquierdo en cualquier proporción de pantalla (`LAUNCHER_VIEW.aside`), sin el mástil ni la base giratoria. Los modelos de Hombro miden un 20 % más que en el primer blockout, para que se noten (RAccess17, 22 de diciembre de 2026).
      - La pose sale de ese cálculo, no de números a ojo, y vale para cualquier pantalla porque se mide en grados. Una prueba de Lune revisa que todo encuadre cumpla las tres reglas. La copia gira alrededor de los ojos con la cámara, así que brazos y arma no se mueven en pantalla al mirar arriba o abajo, y el trazador y los cohetes propios salen de la boca de la copia. Desde la cabina el arma está siempre lista en esta pose y solo baja a Descanso mientras no puede disparar: al correr, durante el dash en carrera y durante su estabilización (ver "Correr" en [combate-controles.md](combate-controles.md)). Al volver a poder, sube en 0,3 s, el mismo tiempo que tarda en poder disparar. En un dash normal sigue arriba. Medido en Studio a FOV 80: la boca queda en el 56,5 % del ancho y el 60,5 % del alto con el Rifle Kestrel y con el Lanzacohetes Shrike, y la mano izquierda alcanza su agarre. Los demás jugadores y las hitboxes del servidor siguen viendo Descanso y Disparo.
  - Dónde va el arma en cada pose está en `src/shared/Data/WeaponPoses.luau`, relativo al Root del chasis. Los brazos llegan a la empuñadura y a `Agarre_Apoyo` con los 7 grados de libertad de abajo (hombro, codo, muñeca). Cada cliente anima el cambio entre poses con un tween Quad: baja en `WeaponPoses.LOWER_TIME` y sube en `READY_TIME`, lo que tarda en poder disparar (`Logic/WeaponPose`). Las cajas de impacto de los brazos siguen la pose, en el servidor y en los clientes (decidido por RAccess17 el 2026-12-14).
  - Los brazos comparten largo de hombro a codo y de codo a mano, y el izquierdo debe alcanzar el agarre delantero cruzando el cuerpo en las dos poses. Proporción humana escalada a la pierna (decidida por RAccess17 el 17 de diciembre de 2026): brazo de 6,0 studs, antebrazo de 4,7 y mano de 3,3, de la muñeca a la punta. El brazo mide un 27 % más que el antebrazo, como en una persona, y el brazo completo es 0,68 veces la pierna (de la cadera al tobillo). Comprobación en pose A (brazos a 45°), medida en Studio: las puntas de los dedos quedan a 9,4 studs del suelo, un poco por encima de la rodilla (8,0); en una persona quedarían cerca de la cadera porque su torso es más largo respecto a la pierna. Antes eran 5,6 y 6,6 con una mano de 4,1: el antebrazo más largo que el brazo y las puntas de los dedos a media espinilla con los brazos colgando. El antebrazo y el puño siguen siendo más gruesos que el brazo superior: el volumen da la fuerza, no el largo.
  - La mano que sostiene el agarre delantero puede girar hasta 40° alrededor del cañón, hacia donde sus articulaciones quedan más cómodas, y su muñeca se detiene en sus límites aunque la palma se separe un poco del agarre: con el Shrike en carrera queda a 0,6 studs (medido en Studio).
  - **Manos** (RAccess17, 24 de diciembre de 2026): cinco dedos con tres falanges articuladas cada uno, para que el puño se cierre y las futuras animaciones de recarga puedan tomar un cargador. Los huesos están en `Data/Hands` y los modelos se construyen con esas mismas medidas. `Logic/HandPose` cierra cada dedo alrededor de cualquier empuñadura a partir de su grosor, así que un arma nueva solo dice cuánto mide la suya. El agarre se fija al armar el Armazón (`HandJoints.hold`) y no cuesta nada por fotograma; un cliente mueve los dedos encima (`HandJoints.pose`). Hoy la mano izquierda se cierra en puño al golpear y al levantar el Táctico.
  - La empuñadura entra al puño inclinada 12°, como la de un rifle real, para que la muñeca derecha no se doble hacia el meñique más de 30° en ninguna pose. Si al apuntar muy abajo (más de 20° de inclinación del arma) la muñeca llega a su límite, la mano se detiene y el arma apunta unos grados menos abajo en lo que ven los demás. En la cabina el arma se queda encuadrada con exactitud.
  - Cada brazo lleva tres huesos con Motor6D en su carpeta `Rig`: `UpperArm` (articulación `Shoulder`), `Forearm` (`Elbow`) y `Hand` (`Wrist`). La hombrera queda en el `Root` del brazo y no se mueve al apuntar.
  - **7 grados de libertad con límites humanos** (decidido por RAccess17 el 17 de diciembre de 2026), del hombro a la muñeca, con los números en `Data/ArmLimits`:
    - **Hombro**, rótula de 3: flexión y extensión, abducción y aducción, y rotación interna y externa.
    - **Codo**, bisagra de 1: solo se dobla, de 0 a 145°, sin hiperextensión ni giro.
    - **Muñeca**, de 3, como la muñeca de un brazo industrial: un collar que gira (prono-supinación), y flexión y desviación. El antebrazo ya no gira sobre sí mismo.
    - Los 7 DoF dejan libre el giro del codo alrededor de la línea del hombro a la muñeca. `ArmPose` elige ese giro para que ninguna articulación pase de sus límites y el codo no suba de forma antinatural.
    - El modelo se guarda en la posición neutra: brazo colgando, codo recto, palma hacia el muslo y pulgar al frente. Desde ahí se miden los ángulos.
  - El validador exige `Agarre_Apoyo` en cada Arma.
- Armas pensadas para la primera persona (decidido por RAccess17 el 14 de diciembre de 2026): el jugador ve su Arma casi siempre desde la cabina, así que cada Arma se diseña primero por cómo se ve en la pose de Disparo en cabina, y después por su silueta desde fuera.
  - Con el viewmodel se ve casi toda el arma desde el receptor hasta la boca: su cara izquierda, su parte de arriba y, abajo, lo que queda por delante de la empuñadura y un poco a la izquierda. La culata y la empuñadura quedan fuera de la pantalla, abajo a la derecha.
  - Lo que distingue a cada Arma (su forma, el acento de color, el contador o la cinta de munición, el cargador, el tambor o la celda de energía, las luces de carga) va del receptor hacia adelante, en la cara izquierda, arriba o debajo un poco a la izquierda. Un cargador justo bajo la empuñadura sigue sin verse.
  - El agarre delantero queda cerca del receptor y no muy por encima de la línea de la empuñadura, para que la mano izquierda lo alcance sin cruzar la vista.
  - Cada Arma nueva se revisa también con una captura desde la cabina, en Disparo en cabina y en Descanso, además de las 4 vistas y la de 100 studs. Si un Arma necesita otro encuadre, se le da su propia pose de cabina en `WeaponPoses.COCKPIT` en lugar de mover la de todas.
  - La mano izquierda lleva su Attachment de agarre, `Apoyo`, en la palma del hueso `Hand`, que se encaja en `Agarre_Apoyo` como `Agarre` en `Montaje`. El validador lo exige en todo brazo izquierdo. Antes la posición de la mano se medía de la pose de descanso y, al acortar el antebrazo, quedaba a 2,3 studs del agarre.
  - Rifle Kestrel (rehecho el 16 de diciembre de 2026; RAccess17 eligió la silueta A entre dos blockouts): ametralladora de 35 mm de 18 studs con culata corta, asa de transporte y un cargador de barril de 2,8 studs de diámetro acostado bajo el receptor, por delante de la empuñadura y 0,8 studs a la izquierda, en verde oliva con una banda de acento. Las balas suben por una rampa a la izquierda hasta una bandeja abierta sobre el receptor, donde se ven tres cartuchos de latón. El agarre delantero (`Agarre_Apoyo`) está 5,8 studs por delante de la empuñadura. Desde la cabina se ven el cargador, su banda y las balas de la bandeja.
  - Apuntado vertical (decidido por RAccess17 el 2026-12-14): el chasis se inclina en la cadera, con la articulación `Waist` (Motor6D del Root de movimiento al chasis), hasta 10° hacia donde mira el piloto. En la pose de disparo, el arma gira el resto alrededor de la línea de los hombros, hasta 40° más. Las piernas no se inclinan. Los límites están en `WeaponPoses` (`AIM_CHASSIS_PITCH`, `AIM_WEAPON_PITCH`). Las hitboxes del chasis se inclinan con él y la de piernas se queda con las piernas.
- Calcomanías en Attachments `Calco_1` y `Calco_2`.
- Los stats viven en el código, nunca en el modelo.

### Rejilla y escala

- Mover en pasos de **0.2 studs** para formas grandes y **0.05** solo para detalle pequeño. Rotar en pasos de 15°.
- Grosor mínimo de placa: 0.2 studs. Por debajo de eso parpadea en móvil a distancia.
- Construir un lado y reflejarlo con Model Reflect, luego romper la simetría a mano en 1 o 2 piezas.

### Formas permitidas

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Solo Parts primitivas | Block, Wedge, CornerWedge, Cylinder, Ball | Máximo rendimiento y todo editable con F3X; es el look Roblox clásico | Bordes muy cuadrados; los biseles se hacen con cuñas |
| B. Parts + pocos Unions | Primitivas, y Unions solo para piezas repetidas con curvas (llantas, cañones, rejillas) | Más riqueza de forma donde importa | Los Unions pesan más en memoria y son frágiles de editar |
| C. Unions libres | Unions donde se quiera | Formas complejas sin límite | Malo para móvil, muchas mallas únicas, difícil de mantener |

**Decidido: B.** Las primitivas cubren el 90 % del trabajo. Un Union se permite si se reutiliza en varias partes (por ejemplo, un cañón base) y entonces se guarda como Package para que todas las copias compartan la misma malla. Todo Union usa `CollisionFidelity = Box` porque no colisiona: las colisiones las llevan `Root` y `Hitbox`.

### Organización

- Partes terminadas en `ReplicatedStorage/Assets/MechaParts/<Ranura>/<IdPieza>`, con la misma ruta reflejada en el repo vía Rojo (archivos `.rbxm`).
- Detalles repetidos (tornillos, rejillas, luces de cabina) como Packages, para cambiar todos a la vez.

## Materiales y paleta

La paleta base tiene 6 colores fijos y 3 zonas de pintura que el jugador personaliza. Ninguna Part usa los colores de serie de Roblox (Bright blue, Lime green, Really red).

### Paleta base

| Nombre | Hex | Uso |
| --- | --- | --- |
| Acero | `#4A4F55` | Estructura, piernas, partes mecánicas |
| Acero claro | `#8A9096` | Pistones, ejes, bordes desgastados |
| Carbón | `#1E2124` | Juntas, huecos, interior de cabina |
| Amarillo obra | `#D9A43A` | Pintura de fábrica por defecto, rayas de peligro |
| Óxido | `#7A4A2E` | Acentos de desgaste, solo en piezas pequeñas |
| Luz de cabina | `#FF8A3D` | Luz de cabina de Osric y Vardek; Kestrel usa luz fría #6FD3FF |

### Zonas de pintura

Cada Part de `Visual` que se puede pintar lleva el atributo `PaintZone`: `Primario`, `Secundario`, `Acento` o `Luz`. Las Parts sin atributo (metal, juntas, pistones) nunca se repintan. Así cualquier pieza nueva acepta las pinturas cosméticas sin trabajo extra, lo que sostiene la monetización A.

La paleta gratis tiene 12 colores para las cuatro zonas (RAccess17, 21 de diciembre de 2026; `Data/Paint`): Blanco hueso `#D8D2C4`, Gris niebla `#8A9096`, Carbón `#2B2F33`, Amarillo obra `#D9A43A`, Naranja seguridad `#C8642B`, Óxido `#7A4A2E`, Arena `#B59A6E`, Verde oliva `#5E6640`, Verde taller `#3F6B5C`, Azul grúa `#3E5F7E`, Azul noche `#27364A` y Vino `#5C2E38`. Una zona sin color elegido conserva el de fábrica. El rojo hostil `#B8322A` nunca entra. Los colores de pago llegan en la Fase 2 y se añaden al final, porque se guarda el índice.

En PvP por equipos, el color de equipo va en las luces de cabina y en una franja de hombro, no en toda la pintura, para que el jugador no pierda su estilo.

### MaterialVariants

Hasta 9 variantes propias en MaterialService, cada una basada en un material de serie para que el fallback se vea bien en gráficos bajos:

| Variante | Material base | Dónde |
| --- | --- | --- |
| PlacaArmazon | Metal | Blindaje principal del Armazón |
| PinturaGastada | SmoothPlastic | Zonas de pintura, con bordes descascarados |
| AceroEstriado | DiamondPlate | Pasarelas, pies, plataformas de las bahías |
| HormigonHangar | Concrete | Suelo y muros de hangar y base |
| MetalOxidado | CorrodedMetal | Detalle de desgaste, chatarra en PvE |
| PanelFotorreactivo | SmoothPlastic | Paneles del Ligero, solo con Camuflaje equipado: oscuros con escamas hexagonales (base SmoothPlastic). Mangueras y suelas usan Rubber de serie |

Se pueden crear con la herramienta `generate_material` del MCP de Studio o a mano con texturas propias. Las 3 de reparación son MetalImpreso (base Metal, granulado mate), PolimeroImpreso (base SmoothPlastic, líneas de capa) y AluminioCNC (base Metal, cepillado claro). Más de 9 variantes suben la memoria de texturas en móvil sin aportar mucho.

### Reglas de Neon y transparencia

- Neon máximo en el 5 % de la superficie visible de un Armazón: cabina, ventilaciones, carga de arma.
- Nada de superficies grandes de Neon en los modelos. Las Parts semitransparentes y los hologramas se permiten desde el 22 de diciembre de 2026 (RAccess17). Cuestan más de dibujar que las de transparencia 0 o 1, así que se usan donde aportan ([guía de rendimiento](https://create.roblox.com/docs/performance-optimization/design)). No hay vidrio de cabina: los sensores llevan lentes de Carbón con un punto de Neon.

## Iluminación y post-proceso

Cada zona tiene un preset de iluminación propio que el cliente aplica al entrar, guardado como módulo de datos en el repo. La iluminación hace gran parte del trabajo de que un juego de Parts no se vea genérico.

| Zona | Ambiente | Lighting | Post-proceso |
| --- | --- | --- | --- |
| Base común | Atardecer industrial cálido, seguro | Sol bajo y naranja, sombras largas, `Atmosphere` con algo de bruma | `ColorCorrection` cálida, `Bloom` suave para los focos del hangar |
| Misión PvE | Polvo y cielo cubierto, hostil | Luz difusa gris, `Atmosphere` densa para ocultar la distancia | `ColorCorrection` desaturada, contraste alto |
| Arena PvP | Frío y legible, competitivo | Luz clara y alta, sombras cortas, poca bruma | Mínimo: solo `ColorCorrection` neutra, para que nada estorbe la lectura de enemigos |

Reglas:

- **Hito 7:** los tres presets están en `src/shared/Data/LightingPresets.luau` y `LightingController` los aplica en cada pantalla, con una transición de 1,2 s.
- `Lighting.Technology = Future`. Roblox reduce la calidad sola en dispositivos débiles, pero hay que comprobar cada preset en un teléfono real de gama baja, no solo en el emulador de Studio, que no refleja bien la memoria ([guía de rendimiento](https://create.roblox.com/docs/performance-optimization/design)).
- Sin `DepthOfField` ni `Blur` permanentes: cuestan en móvil y empeoran la lectura en combate. Se permiten momentos cortos (entrada al Armazón, menú del hangar).
- `PointLight` y `SpotLight` solo donde una luz cuente algo (soldadura del Taller, focos del hangar, cabina del Armazón). Luces pequeñas con `Shadows = false`.
- El Armazón del jugador lleva un único `SpotLight` frontal sin sombras, para que su silueta se lea también en zonas oscuras.

## Entornos

Hay dos escalas de mundo: la escala humana de la base (el Operador a pie) y la escala de Armazón en las zonas de combate. Mezclarlas es lo que hace que un mapa de mechas se sienta como un mapa normal con robots grandes.

### Base común (escala humana)

No hay fábrica ni droppers: la base es un servidor compartido y zona segura donde se pasa poco tiempo entre misiones (meta: menos de 2 minutos), según el [doc de economía](economia.md). Su trabajo visual es que el Armazón luzca y que todo quede a pocos pasos.

- **Distribución:** una nave industrial con 6 bahías de hangar alrededor de un patio central. En el patio están la Fabricadora (impresoras de metal y polímero y un centro CNC a la vista; es decorado, porque se fabrica desde la consola de cada bahía), la tienda, el campo de tiro y la plataforma de despliegue, a menos de 15 segundos a pie desde cualquier bahía.
- **Bahía propia:** el Armazón del Operador siempre de pie en su bahía, con focos, grúa puente y brazos de servicio. Es la vitrina: los demás jugadores ven tu build al pasar.
- **Un solo modelo de bahía** repetido 6 veces: un modelo en `assets/Base/Bay.rbxm` que `BayService` clona sobre las 6 marcas del mapa (RAccess17 lo eligió el 21 de diciembre de 2026 en lugar de un Package, para que quede en Git). La personalización de la bahía (pintura, carteles, luces) es cosmético vendible más adelante.
- **Plataforma de despliegue:** el punto focal del patio, con luces de aviso y compuerta. Es donde se ve la llegada del Armazón en tercera persona.
- **Campo de tiro:** pegado a la nave y a escala de Armazón, con dianas de Parts simples.
- **Blockout del hito 1 de la Fase 1** (21 de diciembre de 2026):
  - **Mapa** (`Workspace.Base`, en el place y fuera de Rojo, como `ArenaPrueba`): patio de 140 × 200 studs con centro en (0, 0, 380), suelo de concreto `#33373C` y una línea amarilla delante de cada fila de bahías.
  - **Plataforma de despliegue** (`Despliegue`): 36 × 36 en el centro del patio, con compuerta, bordes amarillos y 4 luces de aviso.
  - **Marcas de bahía** (`Bahias/Bahia_01` a `06`): tres al oeste (x = -70) y tres al este (x = 70), separadas 52 studs y mirando al patio.
  - **Estaciones aún vacías:** la Fabricadora al norte (sin cartel desde el hito 3b) y la tienda y el campo de tiro al sur, como bloques con su cartel ("TND-01 · TIENDA" y "CDT-01 · CAMPO DE TIRO").
  - **Plataforma de la arena** (`assets/Base/ArenaPad`, la clona `PadService`; RAccess17, 24 de diciembre de 2026, en lugar de la terminal): 36 × 36 en (0, 0, 440), al norte de la de misiones. Bordes naranja, compuerta en dos hojas y cuatro flechas que apuntan al centro.
  - **Letreros de las plataformas** (`assets/Base/PadSign`, uno sobre cada una): pórtico de 28 studs de alto con el tablero de cara a las bahías de los dos lados. Amarillo "MISIÓN PVE" y naranja "ARENA PVP"; debajo, quién hay ahora ("3 OPERADORES EN COMBATE").
  - **Campo de tiro** (`assets/Base/DevRoom`, lo clona el servidor): 240 × 360 studs con centro en (-720, 0, 0), líneas de distancia cada 50 studs, dos coberturas y una plataforma con rampa.
  - **La consola del Hangar** (hito 3b, 11 Parts dentro del modelo de la bahía): mesa inclinada sobre dos pilares entre el número y el pedestal, con asas amarillas, pantalla estarcida "HGR-01 · HANGAR" y un testigo naranja.
  - **La bahía** (31 Parts, sin contar la consola): 48 de ancho, 56 de fondo y 48 de alto, abierta al patio. Tiene pilares con guardas amarillas, una placa con el número y el nombre del Operador sobre la entrada y el número estarcido en el suelo. Dentro, un pedestal para el Armazón, una grúa puente amarilla, dos brazos de servicio y dos focos que lo iluminan.
  - Todo es blockout para que RAccess17 ponga el detalle.
- Al ser un solo espacio fijo, la base puede llevar más detalle que las zonas de combate.

### Zona PvE (escala de Armazón)

- **Arena del Relé: refinería en ruinas** (`assets/Maps/RelayArena.rbxm`, 264 Parts; RAccess17 decidió el 22 de diciembre de 2026 que viva en el repo y no en el place). El servidor la pone en lugar de la provisional.
  - **Recinto:** 500 × 500 con muros de 40, contrafuertes y tuberías; losas a distinta altura y 4 plataformas de 2 a 3 studs.
  - **Coberturas:** 8 piezas de planta de 30 de alto con techo plano para torretas: 2 hornos, 2 intercambiadores, 2 casetas y 2 silos.
  - **Lejos del centro:** dos puentes de tuberías a 50 de alto, uno con un tramo caído. Fuera, solo de fondo: columnas, tanques, chimeneas y una antorcha encendida.
  - Es blockout: el detalle fino lo pone RAccess17.
- **Torreta** (`assets/Enemies/turret_gate.rbxm`, 20 Parts): base de cuatro patas y cabezal con cañón, tambor a un lado, máscara roja hostil y ojo de Neon.
- **Estación de reparación** (`assets/Base/RepairStation.rbxm`): plataforma con franjas y anillo que se enciende al reparar, y un mástil con brazos de servicio.
- **Arena provisional del hito 2 de la Fase 1** (`Workspace.ArenaRele`, en el place y fuera de Rojo; 37 Parts):
  - **Recinto:** 500 × 500 studs con centro en (720, 0, 0), suelo `#3B3D3F` y muros de 40 de alto.
  - **Coberturas:** 8 bloques de 30 de alto con franja amarilla, con pasos de 30 studs o más entre ellos.
  - **Relé** (`Rele`, con un `Root` invisible de 10 × 24 × 10): en el centro, con base, columna con tres bandas amarillas y un emisor naranja de Neon.
  - **Puntos de aterrizaje:** 4 `Llegada_*`, a 45 studs del Relé y mirando hacia fuera.
  - **Entradas de enemigos:** 4 `Entrada_*` en los bordes.
  - Es una herramienta de prueba: las ruinas industriales llegan con la arena final (hito 5).
- **Dron de enjambre** (`assets/Enemies/drone_swarm.rbxm`, 13 Parts): cuerpo oscuro con banda roja hostil `#B8322A`, ojo de Neon rojo, carga debajo y cuatro rotores. Tiene una sola caja de impacto de 5 × 5 × 5.

- Ruinas industriales: refinerías, puertos, canteras. Todo construido para que un Armazón de 24 studs quepa: pasos de **30 studs de ancho mínimo** y coberturas de 10 a 15 studs de alto.
- Enemigos (drones, torretas, Armazones enemigos) con la misma paleta pero un color de acento propio (por ejemplo rojo `#B8322A`) que nunca usan los jugadores.
- Terreno de Roblox (Terrain) para el suelo, con Parts encima para estructuras. Brushtool para esparcir rocas, chatarra y escombros.

### Arena PvP (escala de Armazón)

- Legibilidad ante todo: fondo de colores apagados, coberturas de forma simple, líneas de visión claras.
- Desniveles de cobertura que se alcanzan con rampas o con el salto corto, sin pisos superiores ni caminos verticales (no hay planeo), para que el dash siga siendo el movimiento principal.
- Sin detalle pequeño en las zonas de combate: el presupuesto de Parts se gasta en los Armazones, no en el decorado.
- **Recinto de prueba de la Fase 0** (`Workspace/ArenaPrueba`, construido el 17 de diciembre de 2026, vive en el place y no en Rojo): 360 × 360 studs con centro en (0, 0, -420), suelo de concreto `#33373C` y muros de 40 de alto en `#4A4F55`. Es simétrico respecto al centro: los dos extremos son iguales. Tiene un punto de aparición en cada extremo (`SpawnA` y `SpawnB`, a 160 studs del centro, mirando hacia él). Las coberturas son bloques de 30 de alto, porque el Armazón mide unos 28 y no se agacha: en el 2PT del 17 de diciembre de 2026 RAccess17 vio que las de 10 a 24 casi no servían. Miden de 10 a 48 de ancho y llevan una franja `#D9A43A` en los dos bordes de arriba. Entre ellas quedan pasos de 30 studs o más (medido en Studio: un cuerpo de 30 studs de ancho cruza de un punto de aparición al otro). A cada lado hay una plataforma de 6 de alto con una rampa en cada punta, a la que llega cualquier tipo de piernas. Son 60 Parts. Es una herramienta de prueba, no el diseño de la Arena de la Fase 2.

## Cabina en primera persona

El combate se juega desde dentro de la cabina, así que hay 3 interiores, uno por chasis. La tercera persona queda para la llegada del Armazón, la killcam, la destrucción y el hangar.

- No hay ventanas: el Operador ve el exterior en pantallas que llenan el frente de la cabina, alimentadas por los sensores. En la práctica, la cámara de juego es la "pantalla" y el interior es el marco que la rodea.
- Cada interior se reconoce al instante: Ligero con una pantalla grande y curva y poco espacio, Medio con varias pantallas en mosaico tipo cabina de grúa, Pesado con pantallas pequeñas rodeadas de blindaje y más instrumentos físicos.
- El interior también es de mercenario: paneles reparados con polímero impreso, cables a la vista, algún instrumento atornillado después.
- Los brazos cosméticos se ven siempre (arma en la mano derecha, Táctico en el antebrazo izquierdo). Se ven a través de la pantalla, como si los grabara una cámara de hombro, así que el cosmético sigue en pantalla todo el combate.
- Daño en la cabina: estática, líneas de interferencia y pantallas parpadeando. El sistema de pantallas da una excusa natural para estos efectos.
- En primera persona el exterior propio se oculta en local, salvo los brazos. Solo el Operador dentro del Armazón renderiza su interior.
- Presupuesto: 150 Parts por interior como máximo, sin luces con sombra. No cuenta para los demás jugadores porque no se replica en su vista.
- El HUD se dibuja como si estuviera en esas pantallas; su diseño va en el thread de UI/UX. Se inspira en la idea de cabina con pantallas, no en el HUD de ningún juego concreto.

**Cabinas actuales** (`assets/Cockpits`, `CockpitController`; RAccess17 aprobó los tres diseños el 23 de diciembre de 2026). Reemplazan a las del hito 6, que parecían una rendija porque tapaban los cuatro bordes con losas rectas.

- **Parece una pantalla:** un marco fino de esquinas cortadas flota sobre la vista y la imagen se oscurece un poco hacia los lados y arriba (`ScreenShade`). El interior queda oscuro y solo en los bordes.
- **Abajo no hay cabina:** la pantalla sigue hasta el borde. Los postes y el marco se abren hacia afuera en una curva suave, por debajo de la mitad, y dejan libre la silueta del HUD.
- **Tres monitores físicos encendidos,** atornillados arriba: mapa, misión y Módulos. Su contenido está en el cristal (ver [UI/UX](ui-ux.md)).
- **Ligero (Kestrel):** una sola pantalla curva entre dos tubos delgados, esquinas rojas y luz fría. **Medio (Osric):** cabina de grúa, con cables, interruptores y relojes. **Pesado (Vardek):** blindaje en las esquinas, marco grueso con abrazaderas, tuberías y relojes.
- 101 Parts el Ligero, 142 el Medio y 129 el Pesado, a 0,3 studs de la cámara. Cada pieza se sujeta a su borde o esquina según su profundidad, así que sirve para cualquier proporción de pantalla.
- Se mece un poco con el arma y por debajo del 25 % de blindaje las lámparas, la luz del marco y el cristal de los monitores laten en rojo una vez por segundo. El zoom no la mueve ni la deforma: al estrecharse la vista, `CockpitController` aleja y estira cada pieza para que caiga en el mismo punto, y monta con paneles las carcasas gruesas e inclinadas.
- **Golpe cuerpo a cuerpo** (RAccess17, 23 de diciembre de 2026), con técnica de boxeo: el torso gira 50° hacia atrás con el codo alto y el puño junto al hombro; luego arrancan la cadera y el torso, el hombro se adelanta y el brazo sale el último, hasta pasar 42° al otro lado. En tercera persona es el aviso del ataque. Desde dentro, la vista se echa atrás y se inclina, la cabina se balancea con ella y se ve el brazo entero, del hombro al puño. La vista nunca gira hacia los lados, para que el golpe vaya a donde miras, y todo sigue el ajuste de sacudida. Poses en `WeaponPoses.PUNCH*`, movimiento en `Logic/Melee.pose`.
- En pantallas de menos de 500 píxeles de alto, o con la cabina reducida en Ajustes, queda solo el marco fino y el mapa y la misión se dibujan sobre la vista.
- **Reacciona a los golpes fuertes, no a los pequeños** (RAccess17, 23 de diciembre de 2026; `Logic/CockpitShock`, números en `GameFeel.SHOCK_*`). Cuenta lo que el Armazón pierde en 0,15 s, así que una salva o una escopeta son un solo golpe. Desde el 8 % de su escudo y blindaje juntos, y al máximo con el 30 %: la cabina sale lanzada en el sentido del golpe (desde la derecha, a la izquierda; desde el frente, hacia atrás; desde atrás, hacia adelante; RAccess17, 24 de diciembre de 2026) y vuelve pasándose un poco, los monitores se llenan de estática, caen chispas de una esquina, las lámparas se ponen rojas y unas líneas de interferencia cruzan la vista sin tapar la mira. Dura 0,9 s. Con la Escopeta basta el 1,5 %: a distancia normal llegan pocos perdigones y la cabina no reaccionaba (RAccess17, 23 de diciembre de 2026). El plasma de un dron o una torreta en amenaza I no la mueven. El empujón sigue el ajuste de sacudida de cámara, y nunca parpadea la vista entera.
- Falta la suciedad del entorno.

### Referencia: animación en primera persona de Bungie (GDC 2015)

RAccess17 pidió usar como referencia la charla de David Helsby (Bungie) "The Art of First Person Animation for Destiny", de la GDC 2015 ([GDC Vault](https://gdcvault.com/play/1022297/The-Art-of-First-Person), [video](https://www.youtube.com/watch?v=CXFLu8cityA)). Claude no pudo ver el video, y Polygon, la fuente original de los resúmenes, no se pudo leer. Lo de abajo viene de los resúmenes de [Game Rant](https://gamerant.com/destiny-smooth-fps-boxing/) y [mein-mmo](https://mein-mmo.de/en/warum-spielt-sich-destiny-so-gut-die-tricks-entwickler-153,33071), así que es de segunda mano: si RAccess17 ve la charla y algo no coincide, manda la charla.

| Lo que dijo Bungie | Cómo se aplica en Hardpoint |
| --- | --- |
| Los brazos, el arma y el movimiento de la cámara son lo que más se ve en todo el juego. | Son lo primero que se pule. Cada Arma se diseña por cómo se ve desde la cabina (regla "Armas pensadas para la primera persona"). |
| Una cámara que no se mueve nada se siente flotando; una que sigue cada movimiento del cuerpo marea a cerca del 10 % de los jugadores. Probaron una cámara atada a un corredor real y la descartaron. | Se mantiene lo de "Mareo" en [combate-controles.md](combate-controles.md): balanceo de pasos solo vertical y de 0,3 studs como máximo, y sacudidas con ajuste de intensidad. La cámara sigue los ojos del Armazón (`Vista`), no los huesos animados. |
| Analogía del boxeo: el boxeador adelanta la cabeza para dar impulso y después la corrige de más hacia el otro lado para equilibrarse. Así se ven naturales los golpes y los impulsos. | Para los impulsos del Armazón (dash, aterrizaje, retroceso, golpe cuerpo a cuerpo), el arma y la cámara se adelantan al movimiento y luego lo corrigen un poco de más antes de asentarse. La regla de la UI contra Back, Elastic y rebotes es solo para la interfaz; aquí ese pequeño exceso es intencional y corto. |
| Bajaron el punto de mira respecto a otros shooters para abrir la vista de arriba y de los lados. | No se aplica todavía. Es una decisión de RAccess17 que se prueba en la fase de sensación: cambia dónde se dibuja la mira y dónde converge el disparo. |
| Antes de lanzar una granada, el personaje baja el arma fuera de la vista. Así una sola animación de lanzamiento sirve para todas las armas, en vez de unas 25. | El Táctico, el Hombro, el Núcleo y el cuerpo a cuerpo sacan primero el Arma de la vista, por abajo y en 0,12 s; no la bajan a Descanso, que queda para correr. Así su animación es una sola para cualquier Arma, y mientras actúan no se dispara (decidido por RAccess17 el 21 de diciembre de 2026; antes el Hombro no bajaba el Arma). Desde fuera el Arma no desaparece ni baja: se queda en la mano derecha, y lo que avisa al rival es el brazo izquierdo levantado o el lanzador fuera (RAccess17, 24 de diciembre de 2026). |
| Los animadores tuvieron tiempo para experimentar y pulir. | La sensación de la Fase 0 se ajusta con capturas y mediciones en Studio, como el encuadre de la pose de Disparo en cabina. |



Cada Táctico del MVP tiene un efecto que el rival entiende sin leer nada. Los efectos que ve el enemigo usan el color de equipo del dueño.

| Chasis | Táctico | Efecto visual |
| --- | --- | --- |
| Ligero | Camuflaje | Cada Part de `Visual` pasa a vidrio fino (material Glass) que distorsiona lo que hay detrás, en una oleada de los pies hacia arriba de 0,5 s con un retraso aleatorio pequeño por Part; pierde su color y su pintura, las luces se apagan y no hay sombra. Nunca es invisible del todo: el vidrio dobla lo que hay detrás, igual a cualquier distancia (RAccess17, 24 de diciembre de 2026; antes se aclaraba por debajo de 60 studs), y se nota más cuanto más rápido se mueve. Al terminar se revela todo de golpe, para que el rival lo note al instante. Desde la cabina propia los brazos y el Arma se ven como vidrio más claro. El detalle por chunks triangulares (`CamoChunk`), el clic metálico y el material PanelFotorreactivo quedan para el arte final. ForceField, la primera idea, no se ve en una Part lisa |
| Ligero | Blink | Silueta simplificada (las cajas de la hitbox) que se desvanece en 0.3 s, con un Trail en color de equipo entre origen y destino. Nada de estela arcoíris |
| Ligero | Escaneo | Anillo plano que se expande desde el Armazón y `Highlight` sobre los enemigos revelados |
| Medio | Repulsor | Dos aros de Neon que avanzan y se abren con el cono en 0,3 s, con polvo levantado en el suelo. Muestran hasta dónde llega la onda. El Armazón levanta el brazo izquierdo, con el antebrazo vertical y el puño arriba; en cabina ocupa el tercio izquierdo de la vista. La esfera de ForceField prevista antes no se ve en una Part lisa (comprobado en Studio el 21 de diciembre de 2026) |
| Varios | Hombro (Microcohetes, Cañón de Pulso) | En cabina, el lanzador se asoma por la esquina superior izquierda mientras el Arma está oculta, da un golpe atrás con cada disparo y se retrae fuera de la vista. En los demás Armazones descansa plegado en la espalda, con la boca al cielo; al usarlo sube y gira en pitch hasta quedar sobre el hombro, recula con cada disparo y se vuelve a plegar en 0,5 s. El Cañón de Pulso acumula una luz en la boca mientras carga |
| Medio | PEM | Chispas blanco azuladas; el Armazón afectado apaga sus luces de cabina un momento |
| Medio | Dron dirigido | Dron de Parts (20 como máximo) con luz de equipo y su propia hitbox, porque se puede derribar |
| Pesado | Escudo de Energía | Campo curvo semitransparente con el borde encendido, que sale del emisor, montado fijo en la cara del antebrazo izquierdo que mira al rival con el brazo levantado (`Montaje_Tactico`) (RAccess17, 22 de diciembre de 2026; antes eran placas). Va de naranja a rojo según lo que le queda y parpadea por debajo del 25 %; cada impacto enciende los paneles cercanos. El antebrazo queda paralelo al suelo y cruza el torso, y el brazo derecho recoge el Arma junto al cuerpo, con la boca hacia abajo. Las dos poses son solo de este Táctico. En cabina se dibuja más lejos y casi transparente, para no perder visibilidad |
| Pesado | Barrera | Muro de placas y postes que se clava en el suelo, con una franja de color de equipo |
| Pesado | Embestida | El chasis baja, los pies sueltan chispas y polvo y la cámara tiembla al impactar |

Reglas: máximo unas 50 partículas vivas por efecto, `Highlight` solo para información de combate (Roblox limita cuántos se dibujan a la vez) y ningún efecto de pantalla completa en el jugador que lo recibe, salvo un destello de 0.2 s.

**Objetivo de alto valor (racha PvP).** El que va en racha desde x2 lleva una columna de luz vertical (un Beam en color de equipo) que sale del chasis y se ve por encima de las coberturas, más un ícono sobre la cabina. No usa `Highlight`, para no gastar ese límite. El aviso "NÉMESIS ELIMINADO" es un mensaje del HUD de cabina; su estilo va en el thread de UI/UX.

## Cosméticos

Los cosméticos son la mayor parte del trabajo de arte después del MVP, porque son lo único que compran los Isótopos y la monetización. Hay tres catálogos que no se cruzan ([doc de economía](economia.md)), y cada uno se tiene que distinguir a simple vista.

| Catálogo | Qué incluye | Lenguaje visual |
| --- | --- | --- |
| Básicos (Créditos) | Colores de pintura, calcomanías simples | Limpio y de fábrica: colores lisos, símbolos sencillos |
| Exclusivos (Isótopos) | Brazos, cabinas, accesorios, pinturas animadas, trofeos de bahía | "Ganado en combate": desgaste de batalla, marcas de derribos, piezas recuperadas de enemigos, acentos de luz en el color del Isótopo |
| Premium (Robux) | Packs temáticos de pintura y bahía | Llamativo pero nunca mejor que un exclusivo, para que pagar no parezca superior a pelear |

Reglas:

- Un cosmético no cambia la silueta del chasis ni la hitbox, y no tapa las piezas que el rival necesita leer (Hombro, Táctico, Sistema).
- Brazos y cabinas cosméticos se ven desde la cabina en primera persona, así que son el producto estrella: cada familia de brazos necesita buena pinta vista desde dentro.
- Pinturas animadas: `Texture` con desplazamiento animado o Neon que pulsa en las Parts `Acento`. Nunca partículas permanentes.
- Trofeos de bahía: maquetas hechas con Parts (una pieza de un jefe derrotado, una placa de liga), 60 Parts como máximo cada uno.

## Animación

El reto es que los Armazones son modulares: hay 3 chasis de distinto tamaño, cada uno con sus piernas, más brazos cosméticos de varias familias. Animar cada combinación a mano no escala para un desarrollador solo.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Todo procedural | El código mueve las articulaciones: IKControl para pies, balanceo del torso por velocidad, retroceso por disparo | Funciona con cualquier combinación y pisa bien el terreno; no hace falta saber animar | Mucho código de ajuste; los gestos expresivos (saludos, entrada épica) quedan rígidos |
| B. Todo keyframes | Animaciones hechas en el Animation Editor por clase de pierna y de brazo | Control artístico total | Hay que animar cada clase y cada acción; los pies patinan en pendientes |
| C. Mixto | Piernas y peso procedurales; acciones puntuales (entrada a cabina, emotes, recarga) con keyframes cortos | Lo mejor de ambos: las piernas se adaptan solas y los momentos especiales se ven pensados | Dos sistemas que coordinar |

**Decidido: C.** El caminar es lo que más se ve y lo que más varía entre partes, así que conviene que sea procedural. Los keyframes quedan para pocas acciones que se reutilizan entre todas las partes de una ranura.

Reglas de "peso" para cualquier opción:

- Cada paso pesado: sacudida corta de cámara, polvo en el pie y sonido grave.
- El torso llega tarde a los giros (inercia) y se inclina en los dashes.
- El disparo empuja el brazo y un poco el torso; el arma vuelve a su sitio en unos 0.15 s. El torso y los hombros se echan atrás y giran a un lado distinto en cada disparo (`Recoil.sideOf`), con valores por arma en `Weapons` (`torsoPitch`, `torsoYaw`, `torsoShudder`), para que en ráfaga no se queden quietos.
- Los aterrizajes y el final de un dash hunden la cadera con las rodillas, y un resorte la levanta pasándose un poco (`Logic/AirPose`).
- **Postura de tirador** (RAccess17, 22 de diciembre de 2026, según sus referencias): quieto, el Armazón abre las piernas en A. El pie izquierdo va adelante con la rodilla doblada y el derecho, el del lado del Arma, atrás con la pierna casi estirada. Cada pierna gira entera hacia afuera, rodilla y pie juntos, y la cadera baja y se perfila. De lado conserva la postura y mueve una pierna a la vez; caminando adelante guarda un poco de ella, y al correr vuelve a la zancada normal. Vale en combate, en la vitrina y en el Hangar, y las cajas de impacto de las piernas y el torso la siguen (`GameFeel.STAND`, `Simulation/LegPose`).
- El peso cambia con el chasis: el Ligero da pasos rápidos y cortos, el Pesado pasos lentos con más sacudida. Es el mismo sistema con parámetros distintos.

El Operador a pie usa las animaciones estándar de Roblox. La herramienta `generate_animation` del MCP solo crea animaciones para avatares R15, así que no sirve para los Armazones.

**Dash en carrera.** Al combinar carrera y dash el Armazón sale más lejos. Se tiene que ver caro: llamarada larga de propulsores, el chasis se inclina hacia adelante y al frenar arrastra los pies con chispas y polvo. Después viene una estabilización de 0.6 s: el chasis se asienta, los propulsores humean y se apagan, y el rival lee que es el momento de castigar. Visualmente comunica "máquina pesada empujada al límite", no "robot ágil".

**Recargas toscas y robóticas.** Las manos de un Armazón no están hechas para movimientos finos, así que recargar se parece a hacerlo con un guante de carnaza. Las armas están adaptadas a esa torpeza:

- **Diseño del arma:** cargadores en bloque con asa grande, rieles guía en forma de embudo para meterlos, palancas y botones enormes. Nada de piezas pequeñas que haya que pellizcar.
- **Mano:** 5 dedos, porque el Operador es humano y el Armazón imita su mano. Cada dedo tiene 2 segmentos gruesos, y se mueven en 3 grupos (pulgar, índice y los otros tres juntos). La muñeca tiene sus 3 grados de libertad (ver "Armas a dos manos"), pero la recarga no la anima con giros finos. La mano completa usa unas 12 Parts para que el brazo quepa en sus 25.
- **Animación:** 3 o 4 poses claras unidas con interpolación lineal y velocidad constante, con una pausa corta en cada pose y un pequeño rebote al llegar (el servo se asienta). Por ejemplo: golpe a la palanca, el cargador cae por gravedad, la mano toma uno nuevo del soporte de la cadera, lo empuja por el riel y el arma lo termina de meter.
- **El arma ayuda** (RAccess17, 24 de diciembre de 2026): un arma de este tamaño lleva motores propios. La mano solo trae el cargador nuevo de la cadera y lo deja en la boca del arma; no hay palmada para asegurarlo. El arma suelta el viejo, mete el nuevo y queda lista sola:
  - **Rifle:** la banda de balas sube por la rampa, entra a tirones en la bandeja y el cerrojo, abierto desde el último tiro, mete la primera en la recámara.
  - **Lanzacohetes:** la culata se desliza hacia atrás, gira para tomar un cohete del casete y se cierra. El asa del casete va al lado izquierdo, por donde llega la mano.
  - **Minigun:** la banda sube del tambor y los cañones dan un giro corto.
  - **Escopeta de doble cañón:** se quiebra 50°. Los dos cartuchos van unidos por un culote doble (`CaseBase`): el gastado sale despedido de una pieza, el extractor jala el nuevo, y el arma se cierra y amartilla.
- **Cómo está hecho** (`Data/Reloads`, `Logic/ReloadMotion`, `ReloadFx`). Cada tiempo es una parte de la recarga, así que un Módulo que la acorta acelera todo. Todos ven la recarga de los demás; las cajas de impacto no la siguen. En los modelos, lo que se mueve cuelga de `Rig`: `MagazineJoint`, `ActionJoint`, `FeedJoint`, `BoltJoint`, `BreechJoint` y `HammerJoint`. El Rifle ganó un cerrojo y sube a 27 Parts.
- **El cargador viejo cae al suelo** (RAccess17, 24 de diciembre de 2026). El motor lo saca del arma, y entonces cae, rebota, se acuesta y desaparece a los 2,6 s; hay 6 como máximo a la vez. Lo mueve `FallingPieces` en cada cliente y no la física del motor: con Server Authority, cada corrección del servidor rebobinaba también esas piezas y el cargador volvía a saltar al aire. Es solo visual y no choca con nadie.
- **Vista desde fuera.** En tercera persona cada arma tiene su propia pose de recarga (`outside` en `Data/Reloads`), los dos codos se recalculan y la mano izquierda va a la cadera del Armazón, no a un punto relativo al arma.
- Cada contacto tiene un sonido metálico seco y una sacudida pequeña de cámara. Como la cámara es en primera persona, la recarga se ve de cerca: es uno de los momentos que más vende el peso del Armazón.

## Flujo de trabajo: plugins y MCP de Studio

Claude puede crear Parts en Studio ejecutando Luau con `execute_luau`, ver el resultado con `screen_capture` y generar modelos de primitivas con `generate_procedural_model` ([herramientas del MCP](https://create.roblox.com/docs/studio/mcp)). Lo que no puede hacer es usar los plugins: esos son tu trabajo a mano.

### Quién construye qué

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Todo a mano | Tú construyes cada modelo con F3X y los plugins | Control total y aprendes a construir | Lento; los modelos se vuelven el cuello de botella del proyecto |
| B. Todo Claude por MCP | Claude genera cada modelo con Luau y lo revisa con capturas | Rápido y repetible | Claude no tiene ojo artístico fino; los modelos tienden a verse "correctos pero sosos" |
| C. Claude esboza, tú pules | Claude construye el blockout (Root, Hitbox, Sockets, formas grandes) cumpliendo las reglas; tú añades formas medias y detalle con los plugins | Claude hace lo técnico y repetitivo; tú pones el criterio visual | Requiere ida y vuelta entre ambos |

**Decidido: C.** Las reglas técnicas (nombres, atributos, sockets, colisiones) son fáciles de romper a mano y triviales para un script. El detalle que hace que un modelo no se vea genérico es justo lo que mejor sale de tus manos. Claude además puede ejecutar un validador que revise cualquier modelo (nombres, `PaintZone`, colisiones, conteo de Parts) antes de guardarlo.

### Para qué sirve cada plugin

| Plugin | Tarea en este juego |
| --- | --- |
| F3X Building Tools | Herramienta principal: mover, redimensionar y rotar con incrementos exactos (0.2 / 0.05 studs, 15°) |
| Stravant ResizeAlign | Hacer que dos placas se toquen cara con cara sin huecos; ajustar blindaje sobre la estructura |
| Stravant GapFill & Extrude | Rellenar el hueco entre dos placas en ángulo (biseles, juntas de blindaje) y extruir caras para dar grosor |
| Stravant Model Reflect | Reflejar un brazo o una pierna para tener el lado opuesto |
| Archimedes | Arcos y anillos de Parts: ruedas dentadas, blindaje curvo, tuberías dobladas |
| Brushtool 2.1 | Esparcir rocas, chatarra y escombros en entornos PvE |
| AutoScale Lite | Solo para UI (escalar GUIs a pantallas distintas); se trata en el thread de UI/UX |
| UI Labs | Previsualizar componentes de UI; también del thread de UI/UX |

### Ciclo de una parte nueva

1. Claude crea el blockout por MCP siguiendo la estructura de modelo.
2. Tú lo detallas con los plugins, respetando la paleta y las `PaintZone`.
3. Claude ejecuta el validador y saca capturas desde 4 ángulos y a 100 studs para revisar la silueta. Si es un Arma, también desde la cabina, en Disparo en cabina y en Descanso.
4. El modelo se guarda en el repo con el flujo de syncback de [arquitectura-tecnica.md](arquitectura-tecnica.md#t6-modelos-y-assets).

## Presupuesto de rendimiento

Estos límites son metas iniciales para que el juego corra en un teléfono de gama baja; se ajustan cuando haya mediciones reales. La referencia de Roblox para un dispositivo base es mantenerse por debajo de unas 1,000 llamadas de dibujo y 1,000,000 de triángulos en pantalla ([guía de rendimiento](https://create.roblox.com/docs/performance-optimization/design)).

| Elemento | Límite de Parts visuales | Otros límites |
| --- | --- | --- |
| Chasis (torso y cabina) | 90 (más Arma 27, Táctico 10, Hombro 15) | 1 luz (cabina) |
| Piernas (par) | 60 | Sin luces |
| Sistema | 10 | Sin luces |
| Brazo cosmético (cada uno) | 40, 15 de ellas las falanges de la mano | Partículas solo al disparar |
| Armazón completo | 265 (RAccess17, 24 de diciembre de 2026; antes 250, sin los dedos de las manos), más 150 de cabina interior que solo ve su piloto | 2 luces, sin sombras propias |
| Base común completa (6 bahías) | 5,000 | 20 luces; la bahía es un modelo repetido |
| Enemigo dron | 40 | 1 luz |

**Decidido (A6 = B):** 265 Parts por Armazón (250 hasta que las manos tuvieron dedos, 24 de diciembre de 2026) más 150 de cabina interior. Reemplaza los 150 del doc de mechas. Se valida en Fase 0 con 8 Armazones en pantalla en un móvil de gama baja.

Reglas que ayudan al motor:

- Repetir tamaños, colores y materiales: Roblox agrupa al dibujar las Parts idénticas, así que 20 tornillos iguales cuestan menos que 20 distintos.
- `StreamingEnabled` activo en todos los places, para que el móvil solo cargue lo cercano.
- `CastShadow = false` en todo detalle menor de 1 stud.
- La base usa el mismo modelo de bahía 6 veces (clonado de `assets/`), con tamaños, colores y materiales repetidos para que el motor los agrupe.
- El validador de modelos rechaza cualquier parte que supere su límite.

## Terminología

El juego usa nombres propios para no depender de los de Titanfall. La columna de código fija cómo se llama cada cosa en el repo, en inglés, para que Claude Code sea consistente aunque la UI cambie de idioma.

| En el juego | Qué es | En el código | Se evita |
| --- | --- | --- | --- |
| Armazón | El mecha | `Frame` | Titan, Mech como nombre propio |
| Operador | El jugador | `Operator` | Pilot |
| Créditos | Moneda principal | `Credits` | Cash, Coins |
| Planos | Desbloquean partes | `Blueprint` |  |
| Isótopos | Moneda de cosméticos que solo se gana peleando | `Isotopes` |  |
| Capacidad de Reactor | Límite de peso de la build en PvP | `ReactorCapacity` |  |
| Núcleo | Habilidad que se llena peleando | `Core` | Overdrive |
| Despliegue | Llamar y subir al Armazón | `Deploy` | Titanfall, "caída" |
| Hangar | Donde se personaliza el Armazón | `Hangar` |  |
| Taller | Donde se fabrican partes; desde el hito 3b es parte del Hangar | `Hangar` |  |

Armazón, Operador y Créditos ya venían propuestos en la visión; el resto es propuesta nueva de este documento.

## Decisiones

Cinco decisiones cierran este documento. Las recomendaciones están explicadas en cada sección.

| # | Decisión | Opciones | Recomendación |
| --- | --- | --- | --- |
| A1 | Tono visual | A. Maquinaria de obra militar · B. Militar limpio · C. Juguete premium | A |
| A2 | Formas permitidas | A. Solo primitivas · B. Primitivas + pocos Unions reutilizados · C. Unions libres | B |
| A3 | Animación | A. Procedural · B. Keyframes · C. Mixto | C |
| A4 | Quién construye los modelos | A. RAccess17 a mano · B. Claude por MCP · C. Claude esboza, RAccess17 pule | C |
| A5 | Terminología | Aceptar la tabla o cambiar nombres concretos | Aceptar |

**Decidido por RAccess17 el 14 de diciembre de 2026:** A1 = A (con el lore de mercenarios y cabinas sin ventanas), A2 = B, A3 = C, A4 = C, A5 = aceptar. A6 = B.

**A6:** decidido B, 265 Parts por Armazón más 150 de cabina interior. Todas las decisiones de arte están cerradas.

## Fuentes

- [Design for performance, Roblox Creator Docs](https://create.roblox.com/docs/performance-optimization/design)
- [Connect to the Roblox Studio MCP server, Roblox Creator Docs](https://create.roblox.com/docs/studio/mcp)
- [Hardpoint: visión y loop principal](vision.md)
