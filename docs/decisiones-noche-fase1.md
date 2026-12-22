# Decisiones tomadas por Claude (noche del 22 al 23 de diciembre de 2026)

RAccess17 pidió terminar la Fase 1 de forma autónoma y anotar aquí lo que ninguna spec resolvía. Todo es fácil de cambiar: casi siempre es un número en `src/shared/Data`. Cuando apruebes o cambies una, se borra de esta lista.

## H5a: misión completa

| Tema | Qué elegí | Por qué | Alternativas |
| --- | --- | --- | --- |
| Entrar a mitad: pago | Se cobran solo las oleadas peleadas. La victoria (plano, lástima, desbloquear amenaza) cuenta si peleaste al menos la mitad | Evita entrar en la última oleada y cobrar todo | Pago completo; o nunca contar la victoria |
| Entrar a mitad: salir y volver | Quien sale de una misión no puede volver a caer en ella, va a la cola | Si no, salir y entrar devolvería las reapariciones | Permitirlo sin reapariciones |
| Amenaza I, II y III | Vida ×1 / ×1,35 / ×1,7; daño ×0,8 / ×1,1 / ×1,4; cantidad ×1 / ×1,2 / ×1,4 | Un piloto automático mediocre, solo, cae en la oleada 8 de amenaza I con daño ×1 | `Missions.THREATS` |
| Relé | 8.000 de Integridad (eran 6.000) | Con torretas y mecha hostil, un piloto de puntería perfecta lo perdía en la oleada 10 | `Missions.RELAY_INTEGRITY` |
| Torretas | De 2 a 5 por oleada desde la 3, encima de las coberturas; 900 de vida y 260 por disparo | Obligan a moverse y a usar cobertura | `Missions.WAVES`, `Enemies.TURRET` |
| Mecha hostil | Ligero con Escopeta, Camuflaje y Micromisiles. Al Relé le hace el 5 % del daño que haría a un Armazón | Con todo su daño, la Escopeta tiraba el Relé en segundos | Otra build en `Enemies.ELITE` |
| Reparación | 8 % del blindaje por segundo, tras 3 s sin recibir daño; funciona también durante la oleada | Repararse en combate cuesta dejar de pelear y proteger al Relé | Solo entre oleadas |
| Isótopos de élite | 1 Isótopo con 20 % de probabilidad por mecha hostil derribado, ganes o pierdas | La spec daba la probabilidad, no la cantidad | `Economy.ELITE_ISOTOPES` |
| Escuadrón de otra amenaza | Quien gana en III sin tener la II pasa a III | Es lo que implica "cobran el botín de esa amenaza" | Subir de una en una |
| Primera misión | 5 oleadas: la quinta trae un mecha hostil | Cierra la primera misión con un duelo | Quitarlo de la oleada 5 corta |

## H5b: Módulos de misión

| Tema | Qué elegí | Por qué | Alternativas |
| --- | --- | --- | --- |
| Cuándo se ofrecen | Al caer en la arena y tras las oleadas 2, 4, 6 y 8: cinco en total. En la primera misión no hay oferta al caer | Llega justo al máximo de 5 de la spec | Empezar en la oleada 2, con solo 4 |
| Si no eliges | A los 18 s se instala uno al azar | Nadie se queda sin módulo por estar peleando | Que la oferta espere hasta elegir |
| Cómo se elige | Tres líneas a la izquierda, sin detener el combate: teclas 1, 2 y 3; cruceta izquierda, arriba y derecha; o tocar la línea | No tapa el centro ni quita el control | Pantalla con pausa entre oleadas |
| Módulos repetidos | Las mejoras se suman (+15 % y +15 % = +30 %) y las reducciones se multiplican (−20 % y −20 % = −36 %) | Ninguna reducción llega nunca a cero | No permitir repetidos |
| Salva extendida | No se ofrece con el Cañón de Pulso ni otro Hombro de un solo tiro | Tres tiros de 1.200 a la vez serían demasiado | Darle +25 % de daño en su lugar |
| Quien entra a mitad | Recibe una oferta al caer, no las que se perdió | Mantiene el valor de llegar desde el principio | Ponerlo al día |
| Integridad | Blindaje reforzado también sube el escudo un 15 % | La Integridad del chasis incluye los dos | Solo blindaje |

