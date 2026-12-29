# Línea base visual de Brilloria

Foto del aspecto del juego el 29 de diciembre de 2026, en el commit `2feee4a`, antes de empezar
las mejoras. Sirve para comparar después con los mismos encuadres. No se ha cambiado nada del
juego.

| Informe | Trata de |
|---|---|
| [Entorno](environment-audit.md) | Terreno, agua, vegetación, materiales, luz y Penumbra |
| [Efectos](vfx-audit.md) | Golpes, habilidades, impactos y avisos de ataque |
| [Trazado](level-design-audit.md) | Alturas, escaleras, caminos, hitos y composición |
| [Interfaz](ui-ux-audit.md) | HUD, diálogos y menús |
| [`capturas/`](capturas/) | Las imágenes, por categoría |

## Estado general

Brilloria tiene una identidad clara y constante: volúmenes sencillos, contorno, color limpio y
una idea fuerte, el bosque que recupera el color. Los menús, el río y la puerta del templo ya
están al nivel que se busca. La distancia entre esas piezas y el resto es el problema principal:
**el estilo está bien, el acabado es desigual**.

| Área | Nota | Por qué |
|---|---|---|
| Coherencia de estilo | 7/10 | Un solo lenguaje, salvo rocas, agua quieta y escaleras |
| Color y Penumbra | 8/10 | Lo más propio del juego; lo rompen las lomas |
| Terreno y materiales | 5/10 | Buen césped; bordes dentados y piezas muy lisas |
| Luz y sombras | 6/10 | Clara y legible; rayado y rayos cortados |
| Agua | 5/10 | Río de 8, charcos y canal de 3 |
| Vegetación y densidad | 5/10 | Pocas siluetas, repartidas por igual |
| Composición | 6/10 | Buenos hitos, mucho terreno sin foco |
| Verticalidad | 3/10 | El bosque es casi plano |
| Escaleras y pendientes | 4/10 | Tres estilos y una escondida |
| Efectos de combate | 6/10 | Habilidades con carácter; golpes y números flojos |
| Interfaz | 7/10 | Menús muy cuidados; diálogo y avisos sin rematar |

Las notas son un juicio de dirección artística, no una medida. Valen para repetir la misma
valoración después.

### Frente a la referencia

La referencia pedida es «Colorful Low Poly / Stylized Hand-Painted Fantasy». La mitad *low poly
colorido* se cumple. La mitad *pintado a mano* sólo aparece en el suelo y el río; tejados, rocas,
troncos y tierra son colores planos. Se puede acercar sin cambiar de identidad ni usar texturas,
con degradados y cantos claros por color de vértice.

Esa etiqueta no aparece escrita ni en `docs/` ni en las skills, que hablan de fantasía luminosa,
low-poly y toon. Convendría apuntarla en `brilloria-art` para que todas las fases usen la misma.

## Los diez problemas de mayor impacto

| # | Problema | Prioridad | Dónde |
|---|---|---|---|
| 1 | Los números de daño salen tapados y amontonados | P0 | [VFX-01](vfx-audit.md) |
| 2 | Las lomas siguen verdes en el bosque gris | P0 | [ENV-01](environment-audit.md) |
| 3 | Los bordes de camino forman dientes de sierra | P0 | [ENV-02](environment-audit.md) |
| 4 | La poza de la cascada tiene hierba dentro y costuras | P0 | [ENV-03](environment-audit.md) |
| 5 | El oscurecido del diálogo deja un marco sin cubrir | P0 | [UI-01](ui-ux-audit.md) |
| 6 | El bosque es plano y los acantilados no separan alturas | P1 | [LVL-01](level-design-audit.md) |
| 7 | Todas las armas comparten el mismo impacto | P1 | [VFX-02](vfx-audit.md) |
| 8 | Vegetación repetida y aldea sin identidad | P1 | [ENV-05 y ENV-06](environment-audit.md) |
| 9 | Río, canal, charcos y arroyo son aguas distintas | P1 | [ENV-04](environment-audit.md) |
| 10 | Los avisos de ataque se confunden con auras y objetivo | P1 | [VFX-03](vfx-audit.md) |

**P0**: fallo visible en un sitio principal o constante. **P1**: gran mejora de calidad.
**P2**: refinamiento.

## Orden recomendado

1. **Arreglos cortos**: UI-01, ENV-01, la hierba de ENV-03, UI-02, UI-03 y VFX-04. Poco riesgo y
   se notan desde el primer minuto.
