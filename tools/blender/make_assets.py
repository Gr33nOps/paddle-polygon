"""Builds the 3D models of Paddle Polygon in Blender and exports them for Godot.

Run from the project folder:

    blender --background --factory-startup --python tools/blender/make_assets.py

The look is "2D-style 3D": seen almost from straight above, with flat
colours and no lighting. Every face carries its own colour as a vertex colour:
tops are bright, sides are darker, so a model reads as a solid block without
any lights or textures. Models that take a player's colour are stored in
greys; Godot multiplies them by the player's colour.

The court itself (its white outline) changes shape during a match,
so Godot builds it in code from the same rules.

Outputs:
    assets/models/*.glb                  paddle, ball, shard, pad
    tools/blender/paddle_polygon.blend   the scene, to tweak by hand
"""

import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
MODELS = os.path.join(PROJECT, "assets", "models")

# How bright each kind of face is: tops, bevels, sides.
TOP = 1.0
BEVEL = 0.86
SIDE = 0.64


# --- helpers ------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def flat_material():
    """Shows the vertex colours as they are, with no lighting (like Godot)."""
    mat = bpy.data.materials.get("Flat")
    if mat:
        return mat
    mat = bpy.data.materials.new("Flat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    for node in list(nodes):
        nodes.remove(node)
    attr = nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    emit = nodes.new("ShaderNodeEmission")
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(attr.outputs["Color"], emit.inputs["Color"])
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def shade(color, amount):
    return tuple(max(0.0, min(1.0, c * amount)) for c in color)


def by_facing(normal):
    """Brightness of a face from where it points: up is brightest."""
    if normal.z > 0.9:
        return TOP
    if normal.z > 0.2:
        return BEVEL
    return SIDE


def finish(name, bm, color_fn, seed=1, jitter=0.0):
    """Turns a bmesh into a flat-shaded object with one colour per face."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    colors = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    rng = random.Random(seed)
    for poly in mesh.polygons:
        base = color_fn(Vector(poly.center), Vector(poly.normal))
        tone = shade(base, 1.0 + rng.uniform(-jitter, jitter))
        for loop in poly.loop_indices:
            colors.data[loop].color_srgb = (*tone, 1.0)
    mesh.color_attributes.active_color = colors
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(flat_material())
    return obj


def make_paddle():
    """A crisp bar with pointed ends, 1 m long (Godot stretches it)."""
    bm = bmesh.new()
    outline = [(-0.5, 0.0), (-0.42, -0.075), (0.42, -0.075), (0.5, 0.0), (0.42, 0.075), (-0.42, 0.075)]
    low = [bm.verts.new((x, y, 0.0)) for x, y in outline]
    high = [bm.verts.new((x, y, 0.11)) for x, y in outline]
    n = len(outline)
    for i in range(n):
        bm.faces.new((low[i], low[(i + 1) % n], high[(i + 1) % n], high[i]))
    bm.faces.new(list(reversed(low)))
    bm.faces.new(high)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish("paddle", bm, lambda c, n: (by_facing(n),) * 3, seed=3)


def make_ball():
    """An icosahedron: 20 faces, which reads as a hexagon from above."""
    bm = bmesh.new()
    result = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.105)
    bmesh.ops.rotate(bm, verts=result["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(31.7), 3, "X"))
    return finish("ball", bm, lambda c, n: (0.78 + 0.22 * max(n.z, 0.0),) * 3, seed=5, jitter=0.03)


def make_shard():
    bm = bmesh.new()
    top = bm.verts.new((0, 0, 0.06))
    bottom = bm.verts.new((0, 0, -0.04))
    ring = [bm.verts.new((math.cos(a) * 0.04, math.sin(a) * 0.04, 0.0)) for a in (0.0, 2.1, 4.2)]
    for i in range(3):
        bm.faces.new((ring[i], ring[(i + 1) % 3], top))
        bm.faces.new((ring[(i + 1) % 3], ring[i], bottom))
    return finish("shard", bm, lambda c, n: (0.7 + 0.3 * max(n.z, 0.0),) * 3, seed=13)


def make_pad():
    """A hit zone for the line finale: a thin plate with pointed ends, 1 m long."""
    bm = bmesh.new()
    outline = [(-0.5, 0.0), (-0.42, -0.17), (0.42, -0.17), (0.5, 0.0), (0.42, 0.17), (-0.42, 0.17)]
    low = [bm.verts.new((x, y, 0.0)) for x, y in outline]
    high = [bm.verts.new((x, y, 0.02)) for x, y in outline]
    n = len(outline)
    for i in range(n):
        bm.faces.new((low[i], low[(i + 1) % n], high[(i + 1) % n], high[i]))
    bm.faces.new(list(reversed(low)))
    bm.faces.new(high)
    return finish("pad", bm, lambda c, n: (by_facing(n),) * 3, seed=11)


# --- export -------------------------------------------------------------------

def export(obj, filename):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = os.path.join(MODELS, filename)
    options = dict(filepath=path, use_selection=True, export_format="GLB", export_apply=True, export_yup=True, export_materials="EXPORT")
    try:
        bpy.ops.export_scene.gltf(**options, export_vertex_color="ACTIVE")
    except TypeError:
        bpy.ops.export_scene.gltf(**options, export_colors=True)
    print("exported", path)


# --- main ---------------------------------------------------------------------

def main():
    clear_scene()
    os.makedirs(MODELS, exist_ok=True)
    models = [
        (make_paddle, "paddle.glb"),
        (make_ball, "ball.glb"),
        (make_shard, "shard.glb"),
        (make_pad, "pad.glb"),
    ]
    for index, (build, filename) in enumerate(models):
        obj = build()
        export(obj, filename)
        # Keep a copy in the saved .blend, side by side.
        obj.location = (index * 1.6 - 2.4, 8.0, 0.0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "paddle_polygon.blend"))


main()
