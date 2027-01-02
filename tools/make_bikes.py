#!/usr/bin/env python3
"""Builds the motorcycle models from outlines traced off reference photos (pixels, front to the right)."""
import json, math, os, struct

COLORS = {  # linear rgb, metallic, roughness
    'red': (.55,.012,.015,.2,.28), 'cream': (.78,.74,.64,0,.4), 'grey': (.07,.075,.08,0,.6),
    'black': (.012,.012,.014,.1,.55), 'rubber': (.015,.015,.016,0,.9), 'chrome': (.78,.79,.8,.75,.22),
    'alu': (.38,.39,.41,.6,.45), 'white': (.85,.85,.85,0,.3), 'blue': (.015,.06,.35,.2,.3),
    'lamp': (.9,.9,.82,.2,.08), 'tail': (.7,.01,.005,0,.2), 'amber': (.9,.35,.01,0,.2)}

def sub(a, b): return [a[i]-b[i] for i in range(3)]
def add_(a, b): return [a[i]+b[i] for i in range(3)]
def mul(a, s): return [v*s for v in a]
def cross(a, b): return [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]
def unit(a):
    n = math.sqrt(sum(v*v for v in a)) or 1
    return [v/n for v in a]

class Bike:
    def __init__(self, rear, front, radius, wheelbase):  # wheelbase in metres: visual scale only
        self.s = wheelbase / (front[0]-rear[0]); self.mid = (front[0]+rear[0]) / 2
        self.ground = rear[1] + radius; self.rear, self.front, self.r = rear, front, radius*self.s
        self.parts = {}

    def P(self, px, py, x=0.0): return [x, (self.ground-py)*self.s, -(px-self.mid)*self.s]

    def put(self, colour, verts, normals, tris, node='body'):
        v, n, t = self.parts.setdefault((node, colour), ([], [], []))
        base = len(v); v += verts; n += normals; t += [i+base for tri in tris for i in tri]

    def tube(self, colour, pts, radius, sides=10, node='body'):
        v, n, t = [], [], []
        for k, p in enumerate(pts):
            d = unit(sub(pts[min(k+1, len(pts)-1)], pts[max(k-1, 0)]))
            a = unit(cross(d, [1,0,0] if abs(d[0]) < .9 else [0,1,0])); b = cross(d, a)
            for i in range(sides):
                q = 2*math.pi*i/sides
                out = add_(mul(a, math.cos(q)), mul(b, math.sin(q)))
                v.append(add_(p, mul(out, radius))); n.append(out)
        for k in range(len(pts)-1):
            for i in range(sides):
                a, b = k*sides+i, k*sides+(i+1) % sides
                t += [(a, b, b+sides), (a, b+sides, a+sides)]
        for end, k, o in ((0, 0, 1), (len(pts)-1, (len(pts)-1)*sides, -1)):
            d = unit(sub(pts[end], pts[end+o])); c = len(v); v.append(pts[end]); n.append(d)
            for i in range(sides):
                v.append(v[k+i]); n.append(d)
            t += [(c, c+1+i, c+1+(i+1) % sides) for i in range(sides)]
        self.put(colour, v, n, t, node)

    def line(self, colour, px, radius, x=0.0, mirror=False):
        for sx in ((x, -x) if mirror else (x,)):
            self.tube(colour, [self.P(a, b, sx) for a, b in px], radius)

    def bar(self, colour, px, x0, x1, radius, node='body'):  # cylinder across the bike
        self.tube(colour, [self.P(*px, x0), self.P(*px, x1)], radius, 18, node)

    def slab(self, colour, px, half, x=0.0, bevel=.18):
        """Extruded outline with rounded-off edges."""
        pts = [self.P(a, b) for a, b in px]
        uv = [(-p[2], p[1]) for p in pts]
        if sum(uv[i-1][0]*uv[i][1]-uv[i][0]*uv[i-1][1] for i in range(len(uv))) < 0:
            uv.reverse()
        cu = sum(u for u, _ in uv)/len(uv); cv = sum(w for _, w in uv)/len(uv)
        small = [(cu+(u-cu)*(1-bevel*.5), cv+(w-cv)*(1-bevel*.5)) for u, w in uv]
        rings = [[[x+dx, w, -u] for u, w in ring] for dx, ring in
                 ((-half, small), (-half*(1-bevel*2), uv), (half*(1-bevel*2), uv), (half, small))]
        def face(a, b, c):
            nrm = unit(cross(sub(b, a), sub(c, a)))
            self.put(colour, [a, b, c], [nrm]*3, [(0, 1, 2)])
        m = len(uv)
        for a, b in zip(rings, rings[1:]):
            for i in range(m):
                j = (i+1) % m
                face(a[i], a[j], b[j]); face(a[i], b[j], b[i])
        left = list(range(m))
        def area(a, b, c): return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        while len(left) > 2:  # ear clipping
            for k in range(len(left)):
                i, j, l = left[k-1], left[k], left[(k+1) % len(left)]
                if area(uv[i], uv[j], uv[l]) > 0 and not any(
                        min(area(uv[i], uv[j], uv[p]), area(uv[j], uv[l], uv[p]), area(uv[l], uv[i], uv[p])) >= 0
                        for p in left if p not in (i, j, l)):
                    break
            face(rings[3][i], rings[3][j], rings[3][l]); face(rings[0][i], rings[0][l], rings[0][j])
            left.remove(j)

    def arc(self, colour, centre, r0, r1, a0, a1, half):  # mudguard; angles from the front, degrees
        def at(r, k):
            q = math.radians(a0+(a1-a0)*k/12)
            return (centre[0]+r*math.cos(q), centre[1]-r*math.sin(q))
        self.slab(colour, [at(r1, k) for k in range(13)] + [at(r0, k) for k in range(12, -1, -1)], half, bevel=.08)

    def wheels(self, spokes, spoke_colour, rim_colour):
        for node, axle in (('wheel_rear', self.rear), ('wheel_front', self.front)):
            c = self.P(*axle)
            def ring(radius, x=0.0):
                return [[x, c[1]+radius*math.sin(i/48*math.tau), c[2]+radius*math.cos(i/48*math.tau)] for i in range(49)]
            self.tube('rubber', ring(self.r-.035), .035, 12, node)
            self.tube(rim_colour, ring(self.r-.075), .012, 8, node)
            for i in range(spokes):
                q = i/spokes*math.tau; side = .045 if i % 2 else -.045
                end = [0, c[1]+(self.r-.075)*math.sin(q+.35), c[2]+(self.r-.075)*math.cos(q+.35)]
                self.tube(spoke_colour, [[side, c[1]+.045*math.sin(q), c[2]+.045*math.cos(q)], end], .0025, 5, node)
            self.bar('alu', axle, -.065, .065, .055, node)

    def save(self, path):
        blob = bytearray(); views = []; accs = []; mats = []; meshes = []; nodes = []
        def accessor(data, fmt, target, **info):
            raw = struct.pack('<%d%s' % (len(data), fmt), *data)
            views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(raw), 'target': target})
            blob.extend(raw); accs.append(dict(bufferView=len(views)-1, **info)); return len(accs)-1
        for name in ('body', 'wheel_rear', 'wheel_front'):
            axle = {'body': None, 'wheel_rear': self.rear, 'wheel_front': self.front}[name]
            origin = self.P(*axle) if axle else [0, 0, 0]
            prims = []
            for (node, colour), (v, n, t) in self.parts.items():
                if node != name: continue
                v = [sub(p, origin) for p in v]
                r, g, b, metal, rough = COLORS[colour]
                mats.append({'name': colour, 'doubleSided': True, 'pbrMetallicRoughness':
                             {'baseColorFactor': [r, g, b, 1], 'metallicFactor': metal, 'roughnessFactor': rough}})
                pos = accessor([q for p in v for q in p], 'f', 34962, componentType=5126, count=len(v), type='VEC3',
                               min=[min(p[i] for p in v) for i in range(3)], max=[max(p[i] for p in v) for i in range(3)])
                nor = accessor([q for p in n for q in p], 'f', 34962, componentType=5126, count=len(n), type='VEC3')
                idx = accessor(t, 'I', 34963, componentType=5125, count=len(t), type='SCALAR')
                prims.append({'attributes': {'POSITION': pos, 'NORMAL': nor}, 'indices': idx, 'material': len(mats)-1})
            meshes.append({'primitives': prims})
            nodes.append({'name': name, 'mesh': len(meshes)-1, 'translation': origin})
        js = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0, 1, 2]}], 'nodes': nodes,
                         'meshes': meshes, 'materials': mats, 'accessors': accs, 'bufferViews': views,
                         'buffers': [{'byteLength': len(blob)}]}).encode()
        js += b' ' * (-len(js) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<4sII', b'glTF', 2, 28+len(js)+len(blob)) + struct.pack('<I4s', len(js), b'JSON') + js
                    + struct.pack('<I4s', len(blob), b'BIN\0') + blob)

