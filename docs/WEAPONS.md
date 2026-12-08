# PROJECT AETHER — Propuesta: primeras armas (pendiente de decidir)

Hoy el combate es ataque automático + esquiva. Si las armas solo cambian números, se sienten iguales.
Propuesta: cada arma se diferencia en **cinco ejes**, y cualquier héroe puede usar cualquier arma (sin clases).

1. **Forma del ataque automático**: alcance, arco, cadencia y un combo de 3 golpes con un remate distinto.
2. **Movilidad al atacar**: plantarse (mandoble) o atacar en movimiento (dagas). Cambia cómo te posicionas y esquivas.
3. **Pasiva del arma**: una mecánica que premia un estilo de juego.
4. **Habilidad del arma**: un **segundo botón** junto a la esquiva, con enfriamiento. Es el mayor salto de jugabilidad.
5. **Atributo que la potencia**: el reparto de puntos decide qué armas te sientan mejor.

## Primera tanda propuesta (4)

| Arma | Atributo | Ataque automático | Pasiva | Habilidad (2.º botón) |
|---|---|---|---|---|
| **Espada y escudo** (ya existe) | Fuerza + Agilidad | 2,3 m · 150° · 1,6/s. El 3.er golpe es una estocada. | **Guardia**: −25 % daño frontal cuando no atacas. | **Embestida**: carga corta con el escudo que aturde 1 s. |
| **Mandoble** | Fuerza | 2,8 m · 200° · 0,9/s. El 3.er golpe es un **giro de 360°**. Muy lento al atacar. | **Impulso**: +8 % daño por golpe encadenado (hasta 5). Se pierde al esquivar. | **Golpe sísmico**: onda en cono con gran retroceso. |
| **Dagas dobles** | Agilidad | 1,6 m · 100° · 3,2/s. **Sin penalización al moverte.** | **Puñalada**: +50 % de crítico golpeando por la espalda. | **Danza de sombras**: 3 acometidas encadenadas que atraviesan enemigos. |
| **Bastón arcano** | Espíritu | **Proyectil** de 7 m con pequeña explosión. Daño mágico. | **Sobrecarga**: cada 4.º ataque lanza una nova elemental. | **Esfera de Éter**: gasta **energía**; orbe lento que daña a todo lo que atraviesa. |

Por qué estas cuatro:
- Cubren los tres atributos.
- Dan uso real al Espíritu y a la energía, que hoy apenas tienen efecto.
- Ofrecen tres ritmos muy distintos: plantarse, bailar alrededor y mantener distancia.
- El **arco** queda para la segunda tanda: reutiliza el sistema de proyectiles del bastón y añade
  apuntado a distancia y bonificación por lejanía.

## Qué cambia en el código (etapa de armas)

- `WeaponData` añade:
  - Tipo de daño: físico o mágico.
  - Patrón de ataque: arco cuerpo a cuerpo o proyectil, como `Resource`.
  - Pasos del combo.
  - Multiplicador de movimiento al atacar.
  - Pasiva y habilidad, también como `Resource`.
- `PlayerCombat` delega el golpe en el patrón del arma. `CharacterStats.outgoing_damage` distingue
  daño físico y mágico; la fórmula sigue estando en un solo sitio.
- HUD: botón de habilidad con enfriamiento junto a ESQUIVA.
- La fusión (3 idénticas → siguiente calidad) y la mejora por nivel no cambian.
