# Auditoría de entorno

Terreno, agua, vegetación, materiales, luz y Penumbra del Bosque Esmeralda. Cómo se
hicieron las capturas y qué significan las prioridades: [README](README.md).

Skill responsable por defecto: `brilloria-environment-art`. El coste en Android es una
estimación razonada; no se ha medido en ningún teléfono.

## Lo que ya funciona

- **El río** es la mejor superficie del juego: corriente, espuma, orilla de arena y color con
  profundidad ([recodo](capturas/agua/recodo_rio.jpg), [vado](capturas/agua/vado_centro.jpg)).
  Es la referencia para el resto del agua.
- **La paleta por paraje** se distingue sin leer un cartel: Marchito cálido, Cresta de ceniza,
  Ciénaga fría, Hondonada con setas azules y violetas.
- **La Penumbra** convierte el bosque en otro sitio y deja al héroe como único color
  ([Marchito gris](capturas/penumbra/marchito.jpg)).
- **La puerta del templo** es el hito mejor compuesto del exterior
  ([captura](capturas/terreno/puerta_templo.jpg)).
- Contorno, sombreado por bandas y volúmenes simples son coherentes entre piezas.

## P0

### ENV-01 · Las lomas siguen a todo color dentro del bosque gris

- **Captura**: [detalle](capturas/detalles/lomas_en_gris.jpg),
  [cascada](capturas/penumbra/cascada.jpg), [claro de la higuera](capturas/penumbra/claro_higuera.jpg)
- **Qué se ve**: césped verde, tierra rojiza y flores amarillas en las lomas, con todo lo de
  alrededor gris.
- **Por qué afecta**: el capítulo se llama «El bosque sin color». Una loma verde rompe la idea
  central y adelanta la recompensa de devolver el color.
- **Causa (confirmada en el código)**: `TerraceBuilder.build` usa materiales compartidos de
  `ToonMaterials.terrain()` y `vertex_colored()` que no pasan por `ClearingBuilder._dim()`, así
  que la Penumbra no los tiñe.
- **Mejora**: dar a las lomas materiales registrados en la Penumbra, también a sus rocas y plantas.
- **Complejidad**: baja. **Impacto visual**: alto. **Android**: nulo o casi (algún material más,
  por lo que alguna llamada puede dejar de agruparse).

### ENV-02 · Bordes de camino en dientes de sierra

- **Captura**: [detalle](capturas/detalles/bordes_camino.jpg),
  [claro](capturas/terreno/claro_higuera.jpg), [ruinas](capturas/terreno/ruinas_claro.jpg),
  [Gran Seco](capturas/general/gran_seco.jpg)
- **Qué se ve**: cuando el camino va en vertical por la pantalla, el borde forma picos
  regulares. En horizontal sale suave. Igual en Metal y Vulkan, y a 1600 × 900.
- **Por qué afecta**: el camino está en casi todos los encuadres. Los picos regulares delatan la
  rejilla y parecen un fallo, no una pincelada.
- **Causa**: la máscara del camino se guarda por vértice cada 0,5 m (`GROUND_STEP`, en
  `forest_decor.gd`), y todas las celdas se parten por la misma diagonal (`_quad`). Un borde
  que cruza esa diagonal sale en escalera. Es la explicación que encaja con el código y las
  capturas; falta probarla con un cambio.
- **Mejora**: elegir la diagonal de cada celda según hacia dónde va el borde, o romper el umbral
  con ruido por píxel en `ground.gdshader`. Empezar por la diagonal, que no añade geometría.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: la diagonal no cuesta nada al
  dibujar; el ruido por píxel ocupa toda la pantalla y habría que medirlo. Bajar `GROUND_STEP`
  a 0,25 multiplicaría triángulos justo donde el presupuesto va corto: no se recomienda.

### ENV-03 · La poza de la cascada no parece agua terminada

- **Captura**: [detalle](capturas/detalles/poza_cascada.jpg),
  [cascada](capturas/general/cascada.jpg), [de frente](capturas/agua/cascada_frente.jpg)
- **Qué se ve**: matas de hierba y flores del prado asoman por el agua; se nota la elipse de
  arena del fondo; el arroyo entra como un rectángulo translúcido encima de la poza; y en lo alto
  de la cortina sobresale un pico blanco de la roca.
- **Por qué afecta**: es el hito del norte y el sitio más fotografiable del bosque. Cuatro
  costuras juntas anulan una cortina de agua que por sí sola es buena.
