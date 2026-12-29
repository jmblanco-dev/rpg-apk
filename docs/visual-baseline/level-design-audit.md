# Auditoría de trazado y verticalidad

Lo que se percibe del mapa al recorrerlo: alturas, escaleras, pendientes, hitos y composición.
Método y prioridades: [README](README.md). Skill responsable: `brilloria-level-design`, con
`brilloria-environment-art` para el aspecto.

**Aviso**: mover alturas, caminos o recompensas es un cambio de fondo. Según las reglas del
proyecto, lo que aquí se recomienda se propone y se aprueba antes de construirlo.

## Lo que ya funciona

- Los caminos se leen de un vistazo y las bifurcaciones están claras.
- Los hitos de mazmorra (templo, cueva, guarida) se reconocen por la silueta
  ([cueva](capturas/terreno/puerta_cueva.jpg), [guarida](capturas/terreno/puerta_draco.jpg)).
- El alto de la cascada es la única altura con sensación de lugar: escalera, borde, fogata y
  gruta ([captura](capturas/verticalidad/alto_cascada.jpg)). Es el modelo a seguir.
- La silueta del héroe tras un obstáculo evita perderlo
  ([ejemplo](capturas/verticalidad/acantilado_cresta_bajo.jpg)).

## P1

### LVL-01 · El bosque es plano y sus acantilados no separan alturas

- **Captura**: [Cresta, lado bajo](capturas/verticalidad/acantilado_cresta_bajo.jpg),
  [lado alto](capturas/verticalidad/acantilado_cresta_alto.jpg),
  [vista abierta](capturas/general/general_cresta.jpg)
- **Qué se ve**: a los dos lados del acantilado el suelo está a la misma altura. El recorrido
  registró y = 0 en ambos puntos: la pared es una valla de roca, no un escalón.
- **Por qué afecta**: el nombre «Cresta» promete altura y el jugador no sube nunca. Fuera de las
  lomas (1,3 a 2,4 m) toda la exploración ocurre en un plano.
- **Mejora**: elegir **un** paraje, la Cresta, y darle altura real de unos 2 m con una subida
  principal y una bajada rápida. Medir el resultado antes de repetirlo.
- **Complejidad**: alta (alturas, navegación, enemigos, cámara). **Impacto visual**: muy alto.
  **Android**: medio; la Cresta mide 83 400 triángulos y 80 llamadas más 23 de sombras. Los
  taludes impiden simplificar el suelo y suman triángulos.

### LVL-02 · Los miradores no enseñan nada

- **Captura**: [Cresta arriba](capturas/verticalidad/mirador_cresta_arriba.jpg),
  [Marchito arriba](capturas/verticalidad/mirador_marchito_arriba.jpg),
  [Cresta al pie](capturas/verticalidad/mirador_cresta_pie.jpg)
- **Qué se ve**: la misma loma cuadrada con la misma escalera en los dos. Arriba el encuadre es
  idéntico al de abajo: se ve el mismo trozo de suelo.
- **Por qué afecta**: un mirador promete una vista. Sin ella, sólo premia el cofre.
- **Mejora**: que al llegar la cámara se abra un momento, y que cada uno tenga silueta y tema
  propios (atalaya, roca partida, tocón gigante).
- **Skill de apoyo**: `brilloria-ui-ux`, si el gesto de cámara lleva aviso.
- **Complejidad**: media. **Impacto visual**: alto. **Android**: **riesgo alto si se abre
  mucho**. Con la vista a 2,4 veces se midieron de 144 000 a 191 000 triángulos y hasta 245
  llamadas, muy por encima del tope. La apertura tendría que ser corta y con menos adorno.

### LVL-03 · Tres escaleras de tres juegos

- **Captura**: [loma](capturas/verticalidad/loma_escarpe_pie.jpg),
  [molinero, pie](capturas/verticalidad/escalera_molinero_pie.jpg),
  [molinero, mitad](capturas/verticalidad/escalera_molinero_mitad.jpg),
  [templo](capturas/interiores/templo_piso2.jpg)
