# Hardpoint: mechas y partes

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/YcF9Lr1Y7huXDW6Tb9bwUT). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

Un Armazón parte de un chasis (Ligero, Medio o Pesado), que fija su cuerpo y decide qué habilidades puede llevar. Sobre él se eligen piernas, Arma, Táctico y Hombro; todo cuesta Capacidad de Reactor, con un límite igual para todos, así que nadie puede apilar lo mejor.

## Estructura del Armazón

| Ranura | Qué define | Tipo | Fase |
| --- | --- | --- | --- |
| Chasis | Integridad, hitbox, peso base, clase de peso y catálogo de Tácticos, Hombros, Núcleos y pasivos permitidos | Base | MVP |
| Piernas | Velocidad, cargas de dash, Carga y Estabilidad. Se escalan al tamaño del chasis | Sidegrade | MVP |
| Arma | Se sostiene en la mano derecha; disparo principal. Cualquier chasis | Sidegrade | MVP |
| Táctico | Montado en el antebrazo izquierdo, con recarga. Según chasis | Sidegrade | MVP |
| Hombro | Ordnance con recarga (cohetes, mortero, cañón). Según chasis | Sidegrade | MVP |
| Pasivo de torso | 1 a elegir entre 2 por chasis. No cuesta CR | Sidegrade | Fase 2 |
| Ajustes | Ventaja y desventaja; 1 en Piernas, Arma, Táctico y Hombro | Sidegrade | Fase 2 |
| Cosméticos | Brazos, cabina y accesorios, al estilo de la personalización de Halo: Reach. Sin estadísticas ni CR | Cosmético | Fase 2 |
| Núcleo | Habilidad que se llena peleando. Según chasis | Sidegrade | Fase 3 |

Controles: Disparo, Táctico, Hombro, Dash, Salto y Núcleo; el botón de Núcleo solo aparece cuando está cargado. El torso no tiene habilidad activa: su identidad viene del catálogo del chasis y del pasivo.

## Chasis

Tres chasis al lanzar. Un cuarto solo si cubre un hueco claro, porque cada chasis trae su hitbox, sus animaciones y su catálogo.

| Chasis | CR | Peso | Integridad | Hitbox | Idea de juego |
| --- | --- | --- | --- | --- | --- |
| Ligero | 24 | 25 | 3000 | Pequeña | Flanquear, entrar y salir |
| Medio | 32 | 35 | 4000 | Media | Versátil, sostiene la línea |
| Pesado | 38 | 55 | 5400 | Grande | Aguantar y negar zonas |

El chasis también multiplica la velocidad y la recarga del dash que dan las piernas: Ligero ×1.15, Medio ×1 y Pesado ×0.85 (valores iniciales de la spec de combate).

Catálogo por chasis (en negrita, lo que entra en el MVP):

| Chasis | Tácticos | Hombros | Pasivos de torso (Fase 2) | Núcleo (Fase 3) |
| --- | --- | --- | --- | --- |
| Ligero | **Camuflaje óptico**, Pulso de escaneo, Blink | **Microcohetes**, Humo | Dash más rápido; invisible al radar | Sobremarcha (movimiento) |
| Medio | **Repulsor**, Pulso EMP, Dron dirigido | **Microcohetes**, **Cañón de Pulso** | Autorreparación fuera de combate; menos retroceso | Fuego concentrado (daño) |
| Pesado | **Escudo de Placa**, Barrera desplegable, Embestida | **Mortero**, **Cañón de Pulso** | Blindaje trasero; inmune al empuje | Bastión (escudo) |

Los nombres de Núcleo son provisionales y no copian los de Titanfall. El Camuflaje óptico solo funciona a distancia (más de 60 studs), dura pocos segundos y se rompe al disparar, para que no sea frustrante en PvP.

### Tácticos por chasis

Cada chasis tiene 3 Tácticos exclusivos que refuerzan su papel. El MVP trae uno por chasis y el resto llega en Fase 2 y Fase 3.

