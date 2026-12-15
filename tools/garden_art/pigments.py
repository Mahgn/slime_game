"""Shared colors for authored garden meshes. Inputs are sRGB."""
import bpy


def _rgb(value):
    channels = [int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
                 for c in channels) + (1.0,)


def _material(name, color, roughness, glow=None, strength=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = mat.diffuse_color = _rgb(color)
    inputs["Roughness"].default_value = roughness
    if glow:
        inputs["Emission Color"].default_value = _rgb(glow)
        inputs["Emission Strength"].default_value = strength
    return mat
