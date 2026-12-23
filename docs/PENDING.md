# Sistemas pendientes (prompt 6, diciembre de 2026)

Están planificados pero **no se implementan hasta que el usuario lo pida expresamente**. Esto es
sólo referencia. En el código cada uno está marcado con `TODO(prompt 5, pendiente…)` en el sitio
donde encajaría (`grep -rn "TODO(prompt 5" scripts tools`).

| Sistema | Qué se pidió | Dónde encajaría |
|---|---|---|
| **Misiones diarias** | Pocas, con gemas moderadas (estilo Genshin). Tercera fuente de gemas junto a logros y esquirlas. | `QuestLog` (pestaña «Diarias», `QuestData.Kind.DAILY`), `GemRewards` (tabla cobrada una vez al día) |
| **Nodos mixtos de talentos** | Piden puntos en **dos atributos** a la vez y permiten builds híbridas. | `TalentTree`, `TalentData.required_attributes` (ya admite varios), `tools/progression/make_talents.gd` |
| **Gacha / tienda** | Con gemas. **Ningún poder puede venir del pago.** Nada de dinero real, anuncios ni SDK de pago. | `ChestOpening`, `ChestScreen`, docs/EQUIPMENT.md §9 |
| **Atributos por tramos de nivel** | Puntos de atributo distintos por tramo de nivel (la parte de XP ya está hecha). | `ProgressionConfig.attribute_points_per_level`, `AttributeRules` |

Hecho a petición del usuario: el **altar de portales entre regiones** (fase D, v0.65.0:
`PortalAltar`, `WorldRegions`, `WorldTravelPanel`) la **curva de XP por tramos** (v0.81.0:
`ProgressionConfig.xp_tiers`) el **jefe semanal por zona** (v0.82.0: `WeeklyBoss`, el Draco
guardián de cada región; está hecho el del Bosque, Sylvaryn) y los **conjuntos de armadura
avanzados** (v1.0: uno por clase y región, por zonas, con efecto, ascenso y fabricación con
la esencia de la región; hechos los cinco del Bosque, `docs/EQUIPMENT.md` §7c).

**Sendas de talentos, fase 2** (pedidas y aprobadas; la fase 1 está hecha, v1.0). Queda, para
la región 2: las formas de las otras cuatro habilidades de cada arma (inicial, ulti inicial, ulti
del árbol y tercera del árbol) y la cumbre de cada senda, que sustituyen a los pasivos de los
carriles en los umbrales 16–34. Están diseñadas, con nombre y efecto, en `docs/TALENTS.md` §4
(marcadas con ○). Sitio: `tools/progression/make_talents.gd` (`_senda`), `SendaRules` y un campo
nuevo en el tipo de habilidad cuando la forma lo pida. Los **nodos mixtos** de la tabla de arriba
siguen sin hacerse: las sendas no piden dos atributos.

Reglas que ya siguen y no cambian: nivel máximo 80, la región 1 lleva al nivel ~10–12, gemas sólo
de fuentes raras y en cantidades moderadas, una sola misión seguida para el waypoint y maestría
que mejora sin desbloquear (docs/ROADMAP.md, v0.50.0).