## H6: HUD, Ajustes, campo de tiro y cabinas

| Tema | Qué elegí | Por qué | Alternativas |
| --- | --- | --- | --- |
| Abandonar misión | Tab dentro del Armazón: mantener 1 s, sin botín. No se puede volver a esa misión | No había ninguna forma de salir de una misión | Cobrar como derrota |
| Desplegar desde el menú | Las tarjetas se abren también con Tab desde cualquier punto de la base | Lo pide la spec de UI y acorta el paso por la base | Solo en la plataforma |
| Lista de jugadores de Roblox | Desactivada | Se quedaba con la tecla Tab | Usar otra tecla para el menú |
| Dianas del campo de tiro | Tres Armazones, no dianas planas ni drones | Se prueban las zonas de impacto, el dash y las habilidades de verdad | Añadir drones de práctica |
| Tu cartel del campo de tiro | A ti te lleva a la sala de pruebas; `/campo` te deja ver lo que ven los demás | Así no pierdes tu herramienta | Dos carteles |
| Distancias | En studs ("142 ST"), como en el Hangar | El mock-up usa metros, pero el juego mide todo en studs | Convertir a metros en todo el juego |
| Minimapa | 180 studs de alcance, norte arriba. Muestra enemigos a la vista o a menos de 100 studs en PvE; en PvP, solo a la vista | Sigue la tabla de paredes de la spec | Minimapa que gira contigo |
| Cabina en celular | Se reduce sola al marco | La completa tapaba demasiado en 338 píxeles de alto | Elegirlo a mano |
| Ajustes sin pestañas | Son 7 opciones en una lista | Caben sin desplazarse | Pestañas ya |

## H7: tutorial, iluminación y analítica

| Tema | Qué elegí | Por qué | Alternativas |
| --- | --- | --- | --- |
| Avisos del tutorial | Moverse, disparar, dash, Repulsor, Microcohetes y reparar; cada uno sale cuando hace falta y se va al hacerlo. Al volver a la base, fabricar el primer plano | Sigue lo que aprobaste; no se guarda nada nuevo en el perfil | Botón para saltarlo |
| Últimos enemigos | Con 3 o menos, el mapa y el borde de la vista los marcan aunque haya paredes, solo en PvE | En una prueba, una torreta lejana dejó la oleada parada casi 3 minutos | Que la última torreta se autodestruya |
| Iluminación | Base al atardecer, misión gris y con polvo, Arena clara (`Data/LightingPresets`) | La tabla de la guía de arte, ajustada a ojo en capturas | Mover los números |
| `DepthOfField` y rayos de sol del place | Apagados al entrar | La guía prohíbe el desenfoque permanente | Quitarlos del place |
| Analítica | Embudo de los primeros 5 pasos, resultado de cada misión y segundos en la base entre misiones | Son los criterios de salida de la fase | Más eventos |

## Lo que no hice y por qué

- **Detalle fino de modelos y arena:** según `CLAUDE.md`, lo pones tú con tus plugins. Todo lo nuevo es blockout.
- **Sonidos propios:** siguen los provisionales. Las torretas usan clips de la misma biblioteca.
- **Tienda:** cerrada hasta la Fase 2, como decidiste.
- **Estática por daño en la cabina, polvo y lluvia:** quedan para pulido.
- **Foco frontal del Armazón** (guía de arte): sin hacer; con la luz actual no hay zonas oscuras.
- **`Lighting.LightingStyle` del place** está en `Soft`. La guía pide la tecnología más realista, y eso solo se cambia en Studio, no por código.