| Táctico | Chasis | Qué hace | Papel | Fase |
| --- | --- | --- | --- | --- |
| Camuflaje óptico | Ligero | Casi invisible a distancia unos 4 s; se rompe al disparar; el aim assist lo ignora | Flanquear | MVP |
| Pulso de escaneo | Ligero | Revela a los enemigos en 120 studs a través de paredes durante 3 s, para todo el equipo | Información | Fase 2 |
| Blink | Ligero | Teletransporte corto en línea de vista; deja una estela del color del equipo que delata dónde terminó | Movilidad | Fase 3 |
| Repulsor | Medio | Onda que empuja Armazones y desvía proyectiles simulados; también te impulsa | Control | MVP |
| Pulso EMP | Medio | Granada que ralentiza y bloquea el Táctico enemigo por 3 s | Control | Fase 2 |
| Dron dirigido | Medio | Apuntas a un aliado y el dron vuela hacia él a repararlo; doble pulsación y regresa a repararte a ti. Se puede derribar | Apoyo | Fase 3 |
| Escudo de Placa | Pesado | Bloquea daño frontal mientras se mantiene; se agota y se recarga | Aguantar | MVP |
| Barrera desplegable | Pesado | Muro fijo que bloquea disparos por ambos lados durante 8 s | Negar zonas | Fase 2 |
| Embestida | Pesado | Carga corta hacia adelante que empuja y derriba al primer Armazón que golpea | Cerrar distancia | Fase 2 |

El Dron dirigido no necesita IA: solo vuela hacia el objetivo elegido. El Blink valida en el servidor la distancia y la línea de vista para que no atraviese paredes. Las duraciones son iniciales; los números finales los fija la spec de combate.

### Banco de ideas para después

Tácticos que RAccess17 quiere guardar para futuras temporadas o para cambiar alguno si no funciona en playtests.

| Idea | Chasis sugerido | Qué hace |
| --- | --- | --- |
| Señuelo holográfico | Ligero | Copia que corre y dispara sin hacer daño |
| Bengala de interferencia | Ligero | Rompe el fijado de misiles que vienen hacia ti |
| Estática | Ligero | Llena de ruido la pantalla de un enemigo 1 o 2 s |
| Marcador de objetivo | Medio | El equipo hace más daño al enemigo marcado |
| Pulso de recarga | Medio | Acelera las recargas de Tácticos aliados cercanos |
| Granada de humo con estática | Medio | Bloquea vista y radar en una zona |
| Pisón sísmico | Pesado | Onda corta que aturde a los Armazones cercanos |
| Blindaje reactivo | Pesado | 50% menos daño por 3 s, pero más lento |
| Ancla gravitatoria | Pesado | Zona que ralentiza enemigos |
| Torreta desplegable | Pesado | Torreta fija que dispara al enemigo más cercano |

Descartado: Gancho de anclaje (no encaja).

## Estadísticas

El hangar muestra 6 estadísticas, todas derivadas de lo instalado.

| Estadística | Qué mide | De dónde sale |
| --- | --- | --- |
| Integridad | Vida total | Chasis |
| Velocidad | Studs por segundo caminando | Piernas, reducida si el Peso supera la Carga |
| Dash | Cargas y segundos de recarga | Piernas |
| Estabilidad | Resistencia al aturdimiento y al empuje | Chasis + piernas |
| Peso / Carga | Peso total frente a lo que aguantan las piernas | Peso: suma de todo. Carga: piernas |
| Capacidad de Reactor | Presupuesto usado frente al límite (100) | Suma del CR de cada parte y Ajuste |

Armas, Tácticos y Hombros tienen su propia ficha (daño, alcance, cadencia, recarga, Seguimiento del Arma). Esos números los fija la [spec de combate](combate-controles.md); aquí solo se definen CR y peso.

## Capacidad de Reactor y peso

El límite de Capacidad de Reactor (CR) es 100 para todos, en PvE y en PvP. Una build que funciona en una misión también es legal en la arena.

- **CR es el límite duro.** Si la suma pasa de 100, el hangar no deja desplegar.
- **El peso es un límite blando.** Pasarse de la Carga de las piernas frena, pero no prohíbe.
- **Ajuste de diseño:** con lo más caro de cada ranura la suma pasa de 100. Ninguna build tiene lo máximo en todo.

