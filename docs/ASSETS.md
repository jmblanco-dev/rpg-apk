# BRILLORIA — Recursos gráficos

## Estado actual

- **Héroe:** personajes **KayKit Adventurers 2.0** y animaciones **KayKit Character Animations 1.1**
  (Kay Lousberg, www.kaylousberg.com), licencia **CC0**. Las licencias originales están en
  `assets/characters/kaykit/LICENSE_*.txt`. La atribución no es obligatoria; la damos igualmente.
- **Armas, enemigos y escenario:** generados por código (`scripts/visuals/`, `scripts/world/`):
  primitivas low-poly, material *toon* con borde (*rim*) y contorno.

## Personajes del héroe (`assets/characters/kaykit/`)

| Archivo | Aspecto (`resources/appearance/*.tres`) |
|---|---|
| `Knight.glb` | Caballero (`knight`) |
| `Rogue.glb` | Pícara (`rogue`) |
| `Barbarian.glb` | Bárbaro (`barbarian`) |
| `Ranger.glb` | Explorador (`ranger`) |
| `Mage.glb` | Arcanista (`mage`) |
| `Rogue_Hooded.glb` | Piezas de la Pícara: capucha, máscara, jubón, capa (antes la clase Sombra) |

Todos comparten el esqueleto `Rig_Medium`. `HeroModel` instancia el `.glb` de la cara elegida
(`HeroAppearance.FACES`) y sólo conserva su cabeza (`*_Head`); el resto lo visten las prendas puestas con piezas de cualquiera de
los cinco personajes (`Wardrobe`). Sustituye su material por el toon con su textura de paleta
(contorno extruido por la normal, tinte `dye` de la prenda sin tocar la piel) y cuelga nuestras
armas procedurales de los huesos `handslot.r` / `handslot.l`.

### Animaciones (`hero_animations.res`)

No se guardan los `.glb` de animación (≈5 MB con maniquí incluido): la biblioteca la genera
`tools/kaykit/build_hero_animations.gd` a partir de la carpeta `Animations/gltf/Rig_Medium` del pack:

```
godot --headless --path . --script res://tools/kaykit/build_hero_animations.gd -- <carpeta Rig_Medium>
```

Copia sólo los clips usados (36), quita la traslación de la raíz (el movimiento lo hace la física),
mide el instante de impacto de cada ataque (máxima velocidad de la punta del arma, guardado como
metadato `contact`) y comprime la biblioteca (~140 KB). Para usar otro clip: añadirlo a `CLIPS` en la
herramienta, regenerar y referenciarlo en `HeroClips`.

Para añadir un personaje: copiar su `.glb` (esqueleto `Rig_Medium`) a `assets/characters/kaykit/`,
crear su `.tres` de `HeroAppearance` y añadirlo a `HeroAppearance.PATHS`.

## Qué falta

| Recurso | Uso | Fuente propuesta | Licencia |
|---|---|---|---|
| Slimes y criaturas | Enemigos | Quaternius *Ultimate Monsters* / KayKit *Skeletons* | CC0 |
| Árboles, rocas, vallas, ruinas | Escenario | KayKit *Forest Nature Pack*, Kenney *Nature Kit* | CC0 |
| Iconos de UI | Botones, calidades | Kenney *Game Icons* / diseño propio | CC0 |
| Sonido | Golpes, pasos, esquiva | Kenney *RPG Audio*, *Impact Sounds* | CC0 |

CC0 y OFL permiten uso comercial sin atribución obligatoria. Guardar una copia de cada licencia
junto a los recursos al incorporar un pack.

## Presupuesto orientativo (gama media Android)

- Personaje: ≤ 3 000 triángulos, 1 material.
- Enemigo: ≤ 1 500 triángulos.
- Escena visible: ≤ 100 000 triángulos, ≤ 150 llamadas de dibujo, 1 luz direccional con sombras.
- Texturas: atlas de paleta 256×256 o 512×512, compresión ETC2/ASTC.

