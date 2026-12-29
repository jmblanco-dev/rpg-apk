# Auditoría de interfaz

HUD, menús y diálogos a 1280 × 720, con comprobaciones a 20:9 y 4:3. Método y prioridades:
[README](README.md). Skill responsable: `brilloria-ui-ux`.

## Lo que ya funciona

- **Los menús son lo más acabado del juego**: marco dorado, fondo oscuro, color por sección y
  botones con estado claro ([menú](capturas/menus/menu.jpg), [forja](capturas/menus/forja.jpg),
  [cofres](capturas/menus/cofres.jpg)).
- **Los botones de combate** son grandes, separados y se distinguen por color y arma.
- **Enfriamiento y coste** se entienden sin texto ([captura](capturas/habilidades/senda_ascua.jpg)).
- **20:9 y 4:3**: el HUD se recoloca sin cortes ([20:9](capturas/hud/hud_20x9.jpg),
  [4:3](capturas/hud/hud_4x3.jpg)).
- La comparación «Ahora → Nivel 2» de la forja y las probabilidades de los cofres son claras.

## P0

### UI-01 · El oscurecido del diálogo no llega a los bordes

- **Captura**: [aldea](capturas/hud/dialogo_aldea.jpg), [20:9](capturas/hud/dialogo_20x9.jpg),
  [gruta](capturas/interiores/gruta.jpg)
- **Qué se ve**: un marco de mundo sin oscurecer alrededor de toda la pantalla.
- **Por qué afecta**: sale en cada conversación y parece un fallo de dibujo. En un móvil con
  cámara en la pantalla, el margen de ese lado será mayor.
- **Causa (confirmada en el código)**: el diálogo cuelga de `SafeAreaFrame`, que se encoge 28, 18,
  28 y 16 unidades más la zona de la cámara; su `ColorRect` sólo llena ese marco.
- **Mejora**: que el oscurecido cuelgue del lienzo completo y la caja siga en la zona segura.
- **Complejidad**: baja. **Impacto visual**: alto. **Android**: nulo.

## P1

### UI-02 · El HUD de combate se queda debajo del diálogo

- **Captura**: [aldea](capturas/hud/dialogo_aldea.jpg), [20:9](capturas/hud/dialogo_20x9.jpg)
- **Qué se ve**: pociones y esquiva se transparentan bajo la caja; ataque y palanca asoman por los
  lados. Objetivo y minimapa siguen presentes.
- **Por qué afecta**: compite con el texto e invita a tocar botones que no responden.
- **Mejora**: ocultar los controles con un fundido corto mientras se habla.
- **Complejidad**: baja. **Impacto visual**: alto. **Android**: a favor: menos dibujo.

### UI-03 · Los avisos tapan el objetivo

- **Captura**: [combate](capturas/hud/hud_combate.jpg), [20:9](capturas/hud/hud_20x9.jpg),
  [élites](capturas/jefes/elites.jpg)
- **Qué se ve**: «Nueva misión» o «Fogata descubierta» pisa el borde inferior de la caja de
  Objetivo y sobresale por la izquierda.
- **Por qué afecta**: dos marcos dorados iguales y montados. Justo cuando cambia el objetivo, se
  lee peor.
- **Mejora**: reservarle un hueco fijo bajo el objetivo, alineado con él, o plegar el objetivo
  mientras dura el aviso.
- **Complejidad**: baja. **Impacto visual**: medio-alto. **Android**: nulo.

### UI-04 · Los personajes hablan con una letra en vez de su cara

- **Captura**: [Brezo](capturas/hud/dialogo_aldea.jpg)
- **Qué se ve**: un círculo con la inicial. Lumo sí tiene cara y la heroína también, en su panel.
- **Por qué afecta**: la historia se apoya en los vecinos y hoy no tienen rostro al hablar.
- **Mejora**: retrato del propio modelo, como el de la heroína, capturado una vez y guardado.
- **Skill de apoyo**: `brilloria-art`.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: bajo si se guarda como imagen; no
  mantener una escena 3D viva durante el diálogo.

### UI-05 · El mapa se lee mal

- **Captura**: [mapa](capturas/menus/mapa.jpg)
- **Qué se ve**: terreno casi negro sin explorar, iconos amontonados en la aldea y un gran marco
  verde liso alrededor del rombo. Con poco descubierto, apenas hay relieve ni nombres.
- **Por qué afecta**: es la herramienta para orientarse y no ayuda a elegir adónde ir.
- **Mejora**: aprovechar el espacio, aclarar los caminos, nombrar los parajes, juntar iconos
  cercanos y dar a la zona sin explorar un tratamiento de niebla dibujada.
- **Skill de apoyo**: `brilloria-level-design`.
- **Complejidad**: media. **Impacto visual**: medio-alto. **Android**: bajo, es una imagen fija.
- **Límite**: capturado con el 1 % descubierto. Falta ver un mapa avanzado y el de 20:9.

### UI-06 · Textos pequeños en datos importantes

- **Captura**: [talentos](capturas/menus/talentos.jpg), [Raíz Apagada](capturas/jefes/jefe_raiz.jpg),
  [héroe](capturas/menus/heroe.jpg)
- **Qué se ve**: nombres de talento, subtítulo del jefe, recurso de senda bajo el maná y notas de
  estadísticas son diminutos sobre fondo oscuro.
- **Por qué afecta**: en un teléfono de 6 pulgadas estarán en el límite. No se ha comprobado en uno.
- **Mejora**: un mínimo de 13, que es el del propio proyecto, y 14 o más para lo que decide una
  compra o un talento; acortar textos antes que encogerlos.
- **Complejidad**: baja-media. **Impacto visual**: medio. **Android**: nulo.

## P2

| Id | Problema y captura | Por qué afecta | Mejora | Complejidad · impacto · Android |
|---|---|---|---|---|
| UI-07 | Códice de enemigos sólo con texto ([captura](capturas/menus/codice.jpg)) | Un bestiario sin criaturas no apetece | Retrato pequeño por enemigo, en silueta si no se conoce | Media · medio-alto · cargar por página |
| UI-08 | Mucho panel vacío en [botica](capturas/menus/botica.jpg) y [equipo](capturas/menus/equipo.jpg) | Se ve sin terminar junto a la forja | Ajustar el alto o añadir ilustración | Baja · medio · nulo |
| UI-09 | En 4:3 la heroína queda tras los huecos de equipo ([captura](capturas/menus/equipo_4x3.jpg)) | Tapa manos y armas | Alejar el modelo según el ancho | Baja · bajo · nulo |
| UI-10 | Los paneles de Héroe tocan el marco dorado y el nombre roza la esquina ([captura](capturas/menus/heroe.jpg)) | Rompe el orden del resto | Mismo margen que la forja | Baja · bajo · nulo |
| UI-11 | «Una esquirla brilla cerca» en rosa grande sobre la heroína, con la flecha debajo ([captura](capturas/interiores/cueva_galeria.jpg)) | Se apilan dos avisos en el centro | Llevarlo al hueco de avisos | Baja · medio · nulo |
| UI-12 | La flecha y los metros del objetivo caen sobre el enemigo ([captura](capturas/habilidades/senda_escarcha.jpg)) | Más ruido en el punto que se mira | Ocultarla en combate | Baja · medio · nulo |

## Límites de esta parte

Se han mirado imágenes fijas. No se han valorado animaciones, tacto, sonido ni alcance del
pulgar, y las pantallas de carga y de partidas no se capturaron.
