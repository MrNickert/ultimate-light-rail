"""Build ULR alternative entrances using Blender 5.2 in background mode.

blender --background --factory-startup --python-exit-code 1 --python scripts/generate_entrances.py
All geometry is local to the plot centre. Text uses Blender's built-in font.
No game data or external Blender files are needed to regenerate the assets.
"""
import bpy, math, random, struct
from pathlib import Path
from math import sin,cos,pi,sqrt,ceil
from mathutils import Vector
from collections import defaultdict
root=Path(__file__).resolve().parents[1]/'content'
rng=random.Random(878)
rand=rng.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
palette={}
emission={}
def material(name,col,rough=.52,metal=0,emit=0):
 m=bpy.data.materials.new(name)
 if emit:emission[m]=emit
 palette[m]=(tuple(bytes.fromhex(col)),(round(255*metal),round(255*(1-rough)),255))
 return m
glass=material('Glazing','86bcda',.12,.04)
metal=material('ULR • Graphite powdercoat','303d47',.3,.57)
rail=material('ULR • Satin stainless','a4b0b3',.29,.75)
edge=material('ULR • Glass edge','6496a5',.26,.46)
teal=material('ULR • Petrol enamel','094958',.35,.2)
white=material('ULR • Lettering','fffefd',emit=.5)
glow=material('ULR • 3000K','ffda93',emit=3.5)
dark=material('ULR • Recess','31363b')
bed=material('ULR • Planter','c4bcb0')
soil=material('Soil','45372b')
tile=[material('Concrete '+str(i),v,.84)for i,v in enumerate(['94928c','9c9694','949694','9c9a94','9c9a9c'])]
grout=material('Joint','626464',.9)
curb=material('Street edging','868684',.84)
step=material('Stair stone','a69e94')
nos=material('Nosing','eeeae0')
wall=material('Stair well','817f79')
tact=material('Guidance','e1a845')
wood=material('Oak','b48049')
scene_objs={}
surface_openings=[]
distant=False
def start(name,x):
 global group,offset,parts,angle,origin
 group=bpy.data.collections.new(name);sc.collection.children.link(group)
 parts=defaultdict(lambda:[[],[]]);offset=0;angle=0;origin=(0,0)
 scene_objs[name]=group
def frame(x=0,y=0,a=0):
 global angle,origin
 origin=(x,y);angle=a
def geo(mat,points,faces):
 vs,fs=parts[mat];n=len(vs);X,Y=origin;cc,ss=cos(angle),sin(angle)
 vs.extend((offset+X+x*cc-y*ss,Y+x*ss+y*cc,z)for x,y,z in points)
 fs.extend(tuple(n+i for i in f)for f in faces)
def finish():
 for mat,(pts,faces)in parts.items():
  mesh=bpy.data.meshes.new(mat.name);mesh.from_pydata(pts,[],faces);mesh.materials.append(mat);mesh.update()
  obj=bpy.data.objects.new(mat.name,mesh);group.objects.link(obj)