- **Causa**: la hierba, confirmada: `_grass_room()` descarta puertas y sitios reservados, pero no
  la poza; `_avoid` sólo aparta los árboles. El resto, por lo que se ve en la imagen.
- **Mejora**: excluir la poza de la hierba y las flores; fundir la boca del arroyo con la poza;
  dar al fondo un solo color que oscurezca hacia el centro; esconder el borde superior del agua
  tras la roca.
- **Complejidad**: baja (hierba) y media (unión y borde). **Impacto visual**: alto.
  **Android**: neutro. Quitar la superposición translúcida incluso ahorra relleno.

## P1

### ENV-04 · Cuatro aguas distintas en el mismo bosque

- **Captura**: [comparación](capturas/detalles/agua_tres_lenguajes.jpg),
  [canal viejo](capturas/agua/canal_viejo.jpg), [nido](capturas/agua/nido_alimanas.jpg),
  [arroyo al río](capturas/agua/arroyo_rio.jpg)
- **Qué se ve**: el río fluye; el canal viejo es una cinta celeste casi lisa; los charcos son
  polígonos oscuros con dos barras claras; el arroyo cruza la orilla y pisa el río sin mezclarse.
- **Por qué afecta**: el jugador deja de reconocer «agua» como un solo material y el río bueno
  parece de otro juego.
- **Causa**: los charcos salen de `PropFactory.puddle()`, una malla opaca pintada que no usa el
  shader de agua. El canal viejo sí usa el tipo de agua `CHANNEL`: por qué se ve plano **no está
  confirmado**.
- **Mejora**: pasar los charcos al agua compartida en su versión quieta y con orilla irregular;
  igualar el canal con el caz del molino; hacer una desembocadura con espuma.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: pocos metros cuadrados; vigilar
  las llamadas de dibujo en la zona de la cascada, que ya es la más cargada.

### ENV-05 · Vegetación repetida y praderas vacías

- **Captura**: [Marchito](capturas/general/marchito.jpg), [tocones](capturas/vegetacion/tocones.jpg),
  [claro](capturas/terreno/claro_higuera.jpg), [vista abierta](capturas/general/general_marchito.jpg)
- **Qué se ve**: casi todo el bosque se hace con copa redonda, pino y árbol seco, repartidos
  sueltos y a distancias parecidas. Entre caminos queda pradera con motas y matas.
- **Por qué afecta**: no hay masa de bosque ni claros que contrasten, y los sitios se parecen.
- **Mejora**: agrupar en lugar de repartir: grupos de 3 a 5 con un árbol dominante, sotobosque al
  pie y claros de verdad. Una variante por paraje (copa partida, tronco doble, pino joven) y
  2 o 3 piezas medianas (tronco caído, helecho, roca con musgo) antes que más hierba.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: es la mejora con más riesgo.
  Hay encuadres de 95 000 triángulos sobre un tope de 100 000. Debe hacerse **moviendo**
  piezas, no sumando, y por lotes.

### ENV-06 · La Aldea de Rama no parece un pueblo

- **Captura**: [aldea](capturas/general/aldea.jpg), [entrada](capturas/terreno/aldea_camino.jpg)
- **Qué se ve**: tres cabañas con el mismo tejado y las mismas paredes lisas, tramos de valla
  sueltos que no cierran nada y cuatro pilares de los que uno tapa la fogata.
- **Por qué afecta**: es el centro del capítulo y el primer sitio con vecinos; hoy tiene menos
  identidad que cualquier puerta de mazmorra.
- **Mejora**: distinguir las cabañas por oficio (chimenea, toldo, leñera, huerto), cerrar las
  vallas, abrir el pilar que tapa el fuego y añadir un hito alto que se vea al llegar.
- **Skill**: `brilloria-environment-art`, con `brilloria-level-design` para la colocación.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: medio; la aldea ya mide
  74 300 triángulos y 98 llamadas más 16 de sombras.

### ENV-07 · Rayado de sombra sobre copas, rocas y tejados

- **Captura**: [detalle](capturas/detalles/rayado_sombras.jpg) (el último recorte es calidad Baja)
- **Qué se ve**: un tramado oscuro de rayas finas en la parte alta de las formas redondas.
  Desaparece en Baja, que no tiene sombra de sol. A 900 px y con Vulkan sigue, pero es pequeño.