```
Velocidad = VelocidadPiernas * (1 - min(0.30, 0.01 * max(0, Peso - Carga)))
```

Cada punto de peso sobre la Carga quita 1% de velocidad, hasta 30%, y alarga la recarga del dash en la misma proporción. No hay niveles de parte: una parte rinde igual en PvE y en PvP.

## Partes del MVP

El MVP trae 15 piezas: 3 chasis, 3 piernas, 3 Armas, 3 Tácticos y 3 Hombros. Los números son iniciales y se ajustan en playtests.

| Parte | Ranura | CR | Peso | Rasgo |
| --- | --- | --- | --- | --- |
| Piernas Digitígradas | Piernas | 18 | 12 | Velocidad ×1.2, dash 3 cargas, Carga 65, Estabilidad baja |
| Piernas Bípedas | Piernas | 22 | 18 | Velocidad base, dash 2 cargas, Carga 82 |
| Piernas Reforzadas | Piernas | 24 | 26 | Velocidad ×0.85, dash 1 carga, Carga 120, Estabilidad alta, salto bajo |
| Rifle de Asalto | Arma | 14 | 12 | Daño constante a media distancia |
| Escopeta Pesada | Arma | 16 | 16 | Ráfaga fuerte a corta distancia |
| Lanzacohetes | Arma | 20 | 22 | Daño en área, recarga larga |
| Repulsor | Táctico | 10 | 8 | Onda que empuja Armazones y desvía proyectiles simulados; también impulsa al usuario |
| Camuflaje óptico | Táctico | 12 | 6 | Casi invisible a distancia por pocos segundos; se rompe al disparar |
| Escudo de Placa | Táctico | 10 | 16 | Bloquea daño frontal mientras se mantiene; se agota y se recarga |
| Microcohetes | Hombro | 10 | 8 | Salva corta de cohetes guiados |
| Cañón de Pulso | Hombro | 14 | 14 | Disparo cargado de alto daño |
| Mortero | Hombro | 14 | 18 | Tiro parabólico en área, para negar zonas |

Las velocidades son relativas a las Bípedas. Las piernas también se distinguen por la altura de salto y la velocidad al correr; todos los valores exactos (studs/s, salto, distancia de dash) los fija la spec de combate. Las Piernas Reforzadas toman el papel de tanque que tenían las orugas, pero siguen siendo bípedas: robustas, con postura abierta y pistones a la vista.

Builds de ejemplo:

| Build | Piezas | CR | Peso / Carga | Resultado |
| --- | --- | --- | --- | --- |
| Inicial | Medio, Bípedas, Rifle, Repulsor, Microcohetes | 88 | 81 / 82 | Equilibrada, 12 CR libres para Ajustes |
| Cazador | Ligero, Digitígradas, Escopeta, Camuflaje, Microcohetes | 80 | 67 / 65 | Muy rápida, 2% más lenta por sobrepeso |
| Fortaleza | Pesado, Reforzadas, Rifle, Escudo, Cañón de Pulso | 100 | 123 / 120 | Tanque, sin CR para Ajustes |
| Artillero | Medio, Reforzadas, Lanzacohetes, Repulsor, Cañón de Pulso | 100 | 105 / 120 | Mucho daño a distancia, lenta |
| Tanque lento | Pesado, Bípedas, Rifle, Escudo, Mortero | 98 | 119 / 82 | Legal, pero pierde 30% de velocidad |
| Inválida | Pesado, Reforzadas, Lanzacohetes, Escudo, Mortero | 106 | 137 / 120 | El hangar no deja desplegar |

El jugador empieza con la build Inicial ya fabricada. El resto llega como planos del combate (D2 = C).

## Ajustes (Fase 2)

Los Ajustes dan la profundidad de builds y cuentan en PvP, así que se balancean igual que una parte.

- **Uno por ranura**, en Piernas, Arma, Táctico y Hombro: máximo 4 por build.
- **Siempre ventaja y desventaja.** Cuestan de 2 a 6 CR y tienen peso.
- **Genéricos por ranura.** "Cañón largo" sirve para cualquier Arma.
- **Origen:** cada parte tiene una ranura de Ajuste que se desbloquea con Créditos (precios en [economia.md](economia.md)); los Ajustes genéricos salen como planos de PvE, se fabrican una vez y se asignan en cada loadout. A revisar al empezar la Fase 2.
- **Vigilancia:** si un Ajuste aparece en más de la mitad de las builds de PvP, se revisa.
- **Sin modelo propio:** se ven como una pieza pequeña o calcomanía sobre la parte.

