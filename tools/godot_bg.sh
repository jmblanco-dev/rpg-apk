#!/bin/zsh
# Lanza Godot sin quitarte el foco (v1.0): las herramientas de tools/preview minimizan
# su ventana nada más abrirse y dibujan igual (BRILLORIA_BACKGROUND, background_window.gd),
# y si Godot se pone delante, el foco vuelve a la última app que usabas. Mismos argumentos que el binario de Godot; la salida y el
# código de salida son los suyos. Con --headless no abre ventana y no hace falta.
#
#   tools/godot_bg.sh --path . -s res://tools/preview/capture_place.gd -- plaza
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}

front_name() { lsappinfo info -only name "$(lsappinfo front)" 2>/dev/null | head -1 | cut -d'"' -f2; }
front_bundle() { lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | grep bundleID= | cut -d'"' -f2; }

last=$(front_bundle)
BRILLORIA_BACKGROUND=1 "$GODOT" "$@" < /dev/null &
pid=$!
while kill -0 $pid 2>/dev/null; do
	if [[ $(front_name) == Godot* ]]; then
		[[ -n $last ]] && open -b "$last" 2>/dev/null
	else
		current=$(front_bundle)
		[[ -n $current ]] && last=$current
	fi
	sleep 0.1
done
wait $pid
