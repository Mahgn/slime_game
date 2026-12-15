"""Run in a new background Blender process. See README.md."""
from pathlib import Path
import contextlib
import hashlib
import json
import struct
import sys
import traceback

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
OUT = PROJECT / "assets" / "return"
SOURCE = HERE / "source" / "CloudGarden.blend"
LOG = Path(sys.argv[sys.argv.index("--") + 1])
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True


def inspect(path):
    raw = path.read_bytes()
    signature, version, byte_count, json_size, chunk_type = struct.unpack_from("<4sIII4s", raw)
    if (signature, version, byte_count, chunk_type) != (b"glTF", 2, len(raw), b"JSON"):
        raise ValueError(f"Bad GLB header in {path}")
    doc = json.loads(raw[20:20+json_size])
    if doc.get("images") or doc.get("cameras") or doc.get("animations"):
        raise ValueError(f"Unexpected resources in {path.name}")
    triangles = 0
    for mesh in doc["meshes"]:
        for piece in mesh["primitives"]:
            if piece.get("mode", 4) != 4 or "NORMAL" not in piece["attributes"]:
                raise ValueError(f"Expected triangles with normals in {path.name}")
            triangles += doc["accessors"][piece["indices"]]["count"] // 3
    return dict(triangles=triangles, bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest(),
                materials=[m["name"] for m in doc["materials"]])


def build(report):
    import architecture
    import thicket
    if not bpy.app.background:
        raise RuntimeError("Run in background mode only")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    mats = architecture.palette()
    models = {
        "elytron": ([architecture.elytron()], -6.5, .28),
        "lantern": ([architecture.lantern(mats)], -5, 0),
        "column": ([architecture.column(mats)], -3.4, 0),
        "arch": (architecture.arch(mats), 0, .35),
        "thicket": ([thicket.build()], 5.2, 0),
    }
    OUT.mkdir(exist_ok=True, parents=True)
    for name, (objects, x, z) in models.items():
        collection = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(collection)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            if obj.data.validate(verbose=True):
                raise ValueError(f"Mesh needed repair: {obj.name}")
            for existing in list(obj.users_collection):
                existing.objects.unlink(obj)
            collection.objects.link(obj)
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        path = OUT / (name + ".glb")
        result = bpy.ops.export_scene.gltf(
            filepath=str(path), export_format="GLB", use_selection=True,
            export_yup=True, export_animations=False, export_cameras=False,
            export_lights=False, export_extras=False, export_materials="EXPORT",
            export_texcoords=False, export_normals=True)
        if "FINISHED" not in result:
            raise RuntimeError(f"Export failed: {path}")
        report[name] = inspect(path)
        # Separate the pieces for editing only after exporting at game origin.
        for obj in objects:
            obj.location = Vector((x,0,z))
        collection.instance_offset = (x,0,z)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = None
    for window in bpy.context.screen.areas:
        if window.type == "VIEW_3D":
            space = window.spaces.active
            space.shading.color_type = "MATERIAL"
            space.overlay.show_overlays = False
            view = space.region_3d
            view.view_perspective = "ORTHO"
            view.view_distance = 13.0
            view.view_location = (0,0,1.42)
            view.view_rotation = Vector((0, -1, .41)).to_track_quat("Z", "Y")
    if "FINISHED" not in bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE), compress=True):
        raise RuntimeError("Save failed")
    report["source"] = str(SOURCE)


LOG.mkdir(exist_ok=True, parents=True)
report = dict(blender=bpy.app.version_string, argv=sys.argv, success=False)
with (LOG/"build.log").open("w", encoding="utf-8") as log:
    try:
        with contextlib.redirect_stdout(log), contextlib.redirect_stderr(log):
            build(report)
        report["success"] = True
    except Exception:
        report["error"] = traceback.format_exc()
        raise
    finally:
        (LOG/"done.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