## Marca (icono y pantalla de carga)

- `assets/branding/source/app_icon.png` y `loading_art.png`: arte original del proyecto (propio).
  `app_icon.png` no se importa (`importer="skip"`): sólo lo lee el script de abajo.
- `godot --headless --path . -s res://tools/branding/render_icons.gd` regenera `icon_192.png`,
  `icon_512.png`, las capas adaptativas de 432 px y `splash.png`. Cambiarlos obliga a publicar un APK
  (forman parte de la huella nativa, ver `RELEASES.md`).

## Sonido

- Código en `scripts/audio/`: `Sfx` reproduce los eventos, `SoundBank` y `SoundEvent` los describen.
  Los efectos salen por el bus `SFX` y la música por `Music` (volúmenes de Ajustes).
- La tabla de sonidos es `resources/audio/sound_bank.tres`: cada evento (`hit`, `dodge`, `ui_tap`,
  `music_field`…) tiene una lista de archivos (se elige uno al azar), volumen, variación de tono,
  separación mínima y voces simultáneas. Un evento sin archivos no suena y no da error.
- Para añadir un sonido: copiar el `.ogg` a `assets/audio/sfx/` (o `music/`) y añadirlo a la lista
  `streams` de su evento en el banco. No hace falta tocar código.
- **Sonidos por arma**: `Sfx.play_weapon(id, familia)` usa `id_familia` si existe (`swing_staff`,
  `hit_dagger`, `crit_greatsword`…) y si no el genérico; la espada usa los genéricos.
  `SoundEvent.pitch` es el tono base (dagas más agudas, mandoble más grave).
- **Mezcla**: los impactos (`hit*`, `crit*`) atenúan la cola de los tajos (`duck_prefix = "swing"`,
  −12 dB en 50 ms) y tajos e impactos varían ±1,5 dB de volumen (`volume_jitter`).
- **Sintetizados**: `gen_staff_cast_*`, `gen_staff_hit_*`, `gen_greatsword_swing_*` y `gen_greatsword_hit_*` (WAV) los
  genera `tools/audio/gen_weapon_sfx.py` (`python3 tools/audio/gen_weapon_sfx.py`), sin descargas.
- Formato: OGG Vorbis (los sintetizados, WAV cortos). La música en bucle (`is_music`), unos 96–128 kbps.
- Fuentes: Kenney *RPG Audio*, *Impact Sounds*, *Interface Sounds* (CC0); licencias en
  `assets/audio/sfx/LICENSE_kenney_*.txt`. Música: ver `assets/audio/music/CREDITS.md` (CC0).

| Evento | Sonido (Kenney) |
|---|---|
| `swing` | knifeSlice ×2 |
| `swing_greatsword` / `hit_greatsword` / `crit_greatsword` | soplido grave sintetizado ×3 / golpe en capas sintetizado ×3 / impactPlate heavy (0,72) |
| `swing_dagger` / `hit_dagger` / `crit_dagger` | knifeSlice (tono 1,45) / impactPunch medium (1,45) / impactPunch heavy (1,3) |
| `swing_staff` / `hit_staff` / `crit_staff` | lanzamiento mágico sintetizado ×3 / impacto con campanillas sintetizado ×3 (crítico a tono 0,8) |
| `hit` / `crit` | impactPunch medium / heavy ×5 |
| `block` | impactPlate medium ×5 |
| `dodge` | cloth ×4 |
| `hurt` | impactSoft heavy ×5 |
| `enemy_die` / `boss_die` | drop ×4 / impactBell heavy ×2 |
| `skill` / `skill_fail` | glass ×3 / error |
| `level_up` / `mastery_up` | confirmation 1 / 3 |
| `player_die` | impactPlate heavy |
| `ui_tap` / `ui_open` / `ui_close` | click ×3 / open / close |
| `music_title` / `music_field` | A New Town / A Midnight's Dream |
