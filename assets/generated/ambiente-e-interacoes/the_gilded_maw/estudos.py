"""Build four independent, editable D03 environment studies in Blender."""
from pathlib import Path
from math import cos, pi, sin, tau
from random import Random
import sys
import bpy
from mathutils import Vector

SET = Path(__file__).resolve().parent
PALETTE = {
    "Stone": ("393329", "15120D", .10, .85),
    "Gold": ("C8AD55", "624721", .73, .48),
    "Bronze": ("90702B", "29201A", .60, .67),
    "Ivory": ("D6CBB4", "624721", .26, .70),
    "Slag": ("624721", "15120D", .38, .76),
    "Glint": ("E1CB83", "90702B", .78, .32),
}


def linear(hex_color):
    return tuple((float(int(hex_color[i:i+2], 16)) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)


def materials():
    result = {}
    for name, (base, dark, metal, rough) in PALETTE.items():
        mat = bpy.data.materials.new("D03 " + name)
        mat.diffuse_color = linear(base)
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        rgb = nodes.new("ShaderNodeValToRGB")
        rgb.color_ramp.elements[0].position = .22
        rgb.color_ramp.elements[0].color = linear(dark)
        rgb.color_ramp.elements[1].position = .76
        rgb.color_ramp.elements[1].color = linear(base)
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 1.7
        noise.inputs["Detail"].default_value = 5
        coords = nodes.new("ShaderNodeTexCoord")
        links.new(coords.outputs["Object"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], rgb.inputs[0])
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Distance"].default_value = .24
        bump.inputs["Strength"].default_value = .32
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
        links.new(rgb.outputs["Color"], shader.inputs["Base Color"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])
        shader.inputs["Metallic"].default_value = metal
        shader.inputs["Roughness"].default_value = rough
        result[name] = mat
    return result


def mesh(group, name, verts, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    group.objects.link(obj)
    if mat:
        data.materials.append(mat)
    return obj


def stone(group, name, loc, size, mat, skew=0.0, pitch=0.0, roll=0.0):
    x, y, z = (value * .5 for value in size)
    verts = [(-x,-y,-z), (x,-y,-z), (x,y,-z), (-x,y,-z),
             (-x+skew,-y,z), (x+skew,-y,z), (x+skew,y,z*.84), (-x+skew,y,z)]
    faces = [(3,2,1,0), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7), (4,5,6,7)]
    obj = mesh(group, name, verts, faces, mat)
    obj.location = loc
    obj.rotation_euler = (pitch, roll, 0)
    bevel = obj.modifiers.new("Fractured arris", "BEVEL")
    bevel.width = min(min(size) * .16, .24)
    bevel.segments = 2
    return obj


def tube(group, name, points, mat, radius=.3, sides=10):
    verts, faces = [], []
    for i, (x,y,z) in enumerate(points):
        t = Vector(points[min(i+1,len(points)-1)]) - Vector(points[max(i-1,0)])
        bit = t.normalized().cross(Vector((1,0,0)))
        if bit.length < .05:
            bit = t.normalized().cross(Vector((0,1,0)))
        bit.normalize()
        normal = t.normalized().cross(bit)
        for j in range(sides):
            angle = j*tau/sides
            verts.append(Vector((x,y,z)) + radius * (cos(angle)*bit+sin(angle)*normal))
        if i:
            for j in range(sides):
                k = (j+1)%sides
                faces.append(((i-1)*sides+j,(i-1)*sides+k,i*sides+k,i*sides+j))
    faces += [tuple(reversed(range(sides))), tuple(range(len(verts)-sides, len(verts)))]
    obj = mesh(group, name, verts, faces, mat)
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    return obj


def collection(scene, name):
    group = bpy.data.collections.new(scene.name + " | " + name)
    scene.collection.children.link(group)
    return group


def monoliths(group, m, rng, center, layers, height):
    x,y = center
    for j in range(layers):
        z = 1.4 + j*height
        width = max(2.0, 6.8 - j*.5)
        stone(group, "Displaced slab", (x+sin(j*1.81)*width*.41,y+rng.uniform(-1.4,1.4),z),
              (width, rng.uniform(3,6.1),height*rng.uniform(.64,1.1)),
              m["Gold"] if j%3 == 1 else m["Stone"], rng.uniform(-1.8,1.8),
              rng.uniform(-.23,.23), rng.uniform(-.38,.38))
    for j in range(4):
        stone(group,"Doubled buttress",(x+(j-1.5)*1.02,y+2.2,2.3+j*.8),
              (.35,3.0,5.8+j),m["Slag"],rng.uniform(-.7,.6),.10,.20)


def vault(group, m, y, scale):
    for side in (-1,1):
        for j in range(4):
            x = side * (3.6-j*.35)*scale
            stone(group,"Recessed portal",(x,y+j*.72,2.5*scale),(1.1*scale,.85,5.0*scale),
                  m["Stone"], side*.4,0,side*.15)
    stone(group,"Lintel displaced above jambs",(.5,y,5.45*scale),(8*scale,2,1.2*scale),m["Bronze"],1.6,0,-.12)


def teeth(group, m, y, scale):
    for top in (False,True):
        points=[]
        for j in range(33):
            t=(j-16)/16
            z=((7.4-1.85*t*t) if top else (.15+2.24*t*t))*scale
            points.append((t*7.8*scale,y-.65+abs(t)*2.2,z))
        arcs=(points,) if top else (points[:13],points[20:])
        for arc in arcs:
            tube(group,"Fossilized jaw rail",arc,m["Slag"],.45*scale)
        for j in range(11):
            t = (j-5)/5
            x = t*6.3*scale
            z = ((6.65 - 1.3*t*t) if top else (.50+1.26*t*t))*scale
            if not top and abs(t)<.45:
                continue
            tooth_y=y-1.45+abs(t)*2.2
            stone(group,"Mineral tooth",(x,tooth_y,z),(.84*scale,1.13*scale,(1.52+cos(j*3)*.42)*scale),
                  m["Gold"] if j%3!=1 else m["Ivory"],t*.42,.12*(j%3),t*.23)
            if top and abs(t)<.75:
                stone(group,"Black seal on mineral tooth",(x,tooth_y-.59*scale,z-.12*scale),
                      (.27*scale,.06*scale,.10*scale),m["Slag"],t*.03,0,t*.23)


def locks(group, m, center, radius):
    x,y,z = center
    for r, d in ((radius,.34),(radius*.74,.23),(radius*.49,.16)):
        points = [(x+r*cos(i*tau/64),y+.35*sin(i*tau/64),z+r*sin(i*tau/64)) for i in range(65)]
        tube(group,"Nested seal ring",points,m["Bronze"],d)
        for i in range(14):
            a = i*tau/14
            stone(group,"Seal tooth",(x+r*cos(a),y-.38,z+r*sin(a)),
                  (.26,.31,.58),m["Gold"],.06,0,pi/2-a)
    stone(group,"Seal center",(x,y+.05,z),(radius*.76,.72,radius*.51),m["Stone"],.3,0,-.16)
    for i in range(3):
        stone(group,"Unglyphic engraving sample",(x+(i-1)*.21,y-.38,z-.15),
              (.045,.04,.40-abs(i-1)*.09),m["Bronze"],.03,0,.24*i)


def flow(group, m, rng, center, variant):
    x,y = center
    verts, faces = [], []
    nx, ny = 34, 28
    for iy in range(ny):
        v = iy/(ny-1)
        for ix in range(nx):
            u = ix/(nx-1)-.5
            wave = (sin(v*15-u*5)*.32+cos(u*9+v*6)*.23)*(1+v*2)
            verts.append((x+u*(8+variant*1.2)+sin(v*8)*1.2,y+v*21,-.60+wave))
            if ix and iy:
                k = iy*nx+ix
                faces.append((k-nx-1,k-nx,k,k-1))
    obj=mesh(group,"Fused monetary bed",verts,faces,m["Bronze"])
    for poly in obj.data.polygons:
        poly.use_smooth=True
    for i in range(8):
        a=i*tau/8
        points=[]
        for j in range(25):
            t=j/24
            points.append((x+sin(a)*(1+t*3.7)+sin(t*6+a)*.5, y+10+cos(a)*(1+t*3.7),
                           .3+t*10+sin(t*pi)*2.7))
        tube(group,"Inverted fountain jet",points,m["Gold" if i%2 else "Glint"],.11+i*.019)
    # One point per coin. The modifier instances a shared disk, so its density
    # and scale can be changed without creating thousands of scene objects.
    points = []
    for i in range(1150):
        if i % 3:
            v,u = rng.random(),rng.uniform(-.5,.5)
            wave = (sin(v*15-u*5)*.32+cos(u*9+v*6)*.23)*(1+v*2)
            points.append((x+u*(8+variant*1.2)+sin(v*8)*1.2,y+v*21,-.55+wave+rng.uniform(0,.21)))
        else:
            a,t=rng.uniform(0,tau),rng.random()
            points.append((x+sin(a)*(1+t*3.7),y+10+cos(a)*(1+t*3.7),.4+t*10+sin(t*pi)*2.7))
    coins = mesh(group,"Coin instances",points,[],None)
    geo = bpy.data.node_groups.new("D03 | Coin field", "GeometryNodeTree")
    for name, io, kind in (("Geometry","INPUT","Geometry"),("Radius","INPUT","Float"),
                           ("Geometry","OUTPUT","Geometry")):
        socket = geo.interface.new_socket(name=name, in_out=io, socket_type="NodeSocket"+kind)
        if name=="Radius":
            socket.default_value=.115
            socket.min_value=.01
    n, l = geo.nodes, geo.links
    inp, out = n.new("NodeGroupInput"), n.new("NodeGroupOutput")
    cylinder = n.new("GeometryNodeMeshCylinder")
    cylinder.inputs["Vertices"].default_value=9
    cylinder.inputs["Depth"].default_value=.045
    mat = n.new("GeometryNodeSetMaterial")
    mat.inputs["Material"].default_value=m["Glint"]
    inst = n.new("GeometryNodeInstanceOnPoints")
    rot = n.new("FunctionNodeRandomValue")
    rot.data_type="FLOAT_VECTOR"
    vec_inputs=[s for s in rot.inputs if s.type=="VECTOR"]
    vec_inputs[0].default_value=(-1.45,-1.45,0)
    vec_inputs[1].default_value=(1.45,1.45,tau)
    l.new(inp.outputs["Radius"],cylinder.inputs["Radius"])
    l.new(cylinder.outputs["Mesh"],mat.inputs["Geometry"])
    l.new(mat.outputs["Geometry"],inst.inputs["Instance"])
    l.new(inp.outputs["Geometry"],inst.inputs["Points"])
    l.new(next(s for s in rot.outputs if s.type=="VECTOR"),inst.inputs["Rotation"])
    l.new(inst.outputs["Instances"],out.inputs["Geometry"])
    coins.modifiers.new("Instanced currency","NODES").node_group=geo
    stone(group,"Inverted catchment lid",(x,y+10,11.6),(9,7,.75),m["Stone"],2.1,.19,-.11)


def compress(group,m,rng,center):
    x,y=center
    for j in range(23):
        a=j*2.39996
        r=rng.random()*4.3
        z=max(.12,2.3-r*.40)*rng.uniform(.20,1)
        stone(group,"Compressed hoard",(x+cos(a)*r,y+sin(a)*r,z),
              (rng.uniform(.6,1.9),rng.uniform(.62,2),z+.4),m["Gold" if j%4==0 else "Slag"],
              rng.uniform(-.85,.85),rng.uniform(-.7,.7),rng.uniform(-.6,.6))


def flooded_horizon(group,m):
    verts,faces=[],[]
    columns,rows=65,48
    for row in range(rows):
        y=29+row*1.03
        for col in range(columns):
            x=(col-32)*1.45
            swell=cos(y*.58+x*.18)*.38+sin(y*.21-x*.31)*.16
            verts.append((x,y,-.30+swell))
            if row and col:
                k=row*columns+col
                faces.append((k-columns-1,k-columns,k,k-1))
    bed=mesh(group,"Flooded horizon",verts,faces,m["Bronze"])
    for face in bed.data.polygons:
        face.use_smooth=True
    for i in range(6):
        crest=[]
        for j in range(33):
            t=j/32
            crest.append(((t-.5)*(22+i*4)+sin(i*2.4)*6,35+i*5.7+cos(t*4+i)*2.4,
                          .12+sin(pi*t)**1.6*(.64+i*.12)))
        tube(group,"Petrified wave crest",crest,m["Gold"],.16+i*.013)
    stone(group,"Partially submerged mint",(-1.6,44,2.8),(4.5,6.2,7.9),
          m["Stone"],1.25,-.35,.48)
    stone(group,"Drowned mint cornice",(-.45,43.5,6.24),(7.7,5.3,.8),
          m["Slag"],1.3,-.36,.48)


def transmutation(group,m,x,y,stage):
    stone(group,"Midas door specimen",(x,y,1.35),(1.65,.6,2.72),m["Stone"],.12)
    stone(group,"Working pivot",(x-.73,y-.38,1.4),(.16,.24,2.38),m["Bronze"],.03)
    if stage:
        tube(group,"Gold vein",[(x-.64+i*.09,y-.34,1.2+i*.13+sin(i*1.73)*.14)
                              for i in range(13)],m["Gold"],.036)
    if stage >= 2:
        for i in range(stage * 5):
            offset=i*.11
            stone(group,"Cubic mineral overgrowth",(x-.72+sin(i*2.4)*offset*.43,y-.42,1.46+cos(i*2.4)*offset),
                  (.24+offset*.21,.27+offset*.24,.22+offset*.26),m["Gold"],.08,.26*i,.41*i)


def camera(group,name,loc,at,lens):
    data=bpy.data.cameras.new(name)
    data.lens=lens
    data.clip_end=180
    obj=bpy.data.objects.new(name,data)
    group.objects.link(obj)
    obj.location=loc
    obj.rotation_euler=(Vector(at)-obj.location).to_track_quat("-Z","Y").to_euler()
    return obj


def light(group,name,loc,at,power,color,size):
    data=bpy.data.lights.new(name,"AREA")
    data.energy, data.color, data.size = power,color,size
    obj=bpy.data.objects.new(name,data)
    group.objects.link(obj)
    obj.location=loc
    obj.rotation_euler=(Vector(at)-obj.location).to_track_quat("-Z","Y").to_euler()


def atmosphere(stage, scene):
    scene.world = bpy.data.worlds.new(scene.name + " / atmosphere")
    scene.world.use_nodes=True
    nodes, links = scene.world.node_tree.nodes, scene.world.node_tree.links
    bg=next(n for n in nodes if n.type=="BACKGROUND")
    coord=nodes.new("ShaderNodeTexCoord")
    axes=nodes.new("ShaderNodeSeparateXYZ")
    absolute=nodes.new("ShaderNodeMath")
    absolute.operation="ABSOLUTE"
    horizon=nodes.new("ShaderNodeValToRGB")
    horizon.color_ramp.elements[0].color=(.48,.35,.21,1)
    horizon.color_ramp.elements[1].color=(.024,.019,.014,1)
    horizon.color_ramp.elements[1].position=.49
    links.new(coord.outputs["Normal"],axes.inputs[0])
    links.new(axes.outputs["Z"],absolute.inputs[0])
    links.new(absolute.outputs[0],horizon.inputs["Fac"])
    links.new(horizon.outputs["Color"],bg.inputs["Color"])
    bg.inputs["Strength"].default_value=.56
    light(stage,"High slit",(-8,12,17),(0,8,0),4400,(1,.81,.52),8)
    light(stage,"Back through the vault",(5,30,12),(0,5,3),6500,(1,.72,.36),10)
    light(stage,"Low bounced light",(2,-5,6),(0,16,4),1750,(.76,.80,1),8)


def build(index, m):
    scene=bpy.data.scenes.new((
        "A - Impossible Brutalism","B - The Monetary Flood",
        "C - The Architecture of Possession","D - The Gilded Maw")[index])
    base=collection(scene,"Ground and horizons")
    groups=collection(scene,"Procedural assemblies")
    stage=collection(scene,"Cameras and lights")
    rng=Random(17103+index)
    scene["study_seed"]=17103+index
    scene["status"]="Experimental environment, no approved layout or gameplay."
    stone(base,"Black mineral shelf",(0,26,-1.80 if index==1 else -1.26),(96,99,1.4),m["Stone"],5)
    for i in range(13):
        x=(-1 if i%2 else 1)*rng.uniform(10,26)
        h=rng.uniform(4,24)
        stone(base,"Distant fossil skyline",(x,28+rng.uniform(0,36),h*.32),(rng.uniform(2,7),4,h),
              m["Stone"],rng.uniform(-6,6),.08,rng.uniform(-.46,.46))
    for i in range(8):
        stone(base,"Walkable ribbon",(sin(i*.23)*.82,2.7+i*2.75,-.04),(4.5,2.76,.36),m["Slag"],0,0,0)
    if index in (0,3):
        stacks=[(-8,12,7),(6.8,21,7),(-3.7,31,5)] if index==0 else [(-10,12,7),(10.2,24,7),(-12.7,34,5)]
        for x,y,layers in stacks:
            monoliths(groups,m,rng,(x,y),layers,1.95)
        stone(groups,"Detached transom",(-1,17,13.5),(16,3,2.2),m["Stone"],3.2,0,-.27)
        stone(groups,"Suspended ingot",((-4 if index==3 else 1),14,10.5),(8.7,2.8,1.05),m["Gold"],2.2,.28,.31)
    if index in (1,3):
        flow(groups,m,rng,((-6.5 if index==1 else 7),7),index)
        flow(groups,m,rng,((8.5 if index==1 else -8.1),14),index)
        compress(groups,m,rng,(-9,25))
        if index == 1:
            flooded_horizon(groups,m)
            for side in (-1,1):
                stone(groups,"Riven canal bank",(side*11.4,17,-.18),(1.2,27,1.25),
                      m["Stone"],side*.4,0,side*.10)
                monoliths(groups,m,rng,(side*13.5,25.5),4,1.5)
    if index in (2,3):
        depth=18 if index==2 else 25
        vault(groups,m,depth,1.27)
        teeth(groups,m,depth,1.15)
        locks(groups,m,(-5.5,depth+2,7.7),3.9)
        locks(groups,m,(5.7,depth+3,4.7),2.55)
        if index==2:
            specimens=collection(scene,"Midas specimens - independent states")
            for state in range(3):
                transmutation(specimens,m,-6+state*2.10,29,state)
            camera(stage,"Midas",(-3.90,23.4,2.1),(-3.90,29,1.5),26)
        for side in (-1,1):
            pts=[(side*(3+i*.36),depth-1+i*.43,4+i*.3+sin(i*.25)**2) for i in range(17)]
            tube(groups,"Suspended mineral linkage",pts,m["Bronze"],.15)
    atmosphere(stage,scene)
    # Stand at eye level. Keep the foreground apron open for flat character sprites.
    scene.camera=camera(stage,"POV",(-.70,-5.4 if index!=3 else -1.0,1.38),(0,20,4.3),29)
    camera(stage,"Overall",(19,-11,15),(0,20,4),28)
    camera(stage,"Detail",((-4 if index!=1 else -7),6,3.3),((-3 if index!=1 else -8),18,5.7),37)
    top=camera(stage,"Top",(0,17,56),(0,17,0),34)
    top.data.type="ORTHO"
    top.data.ortho_scale=53
    scene.render.engine="CYCLES"
    scene.cycles.samples=10
    scene.cycles.use_denoising=True
    scene.render.resolution_x=880
    scene.render.resolution_y=495
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    return scene


def capture(scenes):
    dest=SET/"capturas"
    dest.mkdir(exist_ok=True)
    for scene in scenes:
        original=scene.camera
        views=["POV","Overall","Detail","Top"]
        if scene.name.startswith("C "):
            views.append("Midas")
        for view in views:
            scene.camera=next(obj for obj in scene.objects if obj.type=="CAMERA" and obj.name.split(".")[0]==view)
            scene.render.filepath=str(dest/f"{scene.name[0]}_{view.lower()}.png")
            bpy.ops.render.render(write_still=True,scene=scene.name)
        scene.camera=original


def technical(scenes):
    dest=SET/"capturas"
    dest.mkdir(exist_ok=True)
    coordinates=("Overall","Top")
    for scene in scenes:
        original=scene.camera
        scene.render.engine="BLENDER_WORKBENCH"
        shading=scene.display.shading
        shading.light="STUDIO"
        shading.color_type="SINGLE"
        shading.single_color=(.61,.59,.56)
        shading.show_shadows=True
        shading.show_cavity=True
        for view in coordinates:
            scene.camera=next(obj for obj in scene.objects if obj.type=="CAMERA" and obj.name.split(".")[0]==view)
            scene.render.filepath=str(dest/f"{scene.name[0]}_clay_{view.lower()}.png")
            bpy.ops.render.render(write_still=True,scene=scene.name)
        scene.render.engine="CYCLES"
        scene.camera=original


def diagnostics(scenes):
    dest=SET/"capturas"
    mat=bpy.data.materials.new("D03 / Wire review only")
    mat.use_nodes=True
    n,l=mat.node_tree.nodes,mat.node_tree.links
    wire=n.new("ShaderNodeWireframe")
    wire.use_pixel_size=True
    wire.inputs["Size"].default_value=.65
    grade=n.new("ShaderNodeValToRGB")
    grade.color_ramp.elements[0].color=(.017,.014,.012,1)
    grade.color_ramp.elements[1].color=(.74,.51,.26,1)
    glow=n.new("ShaderNodeEmission")
    output=next(node for node in n if node.type=="OUTPUT_MATERIAL")
    l.new(wire.outputs["Fac"],grade.inputs["Fac"])
    l.new(grade.outputs["Color"],glow.inputs["Color"])
    l.new(glow.outputs[0],output.inputs["Surface"])
    for scene in scenes:
        previous=scene.camera
        scene.camera=next(obj for obj in scene.objects if obj.type=="CAMERA" and obj.name.split(".")[0]=="Overall")
        scene.view_layers[0].material_override=mat
        scene.render.resolution_percentage=60
        scene.cycles.samples=4
        scene.render.filepath=str(dest/f"{scene.name[0]}_wire.png")
        bpy.ops.render.render(write_still=True,scene=scene.name)
        scene.view_layers[0].material_override=None
        scene.camera=previous
    flood=next(scene for scene in scenes if scene.name.startswith("B "))
    original=flood.camera
    flood.camera=next(obj for obj in flood.objects if obj.type=="CAMERA" and obj.name.split(".")[0]=="Detail")
    parameters=[]
    for obj in flood.objects:
        for modifier in obj.modifiers:
            if modifier.type=="NODES":
                group=modifier.node_group
                cylinder=next(n for n in group.nodes if n.bl_idname=="GeometryNodeMeshCylinder")
                target=cylinder.inputs["Radius"]
                link=target.links[0]
                source=link.from_socket
                group.links.remove(link)
                parameters.append((group,source,target))
    for title,radius in (("small",.055),("large",.230)):
        for _, _, target in parameters:
            target.default_value=radius
        flood.render.filepath=str(dest/f"B_radius_{title}.png")
        bpy.ops.render.render(write_still=True,scene=flood.name)
    for group,source,target in parameters:
        group.links.new(source,target)
    flood.camera=original


def main():
    m=materials()
    scenes=[build(i,m) for i in range(4)]
    bpy.context.window.scene=scenes[3]
    for scene in tuple(bpy.data.scenes):
        if scene not in scenes and scene.name=="Scene" and {o.name for o in scene.objects} <= {"Cube","Camera","Light"}:
            bpy.data.scenes.remove(scene)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                area.spaces.active.region_3d.view_perspective="CAMERA"
    bpy.ops.wm.save_as_mainfile(filepath=str(SET/"The_Gilded_Maw_Estudos.blend"),copy=True)
    print("D03:", [(s.name,len(s.objects)) for s in scenes])
    if "--capture" in sys.argv:
        capture(scenes)
    if "--technical" in sys.argv:
        technical(scenes)
    if "--refresh-arena" in sys.argv:
        capture(scenes[2:])
        technical(scenes[2:])
    if "--refresh-flood" in sys.argv:
        capture(scenes[1:2])
        technical(scenes[1:2])
    if "--diagnostics" in sys.argv:
        diagnostics(scenes)


if __name__=="__main__":
    main()
