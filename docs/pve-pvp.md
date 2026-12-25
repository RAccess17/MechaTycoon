# Hardpoint: modos PvE y PvP

> Spec aprobada por RAccess17 (diciembre de 2026). Origen: [Claude Doc](https://claude.ai/artifact/C31kUBPXuE1HcsDYzoX5eT). Las correcciones de la consolidación ya están aplicadas; el registro está en [consolidacion.md](consolidacion.md).

Este documento define dónde y cómo se pelea. Parte de las decisiones de visión: partes sidegrade con Capacidad de Reactor igual para todos en PvP (D1 = C), el combate da planos y materiales raros (D2 = C) y nada de pay-to-win (D3 = A + B).

## Decisiones

P1, P3 y P6 quedaron resueltas por otras specs. RAccess17 decidió el 13 de diciembre de 2026: P2 = A + B por fases, P4 = C y P5 = B con rating visible. P7 = C en la Fase 1 y D en la Fase 3. Todas las decisiones de esta área están cerradas.

### P1. Dónde se pelea

Roblox no ofrece colas de partida nativas: su matchmaking solo elige servidores públicos y no permite vetar ni separar en grupos. Una cola PvP entre servidores exige MemoryStoreService y servidores reservados con TeleportService, hecho a mano ([docs de matchmaking](https://create.roblox.com/docs/matchmaking), [petición de pools en DevForum](https://devforum.roblox.com/t/server-matchmaking-pools/4802417)).

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Todo en el servidor del Tycoon | Zonas de PvE y una arena PvP dentro del mismo mapa, lejos de las parcelas | Sin teleports; la fábrica sigue produciendo de verdad mientras peleas; partidas instantáneas | El PvP solo junta a los 6 a 8 jugadores del servidor; más carga en móvil |
| B. Todo en places separados | El Tycoon es un lobby; cada misión o partida es un servidor reservado | Servidores de combate livianos; PvP con jugadores de todo el juego | Teleports de 5 a 15 s en cada ida y vuelta; traspaso de datos con bloqueo de sesión; colas vacías con poca población |
| C. Híbrido por fases | PvE en el mismo servidor. PvP empieza como arena del servidor y pasa a un place con cola cuando haya población | Lo simple primero; la cola se construye solo si hace falta | Habrá que migrar el PvP más adelante |

**Resuelta por la [spec de arquitectura](arquitectura-tecnica.md) (T1 = C): un place en las Fases 0 y 1, y un place Arena propio para el PvP desde la Fase 2.** El PvE vive en el place de la base, que ahora es un hangar común sin fábrica (spec de economía). Yo había recomendado esperar a tener unos 150 jugadores concurrentes antes de separar el PvP, porque una cola vacía lo mata. Desgaste con bots reduce ese riesgo: si la cola no se llena en 30 s, la partida arranca con los jugadores que haya y el resto lo cubren unidades IA.

### P2. Formato de las misiones PvE

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Oleadas | Sobrevivir N oleadas crecientes en una arena | Lo más barato de hacer; prueba el combate rápido | Repetitivo a la larga |
| B. Contratos con objetivo | Destruir, defender, escoltar o recuperar en un mapa | Variedad con los mismos enemigos y mapas | Cada objetivo es código y prueba nuevos |
| C. Mundo abierto | Zona grande con enemigos y eventos que aparecen solos | Sensación de mundo vivo | Lo más caro en IA, streaming y balance |

**Decidido: A en la Fase 1 y B en la Fase 3.** RAccess17 pidió explorar una defensa por oleadas y un modo roguelike; eso está en P7.

### P3. Cómo crece el poder en PvE

**Resuelta por la [spec de mechas y partes](mechas-y-partes.md): sin poder vertical.** La Capacidad de Reactor es 100 para todos, en PvE y en PvP, y no hay niveles de parte. Toda build legal en una misión es legal en la arena.

En PvE el progreso viene de tres cosas: más piezas para combinar, Ajustes desde la Fase 2 y niveles de amenaza más altos con mejor botín. La dificultad sube por los enemigos, no porque el jugador necesite números más grandes.

Riesgo a vigilar: el jugador espera sentirse cada vez más fuerte. Aquí esa sensación tiene que venir de la colección y de dominar builds. Los Módulos de misión de P7, bonos que solo duran una misión de PvE, cubren esa sensación sin tocar el CR.

### P4. Modo PvP principal

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Todos contra todos | Gana quien más derribos hace | Funciona con 2 jugadores | Caótico; no premia jugar en equipo |
| B. Equipos de 3 | Dos equipos, gana el primero en N derribos | Clásico y claro | Con poca gente los equipos quedan cojos |
| C. Desgaste con bots | Equipos que suman puntos por derribar mechas rivales y unidades IA de la arena | Los bots llenan el mapa aunque haya 4 jugadores; reutiliza los enemigos de PvE | Los bots consumen servidor; hay que balancear puntos |
| D. Duelos 1v1 | Desafío directo entre dos jugadores | Trivial de montar en la arena del servidor | No sostiene una sesión larga |

**Decidido: C, Desgaste con bots,** con Todos contra todos como segundo modo (RAccess17, 14 de diciembre de 2026) y duelos 1v1 como extra. Más modos llegarán después.

### P5. Matchmaking y ligas

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Solo casual | Sin ranking | Cero trabajo | Sin meta a largo plazo |
| B. MMR oculto | Un rating interno que reparte equipos parejos | Partidas más justas sin presión | Poco visible para el jugador |
| C. Ligas visibles por temporada | Rangos con reinicio periódico | Retención fuerte | Necesita mucha población y anti-trampas |

**Decidido: B, con dos números separados.** Un MMR oculto y puro que solo sirve para emparejar, y Puntos de Liga visibles, como las copas de Clash Royale. Las reglas de liga están en la spec de economía.

### P6. Qué da el PvP

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Lo mismo que PvE | Planos y materiales al mismo ritmo | Cada jugador elige cómo progresar | Incentiva farmear PvP con cuentas alternas o pactos |
| B. Materiales y cosméticos | Materiales raros con tope diario, insignias y pinturas de PvP; los planos salen sobre todo de PvE | El PvP no es obligatorio para progresar y es difícil de abusar | Menos razón para jugar PvP si no te gusta competir |
| C. Solo cosméticos | El PvP no da progreso | Imposible de abusar | Rompe el pilar "la fábrica alimenta el frente" en PvP |

**Cambiada a A por RAccess17 el 24 de diciembre de 2026:** el progreso no debe estar bloqueado al PvE. El PvP da la misma experiencia que el PvE, y los [niveles](economia.md#niveles) abren los planos. El abuso se frena con la participación mínima, el bono de puesto solo contra otros Operadores y el pago en proporción de las partidas cortas. Los Isótopos siguen comprando solo cosméticos. Hasta ese día regía B.

### P7. Defensa por oleadas y modo roguelike

De Titanfall se toma solo el principio: un cooperativo por oleadas donde se defiende algo. El objetivo, los nombres y las mejoras son propios.

| Opción | Qué hace | Por qué vale la pena | Costo |
| --- | --- | --- | --- |
| A. Oleadas puras | Sobrevivir 10 oleadas | Lo más barato | Se vuelve repetitivo pronto |
| B. Defensa de un objetivo | Proteger un Relé de energía; los enemigos atacan al Relé o a los Armazones | Obliga a posicionarse y coordinar; da tensión | Rutas de la IA hacia el objetivo y balance del Relé |
| C. Defensa + Módulos de misión | B, y cada 2 oleadas cada jugador elige 1 de 3 bonos temporales | Cada partida se siente distinta; el jugador crece dentro de la misión sin tocar el PvP | Unos 8 módulos y una pantalla de elección |
| D. Modo Incursión | Roguelike: cadena de encuentros al azar con módulos y jefe final; si caes, la incursión termina | Rejugabilidad muy alta | Un modo entero más; necesita jefe y variedad de encuentros |

**Decidido: C en la Fase 1 y D en la Fase 3 o después** (RAccess17, 13 de diciembre de 2026). Los Módulos de misión cubren el riesgo de un PvE plano sin tocar el PvP. La Incursión necesita al jefe y a los enemigos de la Fase 3.

## PvE

El PvE da experiencia, igual que el PvP. Se juega solo o en cooperativo con hasta 4 jugadores del mismo servidor, en una zona de despliegue separada de la base. Las cifras son valores de partida para ajustar en pruebas.

### Despliegue

1. El jugador entra al mecha en la plataforma de su hangar y elige misión en la consola de cabina.
2. Puede abrir un escuadrón: los jugadores del servidor ven la invitación y se unen en 20 s.
3. El mecha cae en la zona con una secuencia de llegada corta (cámara, impacto, polvo). Es el momento épico del pilar de Titanfall, hecho con nuestro propio estilo.
4. Al terminar o fallar, vuelve a su hangar con el botín ya guardado; la pantalla de botín aparece al terminar la misión.

Perder en PvE nunca quita partes ni materiales. Fallar da el 30 % del botín ya ganado en la misión. Cada jugador tiene 2 reapariciones por misión, cada una con la llegada desde el cielo; al agotarlas pasa a espectador. Como el blindaje no se regenera solo, cada arena tiene 2 estaciones de reparación. El auto-disparo opcional y la asistencia de apuntado más fuerte (valores PvE de la spec de combate) solo funcionan en PvE.

### Enemigos

Toda la IA corre en el servidor. Tope de 30 enemigos activos a la vez para cuidar móvil.

**Cerebro de los enemigos** (decidido por RAccess17 el 21 de diciembre de 2026). RAccess17 quiere enemigos más listos y amenazantes, con redes neuronales a futuro. Se eligió la opción A:

- Cada enemigo decide a través de un módulo de cerebro con entradas y salidas fijas: lo que percibe entra y una acción sale.
- En la Fase 1 ese cerebro es IA por utilidad: cada enemigo puntúa opciones (atacar, flanquear, cubrirse, ir a por el Relé) y elige la mejor.
- Desde la Fase 3 se puede cambiar el cerebro de un enemigo por una red neuronal entrenada fuera de Roblox, sin tocar el resto del código. Los candidatos son el Artillero y el jefe.
- Las reglas de juego limpio de abajo se aplican fuera del cerebro, así que valen igual con utilidad o con red.

Se descartaron:

- una red solo para el mecha hostil en la Fase 1, porque necesita entrenamiento y datos que aún no existen;
- redes para todos los enemigos desde el primer hito de misión, porque retrasaría el loop y un dron no gana nada con una red.

**Juego limpio** (pedido por RAccess17 el mismo día: listo y amenazante, pero nunca injusto). Valores de partida para afinar en playtest; viven en `src/shared/Data/Enemies.luau`.

| Regla | Qué hace | Valor inicial |
| --- | --- | --- |
| Tiempo de reacción | Desde que un enemigo ve a un Armazón hasta su primer ataque hay una espera | 0,7 s en amenaza I, 0,55 s en II, 0,4 s en III, 0,35 s en IV |
| Turnos de ataque | Cada jugador tiene un número máximo de enemigos que pueden atacarlo a la vez. Los demás se reposicionan, lo rodean sin disparar o atacan al Relé | A distancia (torretas y mechas): 2 por jugador en I y II, 3 en III y IV. Drones disparándole: 2, 3, 3 y 4. Drones disparando al Relé: 2, 3, 4 y 4 |
| Probabilidad de fallar | Ningún disparo enemigo acierta seguro. La puntería empieza baja y sube mientras sigue al mismo objetivo; el dash la reinicia | Del 30 % al 70 % de acierto en 2 s siguiéndolo; × 0,5 contra un Armazón en dash |
| Fuera de la vista | Un enemigo que está detrás del jugador o fuera de su campo de visión espera más antes de su primer ataque | +0,5 s de reacción |
| Aviso antes del golpe fuerte | Todo ataque fuerte se anuncia (ver "Avisos claros" abajo) | Láser de 0,5 s en torretas |

| Enemigo | Fase | Rol | Qué le enseña al jugador |
| --- | --- | --- | --- |
| Dron de enjambre | 1 | Grupos rápidos y frágiles que rodean al mecha y le disparan plasma | Apuntar y moverse a la vez; devolver disparos |
| Torreta fija | 1 | Disparo a distancia desde posiciones elevadas | Usar cobertura y el dash |
| Mecha ligero hostil | 1 | Esquiva y flanquea; es el enemigo élite de las oleadas | Duelos parecidos al PvP |
| Artillero pesado | 3 | Lento, blindado al frente, débil por detrás | Rodear y usar el movimiento |
| Jefe de contrato | 3 | Mecha grande con fases y ataques telegrafiados | Coordinar un escuadrón |

Los enemigos se construyen con Parts como los mechas del jugador y usan la paleta de una facción hostil propia. El nombre y el estilo de esa facción se deciden en el thread de Arte y modelos.

Reglas para los enemigos, alineadas con la spec de combate:

- **Hitboxes simples, separadas del modelo.** Dron: 1 caja. Torreta: 2 cajas (base y cabezal, este con +50 % de daño). Mecha ligero hostil: las 6 cajas de zona del chasis Ligero. Artillero pesado: las 6 cajas del Pesado, con el núcleo trasero como punto débil. Todas llevan la etiqueta AimTarget.
- **Avisos claros.** En primera persona se ve menos alrededor, así que todo ataque fuerte se anuncia: las torretas muestran un láser 0,5 s antes de disparar y los cohetes enemigos son proyectiles del servidor que se esquivan con dash.
- **Daño recibido legible.** Los enemigos activan el mismo indicador direccional de daño que en PvP.

### Misiones de la Fase 1: Defensa

- Una arena con 10 oleadas. El escuadrón defiende un Relé de energía (nombre provisional) en el centro; si el Relé cae, la misión falla.
- Los drones, las torretas y los mechas ligeros hostiles reparten el fuego entre el Relé y los jugadores.
- Cada 5 oleadas aparece un mecha ligero hostil; la oleada 10 trae dos.
- Entre oleadas hay 20 s de pausa para reparar en las estaciones.
- Cada jugador elige 1 de 3 Módulos de misión al caer y tras varias oleadas, más seguido en las amenazas altas.
- Escalado por jugadores: +60 % de vida y +40 % de enemigos por cada jugador extra del escuadrón.
- Cuatro niveles de amenaza (I a IV; RAccess17 añadió la IV el 23 de diciembre de 2026). Cada nivel sube vida, daño y número de enemigos, y mejora el botín. El nivel II se desbloquea al completar el I, y así sucesivamente; quien gana en III sin tener la II desbloquea la IV.
- Duración objetivo: de 8 a 12 minutos por partida.
- **Versión del hito 5a de la Fase 1** (22 de diciembre de 2026; `Data/Missions`, `Data/Enemies`). Cambia lo que sigue del hito 2:
  - **Oleadas:** drones siempre, torretas desde la 3, un mecha hostil en la 5 y dos en la 10. Topes: 7 torretas y 4 mechas hostiles, 30 drones y torretas a la vez.
  - **Amenaza:** la elige quien abre el escuadrón, entre las que tiene desbloqueadas. Los demás se unen aunque no la tengan y cobran su botín (RAccess17).
  - **Entrar a mitad:** con lugar en el escuadrón, quien despliega durante una misión cae al terminar la oleada (RAccess17). Cobra las oleadas que peleó.
  - **Salir y volver** (RAccess17, 23 de diciembre de 2026). Quien pierde la conexión conserva su lugar 3 minutos. Al desplegar otra vez cae enseguida con las reapariciones, los Módulos, el blindaje y las oleadas que tenía, y nada más. Si nadie más puede pelear, la misión lo espera ese tiempo con la arena vacía, y la oleada en curso empieza de nuevo; el daño al Relé se queda. Solo vale en el mismo servidor: si no queda nadie, Roblox lo cierra y la misión se pierde. Quien se quedó sin reapariciones no vuelve. Abandonar con Tab no paga nada y es definitivo.
  - **Torreta:** cae del cielo sobre una cobertura, 900 de vida, cabezal +50 %. Láser de 0,5 s antes de cada disparo; si te escondes o te camuflas, lo pierde. 260 por disparo, 25 al Relé. Su acierto sigue las reglas de juego limpio.
  - **Mecha ligero hostil:** un bot con la build de `Enemies.ELITE`. Cae lejos de los jugadores, rodea las coberturas (`Logic/Steering`) y reparte el fuego: va a por el Relé si no ve a nadie, y a ratos aunque vea. Cada uno ocupa un turno de ataque a distancia; las torretas usan los que sobran.
  - **Reparación:** 2 estaciones (`REP-01` y `REP-02`): 8 % del blindaje por segundo tras 3 s sin daño.
  - **Relé:** 8.000 de Integridad.
  - **Duración medida** en Studio, un jugador en amenaza I: 5 min 20 s con puntería perfecta; con un piloto automático mediocre, 8 oleadas en 5 min 13 s.
  - **Arena:** refinería en ruinas, un modelo del repo que el servidor coloca al iniciar; ver [dirección de arte](direccion-arte.md).
- **Drones de plasma y amenaza IV** (RAccess17, 23 de diciembre de 2026). Cambia lo que sigue. Los números son de partida.
  - **Por qué:** en solitario era casi imposible derribar a todos antes de que se estrellaran, y ese daño no se podía evitar. El ataque kamikaze queda libre para otro enemigo futuro.
  - **Dron:** rodea a su objetivo a 70 studs, sin acercarse a menos de unos 32, y dispara plasma desde 120. Se detiene y brilla 0,55 s antes de cada disparo: es el aviso y el mejor momento para derribarlo. Espera unos 2,5 s entre disparos. Si no puede atacar a un jugador, rodea el Relé y le dispara.
  - **Plasma:** vuela recto a 120 studs/s. Quita 110 a un Armazón (la mitad en dash) o 20 al Relé. Apunta un poco por delante de quien se mueve, más cuanto mayor es la amenaza (30, 50, 70 y 90 %). El Escudo de Energía lo detiene.
  - **Repulsor:** devuelve el plasma hacia donde miras. Devuelto, hace 260 en 9 studs, suficiente para derribar un dron en amenaza I.
  - **Oleadas:** de 5 a 15 drones, un cuarto menos que antes, porque ya no se destruyen solos.
  - **Amenaza IV:** vida ×2,4, daño ×1,8, cantidad ×1,8. Está pensada para builds rotas con 10 Módulos. Paga ×1,5 Créditos y ×1,5 de experiencia.
- **Versión del hito 2 de la Fase 1** (21 de diciembre de 2026; números en `Data/Missions` y `Data/Enemies`):
  - **Contenido:** 10 oleadas de solo drones (de 6 a 24) en amenaza I desde el hito 3a (eran 3). Si todo el escuadrón está en su primera misión, solo 5. Las torretas, el mecha hostil y las demás amenazas llegan en el hito 5. Medido en Studio: las 5 oleadas duran unos 2 min 15 s; las 10 deberían rondar los 5 minutos, por debajo de los 8 a 12 que pide la spec.
  - **Escuadrón:** el primero que mantiene DESPLEGAR en la plataforma de la base abre el escuadrón. Los demás tienen 20 s para unirse, hasta 4. Hay una sola misión a la vez por servidor; con una en curso, quien mantiene DESPLEGAR queda en cola y entra con el siguiente escuadrón.
  - **Despliegue:** todos caen en la arena. La primera oleada llega a los 6 s, y entre oleadas hay 20 s de pausa.
  - **Relé:** 6000 de Integridad.
  - **Reapariciones:** 2 por jugador. Sin ellas, mira su chatarra hasta el final.
  - **Final:** la misión falla si el Relé cae o si nadie del escuadrón puede seguir peleando (también si el último en pie sale del juego). El botín se paga en ese momento y sale el Informe. Cada jugador elige redesplegar (sale otra vez desde la arena en cuanto todo el escuadrón ha elegido) o volver a la base. A los 20 s, quien no haya elegido vuelve a su bahía a pie.
  - **Dron de enjambre** (versión anterior a los drones de plasma)**:** 200 de vida (eran 300; RAccess17 la bajó tras su 2PT del 21 de diciembre de 2026, porque ni un cohete lo destruía de un impacto), 40 studs/s en crucero y 70 en picada, vuela a 16 studs del suelo. Se lanza contra un Armazón desde 90 studs y explota a 8 de su centro: 350 a ese Armazón y a nadie más, o 250 al Relé. En picada solo gira 100°/s, así que un dash lo esquiva. Si falla, se rinde a los 2,5 s y espera 2 s.
  - **Juego limpio aplicado:** tiempo de reacción de 0,7 s (+0,5 s si viene por detrás del piloto) y 3 drones a la vez como máximo por jugador. Los demás rodean al jugador a 55 studs o van a por el Relé, según una preferencia distinta para cada dron.
  - **A quién atacan:** nunca a un Armazón destruido ni a uno que aún está cayendo. Al aterrizar, el tiempo de reacción de cada enemigo empieza de cero.
  - **Arena provisional** (`Workspace.ArenaRele`, en el place): ver [dirección de arte](direccion-arte.md).

### Módulos de misión

Solo existen en PvE, duran una misión y no se guardan, se compran ni se intercambian. Se ofrecen al azar y se pueden apilar. Por misión se ofrecen hasta 5 en amenaza I, 7 en II y 10 en III y IV. Las combinaciones rotas se buscan a propósito: el equilibrio lo ponen las amenazas altas, no los límites a la build (RAccess17, 23 de diciembre de 2026). Por eso Salva extendida sale con cualquier Hombro, también los de un solo tiro. Solo se ofrecen módulos que apliquen a la build: Ventilación rápida y Sobrecalentador requieren un arma de calor, así que no salen en el MVP (todas las armas del MVP usan cargador). Valores iniciales:

| Módulo | Efecto |
| --- | --- |
| Blindaje reforzado | +15 % de Integridad |
| Ventilación rápida | −20 % de calor por disparo |
| Recarga táctica | −20 % de recarga del Táctico |
| Carga extra | +1 carga de dash |
| Salva extendida | +2 proyectiles por salva del Hombro |
| Recuperación | Cada derribo repara el 5 % de la Integridad |
| Sobrecalentador | +25 % de daño del Arma por encima del 70 % de calor |
| Escudo del Relé | El Relé recibe un 30 % menos de daño; ayuda a todo el escuadrón |
| Cargador ampliado | +25 % de munición por cargador |
| Recarga rápida | −20 % de tiempo de recarga del Arma |
| Escudo de respuesta | El escudo vuelve 2 s antes |
| Punto débil | +20 % de daño en puntos débiles |

| Reacción en cadena | Lo que derribas explota: 200 de daño en 25 studs |
| Ojiva múltiple | Cada proyectil del Hombro suelta 3 cargas al impactar, con el 30 % de su daño cada una |
| Ciclo de servicio | Cada derribo quita 2 s a la recarga del Hombro |
| Alimentación directa | Cada derribo devuelve el 30 % del cargador |
| Sobrepresión | +3 % de daño del Arma por acierto, hasta 60 %; se pierde tras 1,5 s sin acertar |
| Embestida térmica | El dash hace 300 de daño a lo que pasa a 24 studs, una vez por dash |
| Inercia | +40 % de todo el daño durante 2 s desde que empieza un dash |
| Descarga | Al romperse tu escudo, una onda hace 250 de daño y empuja 25 studs a lo que esté a 45 |

Los ocho últimos los aprobó RAccess17 el 23 de diciembre de 2026: cambian cómo juegas y se potencian entre sí. Repetir uno suma su efecto; en Sobrepresión sube también el tope. Los de Cargador ampliado a Punto débil los aprobó el 22 de diciembre, para que hubiera 10 útiles en el MVP. Reglas aprobadas por RAccess17 el 23 de diciembre de 2026:

- Hay una oferta al caer (no en la primera misión) y otra tras estas oleadas, sin pausar el combate: 2, 4, 6 y 8 en amenaza I; 1, 2, 4, 5, 7 y 8 en II; todas en III y IV.
- Quien no elige en 18 s recibe uno al azar.
- Quien entra a mitad recibe una sola oferta.
- Las mejoras repetidas se suman y las reducciones se multiplican.
- Blindaje reforzado también sube el escudo.

**Hito 5b:** números en `Data/Modules`, reglas en `Logic/Modules`, `ModuleService` los ofrece. Viajan como un atributo de texto en el Root del Armazón, una letra por Módulo (Roblox admite 50 caracteres), y la simulación, el servidor y el HUD leen lo mismo.

### Contratos de la Fase 3

Los contratos reutilizan mapas y enemigos con un objetivo encima: destruir un objetivo, defender un punto, escoltar un convoy o recuperar una carga. Un tablón de contratos rota cada día, y el contrato con jefe es el que da los planos más raros.

### Incursión (modo roguelike, Fase 3 o después)

Una cadena de 5 a 7 encuentros cortos en orden aleatorio (oleada, defensa, emboscada, élite) que termina con un jefe. Entre encuentros se eligen Módulos de misión, así que cada incursión arma una build temporal distinta. Sin reapariciones: si el escuadrón cae, la incursión termina y se cobra el botín de los encuentros superados. Reutiliza mapas, enemigos y módulos; lo nuevo es el encadenado y el jefe.

### Botín

| Tipo | Fuente | Uso |
| --- | --- | --- |
| Plano | Subir de nivel, en PvE o en PvP | Desbloquea fabricar una parte para siempre |
| Créditos | Cada misión y partida; no hay producción pasiva | Fabricar partes, desbloquear Ajustes y ranuras |
| Isótopos | Élites (20 % de ganar 3) y jefes en PvE; partidas PvP | Solo cosméticos; se ganan jugando y nunca se venden |

- Cada jugador del escuadrón recibe su propio botín; nada se reparte ni se roba.
- Costos y tasas: [spec de economía](economia.md). Las partes se fabrican con Créditos. El primer despliegue sube al nivel 2 y da su plano, como parte del tutorial.

### Planos

El jugador empieza con la build Inicial fabricada (Medio, Rifle, Repulsor, Microcohetes, Supercapacitores). Los 7 planos que quedan se abren con los [niveles](economia.md#niveles), ya no según la amenaza (RAccess17, 24 de diciembre de 2026). Una amenaza más alta da más experiencia.

## Mapas

Los mapas se diseñan para Armazones de 22 a 26 studs de alto y hasta 24 de ancho que corren entre 26 y 38 studs/s, con salto corto y sin planeo. Las medidas son de partida y se validan en la Fase 0.

| Mapa | Fase | Tamaño | Diseño |
| --- | --- | --- | --- |
| Arena de oleadas | 1 | Unos 500 × 500 studs | Plana con desniveles de hasta 4 studs, coberturas de al menos 25 studs de alto, 2 estaciones de reparación y 4 puntos de aparición de enemigos |
| Arena PvP | 2 | Unos 600 × 600 studs | Tres carriles con cruces, coberturas altas, sin pisos superiores; dos zonas de llegada por equipo |
| Mapa de contratos | 3 | Unos 1000 × 1000 studs | Zonas conectadas para escolta o defensa; reutiliza piezas de las arenas |

Sin diseño vertical: la altura sirve de cobertura y de punto de torreta, no de camino. La arena de oleadas y los mapas de contratos viven en el place de la base, lejos de las bahías de hangar y con StreamingEnabled. La arena PvP vive en el place Arena.

## PvP

El PvP llega en la Fase 2. Vive en un place Arena aparte, en servidores reservados. Desgaste es el modo principal, Todos contra todos el segundo y los duelos 1v1 un extra.

### Desgaste (modo principal)

- De 2 a 8 jugadores en dos equipos. Si los equipos quedan impares, el equipo corto recibe más unidades IA.
- Puntos: 1 por dron, 3 por mecha IA, 10 por derribar a un jugador. Gana el primer equipo en 150 puntos o el que más tenga a los 10 minutos.
- Reaparición a los 6 s con una nueva caída del mecha en un punto seguro de tu equipo.
- Las unidades IA son las mismas de PvE con menos vida, para que el jugador de PvE reconozca el terreno. Usan el mismo cerebro y las mismas reglas de juego limpio que en PvE (ver "Enemigos"), con los valores de la amenaza I. Los turnos de ataque cuentan por jugador sin importar el equipo, para que un enjambre no remate a un jugador que ya está peleando con otro (RAccess17 llama "PvPvE" a este modo, 21 de diciembre de 2026).
- La partida empieza cuando hay al menos 2 jugadores listos; los que llegan después entran al equipo más corto.

### Todos contra todos (Fase 2)

**Versión corta en la Fase 1** (RAccess17, 24 de diciembre de 2026: para probar el balance con jugadores reales y que el PvP dé progreso). `MatchService`, `Data/Matches`, `Logic/Match`; números de partida.

- **Dónde:** en `ArenaPrueba`, en el mismo servidor de la base, una partida a la vez. Se entra desde la plataforma ARN-01 del patio o desde el menú global.
- **Empieza** a los 10 s, o en cuanto entran todos los del servidor. Quien llega después cae enseguida.
- **Termina** a los 10 derribos de Operadores o a los 6 minutos.
- **Bots** hasta completar 4, con los tres chasis y el nivel 2 de `Bots.SKILL`. Pelean contra todos, también entre ellos. Derribarlos no cuenta para ganar; su daño sí desempata.
- **Al terminar** nadie puede hacerse daño y sale el informe con la tabla. Se elige OTRA PARTIDA o VOLVER A LA BASE en 20 s.
- **Puntos de aterrizaje:** los 2 del place y 6 que añade el servidor.
- Sin MMR, liga ni racha todavía. Pago en la [spec de economía](economia.md#botín-por-actividad).
- **Desarrollo:** `/partida` entra; `/partida 20` deja 20 s a la que está en curso.

**Versión completa de la Fase 2:**

- De 4 a 8 jugadores en la arena PvP. Si hay menos de 4 humanos, mechas IA completan hasta 4 participantes.
- Gana el primero en 15 derribos de jugadores, o quien más tenga a los 10 minutos. Los derribos de bots no cuentan para ganar.
- Reaparición a los 6 s con la llegada, en el punto más alejado de los rivales.
- Clasificación final por derribos, con el daño como desempate. El top 3 cuenta como victoria para la racha, como fija la spec de economía.
- Puntos de Liga por puesto con 8 jugadores: +30, +20, +10, 0, −5, −10, −15 y −20; con menos jugadores se escalan (con 4: +15, +10, +5, −10). Isótopos antes de la racha: 3 al 1.º, 2 al 2.º y 3.º, y 1 al resto con participación. Detalle en la spec de economía.
- **Solo en solitario.** No se puede entrar en party, para evitar que dos amigos se ayuden contra el resto. Las parties juegan Desgaste.
- Desde x2 de racha, el líder aparece marcado como Objetivo de alto valor para todos.

### Duelos 1v1

Desde la terminal de despliegue, un jugador desafía a otro de su servidor y ambos viajan juntos a un servidor reservado del place Arena. Primero en 3 derribos. Sin botín ni Puntos de Liga, solo estadísticas e insignias, para que no se pueda farmear entre amigos.

### Reglas de justicia

1. **Misma build en todos lados.** El CR es 100 en PvE y en PvP. Al entrar a la arena, el servidor vuelve a validar la build guardada: piezas fabricadas, catálogo del chasis y CR de 100 o menos.
2. **Loadouts.** Cada jugador tiene 3 loadouts gratis (hasta 6 comprando ranuras con Créditos) y elige uno antes de cada partida. Cambiar de loadout solo se permite al reaparecer.
3. **Sin efectos de compras.** La Licencia de Operador, los anuncios con recompensa y cualquier compra no afectan nada dentro de la arena.
4. **Autoridad del servidor.** Movimiento con Server Authority de Roblox; las armas instantáneas las reporta el cliente y el servidor las valida rebobinando hasta 250 ms; cohetes y mortero los simula el servidor. Todo según la spec de combate.
5. **Partes nuevas a prueba.** Una parte recién lanzada puede quedar fuera del PvP una semana mientras se mide su balance.

En la arena, la asistencia de apuntado usa los valores de PvP de la spec de combate (solo mando y táctil, sin centrado) y el auto-disparo opcional queda desactivado.

### Qué muestra el HUD a través de paredes

El HUD de visión artificial (recuadros y señales fuera de pantalla) no puede funcionar como un wallhack en PvP. Regla general: **en PvP nada sigue a un rival a través de paredes de forma continua**; solo se muestra dirección o una última posición conocida, por poco tiempo.

| Señal | PvP | PvE |
| --- | --- | --- |
| Recuadro sobre un enemigo | Solo con línea de visión directa | Igual |
| Señal fuera de pantalla por daño recibido | Dirección del atacante durante 3 s, sin distancia ni silueta | Igual |
| Aviso de quien te apunta (`WarningService`) | Dirección de quien está fijando o ya fijó un arma guiada sobre ti, mientras vuelan sus proyectiles, o de quien te tiene en la mira de un arma de francotirador (`glare` en `Data/Weapons`, para la railgun de la Fase 2). Exige línea de visión y solo se le dice al objetivo | Igual |
| Enemigos fuera de la vista que no te apuntan | Nada en el borde: delatarlos castigaba a quien flanquea (RAccess17, 24 de diciembre de 2026) | Solo en el mapa, a menos de 100 studs |
| Marca de equipo (Marcar enemigo) | Última posición vista, fija, durante 5 s; no sigue al rival | Sigue al enemigo marcado |
| Los últimos 3 enemigos de una oleada | No aplica | Marcados en el mapa, para que nadie busque una torreta escondida |
| Fijación de una pieza guiada con el rival a cubierto (hoy no hay ninguna) | Nada sobre el rival: la mira muestra los segundos que quedan, 0,3 s como máximo. Los cohetes sí lo persiguen | Igual |
| Pulso de escaneo (Táctico del Ligero) | Única excepción: revela a través de paredes en 120 studs durante 3 s | Igual |
| Objetivo de alto valor | Marca visible a cualquier distancia, pero solo como pulso de última posición conocida cada 3 s, sin silueta ni recuadro tras paredes | No aplica |
| Relé y aliados | Siempre visibles | Siempre visibles |

- **Camuflaje óptico:** mientras está activo no genera recuadro ni señales, y pausa el pulso de Objetivo de alto valor.
- **Servidor:** el pulso de Objetivo de alto valor lo envía el servidor cada 3 s con la posición de ese momento; el cliente no la calcula por su cuenta. La línea de visión de los recuadros se comprueba en el cliente, así que un tramposo podría ver posiciones que ya recibe; es el mismo límite que se acepta con el Camuflaje.

### Matchmaking

- **MMR oculto (Fase 2):** un rating puro de habilidad que solo sirve para emparejar. No lo mueven la racha ni las bonificaciones.
- **Puntos de Liga (Fase 2):** el número visible, como las copas de Clash Royale. Suben con victorias, racha, dominación y venganza. Hay piso de liga en Bronce, Plata y Oro; una protección de calentamiento de 3, 2, 1 y 0 partidas diarias sin perder puntos según la liga; no se pierden puntos si abandona un aliado; y cada temporada hay un reinicio parcial. La fuente de verdad es la [spec de economía](economia.md).
- **Cola:** desde la terminal de despliegue. Vive en MemoryStoreService, empareja por MMR y abre un servidor reservado del place Arena con TeleportService. El rango aceptado se amplía con la espera; a los 30 s la partida arranca igual con bots.
- **Partidas con muchos bots:** si los bots ocupan más de la mitad de los puestos de jugadores, los Puntos de Liga ganados o perdidos se reducen a la mitad.
- **Abandono:** salir antes de tiempo cuenta como derrota para quien sale. Quien no hace daño real no cobra nada.
- **Guardado:** ProfileStore bloquea la sesión durante el viaje, para no duplicar ni perder progreso. Al entrar a la arena, el servidor vuelve a validar el CR de 100 y la compatibilidad con el chasis.
- **Vuelta:** al terminar, todos regresan al place de la base con su recompensa ya guardada.

### Recompensas de PvP

- Créditos en cada partida.
- Isótopos: 2 por victoria y 1 por derrota con participación, multiplicados por la racha (x1 a x3). Sin tope diario.
- Racha de combate: sube con victorias seguidas, baja un nivel si pierdes con buen desempeño y se degrada un nivel cada 15 min sin PvP. En party empieza en x1 y es compartida.
- Objetivo de alto valor desde x2, Escolta, dominación y venganza dan Isótopos extra; paga el juego, nunca otro jugador. No se pagan entre jugadores que estuvieron en grupo en las últimas 24 h.
- Insignias, pinturas y calcomanías exclusivas de PvP por liga alcanzada.
- El PvP da experiencia para los niveles, igual que el PvE.
- Cifras y reglas exactas: sección "Racha de combate y Puntos de Liga" de la spec de economía.

## Bots y zonas de prueba

Añadido el 21 de diciembre de 2026 a petición de RAccess17: probar combate entre Armazones sin un segundo jugador, y tener ya los Armazones hostiles de las oleadas.

- **Qué es un bot.** Un Armazón completo que maneja el servidor. Usa la misma simulación, cajas de impacto, armas, habilidades y efectos que un jugador (`Shared/Pilots`); solo cambia quién mueve los controles (`BotService`). Lleva el rojo de los enemigos.
- **Cerebro** (`Logic/BotBrain`, valores en `Data/Bots`). Decide cada 0,1 s. Modos:

| Modo | Qué hace |
| --- | --- |
| Quieto | Nada: un muñeco de tiro |
| Lado a lado | Camina 1,4 s a cada lado |
| Quieto y dispara | Apunta y dispara sin moverse |
| Golpea | Camina hasta ti y te golpea cada 2,5 a 4,5 s, sin disparar: para practicar cómo esquivarlo |
| Combate | Se mantiene entre 70 y 120 studs, se mueve de lado, usa dash cada 2,5 a 5 s, dispara el Hombro con la fijación llena y usa el Repulsor si te acercas a 24 studs o le llega un cohete |

- **Juego limpio.** 0,7 s de reacción, como los enemigos. Lo demás depende del nivel del piloto (`Bots.SKILL`; RAccess17, 23 de diciembre de 2026: eran demasiado buenos). Los bots de prueba usan el nivel 1 y el mecha hostil, el de la amenaza de su misión:

  | Nivel | Acierto, a lo largo de 2,5 s | Giro | Proyectiles que esquiva | Ráfaga y pausa |
  | --- | --- | --- | --- | --- |
  | 1 | 15 a 45 % | 120°/s | 35 % | 1,1 s y 0,9 s |
  | 2 | 20 a 52 % | 140°/s | 50 % | 1,4 s y 0,75 s |
  | 3 | 25 a 60 % | 165°/s | 65 % | 1,8 s y 0,6 s |
  | 4 | 30 a 70 % | 200°/s | 80 % | 2,4 s y 0,4 s |

  Contra un dash acierta el 40 % de eso. Un tiro fallado pasa al lado del rival a cualquier distancia; antes el desvío era un ángulo fijo y de cerca pegaba igual. El Hombro espera 3 s al empezar y de 13 a 17 s más entre usos, ya recargado, más en los niveles bajos.
- **Golpe de los bots** (RAccess17, 24 de diciembre de 2026). En combate golpean a quien tengan a 34 studs o menos, casi de frente, a la vista y ya pasada su reacción; nunca al Relé, ni camuflados, ni a la vez que otra habilidad. Entre dos golpes esperan unos 7 s en el nivel 1, 5,5 en el 2, 4,5 en el 3 y 3,5 en el 4, un 30 % arriba o abajo. Los de Escopeta pelean a esa distancia, así que lo usan seguido; los demás, solo si te acercas. Medido en Studio con un Medio: un dash 0,2 a 0,3 s después de que empiecen esquiva 21 de 22, y el Ligero de nivel 1 destruye a un blanco quieto en unos 23 s, como antes.
- **Reaparición:** a los 3 s, donde empezó. Máximo 7, que con el jugador suman los 8 Armazones medidos en cada dispositivo.
- **Arena PvP, abierta a todos.** Desde el 24 de diciembre de 2026 tiene su propia plataforma y se juega por partidas: ver [Todos contra todos](#todos-contra-todos-fase-2).
- **Campo de tiro, abierto a todos.** Se entra por el cartel CDT-01. Tres Armazones diana (Medio quieto a 70 studs, Ligero de lado a lado a 110, Pesado quieto a 150) que nunca pierden Integridad, y el daño por segundo de la ráfaga en el HUD. Desde el 24 de diciembre de 2026 (RAccess17) también tres drones, uno quieto y dos en ronda, y una torreta: no disparan, sí caen y vuelven a los 3 s. Los jugadores ahí no se hacen daño entre sí. En Studio, `/campo` entra como un jugador normal.
- **Área de debug, solo desarrollo** (RAccess17, 24 de diciembre de 2026; antes era la misma sala del campo de tiro). Existe solo en Studio y en el place de pruebas, para las cuentas de `Data/DevAccess`; a ellas el cartel CDT-01 las lleva aquí. Son 1200 × 1200 studs sin paredes, con líneas cada 50 studs y la distancia escrita cada 100. Salirse del borde destruye el Armazón. La construye `DebugService` y se maneja con el panel de zona o con `/debug`, que además te lleva allí si estás a pie:

  | Orden | Qué hace |
  | --- | --- |
  | `/debug bot [ligero, medio o pesado] [cuántos] [distancia] [modo]` | Pone bots delante; hasta 7 |
  | `/debug modo quieto`, `lado`, `dispara`, `guardia`, `golpea` o `combate` | Cambia lo que hacen los bots |
  | `/debug dron` o `torreta [cuántos] [distancia] [quieto, ronda o ataca]` | Pone enemigos; hasta 30 |
  | `/debug limpiar [bots o enemigos]` · `reponer si/no` | Los quita · los que caen vuelven a los 3 s |
  | `/debug equipo ligero, medio o pesado [arma] [hombro]` | Cambia tu Armazón, sin guardar nada |
  | `/debug ir X Z` · `vida 25` | Te mueve desde el centro · deja tu blindaje al 25 % |
  | `/debug invulnerable si/no [bots]` · `recargas si/no` | Quita el daño · quita las recargas |
  | `/debug medir` · `cuenta` | Empieza a contar · dice impactos, daño, derribos y lo recibido |
  | `/debug ayuda` | La lista |

  En Studio, `ServerStorage.DebugConsole` recibe las mismas órdenes desde el MCP (`Invoke("dron 4 60 ataca")`), espera a que terminen y devuelve la respuesta. Los enemigos del campo de tiro y del área son grupos aparte de los de una misión (`EnemyService.Encounter`).
- **Panel de zona** (tecla G, cruceta abajo o el botón de arriba en táctil): volver a la base. En el área de debug añade: poner y quitar bots, su modo, chasis, arma, hombro y Sistema, ponerse ese equipo, invulnerabilidad propia y de los bots, sin recargas, ver cajas de impacto y registro de daño.
- Entrar en una zona saca al jugador del escuadrón o la cola de la misión.
