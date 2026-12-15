"""Living briar for the garden bridges. Call build() in an empty Blender scene."""

from math import cos, pi, sin, tau

import bpy
from mathutils import Vector
from pigments import _material


def _spline(knots, steps):
    # Control points are written in silhouette order: X, height Z, depth Y, radius.
    points = [Vector((x, y, z, r)) for x, z, y, r in knots]
    points = [2 * points[0] - points[1], *points, 2 * points[-1] - points[-2]]
    for i in range(len(points) - 3):
        a, b, c, d = points[i:i + 4]
        for j in range(steps):
            t = j / steps
            yield b + .5 * t * ((c - a) + t * ((2*a - 5*b + 4*c - d)
                                                + t * (3*(b - c) + d - a)))
    yield points[-2]


def build():
    """Make one textured-by-form mesh, in metres, with its origin at the sill."""
    wood, bark, copper, sap, heart = range(5)
    verts, faces, colors = [], [], []

    def face(indices, color):
        faces.append(indices)
        colors.append(color)

    def stem(knots, *, n=10, steps=3, tone=bark, flat=.65, vein=None, twist=.6):
        # A fluted section with a slowly turning ridge along its length.
        path = list(_spline(knots, steps))
        phase = len(verts) * .287
        rings = []
        for i, p in enumerate(path[:-1]):
            center = p.xyz
            tangent = (path[i+1].xyz - path[max(i-1, 0)].xyz).normalized()
            side = Vector((tangent.z, 0, -tangent.x)).normalized()
            depth = tangent.cross(side)
            t = i / (len(path) - 1)
            roll = twist * (.42 * sin(phase + 4*t) + t - .5)
            ring = []
            for j in range(n):
                angle = tau * j / n + roll
                flute = 1 + .085 * sin(3 * angle + phase - t * 5) + .043 * cos(5 * angle + t)
                offset = cos(angle) * side + flat * sin(angle) * depth
                ring.append(len(verts))
                verts.append(center + offset * (max(.003, p.w) * flute))
            rings.append(ring)
        tip = len(verts)
        verts.append(path[-1].xyz)
        face(tuple(reversed(rings[0])), tone)
        for i, ring in enumerate(rings):
            last = i == len(rings) - 1
            for j in range(n):
                k = (j + 1) % n
                color = tone
                if tone == heart:
                    color = sap if i < 3 or j in (0, n // 2) else heart
                elif tone != sap:
                    if i >= len(rings) * .77:
                        color = copper
                    elif j == n // 3 and tone == bark:
                        color = wood
                if last:
                    face((ring[j], ring[k], tip), color)
                else:
                    nxt = rings[i + 1]
                    face((ring[j], ring[k], nxt[k], nxt[j]), color)

        if vein:
            # Follow an actual turning edge of the bark. The sap tapers into the wood.
            edge, start, end = vein
            line = []
            for i in range(start, end + 1):
                p = verts[rings[i][edge]]
                r = min(.024, path[i].w * .145) * sin(pi * (i - start) / (end - start))
                line.append((p.x, p.z, p.y, r))
            stem(line, n=5, steps=1, tone=sap, flat=1, twist=0)

    # Behind the bud: buttresses flare out of the sill and curl over one another.
    stem([(-1.48,-.04,.01,.32), (-1.43,.44,.03,.26), (-1.56,.95,.04,.22),
          (-1.40,1.42,.02,.25), (-1.28,1.83,.07,.17), (-1.42,2.18,.09,.11),
          (-1.65,2.38,.05,.058), (-1.72,2.55,-.03,0)], n=12, vein=(7,2,18))
    stem([(-.96,-.05,.14,.38), (-1.06,.40,.16,.29), (-.95,.76,.18,.32),
          (-1.04,1.16,.11,.26), (-.88,1.50,.08,.23), (-.47,1.80,.10,.14),
          (-.35,2.06,.12,.068), (-.43,2.26,.14,0)], tone=wood)
    stem([(-.27,-.04,.07,.40), (-.13,.37,.11,.34), (.36,.76,.13,.28),
          (.59,1.15,.12,.31), (.54,1.60,.14,.23), (.31,1.95,.08,.14),
          (.36,2.24,.04,.073), (.56,2.45,.02,0)], vein=(9,10,19))
    stem([(.46,-.05,.11,.38), (.63,.44,.14,.31), (1.02,.92,.13,.31),
          (1.13,1.34,.10,.21), (.93,1.63,.02,.16), (.96,1.92,.01,.085),
          (1.14,2.12,-.03,0)], tone=wood)
    stem([(1.43,-.04,.06,.36), (1.49,.38,.03,.28), (1.38,.85,.05,.25),
          (1.53,1.32,.08,.25), (1.53,1.66,.08,.16), (1.32,2.05,.05,.145),
          (1.40,2.31,.02,.077), (1.60,2.47,-.02,0)], n=12, vein=(11,6,19))
    stem([(1.07,-.04,.05,.29), (.85,.35,.04,.22), (.33,.59,.08,.22),
          (-.27,.85,.07,.27), (-.48,1.27,.12,.32), (-.24,1.67,.10,.245),
          (.09,2.04,.12,.14), (.06,2.27,.16,.064), (-.03,2.42,.16,0)])

    # The two main front roots cross twice and cradle the amber seed.
    stem([(-1.30,-.04,-.11,.30), (-1.14,.28,-.14,.24), (-.81,.49,-.13,.22),
          (-.27,.54,-.06,.21), (.24,.77,-.13,.18), (.48,1.08,-.16,.18),
          (.48,1.43,-.15,.145), (.25,1.72,-.16,.11), (.22,2.00,-.08,.055),
          (.34,2.16,-.05,0)], n=12, vein=(8,3,22))
    stem([(.90,-.05,-.10,.32), (.83,.30,-.14,.28), (.53,.53,-.19,.21),
          (-.12,.73,-.19,.19), (-.53,.99,-.13,.18), (-.66,1.35,-.10,.15),
          (-.51,1.57,-.09,.12), (-.47,1.81,-.13,.085), (-.63,2.01,-.16,0)],
         n=12, vein=(10,1,20))
    stem([(-.72,-.04,-.13,.27), (-.63,.24,-.11,.20), (-.73,.63,-.03,.15),
          (-1.15,.94,-.13,.16), (-1.25,1.35,-.19,.15), (-1.03,1.73,-.16,.14),
          (-.99,2.02,-.09,.10), (-1.13,2.25,-.08,.05), (-1.31,2.28,-.05,0)],
         tone=wood, vein=(7,7,21))
    stem([(1.38,-.04,-.13,.29), (1.25,.36,-.14,.23), (1.31,.71,-.11,.19),
          (1.12,1.03,-.12,.18), (.85,1.32,-.16,.17), (.87,1.60,-.18,.12),
          (1.16,1.84,-.16,.091), (1.27,2.10,-.11,.045), (1.21,2.26,-.12,0)],
         vein=(7,4,19))

    # Lower entwining shoots close the gaps beneath the heavy roots.
    stem([(.01,-.04,-.12,.29), (-.15,.22,-.16,.21), (-.46,.38,-.18,.15),
          (-.58,.65,-.19,.11), (-.86,.89,-.21,.075), (-1.14,.89,-.21,0)], n=8)
    stem([(-1.52,.47,-.08,.16), (-1.32,.73,-.18,.11), (-.98,.83,-.20,.091),
          (-.80,1.12,-.16,.055), (-.87,1.34,-.16,0)], n=8)
    stem([(.25,.03,-.16,.18), (.47,.29,-.19,.14), (.97,.46,-.18,.115),
          (1.11,.74,-.20,.071), (.99,.91,-.20,0)], n=8, tone=wood)
    stem([(1.52,.66,-.08,.16), (1.29,.87,-.19,.13), (.75,.92,-.17,.094),
          (.61,1.18,-.12,.068), (.74,1.42,-.16,0)], n=8, tone=wood)

    # Curved thorns. Several hooks lean in depth so the first crossing has a
    # distinct profile even when the orthographic camera looks along the gate.
    for x, z, y, dx, dz, dy, r in [
        (-1.48,.24,-.04,-.34,.41,-.19,.14), (-1.51,.85,.02,-.20,.61,.26,.14),
        (-1.40,1.34,-.02,-.40,.43,-.24,.15), (-1.30,1.78,.05,.12,.57,.23,.11),
        (-1.49,2.19,.07,-.19,.25,-.35,.089), (-1.15,.94,-.10,.17,.44,-.23,.092),
        (-.96,1.44,.05,.20,.63,.24,.14), (-.67,.32,-.09,-.26,.32,-.26,.108),
        (-.56,1.02,-.13,-.30,.26,-.22,.094), (-.15,1.80,.11,-.13,.43,-.20,.088),
        (.38,1.65,-.10,.30,.45,-.22,.094), (.60,.53,-.16,.25,.31,-.18,.112),
        (1.41,.29,-.03,.37,.46,.17,.155), (1.41,.81,.07,.35,.48,-.18,.144),
        (1.46,1.49,.06,.35,.46,-.27,.128), (1.33,1.94,.04,.40,.29,.17,.091),
        (1.06,1.04,-.13,.18,.44,-.19,.093), (.90,1.39,-.12,-.17,.35,-.21,.082),
    ]:
        stem([(x,z,y,r), (x+.52*dx,z+.27*dz,y+.4*dy,r*.62),
              (x+.95*dx,z+.67*dz,y+.79*dy,r*.29), (x+dx,z+dz,y+dy,0)],
             n=7, steps=2, flat=.85)

    # An opening calyx, a faceted luminous drop and two rising sepals.
    stem([(-.06,.87,-.14,.14), (-.08,1.10,-.18,.28), (-.07,1.33,-.18,.30),
          (-.03,1.52,-.17,.21), (.05,1.69,-.12,.10), (.04,1.89,-.05,0)],
         tone=heart, n=9, steps=2, flat=.57)
    stem([(-.13,.67,-.20,.16), (-.30,.87,-.21,.17), (-.39,1.14,-.23,.12),
          (-.38,1.37,-.24,.083), (-.23,1.65,-.21,0)], n=8, vein=(6,2,10))
    stem([(-.05,.72,-.20,.17), (.19,.97,-.21,.15), (.28,1.22,-.22,.108),
          (.22,1.45,-.21,.056), (.24,1.70,-.16,0)], n=8, tone=copper)
    stem([(-.06,.74,-.24,.17), (-.12,.94,-.28,.19), (-.10,1.14,-.30,.12),
          (-.04,1.37,-.35,0)], n=8, flat=.44, tone=bark)

    # Fit the authored silhouette to the existing game-space collision envelope.
    lo, hi = zip(*[(min(axis), max(axis)) for axis in zip(*verts)])
    depth_scale = min(1.0, .375 / max(abs(lo[1]), hi[1]))
    for v in verts:
        v.x = (v.x - lo[0]) * 3.66 / (hi[0] - lo[0]) - 1.83
        v.y *= depth_scale
        v.z = (v.z - lo[2]) * 2.60 / (hi[2] - lo[2]) - .065

    mesh = bpy.data.meshes.new("Briar Weave")
    mesh.from_pydata(verts, [], faces)
    for material in [
        _material("Heartwood", "392436", .83),
        _material("Bark", "6E3942", .72),
        _material("Tip", "AB5B38", .60),
        _material("Resin", "F89537", .45, "FF751D", .82),
        _material("Bud", "FFE687", .38, "FFBB43", 1.58),
    ]:
        mesh.materials.append(material)
    for poly, color in zip(mesh.polygons, colors):
        poly.material_index = color
        poly.use_smooth = color != heart and len(poly.vertices) <= 4
    mesh.update()
    obj = bpy.data.objects.new("Amber Thicket", mesh)
    bpy.context.collection.objects.link(obj)
    return obj