- **Por qué afecta**: ensucia superficies que el estilo quiere limpias. Sobre roca puede pasar
  por trazo a mano; sobre una copa lisa parece un fallo.
- **Causa probable**: la superficie se da sombra a sí misma. El sol usa `shadow_bias 0.08`,
  `shadow_normal_bias 2.5` y `shadow_blur 0`. Falta comprobarlo cambiando los valores.
- **Mejora**: ajustar el sesgo y volver a mirar que las sombras de pies y troncos no se despeguen.
- **Complejidad**: baja, con cuidado: afecta a todo el juego. **Impacto visual**: medio.
  **Android**: nulo si sólo cambia el sesgo. La sombra depende del aparato: hay que verla en uno.

### ENV-08 · Dos lenguajes de roca

- **Captura**: [cortina](capturas/agua/cortina.jpg), [cresta](capturas/verticalidad/acantilado_cresta_alto.jpg),
  [alto de la cascada](capturas/verticalidad/alto_cascada.jpg)
- **Qué se ve**: la cascada son bultos lisos y grandes; a su lado, columnas hexagonales facetadas.
- **Por qué afecta**: las piezas que se tocan parecen de colecciones distintas, y las columnas
  repiten tanto que se leen como un patrón.
- **Mejora**: un solo criterio: caras facetadas y canto claro para todo, con dos o tres
  alturas y anchos de columna y remates rotos.
- **Complejidad**: media. **Impacto visual**: medio-alto. **Android**: neutro si se respeta el
  número de caras actual.

### ENV-09 · El césped de lo alto es otra superficie

- **Captura**: [alto de la cascada](capturas/verticalidad/alto_cascada.jpg),
  [cornisa](capturas/verticalidad/cornisa_borde.jpg)
- **Qué se ve**: arriba el verde es apagado y casi liso, con un abanico de sombreado; abajo es
  vivo, con manchas y briznas.
- **Por qué afecta**: subir debería ser un premio y el suelo de arriba parece sin terminar.
- **Mejora**: que las superficies elevadas compartan color, manchas y matas con el suelo.
- **Complejidad**: media. **Impacto visual**: medio. **Android**: bajo; el encuadre ya mide
  95 200 triángulos, así que las matas deben salir de otro sitio.

## P2

| Id | Problema y captura | Por qué afecta | Mejora | Complejidad · impacto · Android |
|---|---|---|---|---|
| ENV-10 | Los rayos de luz acaban en un borde visible sobre roca y suelo elevado ([alto](capturas/verticalidad/alto_cascada.jpg), [escalera](capturas/verticalidad/escalera_molinero_pie.jpg)) y dejan manchas en la [aldea](capturas/general/aldea.jpg) | Delatan que son láminas | Desvanecer los dos extremos y apoyar el rayo en la altura real | Baja · medio · nulo |
| ENV-11 | Motas de ambiente como cuadrados blancos ([Hondonada](capturas/general/hondonada.jpg), [poza](capturas/detalles/poza_cascada.jpg)) y brasas como discos naranjas ([hito](capturas/terreno/hito_ceniza.jpg)) | Parecen píxeles rotos | Forma de hoja, espora o chispa en la propia malla | Baja · medio · nulo |
| ENV-12 | Manchas de ceniza con contorno de polígono ([cresta](capturas/general/cresta.jpg)) | Parecen pegatinas sobre la hierba | Integrarlas en la máscara del suelo o romper el borde | Media · medio · mejora si salen de la malla aparte |
| ENV-13 | Tronco de las higueras como una mesa de patas negras ([Ciénaga](capturas/general/cienaga.jpg)) | Es el árbol sagrado de la historia | Raíces que se abran desde un tronco único; skill `brilloria-art` de apoyo | Media · medio · neutro |
| ENV-14 | El arroyo tiene orillas negras y dentadas ([arroyo](capturas/agua/arroyo.jpg)) | Contrasta con la arena del río | Reutilizar la orilla del río | Media · medio · bajo |

## Coherencia de materiales y luz

El suelo pinta manchas suaves; la madera, la roca y los tejados son colores casi planos con
contorno. El conjunto es coherente, pero la parte «pintada a mano» vive sólo en el suelo y el
río. Para acercarse a la referencia bastaría llevar a tejados, rocas y troncos dos recursos sin
textura: degradado de abajo arriba y canto claro, ambos por color de vértice, que en Android no
añaden lecturas de textura.
