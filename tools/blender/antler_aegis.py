"""Égida real (antler_aegis): espada y escudo del Rey Limo, modelados por código.

Uso (desde la raíz del proyecto):
    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python tools/blender/antler_aegis.py

Escribe dos modelos (diseño propio):
  assets/weapons/antler_aegis.glb — espada: hoja ancha en forma de hoja de laurel (más ancha
      a dos tercios), con sección de rombo y un canal de gel (Core) que asoma por las dos
      caras; guarda en forma de corona con tres puntas hacia arriba y una gema; pomo en gota.
  assets/weapons/antler_aegis_shield.glb — escudo: rodela abombada (Blade: brilla con la
      calidad) con un borde de gel (Guard), una corona dorada en relieve (Gold) y un
      umbo de gel en el centro (Gem). La cara mira hacia −X (en Godot también −X), como el
      escudo procedural; el grosor va en X.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import weapon_kit as kit  # noqa: E402

import bpy  # noqa: E402

# Espada: la procedural llega a −0,98 m.
BLADE_TOP = -0.09
BLADE_LENGTH = 0.86
BLADE_WIDTH = 0.15
BLADE_THICK = 0.04
STEPS = 10


def blade_half_width(t: float) -> float:
    # Hoja de laurel: se ensancha hasta t ≈ 0,6 y se cierra en punta.
    return BLADE_WIDTH * 0.5 * (0.82 + 0.45 * math.sin(math.pi * min(t / 0.62, 1.0) * 0.5)) * (1.0 - max(0.0, (t - 0.62) / 0.38) ** 1.6)


def blade_sections(width_scale: float, thick_scale: float, t0: float = 0.0, t1: float = 1.0) -> list:
    sections = []
    for i in range(STEPS + 1):
        t = t0 + (t1 - t0) * i / STEPS
        if t >= 0.999:
            break
        z = BLADE_TOP - BLADE_LENGTH * t
        sections.append(kit.diamond(0.0, z, max(0.004, blade_half_width(t) * width_scale), BLADE_THICK * 0.5 * thick_scale * (1.0 - t * 0.5)))
    return sections


def build_sword() -> None:
    blade = kit.mesh_object("Blade", lambda bm: kit.loft(bm, blade_sections(1.0, 1.0), tip=(0.0, 0.0, BLADE_TOP - BLADE_LENGTH)))
    kit.finish(blade, (1.0, 0.92, 0.55, 1.0))
    core = kit.mesh_object("Core", lambda bm: kit.loft(bm, blade_sections(0.32, 1.45, 0.05, 0.7), tip=(0.0, 0.0, BLADE_TOP - BLADE_LENGTH * 0.78)))
    kit.finish(core, (1.0, 0.95, 0.6, 1.0))

    # Guarda: barra con las puntas hacia abajo (hacia la hoja) y una corona de tres púas
    # hacia arriba, abrazando la empuñadura.
    bar = kit.primitive("Bar", bpy.ops.mesh.primitive_cube_add, (0.0, 0.0, -0.05), size=1.0, scale=(0.3, 0.07, 0.05))
    parts = [bar]
    for side in (-1.0, 1.0):
        parts.append(kit.spike("Tip", (side * 0.13, 0.0, -0.05), (side * 0.2, 0.0, -0.12), 0.035))
    for x, height in ((-0.075, 0.07), (0.0, 0.1), (0.075, 0.07)):
        parts.append(kit.spike("Crown", (x, 0.0, -0.03), (x * 1.2, 0.0, -0.03 + height), 0.026))
    kit.finish(kit.join("Guard", parts), (0.45, 0.95, 0.45, 1.0))

    gem = kit.primitive("Gem", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, -0.05), segments=8, ring_count=4, radius=0.045, scale=(1.0, 1.3, 1.0))
    kit.finish(gem, (1.0, 0.95, 0.6, 1.0))
    grip = kit.primitive("Grip", bpy.ops.mesh.primitive_cylinder_add, (0.0, 0.0, 0.04), vertices=6, radius=0.032, depth=0.15)
    kit.finish(grip, kit.LEATHER)
    pommel = kit.primitive("Pommel", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, 0.14), segments=6, ring_count=4, radius=0.048, scale=(1.0, 1.0, 1.35))
    kit.finish(pommel, (0.45, 0.95, 0.45, 1.0))
    kit.export("antler_aegis.glb")


SHIELD_RADIUS = 0.34
SHIELD_SIDES = 12


def dome(bm) -> None:
    """Rodela abombada: tres anillos que salen hacia −X y un vértice en el centro."""
    sections = []
    for radius, depth in ((SHIELD_RADIUS, 0.0), (SHIELD_RADIUS * 0.72, -0.045), (SHIELD_RADIUS * 0.38, -0.075)):
        sections.append([(depth, math.cos(math.tau * i / SHIELD_SIDES) * radius, math.sin(math.tau * i / SHIELD_SIDES) * radius) for i in range(SHIELD_SIDES)])
    back = [(0.03, p[1], p[2]) for p in sections[0]]
    kit.loft(bm, [back] + sections, tip=(-0.09, 0.0, 0.0))


def rim(bm) -> None:
    """Borde de gel: un aro grueso de sección cuadrada alrededor de la rodela."""
    outer, inner = SHIELD_RADIUS + 0.035, SHIELD_RADIUS - 0.02
    rings = []
    for x, radius in ((0.035, inner), (0.035, outer), (-0.03, outer), (-0.03, inner)):
        rings.append([bm.verts.new((x, math.cos(math.tau * i / SHIELD_SIDES) * radius, math.sin(math.tau * i / SHIELD_SIDES) * radius)) for i in range(SHIELD_SIDES)])
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for k in range(SHIELD_SIDES):
            bm.faces.new((a[k], a[(k + 1) % SHIELD_SIDES], b[(k + 1) % SHIELD_SIDES], b[k]))


def crown(bm) -> None:
    """Corona en relieve sobre la cara: base y cinco puntas (en el plano YZ, a x = −0,07)."""
    x_front, x_back = -0.1, -0.055
    base_y, top_y = -0.03, 0.17
    width = 0.2
    points = 5
    outline = [(-width, base_y - 0.05), (width, base_y - 0.05)]
    for i in range(2 * points + 1):
        y = width - 2.0 * width * i / (2 * points)
        if i % 2 == 0:
            z = base_y
        else:
            z = top_y if i == points else top_y - 0.04
        outline.append((y, z))
    front = [bm.verts.new((x_front, z, y)) for z, y in outline]
    back = [bm.verts.new((x_back, z, y)) for z, y in outline]
    n = len(outline)
    bm.faces.new(front)
    bm.faces.new(tuple(reversed(back)))
    for k in range(n):
        bm.faces.new((front[k], back[k], back[(k + 1) % n], front[(k + 1) % n]))


def build_shield() -> None:
    kit.reset()
    kit.finish(kit.mesh_object("Blade", dome), (1.0, 0.92, 0.55, 1.0))
    kit.finish(kit.mesh_object("Guard", rim), (0.45, 0.95, 0.45, 1.0))
    kit.finish(kit.mesh_object("Gold", crown), kit.GOLD)
    boss = kit.primitive("Gem", bpy.ops.mesh.primitive_uv_sphere_add, (-0.085, 0.0, -0.1), segments=8, ring_count=4, radius=0.06, scale=(0.7, 1.0, 1.0))
    kit.finish(boss, (1.0, 0.95, 0.6, 1.0))
    kit.export("antler_aegis_shield.glb")


kit.reset()
build_sword()
build_shield()