2. **Lectura del combate**: VFX-01, VFX-03 y después VFX-02, en ese orden: primero que se
   entienda, luego que luzca.
3. **Suelo y agua**: ENV-02, el resto de ENV-03, ENV-04 y ENV-07. Son la base de lo siguiente.
4. **Medir en un Android** antes de añadir nada al mundo.
5. **Personalidad de los sitios**: ENV-06, ENV-05, ENV-08, LVL-03 y LVL-05.
6. **Altura**: LVL-01 en la Cresta como prueba y LVL-02. Requiere propuesta aprobada.
7. **Refinamientos** P2.

Al cerrar cada fase, repetir las mismas capturas y comparar.

## Coste medido

En un Mac con calidad Alta y sin HUD ni enemigos. El tope del proyecto es de 100 000 triángulos
y 150 llamadas de dibujo, contando sombras y unas 30 del HUD.

| Encuadre | Triángulos | Llamadas + sombras |
|---|---|---|
| Marchito | 59 540 | 71 + 25 |
| Aldea | 74 328 | 98 + 16 |
| Cascada | 75 369 | 114 + 38 |
| Cortina de agua | 88 031 | 119 + 36 |
| Cresta | 83 416 | 80 + 23 |
| Alto de la cascada | 95 246 | 94 + 25 |
| Pelea con lobos en la Cresta, con HUD | 97 650 | 127 + 21 |

Conclusión: **la cascada ya pasa de 150 llamadas sin contar el HUD, y el alto de la cascada roza
el tope de triángulos.** Las mejoras de entorno deben sustituir, no sumar.

## Qué se ha comprobado y qué no

- **Implementado**: nada del juego. Sólo existe esta carpeta.
- **Probado automáticamente**: nada; no se ejecutaron las pruebas porque no hay código cambiado.
- **Inspeccionado en capturas**: todo lo que se afirma aquí. Los fallos de suelo, agua y sombra
  se repitieron a 1600 × 900 en Metal y a 1600 × 720 con Vulkan
  ([`verificacion/`](capturas/verificacion/)).
- **Verificado en un Android**: nada. Fluidez, tamaño real de los textos y sombras quedan pendientes.
- «Áreas prioritarias anteriores»: no hay una lista en el repositorio. Se han tomado las que
  nombra el encargo: agua, terreno, verticalidad, escaleras, efectos e interfaz.

## Cómo se capturó

| Herramienta | Uso | Dónde escribe |
|---|---|---|
| `capture_place` | Lugares, jefes, sendas, HUD y menús | `.preview/place_<nombre>.png` |
| `capture_combat` | Hoja de 24 fotogramas por arma, en la Plaza | `.preview/combat_<arma>.png` |
| `capture_fx` | Efectos sueltos | `.preview/fx_<nombre>.png` |
| `capture_dragon` | Ataques de Sylvaryn | `.preview/dragon_<paso>.png` |
| `render_preview` | Modelos en un estudio aislado; **no usada**: no es el juego | Admite `--out` |

Las cuatro primeras arrancan el juego real con una partida de prueba aparte, y **ninguna permite
guardar aquí**: su carpeta es fija y habrían sobrescrito capturas anteriores. Sin tocar su
configuración, se ejecutaron en copias temporales del proyecto y se copiaron las imágenes.
Están en JPG para que la carpeta no pese de más.

### Repetir los paisajes

[`recorrido.gd`](herramientas/recorrido.gd) se escribió para esta auditoría. Carga el bosque una
vez y fotografía una lista de puntos sin HUD ni enemigos. Sólo sirve para capturar, no forma
parte del juego y `docs/` no entra en el APK. La carpeta de salida tiene que ser una ruta absoluta.

```bash
tools/godot_bg.sh --path . -s res://docs/visual-baseline/herramientas/recorrido.gd -- "$PWD/docs/visual-baseline/herramientas/puntos_color.txt" "$PWD/.preview/color"
```

```bash
tools/godot_bg.sh --path . -s res://docs/visual-baseline/herramientas/recorrido.gd -- "$PWD/docs/visual-baseline/herramientas/puntos_gris.txt" "$PWD/.preview/gris" --fresh
```

Las capturas `general_*` abren la cámara 2,4 veces para ver la composición: no son un encuadre de
juego. El archivo `.gdignore` evita que Godot importe las imágenes.