| Ajuste (ejemplo) | Ranura | CR | Ventaja | Desventaja |
| --- | --- | --- | --- | --- |
| Cañón largo | Arma | 4 | +15% alcance | −15% Seguimiento del Arma |
| Cargador ampliado | Arma | 3 | +25% cargador | +20% tiempo de recarga |
| Servos ligeros | Piernas | 4 | +8% velocidad | −15% Estabilidad |
| Condensador | Táctico | 4 | −15% recarga del Táctico | −15% de efecto |
| Tubos extra | Hombro | 3 | +1 proyectil por salva, con menos daño por proyectil (la salva sube 5% como máximo) | +15% recarga del Hombro |

Los porcentajes respetan los rangos seguros de la spec de combate: el DPS sostenido nunca cambia más de 5% y las cargas de dash no se modifican con Ajustes.

## Fabricantes

Cada pieza pertenece a uno de 3 fabricantes ficticios, y cada fabricante corresponde a un chasis. El fabricante decide el lenguaje visual, no el poder.

| Fabricante (provisional) | Chasis | Lenguaje visual |
| --- | --- | --- |
| Kestrel Dinámica | Ligero | Ángulos agudos, placas delgadas, espacio negativo, acentos de luz fríos |
| Taller Osric | Medio | Industrial medio, paneles con bisel, cables a la vista |
| Forja Vardek | Pesado | Bloques gruesos, remaches, pistones expuestos, franjas naranjas |

Piernas, Armas, Tácticos y Hombros también tienen fabricante, así que una build mezclada se nota de lejos. Sin bono por set. Los nombres los fija el thread de arte.

## Ensamblaje con Parts

Cada pieza es un Model hecho con Parts, con un Attachment `Montaje`. El Armazón se arma alineando cada `Montaje` con el socket de su padre.

- **Ubicación:** `ReplicatedStorage/Assets/MechaParts/<Ranura>/<IdPieza>`, con ids estables en inglés (`chassis_medium_osric`).
- **Chasis:** incluye torso y cabina, y trae sockets para brazos, Hombro y Núcleo, más los brazos y la cabina de serie. La cámara es en primera persona, así que cada chasis necesita también una cabina interior.
- **Piernas escaladas:** cada tipo de pierna se modela una vez y se escala con `Model:ScaleTo` según el chasis (por ejemplo 0.85, 1.0 y 1.2). La Carga y la velocidad no cambian con la escala.
- **Brazos cosméticos:** Model aparte con un hombro estándar desde el MVP, para abrir la ranura cosmética en Fase 2 sin rehacer chasis.
- **Arma:** se usa a dos manos (decidido por RAccess17 el 2026-12-14). Se suelda al Attachment `Agarre` de la mano derecha, y la mano izquierda toma el agarre delantero, marcado con el Attachment `Agarre_Apoyo` del arma. El arma tiene una pose de descanso (cruzada en la panza, la que guardan los modelos) y una de disparo (al hombro derecho); las dos están en `src/shared/Data/WeaponPoses.luau`. Los dos brazos llegan a la empuñadura y a `Agarre_Apoyo` con IK de dos huesos, para que cualquier brazo sostenga cualquier arma.
- **Táctico:** `Montaje_Tactico` en el antebrazo izquierdo, como un brazalete.
- **Partes visuales:** `CanCollide`, `CanQuery` y `CanTouch` en falso, `Massless` en verdadero, `CastShadow` en falso en piezas pequeñas.
- **Hitbox:** Parts invisibles por chasis. Mismo chasis, misma hitbox, sin importar piernas ni cosméticos.
- **Pintura:** atributo `PaintZone` (`Primario`, `Secundario`, `Acento`, `Luz`); calcomanías en Attachments `Calco_1`, `Calco_2`.
- **Presupuesto:** máximo 250 Parts por Armazón (chasis 90, piernas 60, cada brazo 25, Arma 25, Táctico 10, Hombro 15), más 150 para la cabina interior, que solo renderiza su piloto. Decidido en el thread de arte; se valida en Fase 0.

