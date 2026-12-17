"""Piezas comunes de las armas hechas en Blender (v0.64.1).

Lo importan los scripts de cada arma (royal_aegis.py, royal_cleaver.py, royal_scepter.py):

    sys.path.insert(0, os.path.dirname(__file__))
    import weapon_kit as kit

Ejes: Blender es Z arriba; el exportador glTF pasa Z → Y de Godot e Y → −Z de Godot. Las
hojas bajan por −Z (en Godot, −Y) desde la empuñadura en el origen; los bastones suben
por +Z. El grosor de una hoja va en Y.

Godot elige el material de cada pieza por el prefijo del nombre (HeroModel.MODEL_ROLES):
Blade (brillo de calidad), Core / Gem (color del tajo), Guard / Pommel (acento del arma),
Gold (oro), Haft (asta, color de acento), Grip (cuero).
"""

import math
import os

import bmesh
import bpy

GOLD = (1.0, 0.82, 0.32, 1.0)
LEATHER = (0.42, 0.27, 0.18, 1.0)


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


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


def finish(obj: bpy.types.Object, color: tuple) -> bpy.types.Object:
    """Transformación aplicada, caras planas (low-poly) y un material con nombre."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for polygon in obj.data.polygons:
        polygon.use_smooth = False
    material = bpy.data.materials.new(obj.name.lower())
    material.diffuse_color = color
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return obj


def loft(bm: bmesh.types.BMesh, sections: list, tip=None, cap_start: bool = True) -> None:
    """Une secciones (listas de vértices con el mismo número de puntos, en orden) en un
    tubo cerrado; `tip` (x, y, z) cierra el final en punta; si no, con una tapa."""
    rings = [[bm.verts.new(p) for p in ring] for ring in sections]
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    if tip is not None:
        apex = bm.verts.new(tip)
        last = rings[-1]
        for k in range(n):
            bm.faces.new((last[k], last[(k + 1) % n], apex))
    else:
        bm.faces.new(tuple(rings[-1]))
    if cap_start:
        bm.faces.new(tuple(reversed(rings[0])))


def diamond(x: float, z: float, half_width: float, half_thick: float, skew: float = 0.0) -> list:
    """Sección de rombo de una hoja (filo izquierdo, cara delantera, filo derecho, cara
    trasera). `skew` desplaza la arista central hacia un filo (hojas asimétricas)."""
    return [
        (x - half_width, 0.0, z),
        (x + skew, -half_thick, z),
        (x + half_width, 0.0, z),
        (x + skew, half_thick, z),
    ]


def ring(z: float, radius: float, sides: int, x: float = 0.0, y: float = 0.0, phase: float = 0.0) -> list:
    """Anillo horizontal (para astas y pomos)."""
    return [
        (x + math.cos(phase + math.tau * i / sides) * radius, y + math.sin(phase + math.tau * i / sides) * radius, z)
        for i in range(sides)
    ]


def spike(name: str, base: tuple, apex: tuple, radius: float, sides: int = 4) -> bpy.types.Object:
    """Púa cónica de `base` a `apex` (la orienta un cono de pocas caras)."""
    bx, by, bz = base
    ax, ay, az = apex
    dx, dy, dz = ax - bx, ay - by, az - bz
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    obj = primitive(name, bpy.ops.mesh.primitive_cone_add, ((bx + ax) * 0.5, (by + ay) * 0.5, (bz + az) * 0.5),
                    vertices=sides, radius1=radius, radius2=0.0, depth=length)
    # El cono mira a +Z: se gira hacia la dirección de la púa.
    direction = bpy.context.active_object.matrix_world.to_3x3() @ __import__("mathutils").Vector((0, 0, 1))
    target = __import__("mathutils").Vector((dx, dy, dz)).normalized()
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = direction.rotation_difference(target)
    return obj


def export(out_name: str) -> None:
    out = os.path.join(os.getcwd(), "assets", "weapons", out_name)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True)
    triangles = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            triangles += sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"OK {out}  triángulos {triangles}")
