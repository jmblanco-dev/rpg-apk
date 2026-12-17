"""Cetro gelatinoso (royal_scepter): el cetro del Rey Limo, modelado por código.

Uso (desde la raíz del proyecto):
    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python tools/blender/royal_scepter.py

Escribe assets/weapons/royal_scepter.glb. Diseño propio:
  - Asta de gel (Haft, color de acento del arma) con anillos dorados.
  - Cabezal: una corona dorada de cinco puntas curvas (Gold) que abraza una esfera de gel
    (Blade: en los bastones brilla con el color del tajo) con un núcleo (Core).
  - Bajo la corona, una gota de gel que resbala por el asta (Gem).
  - Regatón dorado abajo.
Los bastones suben por +Z (en Godot, +Y): el cabezal queda arriba, como el procedural.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import weapon_kit as kit  # noqa: E402

import bpy  # noqa: E402

SHAFT_BOTTOM = -0.68
SHAFT_TOP = 0.86
ORB_Z = 1.05
ORB_RADIUS = 0.12


def shaft(bm) -> None:
    # Un poco más grueso arriba; 6 caras.
    kit.loft(bm, [kit.ring(SHAFT_BOTTOM, 0.036, 6), kit.ring(0.3, 0.04, 6), kit.ring(SHAFT_TOP, 0.046, 6)])


def prongs(bm) -> None:
    """Cinco puntas curvas: salen del collar, se abren alrededor de la esfera y se
    cierran un poco por encima de su ecuador."""
    count = 5
    for i in range(count):
        angle = math.tau * i / count
        path = [(0.06, SHAFT_TOP + 0.04), (0.13, ORB_Z - 0.06), (0.14, ORB_Z + 0.04), (0.09, ORB_Z + 0.15)]
        rings = []
        for k, (radius, z) in enumerate(path):
            size = 0.024 * (1.0 - k / len(path) * 0.6)
            cx, cy = math.cos(angle) * radius, math.sin(angle) * radius
            rings.append(kit.ring(z, size, 4, cx, cy, angle + math.pi / 4))
        tip_r = 0.06
        kit.loft(bm, rings, tip=(math.cos(angle) * tip_r, math.sin(angle) * tip_r, ORB_Z + 0.22))


def build() -> None:
    kit.reset()
    kit.finish(kit.mesh_object("Haft", shaft), (0.5, 1.0, 0.55, 1.0))
    gold_parts = [kit.mesh_object("Prongs", prongs)]
    for z, radius in ((SHAFT_TOP, 0.07), (0.45, 0.055), (-0.1, 0.05)):
        gold_parts.append(kit.primitive("Band", bpy.ops.mesh.primitive_cylinder_add, (0.0, 0.0, z), vertices=8, radius=radius, depth=0.05))
    gold_parts.append(kit.primitive("Ferrule", bpy.ops.mesh.primitive_cone_add, (0.0, 0.0, SHAFT_BOTTOM - 0.05), rotation=(math.pi, 0.0, 0.0), vertices=6, radius1=0.045, radius2=0.0, depth=0.12))
    kit.finish(kit.join("Gold", gold_parts), kit.GOLD)

    orb = kit.primitive("Blade", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, ORB_Z), segments=12, ring_count=7, radius=ORB_RADIUS)
    kit.finish(orb, (1.0, 0.85, 0.45, 1.0))
    core = kit.primitive("Core", bpy.ops.mesh.primitive_ico_sphere_add, (0.0, 0.0, ORB_Z), subdivisions=1, radius=ORB_RADIUS * 0.55)
    kit.finish(core, (1.0, 0.95, 0.6, 1.0))
    # Gota de gel que resbala por el asta, bajo el collar.
    drop = kit.primitive("Gem", bpy.ops.mesh.primitive_uv_sphere_add, (0.05, 0.0, SHAFT_TOP - 0.12), segments=6, ring_count=4, radius=0.035, scale=(0.8, 0.8, 1.6))
    kit.finish(drop, (0.5, 1.0, 0.55, 1.0))
    kit.export("royal_scepter.glb")


build()
