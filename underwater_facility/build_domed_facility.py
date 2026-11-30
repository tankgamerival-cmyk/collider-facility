import os, math
import numpy as np
import trimesh
from trimesh.transformations import rotation_matrix

OUT=os.path.dirname(__file__)
parts=[]
COL={'titanium':[75,102,118,255],'edge':[139,173,186,255],'dark':[24,43,56,255],'glass':[23,125,164,220],'gold':[245,163,55,255],'white':[203,224,229,255],'teal':[47,195,190,255],'red':[227,83,67,255],'floor':[47,64,72,255],'black':[12,23,31,255]}
def add(m,name,mat):
    if m is None:return
    m.visual.face_colors=COL[mat]
    parts.append((name,m))
def box(name, center, extents, mat):
    m=trimesh.creation.box(extents=extents);m.apply_translation(center);add(m,name,mat)
def ell(name,c,r,mat,sub=2):
    m=trimesh.creation.icosphere(subdivisions=sub,radius=1);m.apply_scale(r);m.apply_translation(c);add(m,name,mat)
def cyl(name,a,b,r,mat,sections=20,r2=None):
    a=np.array(a,float);b=np.array(b,float);v=b-a
    m=trimesh.creation.cone(r1=r,r2=(r if r2 is None else r2),height=np.linalg.norm(v),sections=sections) if r2 is not None else trimesh.creation.cylinder(radius=r,height=np.linalg.norm(v),sections=sections)
    m.apply_transform(trimesh.geometry.align_vectors([0,0,1],v));m.apply_translation((a+b)/2);add(m,name,mat)
def torus(name,c,major,minor,mat,normal=(0,0,1),seg=48):
    # torus through parametric watertight ring
    u=np.linspace(0,2*np.pi,seg,endpoint=False);v=np.linspace(0,2*np.pi,10,endpoint=False)
    verts=[]
    for x in u:
      for y in v: verts.append([(major+minor*np.cos(y))*np.cos(x),(major+minor*np.cos(y))*np.sin(x),minor*np.sin(y)])
    faces=[]
    for i in range(seg):
      for j in range(10):
        a=i*10+j;b=((i+1)%seg)*10+j;cc=((i+1)%seg)*10+(j+1)%10;d=i*10+(j+1)%10;faces += [[a,b,cc],[a,cc,d]]
    m=trimesh.Trimesh(vertices=verts,faces=faces,process=False)
    m.apply_transform(trimesh.geometry.align_vectors([0,0,1],normal));m.apply_translation(c);add(m,name,mat)
def dome(name,x,y,z0,R,mat='titanium',cut=False):
    # finely tessellated smooth pressure dome, polar axis vertical
    nphi=48; nt=18; verts=[]; faces=[]
    for j in range(nt+1):
      th=(math.pi/2)*j/nt
      for i in range(nphi):
        ph=2*math.pi*i/nphi; verts.append([x+R*math.sin(th)*math.cos(ph),y+R*math.sin(th)*math.sin(ph),z0+R*math.cos(th)])
    for j in range(nt):
      for i in range(nphi):
        a=j*nphi+i;b=j*nphi+(i+1)%nphi;c=(j+1)*nphi+(i+1)%nphi;d=(j+1)*nphi+i;faces += [[a,d,c],[a,c,b]]
    m=trimesh.Trimesh(vertices=verts,faces=faces,process=False);add(m,name+' smooth pressure shell',mat)
    # structural meridian ribs and latitude hoops
    for i in range(16):
      ph=2*math.pi*i/16
      pts=[]
      for j in range(25):
        th=(math.pi/2)*j/24
        pts.append([x+(R+0.65)*math.sin(th)*math.cos(ph),y+(R+0.65)*math.sin(th)*math.sin(ph),z0+(R+0.65)*math.cos(th)])
      for a,b in zip(pts,pts[1:]): cyl(name+' radial pressure rib',a,b,0.72,'edge',8)
    for frac in [.22,.48,.73,.94]:
      rr=R*math.sin(math.asin(frac)); zz=z0+R*math.sqrt(1-frac*frac)
      torus(name+' dome latitude ring',(x,y,zz),rr,.55,'edge')
def module(label,x,y,floorz,R,domecut=False):
    z=floorz
    cyl(label+' habitable deck',(x,y,z-2),(x,y,z+1),R*.96,'floor',48)
    torus(label+' deck armored rim',(x,y,z+1),R*.96,1.7,'edge')
    cyl(label+' pressure hull wall',(x,y,z+1),(x,y,z+17),R,'titanium',48)
    for zz in (z+3,z+10,z+16.5):torus(label+' wall reinforcing hoop',(x,y,zz),R,1.2,'edge')
    dome(label,x,y,z+17,R)
    # evenly spaced recessed luminous portholes around circumference
    for i in range(16):
      a=2*math.pi*i/16; p=np.array([x,y,z+8])+np.array([math.cos(a),math.sin(a),0])*(R+.4)
      norm=[math.cos(a),math.sin(a),0]
      cyl(label+' porthole outer bezel',p-np.array(norm)*.3,p+np.array(norm)*.45,3.15,'dark',24)
      cyl(label+' thick blue glass',p+np.array(norm)*.46,p+np.array(norm)*.7,2.55,'glass',24)
    # perimeter landing lights
    for i in range(24):
      a=i*math.tau/24;ell(label+' deck beacon',(x+(R-3)*math.cos(a),y+(R-3)*math.sin(a),z+2),(.8,.8,.45),'teal',1)