Quién arma el modelo y cómo se replica lo cierra el thread de arquitectura.

## Guardado de builds e inventario

Una build se guarda como ids, nunca como modelo. Todas las piezas se definen en un módulo de datos (`src/shared/Data/MechaParts.luau`).

```lua
chassis_medium_osric = {
    slot = "Chassis",
    manufacturer = "Osric",
    displayName = "Chasis Medio",
    cr = 32, weight = 35, integrity = 4000,
    allowed = {
        Tactical = { "tac_repulsor", "tac_shield" },
        Shoulder = { "sh_microrockets", "sh_pulse" },
        TorsoPassive = { "tp_selfrepair", "tp_lowrecoil" },
        Core = { "core_focusfire" },
    },
    model = "MechaParts/Chassis/chassis_medium_osric",
},
```

```lua
mecha = {
    version = 1,
    blueprints = { chassis_medium_osric = true },
    parts = { chassis_medium_osric = 1 },      -- fabricadas (P4 = A: con 1 basta)
    adjustments = { long_barrel = 1 },
    cosmetics = { arms_osric_std = true },
    activeLoadout = 1,
    loadouts = {
        {
            name = "Inicial",
            slots = { Chassis = "chassis_medium_osric", Legs = "legs_biped_osric",
                      Weapon = "rifle_assault_kestrel", Tactical = "tac_repulsor",
                      Shoulder = "sh_microrockets" },
            torsoPassive = "tp_selfrepair",
            adjustmentsBySlot = { Weapon = "long_barrel" },
            cosmetic = { Arms = "arms_osric_std", Cockpit = "cockpit_osric_std" },
            paint = { Primario = 3, Secundario = 7, Acento = 12, Luz = 2 },
            decals = { Calco_1 = "emblema_04" },
        },
    },
}
```

- **El servidor valida todo:** que cada pieza esté fabricada, sea de su ranura y esté en el catálogo del chasis; que el CR no pase de 100; y recalcula las estadísticas.
- **Cambiar de chasis** vacía Táctico, Hombro, pasivo y Núcleo que no estén en el catálogo nuevo, y el hangar avisa cuáles.
- **Pintura por índice de paleta**, no color libre: mantiene la paleta del juego y permite cosméticos (D3 = A).
- **Una configuración nueva** es copia de la activa. Se distinguen por su número; ponerles nombre necesita el filtro de texto de Roblox y no está hecho.
- **3 loadouts gratis.** Las ranuras 4, 5 y 6 se compran con Créditos (10.000, 30.000 y 80.000 Créd.), nunca con Robux. Ver [consolidacion.md](consolidacion.md).
- **`version` en los datos**, con migración en cada cambio de formato.

## Decisiones

RAccess17 decidió todo lo de esta área el 13 de diciembre de 2026.

| Decisión | Elegido |
| --- | --- |
| P1. Armas | Arma en la mano derecha, Táctico en el antebrazo izquierdo |
| P2. Progresión | Ajustes sidegrade que cuentan en PvP; sin niveles |
| P3. Peso | CR como límite duro y peso como límite blando |
| P4. Fabricar | Una vez, para siempre |
| T1. Torso | El chasis filtra Táctico, Hombro y Núcleo, y da un pasivo a elegir; sin habilidad activa en el torso |
| T2. Brazos | Cosméticos |
| T3. Piernas | Sidegrade, escaladas al chasis, sin orugas |

Consecuencias a vigilar:

- **Economía:** sin niveles, y fabricando cada cosa una sola vez, hacen falta otros gastos de Créditos. Si no alcanza, P4 puede pasar a copias sin romper guardados.
- **Time-to-win leve:** quien juega más tiene más Ajustes; se mitiga con planos comunes fáciles de conseguir.
- **Un Táctico que atrape proyectiles** queda para Fase 3, con nombre propio, porque exige validar impactos contra el estado rebobinado del Táctico.
