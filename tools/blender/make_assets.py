"""Builds the 3D models of Paddle Polygon in Blender and exports them for Godot.

Run from the project folder:

    blender --background --factory-startup --python tools/blender/make_assets.py

The look is "2D-style 3D": seen almost from straight above, with flat
colours and no lighting. Every face carries its own colour as a vertex colour:
tops are bright, sides are darker, so a model reads as a solid block without
any lights or textures. Models that take a player's colour are stored in
greys; Godot multiplies them by the player's colour.

The court itself (floor and the white walls) changes shape during a match,
so Godot builds it in code from the same rules.

Outputs:
    assets/models/*.glb                  paddle, ball, shard, pad
    assets/art/logo.png                  boot splash / README logo (rendered)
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
ART = os.path.join(PROJECT, "assets", "art")

# Player colours (sRGB). Keep in step with scripts/palette.gd.
PLAYERS = [
    (1.00, 0.30, 0.43),
    (0.15, 0.78, 0.98),
    (1.00, 0.82, 0.25),
    (0.61, 0.36, 1.00),
    (0.18, 0.90, 0.62),
    (1.00, 0.54, 0.12),
]
FLOOR = (0.07, 0.06, 0.19)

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


def tint(obj, color):
    colors = obj.data.color_attributes["Col"]
    for item in colors.data:
        c = item.color_srgb
        item.color_srgb = (c[0] * color[0], c[1] * color[1], c[2] * color[2], 1.0)


# --- models -------------------------------------------------------------------
# Blender is Z-up; the glTF export turns that into Godot's Y-up.
# Sizes are in metres: one simulation unit is 1 cm.

def make_paddle():
    """A crisp bar, 1 m long (Godot stretches it), resting on the floor."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= 1.0
        v.co.y *= 0.14
        v.co.z = (v.co.z + 0.5) * 0.11
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.012, segments=1, affect="EDGES", profile=0.5)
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


# --- logo ---------------------------------------------------------------------

def court_corners(sides, radius):
    points = []
    for i in range(sides):
        angle = math.pi * 0.5 - math.pi / sides + math.tau * i / sides
        points.append(Vector((math.cos(angle) * radius, -math.sin(angle) * radius, 0.0)))
    return points


def logo_scene():
    """A hexagon court: dark floor, white walls, a coloured paddle per player, ball."""
    sides = 6
    corners = court_corners(sides, 2.7)
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(c) for c in corners])
    finish("logo_floor", bm, lambda c, n: FLOOR)

    width = 0.08
    height = 0.04
    for i in range(sides):
        a, b = corners[i], corners[(i + 1) % sides]
        before, after = corners[i - 1], corners[(i + 2) % sides]

        def miter(p, q, r):
            # Outward corner point of a wall of this width at p, between q-p-r.
            d1 = (p - q).normalized()
            d2 = (r - p).normalized()
            n1 = Vector((d1.y, -d1.x, 0.0))
            n2 = Vector((d2.y, -d2.x, 0.0))
            if n1.dot(p) < 0:
                n1, n2 = -n1, -n2
            m = (n1 + n2).normalized()
            return p + m * (width / m.dot(n1))

        outer_a = miter(a, before, b)
        outer_b = miter(b, a, after)
        bm = bmesh.new()
        quad = [a, b, outer_b, outer_a]
        low = [bm.verts.new(p) for p in quad]
        high = [bm.verts.new(p + Vector((0, 0, height))) for p in quad]
        for j in range(4):
            bm.faces.new((low[j], low[(j + 1) % 4], high[(j + 1) % 4], high[j]))
        bm.faces.new(high)
        wall = finish("logo_wall_%d" % i, bm, lambda c, n: (by_facing(n),) * 3)
        tint(wall, (1.0, 1.0, 1.0))

        paddle = make_paddle()
        middle = (a + b) * 0.5
        along = (b - a).normalized()
        paddle.location = middle - middle.normalized() * 0.25 + along * (((i * 0.41) % 0.8) - 0.4)
        paddle.rotation_euler.z = math.atan2(along.y, along.x)
        paddle.scale.x = 1.2
        tint(paddle, PLAYERS[i])
    ball = make_ball()
    ball.location = (0.35, 0.2, 0.105)


def render_logo():
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"

    cam_data = bpy.data.cameras.new("Camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 6.6
    cam = bpy.data.objects.new("Camera", cam_data)
    elevation = math.radians(72)
    target = Vector((0.0, 0.0, 0.0))
    cam.location = target + Vector((0.0, -math.cos(elevation), math.sin(elevation))) * 20.0
    cam.rotation_euler = (math.pi * 0.5 - elevation, 0.0, 0.0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    if scene.render.engine == "BLENDER_WORKBENCH":
        scene.display.shading.light = "FLAT"
        scene.display.shading.color_type = "VERTEX"
    scene.render.filepath = os.path.join(ART, "logo.png")
    bpy.ops.render.render(write_still=True)
    print("rendered logo with", scene.render.engine)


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
        # Keep a copy in the saved .blend, off to the side and out of the logo.
        obj.location = (index * 1.6 - 2.4, 8.0, 0.0)
        obj.hide_render = True
    logo_scene()
    render_logo()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "paddle_polygon.blend"))


main()