def common(b, bar_y, grip_px, mirrors, fork_top, fork_colour):
    for x in (.075, -.075):
        b.tube(fork_colour, [b.P(*b.front, x), b.P(*fork_top, x)], .024)
    for side in (1, -1):
        stem = b.P(*bar_y, 0); grip = b.P(*grip_px, .34*side)
        b.tube('chrome', [stem, b.P(bar_y[0]-8, bar_y[1]-12, .16*side), grip], .013)
        b.tube('rubber', [grip, b.P(grip_px[0]-2, grip_px[1], .42*side)], .022)
        head = b.P(*mirrors, .36*side)
        b.tube('chrome', [b.P(*grip_px, .27*side), head], .007)
        b.tube('chrome', [head, add_(head, [0, 0, .025])], .055, 16)

def c50():
    b = Bike((140, 350), (540, 350), 100, 1.18)
    b.wheels(36, 'chrome', 'chrome')
    b.arc('red', b.front, 104, 120, 28, 170, .065); b.arc('red', b.rear, 104, 122, 20, 165, .075)
    b.slab('red', [(62,248),(120,215),(305,213),(330,240),(312,298),(360,345),(340,372),(270,365),(215,300),(140,272),(75,285)], .1)
    b.line('red', [(474,165),(448,240),(415,315),(380,350),(330,355)], .055)
    b.slab('cream', [(452,180),(482,192),(465,255),(438,340),(405,385),(352,392),(345,368),(392,345),(420,290),(438,225)], .19, bevel=.3)
    b.slab('grey', [(72,182),(95,150),(200,157),(305,160),(330,188),(305,198),(80,198)], .13)
    b.slab('cream', [(76,198),(318,198),(305,218),(90,218)], .125)
    b.slab('cream', [(228,262),(295,258),(318,295),(295,318),(238,310)], .02, x=.115, bevel=.3)
    b.slab('alu', [(352,345),(438,340),(442,385),(355,388)], .075)
    b.bar('alu', (335,362), -.12, .12, .075); b.bar('chrome', (335,362), .12, .135, .045)
    b.line('chrome', [(440,372),(428,408),(385,410),(300,405)], .016, x=.13)
    b.line('chrome', [(305,405),(240,400),(60,385)], .038, x=.17)
    b.line('red', [(140,350),(330,345)], .022, x=.075, mirror=True)
    b.line('chrome', [(150,345),(178,225)], .017, x=.125, mirror=True)
    b.bar('black', (330,390), -.22, .22, .015)
    b.line('red', [(505,262),(470,160)], .036, x=.08, mirror=True)
    b.slab('red', [(455,130),(495,128),(505,160),(490,195),(462,190)], .07, bevel=.3)
    b.line('chrome', [(486,160),(522,160)], .075); b.line('lamp', [(520,160),(528,160)], .064)
    b.slab('tail', [(38,222),(66,218),(68,245),(40,246)], .05)
    common(b, (472,130), (420,122), (440,35), (472,165), 'red')
    return b

