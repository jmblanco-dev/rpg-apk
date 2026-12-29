# Brilloria

RPG de acción para Android hecho con Godot 4.7.2 (GDScript, renderizador Mobile). El
mundo, los modelos, los materiales y la interfaz se construyen por código: casi no hay
escenas ni recursos que abrir en el editor. Se trabaja y se responde en español.

## Comandos

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . -s res://tests/run_tests.gd                   # pruebas unitarias
$GODOT --headless --fixed-fps 60 --path . -s res://tests/smoke_main.gd   # el juego entero, ~75 s
$GODOT --headless --path . --import                                      # tras crear un class_name o un recurso
tools/godot_bg.sh --path . -s res://tools/preview/capture_place.gd -- <lugar> [x,z] [nombre]   # captura en .preview/
```

- Lo que abre ventana (capturas, hojas de modelos, medidores) se lanza con
  `tools/godot_bg.sh`: la ventana sale minimizada y no le quita el foco a quien usa el
  Mac. Con `--headless` Godot no dibuja y la captura saldría vacía.
- La cabecera de cada script de `tools/` dice su comando y sus opciones.
- El diseño y sus decisiones están en `docs/` (ARCHITECTURE, REGION1, HUD, ASSETS,
  EQUIPMENT, TALENTS, STORY, RELEASES, PENDING, AUDIT_V1).

## Skills del proyecto

Antes de tocar una de estas áreas, lee su `SKILL.md` y sigue su bucle y su lista final.
Si tu cliente carga skills, invócala; si no, abre el archivo. El índice, con qué skills
consultar juntas, está en `.claude/skills/README.md`.

| Vas a tocar | Lee |
|---|---|
| Héroe, armas, prendas, enemigos, jefes o PNJ | `.claude/skills/brilloria-art/SKILL.md` |
| Efectos, partículas, avisos de ataque o shaders de efecto | `.claude/skills/brilloria-vfx/SKILL.md` |
| Suelo, agua, vegetación, decorado, niebla o luz de una zona | `.claude/skills/brilloria-environment-art/SKILL.md` |
| El mapa: caminos, alturas, atajos, campamentos, cofres, navegación o ritmo | `.claude/skills/brilloria-level-design/SKILL.md` |
| HUD, menús, pantallas, botones o textos | `.claude/skills/brilloria-ui-ux/SKILL.md` |
| Rendimiento, medición o fallos que sólo salen en el móvil | `.claude/skills/brilloria-android-performance/SKILL.md` |

## Reglas del proyecto

- `project.godot`, `export_presets.cfg` y `scripts/boot/boot.gd`: un cambio ahí convierte
  la próxima actualización en un APK entero en lugar de un parche de contenido
  (docs/RELEASES.md). Avisa al usuario antes de tocarlos.
- `signing/` guarda la clave de firma: queda fuera de cualquier lectura, copia o cambio.
- Commits en `main`. Subir, etiquetar y publicar una versión, sólo cuando el usuario lo
  pide.
- Los sistemas de docs/PENDING.md se construyen cuando el usuario los pide expresamente.
- Cambios de fondo en mecánicas, combate, narrativa o progresión, y quitar contenido:
  propón primero y espera respuesta.
- Recursos externos sólo CC0 u OFL, con la licencia junto al archivo y una línea en
  docs/ASSETS.md. Diseños originales.
- En cada informe, por separado: qué está implementado, qué se probó automáticamente, qué
  se inspeccionó en una captura y qué se verificó en un Android. Afirma sólo lo que se
  ejecutó.