def console(label,x,y,z,angle=0):
    box(label+' console plinth',(x,y,z+3),(12,5,5),'dark')
    box(label+' illuminated display',(x,y,z+6),(10,.28,2.5),'teal')
    for dx in [-4,-1.3,1.3,4]:ell(label+' control knob',(x+dx,y-2.6,z+5),(.38,.38,.38),'gold',1)
# Main pressure modules
module('AURELIA CENTRAL COMMAND',0,0,0,44)
module('PELAGIC ENGINEERING WORKSHOP',-117,0,0,39)
module('ABYSSAL CREW HABITAT',0,-119,0,39)
module('TIDAL SUBMERSIBLE HANGAR',119,0,0,48)
# reactor module raised to service deck
module('FISSION REACTOR DOME',0,119,34,40)
# tunnel links: heavy cylindrical pressure corridors, alternating bulkhead collars
for lab,a,b in [('Command to Workshop',(-42,0,14),(-78,0,14)),('Command to Habitat',(0,-42,14),(0,-80,14)),('Command to Hangar',(42,0,14),(77,0,14)),('Command to Reactor',(0,42,14),(0,79,24))]:
    cyl(lab+' glazed pressure corridor',a,b,8,'dark',32)
    cyl(lab+' illuminated corridor core',np.array(a)+[0,0,1],np.array(b)+[0,0,1],5.6,'glass',32)
    for t in [.08,.92]:
      p=np.array(a)*(1-t)+np.array(b)*t;torus(lab+' locking collar',p,8.6,1.4,'edge',normal=(np.array(b)-np.array(a))/np.linalg.norm(np.array(b)-np.array(a)))
# Elevated reactor gantry: four massive diagonal legs, lift shaft and cable guide
for sx in [-1,1]:
 for sy in [-1,1]:
    cyl('Reactor tower splayed support',(sx*49,119+sy*49,0),(sx*33,119+sy*33,34),2.3,'edge',16)
# braces + platform
cyl('Elevator reinforced shaft',(0,78,0),(0,78,42),5.3,'dark',32)
for z in [1,10,20,30,38]:torus('Elevator shaft ring',(0,78,z),5.5,.8,'edge')
box('Reactor access lift car',(0,78,20),(7,7,8),'teal')
for z in [0,34]:
  cyl('Reactor landing apron',(0,119,z),(0,119,z+2),53,'dark',48)
  torus('Reactor landing perimeter',(0,119,z+2),52,1.2,'gold')
# luminous ring around reactor vessel
cyl('Reactor containment vessel',(0,119,37),(0,119,61),14,'dark',40)
for z in [39,45,52,59]:torus('Containment magnetic coil',(0,119,z),16,2,'teal')
for i in range  (12):
 a=i*math.tau/12
 cyl('Reactor coolant riser',(16*math.cos(a),119+16*math.sin(a),39),(16*math.cos(a),119+16*math.sin(a),59),1.1,'gold',12)
ell('Contained reactor plasma',(0,119,49),(10,10,11),'teal',3)
for i in range(8):
 a=i*math.tau/8;console('Reactor console',24*math.cos(a),119+24*math.sin(a),37)
# interiors: command table, control consoles, workshop tooling, habitat pods
cyl('Command holographic map table',(0,0,2),(0,0,5),9,'teal',32)
for i in range(12):
 a=i*math.tau/12;console('Command station',25*math.cos(a),25*math.sin(a),1)
# Workshop workbenches and aligned equipment racks
for i in range(5):
 x=-133+i*8
 box('Workshop fabrication bench',(x,0,5),(6,25,6),'dark')
 box('Workshop bench glow strip',(x,-2,8.2),(4,.5,.35),'gold')
for side in [-1,1]:
 for j in range(4):box('Workshop tool cabinet',(-117+side*28,-17+j*10,7),(5,7,12),'edge')
# Living quarters: ring of sleeping pods + central commons
for i in range(10):
 a=i*math.tau/10
 px=25*math.cos(a);py=-119+25*math.sin(a)
 box('Crew sleeping pod',(px,py,6),(11,5,5),'dark')
 box('Crew pod privacy glass',(px,py,9),(9,4.2,.5),'glass')
for i in range(8):
 a=i*math.tau/8;ell('Habitat lounge chair',(12*math.cos(a),-119+12*math.sin(a),3),(2.4,2.4,2),'teal',1)