def h100s():
    b = Bike((138, 355), (535, 345), 95, 1.2)
    b.ground = 450
    b.wheels(36, 'chrome', 'chrome')
    b.arc('chrome', b.front, 99, 108, 35, 172, .055); b.arc('chrome', b.rear, 102, 112, 45, 150, .065)
    b.slab('red', [(290,218),(302,188),(335,168),(400,163),(438,172),(452,195),(440,226),(400,236),(295,233)], .14, bevel=.3)
    for x in (.143, -.143):
        b.slab('white', [(294,214),(420,190),(430,204),(297,225)], .003, x=x, bevel=0)
        b.slab('blue', [(297,226),(416,209),(408,221),(298,233)], .003, x=x, bevel=0)
    b.slab('black', [(62,200),(75,180),(115,177),(200,188),(300,186),(295,230),(180,237),(80,232)], .12)
    b.slab('red', [(205,233),(338,233),(334,262),(298,292),(238,292),(215,262)], .095)
    b.slab('white', [(212,244),(300,244),(292,254),(220,254)], .004, x=.097, bevel=0)
    b.line('black', [(470,172),(420,322),(335,348),(300,345)], .022)
    b.line('black', [(450,205),(300,232),(70,232)], .018, x=.06, mirror=True)
    b.line('black', [(300,232),(312,340),(165,355)], .018, x=.07, mirror=True)
    b.line('black', [(138,355),(305,345)], .022, x=.075, mirror=True)
    for k in range(6):  # cooling fins
        y = 255 + k*10
        b.slab('alu', [(352-k*5,y),(410-k*5,y+14),(407-k*5,y+20),(349-k*5,y+6)], .085, bevel=.05)
    b.bar('alu', (350,345), -.11, .11, .095); b.bar('chrome', (350,345), .11, .128, .06)
    b.line('chrome', [(398,300),(418,335),(405,365),(368,378),(300,381),(230,381)], .022, x=.14)
    b.line('chrome', [(240,381),(62,372)], .043, x=.16)
    b.line('red', [(163,355),(200,245)], .03, x=.13, mirror=True)
    b.line('chrome', [(180,305),(200,245)], .018, x=.13, mirror=True)
    b.line('red', [(512,275),(470,166)], .034, x=.08, mirror=True)
    b.line('chrome', [(85,232),(30,222),(10,198),(35,176),(70,178)], .011, x=.1, mirror=True)
    b.slab('tail', [(14,197),(42,197),(42,222),(14,222)], .055)
    b.line('black', [(470,160),(505,158)], .08); b.line('lamp', [(503,158),(512,158)], .068)
    b.slab('black', [(450,128),(490,122),(492,140),(455,146)], .08, bevel=.3)
    for x in (.14, -.14):
        b.bar('amber', (514,155), x-.025, x+.025, .03); b.bar('amber', (92,245), x-.025, x+.025, .03)
    b.bar('black', (335,385), -.24, .24, .016)
    common(b, (462,135), (410,130), (420,50), (470,165), 'chrome')
    return b

if __name__ == '__main__':
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'models')
    os.makedirs(out, exist_ok=True)
    for name, make in (('c50', c50), ('h100s', h100s)):
        bike = make(); bike.save(os.path.join(out, name + '.glb'))
        print(name, sum(len(t) for _, _, t in bike.parts.values()) // 3, 'triangles')
