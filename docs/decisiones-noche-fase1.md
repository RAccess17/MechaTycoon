# Decisiones tomadas por Claude (noche del 22 al 23 de diciembre de 2026)

RAccess17 revisó la lista el 23 de diciembre de 2026. Lo aprobado o cambiado ya está en su spec y se borró de aquí. Queda la dificultad, que se decide después de jugar varias misiones: por ahora solo la ha probado un piloto automático.

## Dificultad (provisional)

| Tema | Qué elegí | Por qué | Dónde se cambia |
| --- | --- | --- | --- |
| Amenaza I a IV | Vida ×1 / ×1,35 / ×1,7 / ×2,4; daño ×0,8 / ×1,1 / ×1,4 / ×1,8; cantidad ×1 / ×1,2 / ×1,4 / ×1,8 | Un piloto automático mediocre, solo, cae en la oleada 8 de amenaza I con daño ×1 | `Missions.THREATS` |
| Relé | 8.000 de Integridad (eran 6.000) | Con torretas y mecha hostil, un piloto de puntería perfecta lo perdía en la oleada 10 | `Missions.RELAY_INTEGRITY` |
| Torretas | De 2 a 5 por oleada desde la 3, encima de las coberturas; 900 de vida y 260 por disparo | Obligan a moverse y a usar cobertura | `Missions.WAVES`, `Enemies.TURRET` |
| Mecha hostil | Ligero con Escopeta, Camuflaje y Micromisiles. Al Relé le hace el 5 % del daño que haría a un Armazón | Con todo su daño, la Escopeta tiraba el Relé en segundos | `Enemies.ELITE` |
| Pilotos de los Armazones enemigos | Cuatro niveles, uno por amenaza; el mecha hostil lleva además un 15 % menos de vida | RAccess17 los encontró demasiado buenos e injustos | `Bots.SKILL`, `Enemies.ELITE` |
| Drones de plasma | 110 de daño, 120 studs/s, aviso de 0,55 s, y un cuarto menos de drones por oleada | El plasma se ve venir y el Repulsor lo devuelve | `Enemies.DRONE`, `Enemies.PLASMA`, `Missions.WAVES` |
| Premio de la amenaza IV | ×1,5 Créditos, sin planos propios | No quedan piezas del MVP para darle un grupo | `Economy.THREAT_PAY` |
| Números de los 8 Módulos nuevos | Los de la tabla de [PvE](pve-pvp.md#módulos-de-misión) | Reacción en cadena derriba un dron entero en amenaza I | `Data/Modules` |

## Lo que no hice y por qué

- **Detalle fino de modelos y arena:** según `CLAUDE.md`, lo pones tú con tus plugins. Todo lo nuevo es blockout.
- **Sonidos propios:** siguen los provisionales. Las torretas usan clips de la misma biblioteca.
- **Tienda:** cerrada hasta la Fase 2, como decidiste.
- **Estática por daño en la cabina, polvo y lluvia:** quedan para pulido.
- **Foco frontal del Armazón** (guía de arte): sin hacer; con la luz actual no hay zonas oscuras.
- **`Lighting.LightingStyle` del place** está en `Soft`. La guía pide la tecnología más realista, y eso solo se cambia en Studio, no por código.
