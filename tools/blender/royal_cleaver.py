"""Cuchilla del Rey (royal_cleaver): el mandoble que cortó la corona del Rey Limo.

Uso (desde la raíz del proyecto):
    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python tools/blender/royal_cleaver.py

Escribe assets/weapons/royal_cleaver.glb. Diseño propio:
  - Hoja de cuchilla: más ancha hacia el final y con la punta cortada en bisel (el filo,
    hacia +X, es más largo que el lomo). Sección asimétrica: el lomo es grueso y el filo fino.
  - Clavados en el lomo, tres trozos de la corona del Rey (Gold) que asoman hacia fuera.
  - Una veta de gel (Core) a lo largo de la hoja que asoma por las dos caras.
  - Guarda ancha con dos ganchos hacia la hoja, empuñadura larga a dos manos y pomo.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import weapon_kit as kit  # noqa: E402

import bpy  # noqa: E402

BLADE_TOP = -0.14
BLADE_LENGTH = 1.36      # la procedural llega a −1,55 m
SPINE_SHORT = 0.12       # el lomo acaba antes que el filo (bisel de la punta)
STEPS = 9


def half_width(t: float) -> float:
    return 0.08 + 0.045 * t


def sections(width_scale: float, thick: float, t0: float, t1: float, bevel: bool) -> list:
    rings = []
    for i in range(STEPS + 1):
        t = t0 + (t1 - t0) * i / STEPS
        w = half_width(t) * width_scale
        z_edge = BLADE_TOP - BLADE_LENGTH * t
        z_spine = BLADE_TOP - (BLADE_LENGTH - (SPINE_SHORT if bevel else 0.0)) * t
        center = -0.01
        rings.append([
            (center - w, 0.0, z_spine),            # lomo
            (center - w * 0.55, -thick, z_spine),  # cara delantera, cerca del lomo
            (center + w, 0.0, z_edge),             # filo
            (center - w * 0.55, thick, z_spine),   # cara trasera
        ])
    return rings


def build() -> None:
    kit.reset()
    blade = kit.mesh_object("Blade", lambda bm: kit.loft(bm, sections(1.0, 0.03, 0.0, 1.0, True)))
    kit.finish(blade, (0.65, 1.0, 0.5, 1.0))
    core = kit.mesh_object("Core", lambda bm: kit.loft(bm, [
        [(x * 0.3 + 0.01, y * 1.5, z) for x, y, z in ring] for ring in sections(1.0, 0.03, 0.06, 0.82, False)
    ], tip=(0.0, 0.0, BLADE_TOP - BLADE_LENGTH * 0.9)))
    kit.finish(core, (0.7, 1.0, 0.5, 1.0))

    # Trozos de la corona del Rey clavados en el lomo, asomando hacia −X.
    shards = []
    for t, height in ((0.3, 0.1), (0.48, 0.14), (0.66, 0.1)):
        z = BLADE_TOP - (BLADE_LENGTH - SPINE_SHORT) * t
        x = -0.01 - half_width(t)
        shards.append(kit.spike("Shard", (x + 0.03, 0.0, z), (x - height, 0.0, z + 0.04), 0.035))
    kit.finish(kit.join("Gold", shards), kit.GOLD)

    bar = kit.primitive("Bar", bpy.ops.mesh.primitive_cube_add, (0.0, 0.0, -0.08), size=1.0, scale=(0.5, 0.09, 0.07))
    hooks = [bar]
    for side in (-1.0, 1.0):
        hooks.append(kit.spike("Hook", (side * 0.22, 0.0, -0.09), (side * 0.3, 0.0, -0.22), 0.045))
    kit.finish(kit.join("Guard", hooks), (1.0, 0.8, 0.3, 1.0))
    gem = kit.primitive("Gem", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, -0.08), segments=8, ring_count=4, radius=0.055, scale=(1.0, 1.35, 1.0))
    kit.finish(gem, (0.7, 1.0, 0.5, 1.0))
    grip = kit.primitive("Grip", bpy.ops.mesh.primitive_cylinder_add, (0.0, 0.0, 0.1), vertices=6, radius=0.038, depth=0.3)
    kit.finish(grip, kit.LEATHER)
    pommel = kit.primitive("Pommel", bpy.ops.mesh.primitive_cone_add, (0.0, 0.0, 0.28), vertices=6, radius1=0.06, radius2=0.02, depth=0.09)
    kit.finish(pommel, (1.0, 0.8, 0.3, 1.0))
    kit.export("royal_cleaver.glb")


build()
