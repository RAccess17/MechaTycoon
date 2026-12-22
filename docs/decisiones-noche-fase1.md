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
