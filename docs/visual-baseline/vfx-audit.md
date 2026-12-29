# Auditoría de efectos de combate

Golpes, habilidades, impactos y avisos de ataque. Método y prioridades: [README](README.md).
Skill responsable: `brilloria-vfx`. Las hojas de combate son 24 fotogramas seguidos de un
ataque real en la Plaza, que es donde trabaja esa herramienta; las sendas, élites y jefes se
capturaron en el bosque, el templo y la guarida.

## Lo que ya funciona

- **La grieta del mandoble**: silueta propia, dirección clara y rastro que se apaga
  ([hoja](capturas/combate/combat_greatsword_skill.jpg)). Es la referencia para el resto.
- **El sello del bastón** ([hoja](capturas/combate/combat_arcane_staff_main.jpg)) y **la escarcha**, con
  cristales de forma propia sobre el enemigo ([captura](capturas/habilidades/senda_escarcha.jpg)).
- **La franja del picado de Sylvaryn**: se entiende dónde va a caer
  ([captura](capturas/jefes/dragon_dive.jpg)).
- El corte morado en X de las dagas remata bien el combo.

## P0

### VFX-01 · Los números de daño no se leen

- **Captura**: [detalle](capturas/detalles/numeros_de_dano.jpg),
  [dagas](capturas/combate/combat_twin_daggers_main.jpg), [espada](capturas/combate/combat_knight_sword.jpg),
  [juicio](capturas/habilidades/senda_juicio.jpg), [veneno](capturas/habilidades/senda_veneno.jpg)
- **Qué se ve**: el número nace detrás de la barra de vida y del triángulo de objetivo y sólo se
  lee cuando ya se está yendo. En los combos, tres o cuatro críticos se apilan en una mancha
  roja. «¡Aturdido!» y «¡Enraizado!» caen encima de su propio número. Si el enemigo está debajo
  del héroe en pantalla, todo tapa la cabeza del héroe.
- **Por qué afecta**: es la respuesta principal a cada golpe. Pasa con todas las armas y es peor
  cuanto mejor pega el jugador.
- **Causa (confirmada en el código)**: `CombatFX.floating_text()` crea texto en el mundo, y las
  barras se pintan encima en el lienzo (`enemy_bars_overlay.gd`). Lo único que separa los números
  es un desvío al azar de ±0,35 m, menor que el ancho de un crítico; no hay carriles ni suma.
- **Mejora**: nacer a un lado de la barra; repartir en carriles alternos; sumar en un solo número
  los golpes seguidos de una habilidad; poner el estado en otra línea y más pequeño.
- **Skill de apoyo**: `brilloria-ui-ux`.
- **Complejidad**: media. **Impacto visual**: muy alto. **Android**: neutro o a favor, con menos
  textos a la vez.

## P1

### VFX-02 · Todas las armas golpean igual

- **Captura**: [espada](capturas/combate/combat_knight_sword.jpg),
  [arco](capturas/combate/combat_hunter_bow.jpg), [bastón](capturas/combate/combat_arcane_staff.jpg),
  [mandoble](capturas/combate/combat_greatsword.jpg)
- **Qué se ve**: el mismo aro crema (naranja si es crítico) y el enemigo convertido en silueta
  blanca, sea flecha, magia o mandoble.
- **Por qué afecta**: el tajo dice qué arma es, pero el impacto no. El blanco total borra además
  al enemigo durante el momento más importante.
- **Causa**: `impact_ring()` recibe sólo color y tamaño según sea crítico, no el arma.
- **Mejora**: cambiar la forma por familia: corte alargado para filos, estrella corta para
  flecha, anillo de runas para magia, polvo y grieta para el mandoble. Bajar el destello blanco a
  un tinte claro que conserve los rasgos.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: bajo si reutiliza una malla por
  familia y se precalienta el material.

### VFX-03 · Los avisos de ataque se confunden entre sí

- **Captura**: [élites](capturas/jefes/elites.jpg), [Raíz Apagada](capturas/jefes/jefe_raiz.jpg),
  [cola del Draco](capturas/jefes/dragon_tail_penumbra.jpg), [pulso](capturas/jefes/dragon_pulse.jpg)
- **Qué se ve**: aura de élite, área de ataque, aro de objetivo e invocaciones son círculos en el
  suelo de tamaño y grosor parecidos. El rojo pierde contraste sobre la arena naranja, y el aro
  blanco del objetivo compite con el aviso.
