# Propuesta: alturas con sentido en todo el mapa de la región 1

Estado: **construida en la v1.0.2** con cambios acordados después: sin C1–C3 ni C5, con
escalas en lugar de toboganes y con la regla «sólo se pelea en el mismo nivel». R1 y R2 no se
construyeron (ver «Alturas» en docs/REGION1.md). Lo que sigue es la propuesta original. Planta: [alturas-planta.svg](alturas-planta.svg).

## La idea

Hoy las alturas son rellanos sueltos en un bosque llano. La propuesta le da una regla al mapa
entero: **el valle es un cuenco**. El centro y la esquina de llegada (cerca de la cámara) se quedan
bajos y llanos, y el terreno sube hacia el norte y el oeste, que es donde están los sitios finales
(Cresta, cascada, templo, cueva) y donde lo alto no tapa el camino. Subir es acercarse a algo
importante.

Tres capas, que se pueden elegir por separado.

## Capa 1 · Zonas a otro nivel (N)

| | Qué | Alto | Cómo se sube | Qué cambia |
|---|---|---|---|---|
| N1 | **Meseta de la Cresta**: toda la Cresta de ceniza, de la pared del río a la cara sur | 2,4 m | Tres escaleras en los tres huecos que ya tienen sus acantilados (vado del centro, camino del este, vado del norte) | Sus dos campamentos y su fogata quedan arriba: es la primera zona con combate en alto. La cornisa actual pasa a ser su balcón sobre el río |
| N2 | **Gradas del Templo**: dos escalones anchos antes del zócalo | 1,2 y 2,4 m | Escalinata por cada camino (el de la Ciénaga y el del oeste) | El campamento de la entrada queda en la primera grada. El templo se ve desde lejos como el punto más alto |
| N3 | **Repisa de la cueva**: la boca, sobre un escalón de roca | 1,3 m | Escalera al este | El campamento del camino sigue abajo |
| N4 | **Rellano del molino**: un nivel intermedio bajo lo alto de la cascada | 1,2 m | El sendero del molinero lo atraviesa | La cascada se lee en tres niveles |
| N5 | **Balcón de llegada**: el portal, sobre una terraza baja | 1,0 m | Escalinata hacia la aldea | Lo primero que se ve al llegar es el valle desde arriba |
| N6 | **Ribazos de la Hondonada**: dos taludes bajos al norte y al oeste | 0,8 m | Se entra por el camino, que baja entre ellos | La Hondonada se lee hundida sin bajar el suelo |

El Bosque marchito, el Claro de la higuera y la Ciénaga se quedan llanos: son el fondo del cuenco y
donde más se pelea.

## Capa 2 · Rutas altas (R)

| | Recorrido | Qué aporta |
|---|---|---|
| R1 | **Paso del escarpe**: por encima del escarpe entre la Ciénaga y la Cascada, con un tronco-puente sobre el camino que lo cruza | Atajo Ciénaga → Cascada que evita el campamento del camino y acaba en una bajada sobre el campamento del molino. Se pasa por debajo del puente yendo por el camino normal |
| R2 | **Camino alto del norte**: de la meseta de la Cresta por la pared del río, puente sobre el río encima de la cascada, Peña del Alba, puente del árbol y lo alto de la cascada | Une la Cresta con la Cascada sin bajar al valle. Necesita N1 |
| R3 | **Cornisa del oeste**: de la repisa de la cueva a las gradas del templo, pegada al acantilado del oeste | Segunda ruta cueva → templo, con bajada de un solo sentido al llegar. Necesita N2 y N3 |

Cada ruta se abre desde un extremo, como los atajos actuales, y ahorra al menos 40 m (la regla que
ya comprueba `layout_check`).

## Capa 3 · La altura en el combate (C)

| | Regla | Por qué |
|---|---|---|
| C1 | **Nidos en alto**: lanzaesporas apostados en repisas de 1,3 m (cinco, marcados en la planta) | Dispara desde arriba; hay que subir a por él o esquivar mientras se pelea abajo |
| C2 | **Los lobos saltan**: suben de un brinco a las alturas de hasta 1,3 m. Los miradores quedan excluidos | Una repisa baja deja de ser un refugio; las de 2,4 m siguen siéndolo |
| C3 | **Caída en picado**: bajar por un tobogán o un borde sobre un enemigo es un golpe en área que aturde 1 s | Premia llegar por arriba (R1 acaba justo encima de un campamento) |
| C4 | **Retirada**: un enemigo que no puede alcanzarte durante 3 s vuelve a su sitio y se cura | Evita matar desde arriba sin riesgo con arco o bastón. Hoy no hay ninguna regla así |
| C5 | **Ventaja de altura** para arco y bastón (más alcance desde arriba) | Opcional; no la recomiendo: con C4 ya hay equilibrio y esto lo complica |

## Qué obliga a tocar

- **Suelo por trozos**: N1 y N2 son grandes; la hierba, los árboles y las rocas generados deben
  ponerse a la altura del terreno. Es la parte cara y la que se descartó en la fase 5.
- **Enemigos**: ya toman su altura del terreno, pero hoy ninguno vive arriba. Con N1 hay que
  comprobar persecución, avisos de ataque y botín sobre la meseta.
- **Trazado**: `layout_check` y la planta tienen que entender que una zona entera está en alto.
- **Presupuesto**: la Cresta ya ronda los 96 000–104 000 triángulos. Cada pared nueva cuenta.
- **Ritmo**: R1–R3 acortan recorridos; hay que volver a pasar las cuentas de duración y experiencia.
- **Combate** (C2–C4): cambian reglas de pelea; hay que repetir los duelos de bots.

## Paquetes

| | Incluye | Alcance |
|---|---|---|
| **A · Remates** | N3, N4, N5, N6, R1, C1, C4 | Sin zonas enteras en alto. El mapa gana lectura y una ruta, con poco riesgo |
| **B · El cuenco** (recomendado) | A + N1, N2, R2, R3 | El mapa entero sube hacia el norte y el oeste. Es el rediseño que pedías |
| **C · Completo** | B + C2, C3 | Además, la altura cambia cómo se pelea |

Orden de construcción dentro de B: N1 (lo más incierto, primero) → R2 → N2 → N3 y R3 → R1 → N4–N6 →
C1 y C4. Una planta y una captura por pieza antes de pasar a la siguiente.