# Hangar mouth clearly cut through front side (view from -Y); frame, visible shuttle
box('Hangar mouth dark interior',(119,-46,15),(39,3,25),'black')
for x in [99,139]:cyl('Hangar portal pillar',(x,-49,2),(x,-49,31),2.4,'edge',16)
cyl('Hangar portal lintel',(99,-49,31),(139,-49,31),2.4,'gold',16)
# compact detailed submarine facing outward; aerodynamic tapered pressure capsule along Y
ell('Deep diving sub main pressure hull',(119,-67,13),(11,18,6),'white',3)
ell('Sub cockpit glass',(119,-76,17),(7,6,4.2),'glass',3)
for x in [111,127]:
 ell('Sub stabilizer fin',(x,-64,10),(1.8,10,4),'gold',2)
for y in [-76,-69,-62,-55]:torus('Sub hull rib',(119,y,13),6.1,.42,'edge',normal=(0,1,0),seg=32)
for x in [115,123]:
 cyl('Sub thruster nozzle',(x,-51,13),(x,-47,13),2,'dark',20)
 ell('Sub thruster glow',(x,-50.5,13),(1.3,1.3,1.3),'teal',1)
# external umbilical cranes, antenna masts, tether drums
for x,y in [(-117,32),(119,35),(0,-35),(0,153)]:
 cyl('Service mast',(x,y,16),(x,y,34),.8,'edge',12)
 ell('Mast beacon',(x,y,35),(1.5,1.5,1.5),'gold',2)
# Seafloor foundation and restrained terrain
cyl('Central seafloor foundation',(0,0,-9),(0,0,-5),61,'dark',64)
torus('Foundation perimeter',(0,0,-5),60,2.2,'edge')
# Bolted foundation pads under spokes
for x,y in [(-117,0),(0,-119),(119,0),(0,119)]:
 cyl('Module anchoring footing',(x,y,-8),(x,y,-3),25,'dark',40)
 torus('Footing collar',(x,y,-3),24,1.2,'gold')
# Slightly open the spacing to give the connected complex a truly monumental footprint (~440 studs).
for _, m in parts:
    m.apply_scale([1.35, 1.35, 1.0])
# export as independently named meshes
scene=trimesh.Scene()
for name,m in parts:
    baked=m.copy()
    rgba=np.array(m.visual.face_colors[0],dtype=np.uint8)
    mat=trimesh.visual.material.PBRMaterial(baseColorFactor=rgba,metallicFactor=.58,roughnessFactor=.34,alphaMode='BLEND' if rgba[3]<255 else 'OPAQUE',doubleSided=True)
    baked.visual=trimesh.visual.TextureVisuals(material=mat)
    scene.add_geometry(baked,geom_name=name,node_name=name)
# Convert the Z-up model to glTF's Y-up convention before export.
scene.apply_transform(rotation_matrix(-math.pi/2,[1,0,0]))
glb=os.path.join(OUT,'DomedDeepSeaFacility.glb')
scene.export(glb)
print('EXPORTED',glb,'meshes',len(parts),'bytes',os.path.getsize(glb),'bounds',scene.bounds.tolist())
# Render with pyrender actual geometry (exterior + shell-cutaway view)
try:
 import pyrender
 from PIL import Image
 def render(filename,cut=False):
  sc=pyrender.Scene(bg_color=[.008,.035,.065,1],ambient_light=[.14,.18,.22])
  for name,m in parts:
   if cut and any(q in name for q in ['smooth pressure shell','radial pressure rib','dome latitude ring']): continue
   # central command shell removed only for cutaway, all other domes also removed if keyword currently global
   try:
    rgba=np.array(m.visual.face_colors[0],dtype=float)/255.0
    pmat=pyrender.MetallicRoughnessMaterial(baseColorFactor=rgba, metallicFactor=.58, roughnessFactor=.34, alphaMode='BLEND' if rgba[3]<.99 else 'OPAQUE')
    pm=pyrender.Mesh.from_trimesh(m, material=pmat, smooth=False)
   except: continue
   sc.add(pm)
  cam=pyrender.PerspectiveCamera(yfov=math.pi/4)
  pose=np.eye(4); pose[:3,3]=[440,-600,470]; target=np.array([0,5,26]); forward=target-pose[:3,3]; forward/=np.linalg.norm(forward); right=np.cross(forward,[0,0,1]);right/=np.linalg.norm(right);up=np.cross(right,forward);pose[:3,:3]=np.column_stack((right,up,-forward));sc.add(cam,pose=pose)
  for loc,intensity in [([400,-300,600],3.5),([-350,250,350],2.4),([0,0,600],1.6)]:
   l=pyrender.DirectionalLight(color=np.ones(3),intensity=intensity);lp=np.eye(4);lp[:3,3]=loc;lp[:3,:3]=pose[:3,:3];sc.add(l,pose=lp)
  r=pyrender.OffscreenRenderer(1500,1000); color,depth=r.render(sc);r.delete();Image.fromarray(color).save(os.path.join(OUT,filename))
 render('DomedDeepSeaFacility_actual.png',False)
 print('RENDERED exterior')
except Exception as e:
 print('PYRENDER_FAIL',repr(e))