- **Por qué afecta**: «sal de aquí» debe ganar a todo lo demás. Es un problema de juego.
- **Mejora**: reservar el relleno rojo con borde claro para el peligro; el objetivo, sólo
  marcas cortas; el aura de élite, pegada al cuerpo. Que el relleno crezca hasta el golpe.
- **Skill de apoyo**: `brilloria-ui-ux`.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: neutro; los rellenos grandes
  cuestan relleno de pantalla, sin subir su tamaño.

### VFX-04 · La caída del Juicio es una columna amarilla opaca

- **Captura**: [hoja](capturas/combate/combat_knight_sword_main.jpg),
  [efectos sueltos](capturas/combate/fx_vb.jpg) (cuarta fila)
- **Qué se ve**: un cilindro amarillo casi quemado, con el extremo superior recortado como un vaso.
- **Por qué afecta**: es la habilidad principal de la espada y en su punto máximo se lee como una
  pieza sin terminar.
- **Causa (confirmada)**: `_light_pillar()` usa un cilindro abierto con color por encima de 1 y
  opacidad 0,7, sin desvanecer hacia arriba. Es la misma pieza de subir de nivel y cofres raros.
- **Mejora**: desvanecer con la altura, núcleo claro estrecho y borde dorado.
- **Complejidad**: baja. **Impacto visual**: alto. **Android**: neutro.

### VFX-05 · Polvo y salpicaduras son bolas macizas

- **Captura**: [efectos sueltos](capturas/combate/fx_vb.jpg) (dos últimas filas),
  [cúpula](capturas/habilidades/senda_juicio.jpg)
- **Qué se ve**: esferas lisas y opacas que flotan; en la embestida del escudo, una cúpula lila de
  contorno poligonal que cubre a los dos personajes.
- **Por qué afecta**: contrasta con la grieta y el sello, que tienen forma propia, y abarata a los jefes.
- **Mejora**: nubes aplastadas que se encogen al apagarse, con dos tonos; la cúpula, sólo borde.
- **Complejidad**: baja-media. **Impacto visual**: medio-alto. **Android**: bajo; menos y mayores
  partículas, sin pilas de transparencias.

### VFX-06 · El ataque básico pesa poco

- **Captura**: [espada](capturas/combate/combat_knight_sword.jpg),
  [bastón](capturas/combate/combat_arcane_staff.jpg), [arco](capturas/combate/combat_hunter_bow.jpg)
- **Qué se ve**: el tajo de la espada es celeste pálido y casi se pierde en la hierba clara; el
  proyectil del bastón es fino y blanco; el destello de disparo cae sobre la capucha.
- **Por qué afecta**: es la acción que más se repite.
- **Mejora**: borde oscuro o tono más saturado en el tajo, estela con cuerpo en los proyectiles y
  el destello en la punta del arma.
- **Complejidad**: baja. **Impacto visual**: medio-alto. **Android**: neutro.

## P2

| Id | Problema y captura | Por qué afecta | Mejora | Complejidad · impacto · Android |
|---|---|---|---|---|
| VFX-07 | Sylvaryn se sale por arriba y queda bajo la barra ([pulso](capturas/jefes/dragon_pulse.jpg), [cola](capturas/jefes/dragon_tail_penumbra.jpg)) | Se pierde la cabeza, que es lo que avisa | Desplazar el encuadre hacia el jefe | Media · alto · vigilar si se abre la cámara |
| VFX-08 | El aro dorado de subir de nivel ocupa el centro en plena pelea ([captura](capturas/hud/hud_combate.jpg)) | Tapa al enemigo | Más fino y breve si hay enemigos cerca | Baja · medio · nulo |
| VFX-09 | El rayo amarillo del crítico repite y crece con los números ([dagas](capturas/combate/combat_twin_daggers_main.jpg)) | Suma ruido a VFX-01 | Un rayo por golpe múltiple | Baja · medio · a favor |

## Límites de esta parte

- Son fotogramas sueltos: el ritmo, la parada de impacto y la sacudida no se han juzgado.
- `senda_baluarte` y `senda_furia` se tomaron entre dos golpes y no muestran su efecto.
- El combate se mide mejor en un teléfono: el precalentado y los tirones no se ven aquí.