- **Qué se ve**: troncos entre piedras en las lomas, tablones oscuros en el molinero y losa en el
  templo. La del molinero nace entre rocas que ocultan parte del tramo y del héroe.
- **Por qué afecta**: la escalera es la señal de «aquí se sube». Si cambia cada vez y además se
  esconde, el jugador no la aprende y pasa de largo del mejor sitio elevado.
- **Mejora**: un solo lenguaje en el exterior (el de troncos), con canto claro en cada peldaño y
  arranque sobre el camino. Despejar las rocas del molinero. La losa se queda para el templo.
- **Complejidad**: baja-media. **Impacto visual**: medio-alto. **Android**: neutro.

### LVL-04 · Caminos anchos, uniformes y alguno que muere en nada

- **Captura**: [canal viejo](capturas/agua/canal_viejo.jpg),
  [vista abierta de la aldea](capturas/general/general_aldea.jpg), [cruce](capturas/general/aldea.jpg)
- **Qué se ve**: casi todos tienen el mismo ancho y el mismo tono; junto al canal, el camino
  termina en un borde redondo en mitad del césped.
- **Por qué afecta**: sin jerarquía no se distingue la ruta principal de un desvío, y un final
  seco parece un error.
- **Mejora**: principal ancha y clara; secundarias a un 60 % con hierba invadiendo; senderos de
  secreto casi borrados. Todo final debe acabar en algo.
- **Complejidad**: media. **Impacto visual**: medio-alto. **Android**: neutro.

### LVL-05 · Las copas y las rocas tapan al héroe en el combate

- **Captura**: [Marchito](capturas/verificacion/metal900_marchito.jpg),
  [combate](capturas/hud/hud_combate.jpg)
- **Qué se ve**: árboles pegados al camino cubren al héroe y al enemigo. La silueta ayuda, pero
  no deja leer la animación ni el aviso de ataque. En la segunda, un árbol tapa al objetivo entero.
- **Por qué afecta**: jugabilidad además de estética: se pierde el momento de esquivar.
- **Mejora**: franja libre al sur y al este de caminos y zonas de pelea (los lados que quedan
  delante de la cámara), usando ahí piezas bajas.
- **Complejidad**: baja-media. **Impacto visual**: medio-alto. **Android**: neutro.

## P2

| Id | Problema y captura | Por qué afecta | Mejora | Complejidad · impacto · Android |
|---|---|---|---|---|
| LVL-06 | El tobogán acaba en una cuña recta sobre la hierba ([captura](capturas/verticalidad/loma_escarpe_tobogan.jpg)) | La bajada rápida se ve colocada encima | Extender la tierra en abanico al pie | Baja · medio · nulo |
| LVL-07 | Las lomas son bloques de planta casi cuadrada ([Marchito](capturas/verticalidad/mirador_marchito_arriba.jpg)) | Se repite la misma pieza | Dos o tres plantas irregulares | Media · medio · bajo |
| LVL-08 | Galería de la cueva y pisos del templo con mucho suelo uniforme ([galería](capturas/interiores/cueva_galeria.jpg), [piso 1](capturas/interiores/templo_piso1.jpg)) | Menos presencia que sus puertas | Un foco de luz y un hito por sala | Media · medio · hay margen: de 28 000 a 46 000 triángulos |

## Composición por paraje

| Paraje | Foco actual | Lectura | Qué falta |
|---|---|---|---|
| Aldea | Fogata entre pilares | Media | Un hito alto y casas distintas |
| Marchito | Cruce de caminos | Media | Un árbol dominante |
| Gran Seco | Árbol gigante | Alta | Nada urgente |
| Cascada | Cortina de agua | Alta, rota por las costuras | ENV-03 |
| Cresta | Hito de ceniza | Media | Altura real |
| Ciénaga | Higuera y charcos | Media | Agua creíble |
| Hondonada | Higuera y setas | Alta | Nada urgente |
| Templo | Puerta | Muy alta | Nada urgente |
