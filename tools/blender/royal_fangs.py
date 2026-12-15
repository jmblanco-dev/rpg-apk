"""Colmillos de gel (royal_fangs): una daga del Rey Limo, modelada por código.

Uso (desde la raíz del proyecto):
    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python tools/blender/royal_fangs.py

Escribe assets/weapons/royal_fangs.glb. Diseño propio:
  - Hoja curva en forma de colmillo, con sección de rombo (arista central) y una púa
    en el filo interior, como una gota de limo que se escurre.
  - Núcleo de gel que asoma por las dos caras (brilla con el color del tajo).
  - Guarda dorada con dos puntas de corona hacia la hoja y una gema en el centro.
  - Empuñadura de cuero y pomo dorado en forma de gota.

Ejes: Blender es Z arriba; el exportador glTF pasa Z → Y de Godot e Y → −Z de Godot.
Aquí la empuñadura está en el origen y la hoja baja por −Z (en Godot, −Y), como las
armas procedurales de HeroModel. El grosor de la hoja va en Y (en Godot, Z).

Godot elige el material de cada pieza por el nombre del objeto (HeroModel):
Blade, Core, Gem, Guard, Pommel, Grip.
"""

import math
import os

import bmesh
import bpy

OUT = os.path.join(os.getcwd(), "assets", "weapons", "royal_fangs.glb")

# Medidas en metros (antes de WEAPON_SCALE de HeroModel). La daga procedural mide
# unos 0,62 m de pomo a punta; ésta, algo más, para que el colmillo se lea.
BLADE_TOP = -0.06       # dónde empieza la hoja (justo bajo la guarda)
BLADE_LENGTH = 0.46
BLADE_WIDTH = 0.12      # ancho en la base
BLADE_THICK = 0.045     # grosor de la arista central en la base
BEND = 0.11             # cuánto se curva la punta hacia fuera (+X)
RINGS = 9               # anillos de la hoja (más = curva más suave)


def blade_center(t: float) -> tuple[float, float]:
    """Centro de la hoja (x, z) a lo largo de ella: t = 0 base, 1 punta."""
    return BEND * t * t, BLADE_TOP - BLADE_LENGTH * t


def blade_width(t: float) -> float:
    return BLADE_WIDTH * (1.0 - t) ** 0.7


def blade_thick(t: float) -> float:
    return BLADE_THICK * (1.0 - t) ** 0.5


def loft(bm: bmesh.types.BMesh, t0: float, t1: float, width_scale: float, thick_scale: float) -> None:
    """Hoja de sección de rombo entre t0 y t1, cerrada en punta."""
    rings = []
    for i in range(RINGS):
        t = t0 + (t1 - t0) * i / RINGS
        x, z = blade_center(t)
        w = blade_width(t) * width_scale * 0.5
        h = blade_thick(t) * thick_scale * 0.5
        rings.append([
            bm.verts.new((x - w, 0.0, z)),   # filo interior
            bm.verts.new((x, -h, z)),        # arista delantera
            bm.verts.new((x + w, 0.0, z)),   # filo exterior
            bm.verts.new((x, h, z)),         # arista trasera
        ])
    tip_x, tip_z = blade_center(t1)
    tip = bm.verts.new((tip_x, 0.0, tip_z))
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    last = rings[-1]
    for k in range(4):
        bm.faces.new((last[k], last[(k + 1) % 4], tip))
    bm.faces.new(tuple(reversed(rings[0])))


def barb(bm: bmesh.types.BMesh) -> None:
    """Púa en el filo interior: una cuña que baja y sale hacia −X."""
    t_a, t_b = 0.22, 0.42
    xa, za = blade_center(t_a)
    xb, zb = blade_center(t_b)
    xa -= blade_width(t_a) * 0.45
    xb -= blade_width(t_b) * 0.45
    apex = (xb - 0.06, 0.0, zb - 0.02)
    h = BLADE_THICK * 0.3
    front = [bm.verts.new((xa, -h, za)), bm.verts.new((xb, -h, zb))]
    back = [bm.verts.new((xa, h, za)), bm.verts.new((xb, h, zb))]
    tip = bm.verts.new(apex)
    bm.faces.new((front[0], front[1], tip))
    bm.faces.new((back[1], back[0], tip))
    bm.faces.new((front[0], tip, back[0]))
    bm.faces.new((front[1], back[1], tip))
    bm.faces.new((front[0], back[0], back[1], front[1]))


def mesh_object(name: str, build) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def primitive(name: str, op, location, rotation=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0), **kwargs) -> bpy.types.Object:
    op(location=location, rotation=rotation, **kwargs)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return obj


def join(name: str, parts: list) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    return obj


def finish(obj: bpy.types.Object, color: tuple) -> None:
    """Escala aplicada, caras planas (estilo low-poly) y un material con nombre."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for polygon in obj.data.polygons:
        polygon.use_smooth = False
    material = bpy.data.materials.new(obj.name.lower())
    material.diffuse_color = color
    obj.data.materials.clear()
    obj.data.materials.append(material)


def build() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    blade = mesh_object("Blade", lambda bm: (loft(bm, 0.0, 1.0, 1.0, 1.0), barb(bm)))
    finish(blade, (0.55, 1.0, 0.75, 1.0))

    # El núcleo es más estrecho pero algo más grueso que la hoja: asoma por las dos caras.
    core = mesh_object("Core", lambda bm: loft(bm, 0.04, 0.78, 0.55, 1.5))
    finish(core, (0.8, 1.0, 0.9, 1.0))

    gold = (1.0, 0.85, 0.35, 1.0)
    bar = primitive("Bar", bpy.ops.mesh.primitive_cube_add, (0.0, 0.0, -0.035), size=1.0, scale=(0.2, 0.06, 0.035))
    prongs = []
    for side in (-1.0, 1.0):
        prongs.append(primitive(
            "Prong", bpy.ops.mesh.primitive_cone_add, (side * 0.105, 0.0, -0.085),
            rotation=(0.0, side * -0.5 + math.pi, 0.0), vertices=4, radius1=0.038, radius2=0.0, depth=0.13,
        ))
    guard = join("Guard", [bar] + prongs)
    finish(guard, gold)

    gem = primitive("Gem", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, -0.035), segments=8, ring_count=4, radius=0.048, scale=(1.0, 1.25, 1.0))
    finish(gem, (0.8, 1.0, 0.9, 1.0))

    grip = primitive("Grip", bpy.ops.mesh.primitive_cylinder_add, (0.0, 0.0, 0.04), vertices=6, radius=0.03, depth=0.13)
    finish(grip, (0.42, 0.27, 0.18, 1.0))

    pommel = primitive("Pommel", bpy.ops.mesh.primitive_uv_sphere_add, (0.0, 0.0, 0.125), segments=6, ring_count=4, radius=0.04, scale=(1.0, 1.0, 1.3))
    finish(pommel, gold)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
    triangles = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print(f"OK {OUT}  triángulos {triangles}")


build()
