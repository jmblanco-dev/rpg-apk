# Sistemas pendientes (prompt 6, diciembre de 2026)

Están planificados pero **no se implementan hasta que el usuario lo pida expresamente**. Esto es
sólo referencia. En el código cada uno está marcado con `TODO(prompt 5, pendiente…)` en el sitio
donde encajaría (`grep -rn "TODO(prompt 5" scripts tools`).

| Sistema | Qué se pidió | Dónde encajaría |
|---|---|---|
| **Jefe semanal por zona** | Un jefe difícil por zona, una vez por semana, que da mejoras específicas de esa zona. | `scripts/region/region_one.gd` (datos de la zona); recompensas como las de jefe |
| **Misiones diarias** | Pocas, con gemas moderadas (estilo Genshin). Tercera fuente de gemas junto a logros y esquirlas. | `QuestLog` (pestaña «Diarias», `QuestData.Kind.DAILY`), `GemRewards` (tabla cobrada una vez al día) |
| **Nodos mixtos de talentos** | Piden puntos en **dos atributos** a la vez y permiten builds híbridas. | `TalentTree`, `TalentData.required_attributes` (ya admite varios), `tools/progression/make_talents.gd` |
| **Sets de armadura avanzados** | Mejorar los sets de forma parecida a las armas avanzadas (ascender, esencias, fragmentos). | `GearSet`, `GearForge`, docs/EQUIPMENT.md §6–7 |
| **Gacha / tienda** | Con gemas. **Ningún poder puede venir del pago.** Nada de dinero real, anuncios ni SDK de pago. | `ChestOpening`, `ChestScreen`, docs/EQUIPMENT.md §9 |
| **Atributos por tramos de nivel** | Puntos de atributo distintos por tramo de nivel (la parte de XP ya está hecha). | `ProgressionConfig.attribute_points_per_level`, `AttributeRules` |

Hecho a petición del usuario: el **altar de portales entre regiones** (fase D, v0.65.0:
`PortalAltar`, `WorldRegions`, `WorldTravelPanel`) y la **curva de XP por tramos** (v0.81.0:
`ProgressionConfig.xp_tiers`).

Reglas que ya siguen y no cambian: nivel máximo 80, la región 1 lleva al nivel ~10–12, gemas sólo
de fuentes raras y en cantidades moderadas, una sola misión seguida para el waypoint y maestría
que mejora sin desbloquear (docs/ROADMAP.md, v0.50.0).