def box(mat,x,y,z,w,d,h):
 geo(mat,[(x+i*w/2,y+j*d/2,z+k*h/2) for k in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def pole(mat,p,q,r,n=8):
 a,b=Vector(p),Vector(q);v=(b-a).normalized()
 x=v.orthogonal().normalized()*r;y=v.cross(x)
 geo(mat,[pt+x*cos(i*2*pi/n)+y*sin(i*2*pi/n) for pt in (a,b) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(reversed(range(n))),tuple(range(n,2*n))])
def paving(w,d,holes,street=True):
 # Rectangles clip the actual floor slab. No transparent stair masking.
 if street and not distant:surface_openings.append(holes)
 xs=sorted(set([-w/2,w/2]+[a[i]for a in holes for i in [0,1]]))
 ys=sorted(set([-d/2,d/2]+[a[i]for a in holes for i in [2,3]]))
 for u,v in zip(xs,xs[1:]):
  for a,b in zip(ys,ys[1:]):
   if any(x0<=u and v<=x1 and y0<=a and b<=y1 for x0,x1,y0,y1 in holes):continue
   if distant:
    box(tile[2],(u+v)/2,(a+b)/2,-.1725,v-u,b-a,.345)
    continue
   box(grout,(u+v)/2,(a+b)/2,-.185,v-u,b-a,.32)
   for i in range(math.floor(u),ceil(v)):
    for j in range(math.floor(a),ceil(b)):
     l,r=max(i,u),min(i+1,v);f,g=max(j,a),min(j+1,b)
     geo(rng.choice(tile),[(x,y,0)for x,y in [(l+.013,f+.013),(r-.013,f+.013),(r-.013,g-.013),(l+.013,g-.013)]],[(0,1,2,3)])
 for s in (-1,1):
  inset=.30 if street else 0
  box(bed,s*(w/2-.07),inset/2,.012,.14,d-inset,.03)
  if s>0 or not street:box(bed,0,s*(d/2-.07),.012,w-.28,.14,.03)
 if street:
  # One uninterrupted sloping nosing, high side at the public sidewalk.
  pts=[(x,-d/2+y,z)for x in (-w/2,w/2) for y,z in [(0,-.045),(.3,-.045),(.3,.005),(0,.045)]]
  geo(curb,pts,[(0,3,2,1),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4)for i in range(4)])
def route(x,y,w,d):
 box(tact,x,y,.012,w,d,.024)
 if distant:return
 for j in range(-2,3):
  box(tact,x+(.09*j if d>w else 0),y+(.09*j if w>d else 0),.032,.036 if d>w else w,d if d>w else .036,.018)
def glassguard(x,y,nx,ny):
 if distant:
  geo(glass,[(x,y,.11),(nx,ny,.11),(nx,ny,1.08),(x,y,1.08)],[(0,1,2,3)])
  box(rail,(x+nx)/2,(y+ny)/2,1.09,abs(nx-x)+.08,abs(ny-y)+.08,.08)
  return
 L=math.hypot(nx-x,ny-y);N=ceil(L/1.6)
 for i in range(N):
  a=i/N;b=(i+1)/N
  geo(glass,[(x+(nx-x)*t,y+(ny-y)*t,h)for t,h in [(a,.11),(b,.11),(b,1.08),(a,1.08)]],[(0,1,2,3)])
  pole(edge,(x+(nx-x)*a,y+(ny-y)*a,.09),(x+(nx-x)*a,y+(ny-y)*a,1.08),.018,6)
 pole(rail,(x,y,1.09),(nx,ny,1.09),.04)
 pole(metal,(x,y,.11),(nx,ny,.11),.056)
def stair(w,d,cover):
 # local stair along +Y
 y=-d/2;N=round((d-1)/.36);run=(d-1)/N;rise=min(.15,4.5/N)
 for i in range(N):
  z=-(i+1)*rise
  if distant:
   # Retain each tread and riser, omitting hidden faces and nosings.
   pts=[(x,yy,zz) for yy,zz in ((y+i*run,z+rise),(y+i*run,z),(y+(i+1)*run,z)) for x in (-w/2,w/2)]
   geo(step,pts,[(0,2,3,1),(2,3,5,4)])
   continue
  box(step,0,y+(i+.5)*run,z-.105,w,run,.21)
  box(nos,0,y+(i+1)*run-.036,z+.004,w,.068,.01)
 box(tile[2],0,d/2-.5,-N*rise-.15,w,1,.3)
 for s in (-1,1):
  x=s*w/2
  box(wall,x-s*.043,0,-N*rise/2,.085,d,N*rise)
  box(bed,x+s*.125,0,.065,.25,d,.13)
  glassguard(x+s*.11,y,x+s*.11,d/2)
  if distant:continue
  pole(rail,(x-s*.21,y,.9),(x-s*.21,d/2-1,.9-N*rise),.036)
  for i in range(0,N,4):
   z=.9-i*rise
   pole(metal,(x-s*.06,y+i*run,z),(x-s*.21,y+i*run,z),.023)
  for i in range(6,N,8):
   z=1.28-i*rise
   if z<-.13:
    box(metal,x-s*.09,y+i*run,z,.07,.63,.18)
    box(glow,x-s*.133,y+i*run,z,.025,.5,.089)
 glassguard(-w/2-.1,d/2+.1,w/2+.1,d/2+.1)
 box(tact,0,y-.29,.012,w,.49,.024)
 if cover:
  width=w+.85;depth=d+.55
  vault(width,depth,3.24,.64,ceil(depth/1.6))
  for s in (-1,1):
   for j in range(ceil(depth/4)+1):
    x=s*(width/2-.107);py=-depth/2+.13+(depth-.26)*j/ceil(depth/4)
    if distant:
     box(metal,x,py,1.65,.154,.154,3.26)
     continue
    pole(metal,(x,py,.025),(x,py,3.28),.077,12)
    pole(rail,(x,py,.01),(x,py,.19),.122,12)
    pole(rail,(x,py,3.04),(x,py,3.23),.103,12)
def vault(w,d,eave,rise,bays):
 m=24 if w>10 else 12;R=(w*w/4+rise*rise)/(2*rise)
 if distant:m//=2
 profile=[(-w/2+w*i/m,eave+rise-R+sqrt(R**2-(-w/2+w*i/m)**2))for i in range(m+1)]
 if distant:
  # One curved glazing sheet. Keep every rib at the same spacing.
  pts=[(x,y,z)for y in (-d/2,d/2) for x,z in profile]
  geo(glass,pts,[(j,j+1,j+2+m,j+1+m)for j in range(m)])
  for i in range(bays+1):
   y=-d/2+i*d/bays
   thick=(.135 if w>10 else .08)*(1.55 if i in (0,bays) else 1)
   pts=[(x,y+dy*thick/2,z+dz*thick) for x,z in profile for dy,dz in [(-1,-1),(-1,.42),(1,.42),(1,-1)]]
   geo(metal,pts,[(4*j+k,4*j+4+k,4*j+5+k,4*j+k+1)for j in range(m)for k in range(3)])
  for s in (-1,1):box(metal,s*w/2,0,eave-.04,.155,d+.14,.21)
  for i in range(3,m,3):
   x,z=profile[i];box(edge,x,0,z,.045,d,.024)
  return
 for i in range(bays+1):
  y=-d/2+i*d/bays
  if i<bays:
   pts=[(x,yy,z)for yy in (y,y+d/bays) for x,z in profile]
   geo(glass,pts,[(j,j+1,j+2+m,j+1+m)for j in range(m)])
  thick=(.135 if w>10 else .08)*(1.55 if i in (0,bays) else 1)
  pts=[(x,y+dy*thick/2,z+dz*thick) for x,z in profile for dy,dz in [(-1,-1),(1,-1),(1,.42),(-1,.42)]]
  geo(metal,pts,[(4*j+k,4*j+(k+1)%4,4*j+4+(k+1)%4,4*j+4+k) for j in range(m)for k in range(4)])
  if i%2==1:
   arch_strip(profile,y,thick)
  for s in (-1,1):
   box(rail,s*(w/2-.13),y,eave-.12,.2,.17,.13)
 for s in (-1,1):
  box(metal,s*w/2,0,eave-.04,.155,d+.14,.21)
  box(rail,s*w/2,0,eave+.069,.09,d+.1,.02)
  box(glow,s*(w/2-.03),0,eave-.152,.043,d-.21,.018)
 for i in (range(3,m,3) if w>10 else [3,6,9]):
  x,z=profile[i]
  box(edge if w>10 else metal,x,0,z,.045 if w>10 else .019,d,.024)
def arch_strip(profile,y,depth):
 # Recessed ribbon beneath the powder-coated rib, lit from either side.
 for side in (-1,1):
  pts=[(x,y+dy,z-depth-.008)for x,z in profile for dy in (-.032,.032)]
  faces=[(2*j,2*j+2,2*j+3,2*j+1)for j in range(len(profile)-1)]
  geo(glow,pts,faces if side==1 else [f[::-1]for f in faces])

def txt(x,y,z,size,string):
 if distant:return
 curve=bpy.data.curves.new('ULR','FONT');curve.body=string;curve.align_x='CENTER';curve.align_y='CENTER';curve.size=size;curve.resolution_u=2;curve.extrude=0;curve.materials.append(white)
 ob=bpy.data.objects.new('Wayfinding',curve);group.objects.link(ob)
 ob.location=(offset+origin[0]+x*cos(angle)-y*sin(angle),origin[1]+x*sin(angle)+y*cos(angle),z)
 ob.rotation_euler=(pi/2,0,angle)
def sign(x,y):
 box(teal,x,y,1.49,.91,.27,2.95)
 if distant:return
 box(rail,x,y,.16,.935,.285,.32);box(rail,x,y,2.98,.93,.295,.06)
 txt(x,y-.145,1.79,.325,'ULR')
 box(white,x,y-.144,2.29,.43,.018,.48);box(teal,x,y-.16,2.36,.355,.02,.22)
 for s in (-1,1):
  pole(teal,(x+s*.131,y-.16,2.13),(x+s*.131,y-.18,2.13),.04)
  pole(white,(x,y-.16,2.52),(x+s*.119,y-.16,2.71),.012)
 pole(white,(x-.18,y-.16,2.71),(x+.18,y-.16,2.71),.012)
def lamp(x,y):
 if distant:
  box(metal,x,y,1.9,.17,.17,3.8)
  box(glow,x,y,4.205,.17,.17,.81)
  return
 reserve_planting(x,y)
 pole(metal,(x,y,0),(x,y,3.8),.085,12)
 pole(glow,(x,y,3.8),(x,y,4.52),.084,12)
 pole(metal,(x,y,4.52),(x,y,4.61),.106,12)
 for s in (-1,1):pole(metal,(x+s*.082,y,3.8),(x+s*.082,y,4.56),.017,6)
def bench(x,y,w,d):
 if distant:
  box(wood,x,y,.32,w,d,.39)
  return
 for i in range(-2,3):
  box(wood,x+i*.118*(w<d),y+i*.118*(w>d),.47,w if w>d else .104,d if d>w else .104,.095)
 for s in (-1,1):
  box(metal,x+s*w*.345*(w>d),y+s*d*.345*(w<d),.22,.13 if w>d else .52,.13 if w<d else .52,.44)

# Only data for native vegetation. Coordinates include the raised planter.
green=defaultdict(list)
def reserve_planting(x,y):
 # Keep native shrubs out of lamp bases and tree trunks.
 key=group.name[:2]
 u,v=origin
 X,Y=u+x*cos(angle)-y*sin(angle),v+x*sin(angle)+y*cos(angle)
 green[key]=[p for p in green[key] if p[0]!='azalea_01' or math.hypot(X-p[1],Y-p[2])>.78]
def plant(model,x,y,z,scale):
 key=group.name[:2]
 u,v=origin
 green[key].append((model,u+x*cos(angle)-y*sin(angle),v+x*sin(angle)+y*cos(angle),z,scale))
def tree(x,y,h):
 if distant:return
 reserve_planting(x,y)
 plant("apple_01",x,y,.49,h/6.845)
def planter(x,y,w,d):
 box(bed,x,y,.24,w,d,.48);box(soil,x,y,.48,w-.25,d-.25,.033)
 if distant:return
 for s in (-1,1):
  if w>d:box(glow,x,y+s*d/2,.345,w-.16,.015,.029)
  else:box(glow,x+s*w/2,y,.345,.015,d-.16,.029)
 n=max(1,round(max(w,d)/1.44))
 for i in range(n):
  t=((i+.5)/n-.5)
  plant("azalea_01",x+(w*t if w>d else 0),y+(d*t if d>=w else 0),.49,.62)
# Dimensions in metres. All four stair geometry instances share one definition.
PLOT=48; SIDE=32; VOID_W=4; VOID_L=8
HALF=SIDE/2; EAVE=4.35; RISE=3.38; DOOR=5; RADIUS=12
MEZZ=-2.85
assert HALF-RADIUS-VOID_W/2==2
electric=material('Kiosk • touch display','1d798e',.25,emit=.5)
ivory=material('Kiosk • porcelain enamel','e4e6de',.32,.24)
apricot=material('Tickets • tangerine','ee772d',.29,.19)
ink=material('Kiosk • display bezel','101d29',.27)
brands=[material('Product '+str(i),v,.3,.08) for i,v in enumerate(['dc4247','68c4e6','f7bd4c','61ae76','9073aa','ff913d'])]
def seat(x,y,w=2.42):
 bench(x,y,w,.58)
 for h in (.69,.83,.97):box(wood,x,y+.31,h,w,.077,.122)
 for s in (-1,1):
  X=x+s*.345*w
  box(metal,X,y+.36,.71,.086,.073,.64)
  pole(rail,(X,y-.195,.475),(X,y-.195,.694),.028)
  pole(rail,(X,y-.195,.694),(X,y+.294,.694),.028)
def vending(x):
 box(metal,x,0,.068,1.35,.86,.136)
 box(teal,x,0,1.124,1.47,.924,2.01)
 box(rail,x,0,2.136,1.484,.939,.043)
 box(ink,x-.15,-.473,1.21,1.066,.051,1.33)
 box(white,x-.15,-.508,1.895,1.056,.032,.02)
 for j in range(5):
  z=.606+j*.252
  box(rail,x-.149,-.53,z,1.05,.133,.036)
  for k in range(6):
   u=x-.565+k*.167;mat=brands[(j*2+k//2)%6]
   if j>=2:
    pole(mat,(u,-.541,z+.019),(u,-.541,z+.193),.059)
    pole(ivory,(u,-.541,z+.193),(u,-.541,z+.21),.056)
    pole(white,(u,-.541,z+.074),(u,-.541,z+.096),.06)
   else:
    box(mat,u,-.545,z+.106,.13,.08,.17)
    box(white,u,-.587,z+.13,.086,.009,.025)
 for s in (-1,1):box(white,x-.15+s*.516,-.6,1.24,.014,.022,1.25)
 geo(glass,[(u,-.612,z)for u,z in [(x-.68,.58),(x+.38,.58),(x+.38,1.88),(x-.68,1.88)]],[(0,1,2,3)])
 txt(x-.14,-.47,2,.119,'SNACKS  +  DRINKS')
 box(ink,x+.548,-.48,1.43,.262,.074,.54)
 box(electric,x+.548,-.52,1.46,.209,.017,.398)
 for z in [1.54,1.45,1.36]:box(white,x+.548,-.535,z,.126,.024,.021)
 box(ink,x+.55,-.482,1.025,.18,.05,.17)
 box(glow,x+.55,-.513,1.04,.113,.016,.028)
 box(ink,x-.13,-.477,.353,.956,.071,.278)
 box(rail,x-.13,-.52,.244,.954,.083,.045)
 for j in range(5):box(metal,x+.56,-.471,.22+j*.047,.179,.03,.021)
def ticket(x):
 box(metal,x,0,.1,.88,.66,.2)
 box(ivory,x,0,1.01,.94,.691,1.685)
 box(apricot,x,0,1.916,.974,.744,.246)
 txt(x,-.379,1.917,.148,'TICKETS')
 box(ink,x,-.36,1.317,.81,.079,.86)
 box(electric,x,-.416,1.427,.667,.048,.436)
 txt(x,-.449,1.525,.092,'ULR')
 for j in [-1,1]:box(white,x+j*.136,-.446,1.342,.207,.02,.094)
 box(apricot,x+.249,-.434,1.054,.182,.075,.165)
 box(rail,x-.116,-.42,1.077,.36,.065,.044)
 box(ink,x,-.356,.65,.56,.05,.14);box(apricot,x,-.425,.586,.615,.169,.05)
 for s in [-1,1]:box(apricot,x+s*.456,-.35,1.033,.039,.022,1.57)
def mapboard(x):
 for s in [-1,1]:box(metal,x+s*1.18,0,1.18,.106,.192,2.36)
 box(teal,x,0,1.546,2.64,.15,1.884)
 box(ivory,x,-.087,1.424,2.51,.039,1.507)
 txt(x,-.086,2.327,.165,'ULR   /   NETWORK MAP')
 routes=[[(-1,-.38),(-.5,-.38),(.14,.26),(.97,.26)],[(-1,.35),(-.59,.35),(-.15,-.09),(.36,-.09),(.83,-.56)],[(-.36,-.57),(-.36,-.03),(.22,.55),(.81,.55)],[(.61,-.58),(.61,.33),(.92,.64)]]
 for i,points in enumerate(routes):
  def pt(point):return (x+point[0],-.124-.004*i,1.42+point[1])
  for a,b in zip(points,points[1:]):pole(brands[i],pt(a),pt(b),.022,8)
  for a in points:
   X,Y,Z=pt(a)
   pole(ink,(X,-.178,Z),(X,-.15,Z),.048,12)
   pole(white,(X,-.187,Z),(X,-.179,Z),.033,12)
def departures(x):
 for s in [-1,1]:box(metal,x+s*1.18,0,1.18,.106,.192,2.36)
 box(teal,x,0,1.546,2.64,.15,1.884)
 box(ink,x,-.087,1.424,2.51,.039,1.507)
 txt(x,-.086,2.327,.165,'ULR   /   DEPARTURES')
 for i,(destination,minutes) in enumerate([('Central','2'),('City Park','4'),('Airport','6'),('Harbour','7'),('Museum','9')]):
  z=1.99-.283*i
  box(brands[i],x-.995,-.124,z,.268,.024,.191)
  txt(x-.995,-.149,z,.142,str(i+1))
  txt(x-.21,-.135,z,.151,destination)
  txt(x+.813,-.135,z,.151,minutes+' min')
  box(metal,x,-.119,z-.137,2.34,.009,.012)
def garden(x,y):
 frame(x,y)
 pole(bed,(0,0,.01),(0,0,.56),2.28,96)
 pole(soil,(0,0,.56),(0,0,.57),2.11,96)

 plant('azalea_01',0,0,.57,.95)
 for j in range(7):
  a=j*2*pi/7
  plant('azalea_01',1.33*cos(a),1.33*sin(a),.57,.69)
 for i in range(5):
  a=2*pi*i/5+pi/12
  frame(x+2.8*sin(a),y-2.8*cos(a),a)
  seat(0,0,2.38)
def plaza():
 if distant:
  pole(bed,(0,0,.01),(0,0,.56),2.28,16)
  pole(soil,(0,0,.56),(0,0,.57),2.11,16)
  for i in range(5):
   a=2*pi*i/5+pi/12
   frame(2.8*sin(a),-2.8*cos(a),a)
   bench(0,0,2.38,.58)
  frame()
  return
 garden(0,0)
 # Ring of outward-facing amenities and seating, inward-facing gates.
 for j in range(4):
  a=j*pi/2
  frame(15.4*sin(a),-15.4*cos(a),a+pi)
  ticket(-9.2)
  frame(6.23*sin(a),-6.23*cos(a),a)
  if j%2==0:
   vending(-.84);vending(.84)
  else:
   mapboard(-1.48);departures(1.48)
  for s in (-1,1):
   frame(5.42*cos(a)+5.42*sin(a)+s*.4*cos(a),5.42*sin(a)-5.42*cos(a)+s*.4*sin(a),a+s*pi/2)
   seat(0,0,2.18)
 frame()
def hall():
 for i in range(4):
  frame(0,0,i*pi/2)
  b=HALF-DOOR
  for j in range(8):
   left=-b+j*b/4;right=left+b/4
   geo(glass,[(u,-HALF,z) for u,z in [(left,.08),(right,.08),(right,EAVE),(left,EAVE)]],[(0,1,2,3)])
   if j: box(metal,left,-HALF,EAVE/2,.12,.15,EAVE)
  box(metal,0,-HALF,.09,2*b,.16,.18)
  box(metal,0,-HALF,EAVE-.065,2*b,.18,.13)
  for s in (-1,1):
   box(metal,s*b,-HALF,EAVE/2,.24,.25,EAVE)
   box(glow,s*b,-HALF-.14,2.4,.062,.032,1.35)
  box(metal,HALF,-HALF,EAVE/2,.24,.24,EAVE)
 frame()
def hall_roof():
 for i in range(4):
  frame(0,0,i*pi/2)
  for s in (-1,1):
   x=s*(HALF-DOOR/2)
   box(teal,x,-HALF,3.8,DOOR,.22,.96)
   box(metal,x,-HALF,EAVE-.065,DOOR,.18,.13)
   txt(x,-HALF-.12,3.8,.72,'U L R')
 # Same circular profile, samples and seam intervals as the curved gable infill.
 frame(0,0,pi/2);vault(SIDE,SIDE,EAVE,RISE,16)
 R=(HALF**2+RISE**2)/(2*RISE)
 def height(x):return EAVE+RISE-R+sqrt(R**2-x*x)
 for s in (-1,1):
  segments=12 if distant else 24
  for j in range(segments):
   a=-HALF+SIDE*j/segments;b=-HALF+SIDE*(j+1)/segments
   geo(glass,[(a,s*HALF,EAVE),(b,s*HALF,EAVE),(b,s*HALF,height(b)),(a,s*HALF,height(a))],[(0,1,2,3)])
   if j and j%3==0:
    box(metal,a,s*HALF,(EAVE+height(a))/2,.09,.11,height(a)-EAVE)
 frame()
def build_compact(suffix):
 start('01   Compact   16 × 16 m'+suffix,-44)
 paving(16,16,[(-2,2,-5,5)])
 stair(4,10,True)
 route(0,-6.6175,.49,2.165);sign(-3.52,-6.24)
 for s in (-1,1):
  planter(s*6.28,.75,1.92,9.21)
 bench(-4.99,-1,.58,3.45);tree(-6.19,3.1,5.42);lamp(6.23,1.54)
 finish()
if __name__ == '__main__':build_compact('')
def build_surface(suffix):
 global holes
 start('02   Plaza   32 × 32 m'+suffix,-15)
 # Preserve tree heights and the Hall paving pattern across footprint edits.
 state=rng.getstate()
 paving(32,32,[(-5,5,-9,-5),(-5,5,4,8)])
 rng.setstate(state)
 for _ in range(32*32-2*18*4):rng.choice(tile)
 frame(0,-7,-pi/2);stair(4,10,True);frame(0,6,pi/2);stair(4,10,True);frame()
 route(-10.5,-11.23,.5,8.94);route(10.5,10.81,.5,10.10)
 route(-7.8925,-7,4.715,.48);route(7.8925,6,4.715,.48)
 for s in (-1,1):
  planter(s*14,1.2,2.35,24)
  for y in [-7,1,9]:
   bench(s*12.53,y,.58,3.16)
   tree(s*14,y+1.8,rand(4.5,6.3))
  for y in (-12,5):lamp(s*13.92,y)
  sign(s*12.15,-12.56)
 # Keep both straight pedestrian lanes at x=±10.5 clear at either end.
 for s in (1,-1):
  planter(0,s*13.95,16,2.35)
  bench(-2,s*12.41,4,.58);tree(-4,s*14,5.1);lamp(4,s*13.95)
 finish()
 start('03   Central Hall   48 × 48 m'+suffix,30)
 a=VOID_W/2;b=VOID_L/2;c=RADIUS-a;d=RADIUS+a
 holes=[(-b,b,-d,-c),(-b,b,c,d),(-d,-c,-b,b),(c,d,-b,b)]
 assert all(sorted((r-l,u-d))==[VOID_W,VOID_L] for l,r,d,u in holes)
 paving(PLOT,PLOT,holes)
 for j in range(4):
  frame(0,0,j*pi/2)
  stop=23.70 if j==0 else 23.86
  route(13.5,-(stop+11.755)/2,.49,stop-11.755)
  route(8.895,-12,8.72,.49)
  stop=23.70 if j==3 else 23.86
  route((stop+13.745)/2,-13.5,stop-13.745,.49)
  sign(10.9,-18.48)
  # Leave the passenger connection and approach from the street clear.
  inset=1.6 if j==0 else 0
  for s in (-1,1):
   planter(s*5.35,-21.68+inset,9.24,2.54)
   tree(s*7.7,-21.68+inset,5.1)
   bench(s*4.35,-20.08+inset,3.5,.58)
   lamp(s*1.6,-21.61+inset)
  planter(20.64,-20.64,4.62,4.62)
  tree(20.64,-20.64,6.45)
 frame();plaza();hall()
 finish()
 start('04   Central Hall   roof and gables'+suffix,30)
 hall_roof()
 finish()
 start('05   Street flights • descending clockwise'+suffix,30)
 for j in range(4):
  a=j*pi/2
  frame(RADIUS*sin(a),-RADIUS*cos(a),a+pi/2)
  stair(VOID_W,VOID_L,False)
 finish()
if __name__ == '__main__':
 build_surface('')
 start('06   Open intermediate concourse • -2.85 m',30)
 paving(32,32,holes+[(-5,-1,-4,4),(1,5,-4,4)],street=False)
 for j in range(4):
  frame(0,0,j*pi/2)
  # Full-height perimeter to the underside of the upper slab.
  box(wall,0,-15.93,1.2525,31.86,.14,2.505)
  box(teal,0,-15.849,1.8,31.72,.02,.15)
  route(-5.8925,-12,3.785,.43)
  route(-8,-9.5,.43,5.43)
  if j%2==0:
   route(-5.5,-7,4.57,.43)
  else:
   route(-.5,-7,14.57,.43)
 for s in [-1,1]:
  frame(s*3,0,0 if s<0 else pi)
  stair(4,8,False)
  route(0,-5.875,.43,2.68)
 frame()
 finish()
 for o in group.objects:o.location.z=MEZZ
# TF3 static mesh. Counts and offsets in the mesh descriptor are bytes.
# Constant UVs sample the centre of one 8 px palette stripe. This avoids
# sampling an unrelated atlas island and works with either V orientation.
def write(filename,text):
 (root/filename).write_text(text,encoding='utf8',newline='\n')

def dds(filename,colors,opacity=None,size=None):
 # Solid 4x4 BC1/3 blocks. Standard complete DDS mip chain.
 alpha=opacity is not None
 # Leave the solid atlas intact. Glass also needs a usable half-size mip.
 w,h=size or ((256,16) if len(colors)>1 else (64,64))
 levels=w.bit_length()
 pitch=w*h*(1 if alpha else .5)
 header=struct.pack('<4s7I11I2I4s5I5I',b'DDS ',124,0xa1007,h,w,int(pitch),0,levels,*([0]*11),32,4,b'DXT5' if alpha else b'DXT1',*([0]*5),0x401008,0,0,0,0)
 pixels=bytearray(header)
 for level in range(levels):
  cols=max(1,w//4)
  line=bytearray()
  for i in range(cols):
   samples=colors[i*len(colors)//cols:max(i*len(colors)//cols+1,(i+1)*len(colors)//cols)]
   r,g,b=[sum(ch)/len(samples) for ch in zip(*samples)]
   code=(round(r*31/255)<<11)|(round(g*63/255)<<5)|round(b*31/255)
   if alpha:line.extend(bytes([opacity,opacity])+bytes(6))
   line.extend(struct.pack('<HHI',code,code,0))
  pixels.extend(line*max(1,h//4))
  w=max(1,w//2);h=max(1,h//2)
 (root/filename).write_bytes(pixels)

solid=[m for m in palette if m!=glass]
assert len(solid)<=32
if __name__ == '__main__':
 for k,suffix in enumerate(('alb','mga')):
  colors=[palette[m][k]for m in solid]
  dds('entrance_solid_'+suffix+'.dds',colors+[colors[-1]]*(32-len(colors)))
  dds('entrance_glass_'+('albo' if k==0 else 'mga')+'.dds',[palette[glass][k]],66 if k==0 else None)

prefix='mrnickert_ultimate_metro::/'
def mtl(name,transparent):
 props=[]
 def sampler(param,key,file):
  props.append(param+'={fragmentSamplers={'+key+'={fileName="'+prefix+'entrance_'+name+'_'+file+'.dds",type="TWOD"}}}')
 if transparent:
  sampler('map_albedo_opacity','albedoOpacityTex','albo')
  props.append('two_sided={fragmentProperties={{twoSided=true,flipNormal=true}}}')
  props.append('alpha_test={fragmentProperties={{alphaThreshold=0.5,a2CThreshold=0,disableDepthAndNormalWrite=true}}}')
 else:
  sampler('map_albedo','albedoTex','alb')
 sampler('map_metal_gloss_ao','metalGlossAoTex','mga')
 props.append('light_receiver={fragmentProperties={{lightMask=2,isLegacyMaterial=false}}}')
 kind='PHYS_TRANSPARENT' if transparent else 'PHYSICAL'
 write('entrance_'+name+'.mtl','function data()\n return {order=0,type="'+kind+'",params={\n  '+',\n  '.join(props)+'\n }}\nend\n')
if __name__ == '__main__':
 mtl('solid',False)
 mtl('glass',True)
 # Native PHYSICAL_NRML_MAP_LIGHT uses a grayscale DXT5 light mask with
 # opaque alpha. Reuse the same atlas UVs and neutral BC5 normal as TF3.
 mask=[(round(255*sqrt(emission.get(m,0)/3.5)),)*3 for m in solid]
 dds('entrance_light_e.dds',mask+[(0,0,0)]*(32-len(mask)),255,(512,64))
 write('entrance_light.mtl','''function data()
 return {order=0,type="PHYSICAL_NRML_MAP_LIGHT",params={
  map_albedo={fragmentSamplers={albedoTex={fileName="@entrance_solid_alb.dds",type="TWOD"}}},
  map_metal_gloss_ao={fragmentSamplers={metalGlossAoTex={fileName="@entrance_solid_mga.dds",type="TWOD"}}},
  map_normal={fragmentSamplers={normalTex={fileName="::/placeholders/mat/tex/default_normal_map.dds",redGreen=true,type="TWOD"}}},
  map_id={fragmentSamplers={idTex={fileName="::/placeholders/mat/tex/default_map_id.dds",type="TWOD"}}},
  map_lgt={fragmentSamplers={lightMaskTex={fileName="@entrance_light_e.dds",type="TWOD"}}},
  texcoord_scale={fragmentProperties={{texCoordScale=1}}},
  window_light_color={fragmentProperties={{color1={2.2,1.58,.92},color2={3.5,2.52,1.52}}}},
  light_receiver={fragmentProperties={{lightMask=2,isLegacyMaterial=false}}}
 }}
end
'''.replace('@',prefix))

 groups=list(scene_objs.values())
 distant=True
 build_compact(' LOD1')
 build_surface(' LOD1')
 far_groups=list(scene_objs.values())[len(groups):]
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
identity='{1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}'
def vec(vals):return '{'+','.join('%.6f'%v for v in vals)+'}'
def mesh_data(stem,collections):
 emitters=set(emission)
 if stem=='ulr90_trough':emitters.discard(white) # White flower petals, not lettering
 lit=not stem.endswith('_lod1') and any(
  obj.data.materials[0] in emitters for collection in collections for obj in collection.objects)
 attrs={k:{} for k in ('position','normal','uv0')}
 if lit:attrs['tangent']={}
 indices=[{k:[] for k in attrs}for _ in range(3)]
 for collection in collections:
  for obj in collection.objects:
   ob=obj.evaluated_get(deps)
   mesh=ob.to_mesh()
   mat=mesh.materials[0].original
   uv=(.5,.5) if mat==glass else ((solid.index(mat)+.5)/32,.5)
   target=indices[2 if lit and mat in emitters else int(mat==glass)]
   coords=[tuple(round(c,6)for c in ob.matrix_world@v.co)for v in mesh.vertices]
   mesh.calc_loop_triangles()
   for tri in mesh.loop_triangles:
    p,q,r=[coords[i]for i in tri.vertices]
    normal=(Vector(q)-Vector(p)).cross(Vector(r)-Vector(p))
    if normal.length_squared<1e-16:continue
    normal.normalize()
    # Constant palette UVs have no derivative. Choose an orthogonal local
    # tangent for TF3's flat normal map, with positive bitangent handedness.
    tangent=tuple(round(c,6)for c in normal.orthogonal().normalized())+(1.,) if lit else None
    normal=tuple(round(c,6)for c in normal)
    for vertex in (p,q,r):
     for key,val in zip(attrs,(vertex,normal,uv,tangent)):
      stream=attrs[key]
      target[key].append(stream.setdefault(val,len(stream)))
   ob.to_mesh_clear()
 blob=bytearray()
 def block(key,record,components=''):
  info='%s={offset=%d,count=%d%s}'%(key,len(blob),len(record),components)
  blob.extend(record)
  return info
 descriptors=[]
 for k,stream in attrs.items():
  n=len(next(iter(stream)))
  descriptors.append(block(k,b''.join(struct.pack('<%df'%n,*v)for v in stream),',numComp='+str(n)))
 subs=[];materials=[]
 for sub,material in zip(indices,('solid','glass','light')):
  if not sub['position']:continue
  materials.append('"'+prefix+'entrance_'+material+'.mtl"')
  assert len({len(a)for a in sub.values()})==1 and len(sub['position'])%3==0
  fields=[block(k,struct.pack('<%dI'%len(v),*v))for k,v in sub.items()]
  subs.append('{indices={'+','.join(fields)+'}}')
 (root/(stem+'.msh.blob')).write_bytes(blob)
 write(stem+'.msh','function data()\n return {vertexAttr={'+','.join(descriptors)+'},\n subMeshes={\n  '+',\n  '.join(subs)+'\n }}\nend\n')
 axes=list(zip(*attrs['position']))
 lo=vec([min(a)for a in axes]);hi=vec([max(a)for a in axes])
 print(stem,len(attrs['position']),'points',len(blob),'bytes',lo,hi,[len(g['position'])//3 for g in indices],'triangles')
 return lo,hi,len(blob),','.join(materials)

def night(x,y,z,radius,strength,width=None):
 # Match TF3 airfield point lights and the native platform roof's cheap
 # downward area source. These illuminate neighbouring surfaces at night.
 kind='POINT'
 axes=[1,0,0,0,0,1,0,0,0,0,1,0]
 area=''
 if width:
  kind='CHEAP_CYLINDRICAL'
  axes=[1,0,0,0,0,0,-1,0,0,1,0,0]
  area='angleMax=50,width=%g,length=5,height=2,'%width
 return '''{mode="LIGHT",type="%s",meshId="",lightId="",mask=0,invertMask=true,
    %scolor={1,.762692,.46},strength=%g,radius=%g,fromTime=20,toTime=6,
    visibleFrom=-1,visibleTo=-1,transf=%s}'''%(kind,area,strength,radius,vec(axes+[x,y,z,1]))

def entrance_lights(name):
 if name=='compact':
  return [night(0,0,2.85,8,.95),night(0,-2.8,.65,5,.65),night(6.23,1.54,4.14,8,.7)]
 if name=='plaza':
  return [night(0,y,2.85,8,.95) for y in (-7,6)]+[
   night(-3,-7,.65,5,.65),night(3,6,.65,5,.65)]+[
   night(x,y,4.14,9,.65) for x,y in [(-13.92,-12),(13.92,-12),(-13.92,5),(13.92,5),(4,13.95),(4,-13.95)]]
 lights=[night(0,0,5.75,13,1.05)]
 for i in range(4):
  def rotated(x,y,z,r,power):
   for _ in range(i):x,y=-y,x
   return night(x,y,z,r,power)
  lights.extend([rotated(12,-2,2.4,8,.95),rotated(7,7,5.5,12,.85),
                 rotated(1.6,-21.61+(1.6 if i==0 else 0),4.14,10,.72),
                 rotated(14,14,3.55,9,.75)])
 for x in (-3,3):lights.append(night(x,0,-1.7,6,.62))
 return lights

def export(name,collections,openings,far=None,switch=1500):
 stem='entrance_'+name
 lo,hi,_,mtls=mesh_data(stem,collections)
 def lod(mesh,near,limit,materials):
  return '''{visibleFrom=%d,visibleTo=%d,node={name="RootNode",transf=id,children={{
   name="%s",
   mesh="%s%s.msh",materials={%s},transf=id
  }}}}'''%(near,limit,stem,prefix,mesh,materials)
 lods=[lod(stem,0,switch,mtls)]
 if far:
  _,_,size,far_mtls=mesh_data(stem+'_lod1',far)
  assert size<=220*1024,(name,size)
  lods.append(lod(stem+'_lod1',switch,1500,far_mtls))
 # Street station DISCARD masks use the child node name, X length, Y width.
 # Extend 5 cm under each edge of the tiled surface. No mask on lower floors.
 lights=entrance_lights(name)
 for x0,x1,y0,y1 in openings:
  lights.append('''{mode="DISCARD",type="PARALLEL",meshId="%s",lightId="",mask=1,invertMask=false,
    angleMax=360,backFaceLit=true,color={1,0,0},strength=10,radius=2,
    fromTime=0,toTime=24,visibleFrom=-1,visibleTo=-1,length=%.2f,width=%.2f,
    transf={1,0,0,0,0,1,0,0,0,0,1,0,%.2f,%.2f,0,1}}'''%(stem,x1-x0+.1,y1-y0+.1,(x0+x1)/2,(y0+y1)/2))
 write(stem+'.mdl','''function data()
 local id=%s
 return {version=2,metadata={lightSourceList={lights={
   %s
  }}},boundingInfo={bbMin=%s,bbMax=%s},
  collider={type="BOX",params={halfExtents={0,0,0}},transf=id},
  lods={%s}}
end
'''%(identity,',\n   '.join(lights),lo,hi,',\n  '.join(lods)))

if __name__ == '__main__':
 rows=['-- Native models, local metres relative to the centre of each entrance.','return {']
 for i,name in enumerate(('compact','plaza','hall')):
  if name=='compact':export(name,groups[:1],surface_openings[i],far_groups[:1],150)
  elif name=='plaza':export(name,groups[1:2],surface_openings[i],far_groups[1:2],180)
  else:export(name,groups[2:],surface_openings[i],far_groups[2:],230)
  rows.append(' '+name+'={')
  for model,x,y,z,scale in green['0'+str(i+1)]:
   rows.append('  {id="::/assets/vegetation/trees/%s/%s.mdl",x=%.4f,y=%.4f,z=%.4f,scale=%.4f},'%(model,model,x,y,z,scale))
  rows.append(' },')
 rows.append('}')
 write('entrance_green.lua','\n'.join(rows)+'\n')
