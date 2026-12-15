"""Original bronze and limestone garden furnishings. Local Z is up, -Y faces the path."""
from math import cos, sin, tau, pi
from random import Random
import bpy
import bmesh
from mathutils import Vector
from pigments import _material

SHADE, STONE, PALE, JADE, BRONZE, GILT, HONEY, OPAL, IVY, MOSS, SAGE = range(11)


def palette():
    return [
        _material("Basalt", "535974", .87),
        _material("Weathered limestone", "ABACA0", .84),
        _material("Cut limestone", "D6CDAF", .82),
        _material("Verdigris", "3B7771", .68),
        _material("Old bronze", "915634", .58),
        _material("Burnished rim", "EBAF59", .42, "FF9B38", .095),
        _material("Honey glass", "F8AF36", .42, "FF9A22", .86),
        _material("Sunstone", "FFB248", .39, "FFAD48", .82),
        _material("Ivy", "25504B", .92),
        _material("Velvet moss", "4F7952", .95),
        _material("Young leaves", "9BB768", .82),
    ]


class Mesh:
    def __init__(self):
        self.v, self.f, self.colors = [], [], []

    def face(self, ids, color):
        self.f.append(tuple(ids))
        self.colors.append(color)

    def loft(self, loops, colors, closed=False):
        """Join constant-width sections. Open sweeps get flat end caps."""
        rows = []
        for loop in loops:
            start = len(self.v)
            self.v.extend(loop)
            rows.append(range(start, len(self.v)))
        if closed:
            rows.append(rows[0])
        else:
            self.face(reversed(rows[0]), colors[0])
            self.face(rows[-1], colors[-1])
        for i, (a, b) in enumerate(zip(rows, rows[1:])):
            for j in range(len(a)):
                self.face((a[j-1], a[j], b[j], b[j-1]), colors[i])

    def turn(self, profile, n=16, origin=(0, 0, 0), flutes=0):
        loops = []
        for h, r, color in profile:
            ring = []
            for j in range(n):
                t = (j + .5) * tau / n
                radius = r * (1 - flutes * (j % 2))
                ring.append((origin[0] + cos(t)*radius, origin[1] + sin(t)*radius, origin[2]+h))
            loops.append(ring)
        self.loft(loops, [c for z, r, c in profile])

    def leaf(self, origin, axis, width, normal, profile, material):
        """A folded leaf. Rows give length, half-width, relief and thickness."""
        o, u, v, w = map(Vector, (origin, axis, width, normal))
        loops = []
        for t, r, d, h in profile:
            c = o + t*u + d*w
            loops.append((c-r*v, c+h*w, c+r*v, c-h*w))
        self.loft(loops, [material]*len(loops))

    def arc(self, angle, end, profile, color, steps, center=(0, 0, 0), tilt=0):
        loops = []
        for i in range(steps+1):
            t = angle + (end-angle)*i/steps
            loop = []
            for radius, y in profile:
                x, z = radius*cos(t), radius*sin(t)
                loop.append((x+center[0], y*cos(tilt)+z*sin(tilt)+center[1],
                             z*cos(tilt)-y*sin(tilt)+center[2]))
            loops.append(loop)
        self.loft(loops, [color]*len(loops))

    def finish(self, name, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        used = sorted(set(self.colors))
        for index in used:
            mesh.materials.append(materials[index])
        for p, color in zip(mesh.polygons, self.colors):
            p.material_index = used.index(color)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def wreath(m, height, count, profile, color, offset=0):
    for i in range(count):
        a = tau*i/count + offset
        m.leaf((0, 0, height), (0, 0, 1), (-sin(a), cos(a), 0), (cos(a), sin(a), 0),
               profile, color)


def lantern(materials):
    m = Mesh()
    # Stone footing and a slender hammered metal stem.
    m.turn([(0,.34,SHADE),(.085,.34,STONE),(.13,.29,SHADE),(.155,.265,BRONZE),
            (.21,.26,GILT),(.23,.248,JADE),(.32,.174,JADE),(.46,.13,BRONZE),
            (.55,.16,GILT),(.59,.19,BRONZE),(.68,.27,GILT),(.71,.275,GILT)], 12)
    m.turn([(.65,.105,HONEY),(.76,.205,HONEY),(.87,.244,OPAL),(1.05,.223,OPAL),
            (1.185,.146,HONEY),(1.23,.084,HONEY)])
    # Alternating petals clasp the globe without covering its brightest facets.
    wreath(m,.58,6, [(0,.06,.153,.025),(.156,.146,.26,.045),(.265,.088,.35,.035),
                     (.371,.004,.377,.006)], JADE)
    wreath(m,.59,6, [(0,.057,.159,.015),(.13,.10,.269,.03),(.225,.053,.29,.03),
                     (.30,.005,.285,.007)], GILT, pi/6)
    wreath(m,.69,4, [(0,.017,.19,.015),(.17,.019,.265,.022),(.31,.017,.263,.02),
                     (.50,.020,.183,.017)], BRONZE, pi/4)
    m.turn([(1.16,.172,BRONZE),(1.20,.243,GILT),(1.23,.248,JADE),
            (1.274,.18,JADE),(1.36,.091,BRONZE),(1.39,.081,GILT),
            (1.425,.063,HONEY),(1.55,.006,GILT)], 12)
    return m.finish("Bloom lantern", materials)


def column(materials):
    m = Mesh()
    # One continuous turned stone. Keep the bedding and the arch seat flat,
    # weather only the bevels, and ease the shaft into both collars.
    profile = [
        (0,.538,SHADE),(.035,.580,SHADE),(.092,.587,STONE),(.139,.564,STONE),
        (.184,.509,PALE),(.198,.482,BRONZE),(.22,.474,GILT),(.242,.472,JADE),
        (.254,.459,JADE),(.301,.442,STONE),(.39,.415,STONE),(.55,.394,STONE),
        (.91,.368,STONE),(1.24,.354,STONE),(1.39,.360,STONE),(1.468,.375,JADE),
        (1.492,.393,BRONZE),(1.505,.407,GILT),(1.529,.412,JADE),
        (1.562,.403,JADE),(1.645,.419,JADE),(1.729,.459,JADE),(1.79,.500,BRONZE),
        (1.81,.517,GILT),(1.833,.520,BRONZE),(1.85,.508,STONE),
        (1.878,.543,STONE),(1.935,.548,PALE),(1.978,.520,PALE),(2,.471,PALE)]
    loops = [[] for _ in profile]
    for j in range(40):
        a = (j+.5)*tau/40
        lower = .011*sin(3*a)+.008*cos(5*a)-.021*max(0,cos(4*a+.9))**12
        upper = .008*cos(3*a)-.013*max(0,cos(5*a))**8
        for k, (z,r,_) in enumerate(profile):
            if k < 5:
                r += lower
                z += lower*.48 if k in (2,3) else 0
            elif k >= 26:
                r += upper
                z += upper*.6 if k < 29 else 0
            elif 10 <= k <= 14:
                r += .006*cos(8*a)
            loops[k].append((r*cos(a),r*sin(a),z))
    m.loft(loops, [c for z,r,c in profile])

    # Carved leaves grow out of the shaft. Sink both ends into the stone
    # so the relief always meets the curved surface, even on a short post.
    wreath(m,.272,8,[(0,.092,.424,.014),(.06,.129,.421,.037),
                     (.135,.108,.404,.037),(.23,.054,.398,.019),
                     (.3,.004,.389,.004)],PALE,pi/8)
    wreath(m,1.52,8,[(0,.006,.398,.008),(.076,.058,.412,.021),
                     (.16,.124,.432,.038),(.218,.137,.464,.033),
                     (.282,.085,.490,.020)],PALE)
    wreath(m,1.585,8,[(0,.004,.402,.004),(.085,.044,.431,.017),
                      (.139,.056,.458,.019),(.209,.005,.497,.008)],GILT,pi/8)
    obj = m.finish("Lotus capital", materials)
    obj.data.set_sharp_from_angle(angle=.75)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def voussoirs(m):
    """Individual stones with hand-placed joints. The ends weather independently."""
    rng = Random(523)
    # End angle in degrees, outer radii at both ends, soffit, front depth.
    spans = [
        (14, 2.51, 2.46, 1.83, .39), (24, 2.42, 2.48, 1.92, .35),
        (42, 2.47, 2.41, 1.89, .39), (56, 2.49, 2.54, 1.80, .42),
        (65, 2.43, 2.39, 1.90, .34), (82, 2.42, 2.53, 1.85, .39),
        (98, 2.63, 2.67, 1.67, .46), (108, 2.46, 2.44, 1.92, .36),
        (128, 2.51, 2.38, 1.84, .405), (141, 2.44, 2.48, 1.90, .36),
        (159, 2.43, 2.54, 1.82, .425), (167, 2.45, 2.37, 1.94, .36),
        (180, 2.43, 2.53, 1.85, .405),
    ]
    # A recessed dark bed peeks through the chipped joints.
    m.arc(.04, pi-.04, [(2,-.25),(2.31,-.25),(2.31,.24),(2,.24)], SHADE, 32)
    a = 0
    for i, (deg, lo, hi, inner, depth) in enumerate(spans):
        b = pi*deg/180
        key = i == 6
        sections = []
        roll = rng.uniform(-.041, .041)
        for t in (0, .108, .46, .855, 1):
            end = t in (0, 1)
            chip = rng.uniform(.033,.077) if end else 0
            outer = lo + t*(hi-lo) - chip + rng.uniform(-.024,.026)
            lower = inner + chip + (.12*abs(2*t-1) if key else roll*(2*t-1))
            front = depth + (.035 if key and not end else 0) - chip
            cut = rng.uniform(.039,.112)
            section = []
            for r, y in [(lower,-front+.065), (lower+.063,-front),
                         (outer-cut,-front), (outer,-front+cut),
                         (outer-.025,.258), (outer-.091,.34),
                         (lower+.075,.335), (lower,.256)]:
                # The joints have a slant that changes around the arch.
                angle = a+.003+t*(b-a-.006)
                lean = (1-t)*sin(i*4.1) + t*sin((i+1)*4.1)
                angle += .052*lean*(r-2.16)
                section.append((r*cos(angle), y, r*sin(angle)))
            sections.append(section)
        mat = STONE if i in (0,2,4,7,9,11) else PALE
        m.loft(sections, [STONE,mat,mat,mat])
        a = b


def hanging_garden(m):
    """Mounds of moss spilling over the parapet and a few thin, leafy runners."""
    rng = Random(215)
    for deg, radius, length, size in [
        (9,2.43,.49,.78), (22,2.42,1.25,1.04), (31,2.42,.61,.80),
        (60,2.37,.28,.54), (110,2.43,.65,.76), (119,2.40,1.09,1.),
        (130,2.40,1.32,1.13), (143,2.43,.56,.81), (169,2.39,.69,.63),
    ]:
        a = deg*pi/180
        x, z = radius*cos(a), radius*sin(a)
        for j in range(4):
            angle = a + rng.uniform(-.086,.086)*size
            span = rng.uniform(.115,.235)*size
            origin = (radius*cos(angle), rng.uniform(-.25,.04), radius*sin(angle))
            # The moss hugs the stone, breaking into separate sprays at its rim.
            m.turn([(-span*.52,span*.7,IVY), (-span*.06,span,MOSS),
                    (span*.32,span*.67,MOSS)], 6,origin)
            for k in range(5):
                yaw = k*tau/5 + rng.uniform(-.4,.4)
                up = rng.uniform(-.14,.86)
                axis = Vector((cos(yaw),sin(yaw),up)).normalized()
                width = Vector((-sin(yaw),cos(yaw),0))
                m.leaf(origin, axis*span, width*span, axis.cross(width)*span,
                       [(0,.06,0,.026),(.63,.403,.35,.091),
                        (rng.uniform(1.04,1.56),.012,.05,.024)],
                       rng.choice([MOSS,JADE,IVY,SAGE]))
        # One runner follows the face, another curls out over the contour.
        for j in (0,1):
            dx = rng.choice((-1,1)) * rng.uniform(.076,.194)
            start = x + j*.16
            drop = length * (1 if j == 0 else .54)
            vine = []
            for step in range(9):
                t = step/8
                xx = start + dx*sin(4*t)
                y = -.22 - .24*min(1,4*t) + .032*sin(7*t)
                h = z + .032 - drop*t
                r = .017-.013*t
                vine.append([(xx-r,y,h),(xx,y-r,h),(xx+r,y,h),(xx,y+r,h)])
                if step in (0,8):
                    continue
                sign = 1 if step%2 else -1
                scale = rng.uniform(.72,1.35)*size*(1-.38*t)
                m.leaf((xx,y,h), (sign*.122*scale,-.026,-.175*scale),
                       (.155*scale,0,sign*.109*scale), (0,-1,0),
                       [(0,.036,0,.005),(.36,.42,.014,.025),(1,.012,.024,.004)],
                       rng.choice((IVY,MOSS,JADE)) if step>2 else SAGE)
            m.loft(vine,[IVY]*8)
        if deg in (22,110,119,143):
            for dx, dz in [(-.08,.095),(.062,.159),(.137,.066)]:
                m.turn([(-.159,.013,MOSS), (0,.037,OPAL), (.055,.006,HONEY)],
                       5, (x+dx,-.31,z+dz))


def arch(materials):
    m = Mesh()
    voussoirs(m)
    hanging_garden(m)
    # A handful of gilded leaf inlays remain on the broadest stones.
    for angle, depth, sign in [(37,.398,1),(49,.425,1),(73,.397,1),
                               (115,.409,-1),(149,.431,-1)]:
        a = angle*pi/180
        u = Vector((-sin(a),0,cos(a)))*sign
        v = Vector((cos(a),0,sin(a)))
        p = v*2.091 - u*.144 + Vector((0,-depth,0))
        m.leaf(p,u+.42*v,v-.42*u,(0,-1,0),
               [(0,.008,0,.009),(.123,.068,0,.019),(.286,.005,0,.008)],GILT)
    # A sprouting bronze bud. Keep the centre clear around the moving sun.
    for sign in (-1, 1):
        m.leaf((0,-.483,1.77), (sign*.30,0,.49), (.52,0,-sign*.29), (0,-1,0),
               [(0,.016,.011,.014),(.58,.14,.014,.047),(1,.006,.003,.006)], BRONZE)
        m.leaf((0,-.515,1.79), (sign*.28,0,.46), (.52,0,-sign*.29), (0,-1,0),
               [(0,.009,.012,.009),(.56,.064,.021,.022),(1,.006,.004,.005)], GILT)
    m.leaf((0,-.512,1.87), (0,0,1), (1,0,0), (0,-1,0),
           [(0,.056,0,.022),(.185,.147,0,.049),(.394,.107,0,.033),(.657,.005,0,.01)], BRONZE)
    m.leaf((0,-.548,1.94), (0,0,1), (1,0,0), (0,-1,0),
           [(0,.021,0,.012),(.136,.082,0,.046),(.295,.054,0,.032),(.428,.005,0,.008)], HONEY)
    m.turn([(1.32,.05,GILT),(1.52,.025,BRONZE),(1.61,.067,GILT),
            (1.69,.122,BRONZE),(1.80,.149,BRONZE)], 10)
    crown = m.finish("Garden arch", materials)

    # A gently inclined openwork sun, seen nearly face-on by the game camera.
    m = Mesh()
    tilt = .36
    center = (0,0,.61)
    m.arc(0, tau, [(.587,-.018),(.614,-.04),(.654,0),(.612,.04)], GILT,
          48, center, tilt)
    for i in range(8):
        a = i*tau/8
        u = (cos(a),sin(a)*sin(tilt),sin(a)*cos(tilt))
        v = (-sin(a),cos(a)*sin(tilt),cos(a)*cos(tilt))
        w = (0,-cos(tilt),sin(tilt))
        length = .953 if i % 2 == 0 else .704
        m.leaf(center,u,v,w,[(.225,.046,.006,.02),(.492,.104,0,.062),
                             (length,.004,.014,.006)],GILT if i%2==0 else BRONZE)
        if i%2==0:
            m.leaf(center,u,v,w,[(.257,.024,.048,.013),(.475,.047,.067,.02),
                                 (.797,.002,.04,.004)],OPAL)
    m.turn([(-.35,.016,HONEY),(-.21,.207,HONEY),(.035,.293,OPAL),
            (.21,.223,OPAL),(.357,.014,HONEY)], 10, center)
    sun = m.finish("Sunheart", materials)
    return crown, sun



def elytron():
    """A domed wing case with a fine inlaid vein. Godot supplies the paired hinge."""
    m = Mesh()
    rows = [(-.48,.036,.047,-.005),(-.39,.244,.21,.01),(-.24,.32,.28,.005),
            (-.06,.354,.287,-.01),(.14,.326,.239,-.026),(.34,.227,.157,-.062),
            (.49,.117,.07,-.097),(.62,.006,-.09,-.10)]
    loops = []
    for y, r, top, base in rows:
        section = []
        for j in range(16):
            a = tau*j/16
            lift = sin(a)
            section.append((r*cos(a), y, base+(top-base)*lift*(1 if lift>0 else .54)))
        loops.append(section)
    m.loft(loops, [1,1,0,0,0,0,0,0])
    # Dark underside and hem, following the silhouette as the shell tapers.
    for i in range(len(rows)-1):
        for j in range(16):
            if j in (0,9):
                m.colors[2+i*16+j] = 2
            elif j > 9:
                m.colors[2+i*16+j] = 1
    m.leaf((0,0,0), (0,1,0), (1,0,0), (0,0,1), [
        (-.39,.004,.208,.007),(-.24,.043,.282,.043),(-.06,.033,.29,.035),
        (.14,.024,.24,.029),(.34,.016,.155,.018),(.49,.003,.069,.004)], 2)
    obj = m.finish("Elytron", [_material("Chitin","672135",.36),
                               _material("Mantle","402237",.48),
                               _material("Trim","C69650",.42)])
    for polygon in obj.data.polygons:
        polygon.use_smooth = polygon.material_index != 2
    return obj
