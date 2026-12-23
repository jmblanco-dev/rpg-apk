#!/bin/sh
# Construye un arma de Sculta (v0.86.x): tools/sculta/<id>.sculta → assets/weapons/<id>.glb.
#
# Uso (desde la raíz del proyecto):
#     sh tools/sculta/build.sh <id>            (un arma)
#     sh tools/sculta/build.sh <id> armor      (un adorno de prenda → assets/armor/<id>.glb)
#
# También deja el render propio de Sculta (4 vistas) en .preview/sculta_<id>.png y reimporta
# en Godot. La versión de Sculta va fijada: si cambia su lenguaje, no se rompen las armas.
# Necesita Node (npx); la primera vez descarga el paquete (unos 2 MB) en la caché de npm.
set -e
SCULTA_VERSION=0.4.7
id="$1"
# Segundo argumento: carpeta de assets/ a la que va (weapons por defecto; armor para los
# adornos de las prendas de conjunto, HeroModel._add_ornament).
kind="${2:-weapons}"
if [ -z "$id" ]; then
	echo "Uso: sh tools/sculta/build.sh <id> [weapons|armor]   (hay que crear antes tools/sculta/<id>.sculta)" >&2
	exit 2
fi
if [ "$id" = "plantilla" ]; then
	echo "La plantilla no se construye: cópiala a tools/sculta/<id>.sculta." >&2
	exit 2
fi
src="tools/sculta/$id.sculta"
[ -f "$src" ] || { echo "No existe $src" >&2; exit 2; }
mkdir -p "assets/$kind" .preview
# --strict: si alguna pieza no sale cerrada (o una booleana es aproximada) no escribe nada.
npx -y -p "sculta-3d@$SCULTA_VERSION" sculta eval --strict --scene \
	--out "assets/$kind/$id.glb" --render ".preview/sculta_$id.png" "$src"
godot --headless --path . --import > /dev/null 2>&1 || true
echo "Listo: assets/$kind/$id.glb  (mira .preview/sculta_$id.png y render_preview.gd -- weapon <variante> o armor <piezas>)"
