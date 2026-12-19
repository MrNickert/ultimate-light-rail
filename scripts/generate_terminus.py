"""Build only ULR passenger terminal assets with Blender 5.2 in background mode.

blender --background --factory-startup --python-exit-code 1 --python scripts/generate_terminus.py
The local track axis is X. Floor Z is zero. All materials come from the
Underground entrance atlas. Never rewrite its textures from this generator.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_entrances as e
from generate_entrances import box, pole, geo, frame, txt, metal, glass, rail, teal, glow

PI = math.pi


def roof(span, length, eave, rise, bays, end_walls=False):
    """Cylindrical roof along local Y, with inset ribs to avoid tile overlap."""
    half = span / 2
    radius = (half * half + rise * rise) / (2 * rise)
    n = 8 if e.distant else 16
    profile = []
    for i in range(n + 1):
        x = half * (2 * i / n - 1)
        profile.append((x, eave + rise - radius + math.sqrt(radius**2 - x*x)))
    geo(glass, [(x, y, z) for y in (-length/2, length/2) for x, z in profile],
        [(i, i+1, i+n+2, i+n+1) for i in range(n)])
    for i in range(bays+1):
        y = (length-.1) * (i/bays-.5)
        verts = [(x, y + dy, z + dz) for x,z in profile
                 for dy,dz in [(-.042, -.1), (.042, -.1), (.042, 0), (-.042, 0)]]
        geo(metal, verts, [(4*j+k, 4*j+(k+1)%4, 4*j+4+(k+1)%4, 4*j+4+k)
                           for j in range(n) for k in range(4)])
        if not e.distant and (end_walls or i in (1,4)):
            e.arch_strip(profile,y,.1)
    for s in (-1, 1):
        x = s*(half-.065)
        box(metal,x,0,eave-.07,.13,length,.17)
        if not e.distant:
            box(glow,x,0,eave-.16,.052,length-.12,.018)
        if end_walls:
            y = s*(length/2-.05)
            geo(glass, [(x,y,h) for x,z in profile for h in (eave,z)],
                [(2*j,2*j+2,2*j+3,2*j+1) for j in range(n)])
            for j in range(n//4,n,n//4):
                x,z = profile[j]
                box(metal,x,y,(z+eave)/2,.068,.07,z-eave)
    if not e.distant:
        for i in (n//4,n//2,n*3//4):
            x,z = profile[i]
            box(e.edge,x,0,z-.014,.04,length,.025)


def hall():
    roof(5,10,5.5,1.8,8,True)
    for s in (-1,1):
        x = s*2.44
        # The glass transom runs above all platform canopies. Below this,
        # the runtime installs individual screens, leaving each door open.
        geo(glass,[(x,y,h) for y,h in [(-4.95,4.05),(4.95,4.05),(4.95,5.5),(-4.95,5.5)]],[(0,1,2,3)])
        for k in range(-3,4):
            box(metal,x,k*1.2375,4.78,.084,.049,1.45)
        box(metal,x,0,4.13,.12,10,.16)
        for t in (-1,1):
            box(metal,x,t*4.94,2.75,.12,.12,5.5)
            if not e.distant:
                box(rail,x,t*4.94,.19,.12,.12,.38)
        y = s*4.95
        geo(glass,[(u,y,z) for u,z in [(-2.44,.08),(2.44,.08),(2.44,5.5),(-2.44,5.5)]],[(0,1,2,3)])
        for k in (-1,0,1):
            box(metal,k*1.22,y,2.75,.086,.093,5.5)
        for z in (.08,4.13,5.43):
            box(metal,0,y,z,4.91,.1,.14)
        box(metal,2.44,s*4.28,2.03,.12,.06,4.06)
        geo(glass,[(2.44,s*u,z) for u,z in [(4.28,.08),(4.94,.08),(4.94,4.05),(4.28,4.05)]],[(0,1,2,3)])
        box(metal,2.44,s*4.61,.08,.12,.66,.16)


def canopy():
    frame(0,0,PI/2)
    roof(4.5,10,3.37,.63,5)


def post():
    pole(metal,(0,0,0),(0,0,4.0),.07,10)
    pole(rail,(0,0,0),(0,0,.165),.097,10)
    for s in (-1,1):
        pole(metal,(0,0,2.7),(0,s*2.17,3.31),.058,8)
        pole(metal,(0,s*1.05,3),(0,s*1.05,3.82),.036,6)
    box(rail,0,0,2.65,.148,.148,.12)


def screen():
    geo(glass,[(0,y,h) for y,h in [(-1,.11),(1,.11),(1,4.05),(-1,4.05)]],[(0,1,2,3)])
    for s in (-1,1):
        box(metal,0,s*.982,2.025,.10,.036,4.05)
    box(metal,0,0,.06,.10,2,.12)
    box(e.edge,0,0,3.11,.056,2,.043)
    box(rail,0,0,1.025,.052,2,.022)


def lintel():
    # Bridge the complete platform opening with glass and an arched steel
    # bearing matching the roof profile. The same transom carries the signs
    # when the player omits the canopies, or at the narrower street entrance.
    geo(glass,[(0,y,h) for y,h in [(-2.4,3.1),(2.4,3.1),(2.4,4.06),(-2.4,4.06)]],[(0,1,2,3)])
    box(metal,0,0,3.129,.192,4.8,.058)
    for s in (-1,1):
        box(metal,0,s*2.365,3.58,.192,.07,.96)
        box(metal,0,s*1.435,3.58,.086,.055,.96)
    radius = (2.25**2 + .63**2) / 1.26
    for i in range(17):
        y = 2.25*(i/8-1)
        z = 4 - radius + math.sqrt(radius**2 - y*y)
        if i:
            verts = [(x,u,h+dz) for u,h in ((prev_y,prev_z),(y,z))
                     for x,dz in [(-.1,-.068),(-.1,0),(.1,0),(.1,-.068)]]
            geo(metal,verts,[(k,(k+1)%4,4+(k+1)%4,4+k) for k in range(4)])
        prev_y,prev_z = y,z


def sign():
    box(teal,0,0,3.39,.092,2.8,.58)
    for s in (-1,1):
        frame()
        box(metal,0,s*1.1,3.855,.055,.055,.39)
        frame(0,0,s*PI/2)
        txt(0,-.049,3.39,.47,'U L R')


def tickets():
    frame(.025,0,-PI/2)
    for s in (-1,1):
        if e.distant:
            box(e.ivory,s*.531,0,1,.97,.7,2)
            box(e.apricot,s*.531,0,1.916,.98,.745,.246)
            box(e.ink,s*.531,-.36,1.24,.81,.079,.8)
        else:
            e.ticket(s*.531)
        box(metal,s*1.18,.34,1.35,.067,.088,2.7)
    box(teal,0,.34,2.72,2.64,.15,1.1)
    box(e.ink,0,.25,2.69,2.48,.045,.91)
    if not e.distant:
        for i,(label,time) in enumerate([('Central','2'),('City Park','4'),('Airport','6'),('Harbour','7')]):
            z = 3-.21*i
            box(e.brands[i],-1,.21,z,.25,.016,.17)
            txt(-1,.196,z,.145,str(i+1))
            txt(-.21,.213,z,.16,label)
            txt(.81,.213,z,.16,time+' min')


def vending():
    frame(.06,0,-PI/2)
    if e.distant:
        box(teal,0,0,1.075,1.47,.924,2.15)
        box(e.ink,-.15,-.473,1.21,1.066,.051,1.33)
    else:
        e.vending(0)


def bench():
    frame(0,0,-PI/2)
    e.seat(0,0)


def planter():
    # A native tree is added separately by the station builder.
    n = 16 if e.distant else 48
    pole(e.bed,(0,0,0),(0,0,.44),.88,n)
    pole(e.wood,(0,0,.44),(0,0,.51),1,n)
    pole(e.soil,(0,0,.51),(0,0,.52),.60,n)
    if not e.distant:
        for i in range(n):
            angle = 2*PI*i/n
            c,s = math.cos(angle),math.sin(angle)
            pole(e.dark,(.606*c,.606*s,.51),(.998*c,.998*s,.51),.004,4)
            a = angle+2*PI/n
            pole(glow,(.89*c,.89*s,.41),(.89*math.cos(a),.89*math.sin(a),.41),.015,4)


def tactile():
    # One linear metre, installed at the local deck height. The ribs have
    # the same spacing, relief and palette entry as the Underground plazas.
    e.route(0, 0, 1, .45)


def trough():
    # Narrow enough for a shared island. Runtime fills it with native azaleas.
    box(metal,0,0,.048,1.66,.68,.096)
    box(e.bed,0,0,.26,1.8,.8,.36)
    box(e.soil,0,0,.445,1.62,.62,.036)
    for s in (-1,1):
        box(rail,0,s*.369,.457,1.8,.062,.034)
        box(rail,s*.869,0,.457,.062,.676,.034)
    if not e.distant:
        for side in (-1,1):
            box(glow,0,side*.34,.065,1.62,.018,.028)
        # Low flowers along the rim remain visible below the shrub crowns.
        for i in range(10):
            x = -.72+i*.16
            for side in (-1,1):
                y = side*(.28+.034*math.cos(3*i))
                z = .57+.038*math.sin(5*i+side)
                pole(teal,(x,y,.46),(x,y,z),.009,4)
                pole(e.white,(x,y,z),(x,y,z+.04),.054,6)
                pole(e.tact,(x,y,z+.04),(x,y,z+.051),.023,5)


def lighting(name):
    if name=='canopy':
        return [e.night(0,0,3.05,9,.78,10)]
    if name=='hall':
        # Fractions along local Y follow the instance's actual hall width.
        return [e.night(0,y,4.7,10,.78) for y in (-3.75,-1.25,1.25,3.75)]
    if name=='planter':
        return [e.night(0,0,1.45,3,.32)]
    return []


def build(name, fn, switch):
    stem = 'ulr90_'+name
    levels = [(0,switch),(switch,1500)] if switch else [(0,1500)]
    lods = []
    for i,(near,far) in enumerate(levels):
        mesh = stem + ('_lod1' if i else '')
        e.distant = bool(i)
        e.start(mesh,0)
        fn()
        e.finish()
        e.bpy.context.view_layer.update()
        lower,upper,size,mtls = e.mesh_data(mesh,[e.group])
        if i==0:
            lo,hi = lower,upper
        else:
            def coords(vector):
                return [float(v) for v in vector[1:-1].split(',')]
            assert all(a <= b for a,b in zip(coords(lo),coords(lower)))
            assert all(a >= b for a,b in zip(coords(hi),coords(upper)))
        if far==1500:
            assert size <= 220*1024
        lods.append('''{visibleFrom=%d,visibleTo=%d,node={name="RootNode",transf=id,children={{
   name="%s",mesh="%s%s.msh",materials={%s},transf=id
  }}}}''' % (near,far,stem,e.prefix,mesh,mtls))
    lamps=lighting(name)
    metadata='{lightSourceList={lights={'+',\n  '.join(lamps)+'}}}' if lamps else '{}'
    e.write(stem+'.mdl','''function data()
 local id=%s
 return {version=2,metadata=%s,boundingInfo={bbMin=%s,bbMax=%s},
  collider={type="BOX",params={halfExtents={0,0,0}},transf=id},
  lods={%s}}
end
''' % (e.identity,metadata,lo,hi,',\n  '.join(lods)))


assets = [(hall,240),(canopy,160),(post,0),(screen,0),(lintel,0),(sign,0),
          (tickets,110),(vending,95),(bench,0),(planter,120),(tactile,0),(trough,80)]
for fn,switch in assets:
    if '--' in sys.argv and fn.__name__ not in sys.argv[sys.argv.index('--')+1:]:
        continue
    build(fn.__name__,fn,switch)
