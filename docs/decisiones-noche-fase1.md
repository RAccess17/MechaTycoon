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
