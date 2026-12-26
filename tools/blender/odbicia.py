"""Kule materialowe do textures/odbicia.webp: co widac w lakierze, szybie i chromie, gdy patrzy sie prosto z gory.
Polozenie piksela na kuli = kierunek normalnej, wiec shader od razu wie, co odbija dana blacha. python odbicia.py <katalog> <plik>"""
import sys, os, numpy as np, cv2
from wspolne import *
TMP, OUT = sys.argv[1], sys.argv[2]; PX = 256; ims = []
for k, (base, metal, rough, coat) in enumerate(((0, 0, .5, 1), (.012, 0, .03, 1), (.75, 1, .08, 0))):
    s = start(PX, PX, 2.0, 160); s.cycles.use_denoising = True; w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes['Background']
    N = nt.nodes.new; tc = N('ShaderNodeTexCoord'); sx = N('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Generated'], sx.inputs[0]); rp = N('ShaderNodeValToRGB'); e = rp.color_ramp.elements
    e[0].position = .0; e[0].color = (.05, .055, .05, 1); e[1].position = 1; e[1].color = (.16, .34, .80, 1)
    for p, c in ((.10, (.10, .105, .10, 1)), (.17, (.85, .90, .95, 1)), (.45, (.38, .58, .95, 1))): q = e.new(p); q.color = c      # domy na horyzoncie, jasna mgielka, blekit
    nt.links.new(sx.outputs[2], rp.inputs[0]); ns = N('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 2.6; ns.inputs['Detail'].default_value = 8; nt.links.new(tc.outputs['Generated'], ns.inputs['Vector'])
    mr = N('ShaderNodeMapRange'); mr.inputs[1].default_value = .50; mr.inputs[2].default_value = .64; nt.links.new(ns.outputs[0], mr.inputs[0]); up = N('ShaderNodeMath'); up.operation = 'MULTIPLY'; m2 = N('ShaderNodeMapRange'); m2.inputs[1].default_value = .14; m2.inputs[2].default_value = .3
    nt.links.new(sx.outputs[2], m2.inputs[0]); nt.links.new(mr.outputs[0], up.inputs[0]); nt.links.new(m2.outputs[0], up.inputs[1]); mx = N('ShaderNodeMix'); mx.data_type = 'RGBA'; nt.links.new(up.outputs[0], mx.inputs[0]); nt.links.new(rp.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = (1.5, 1.5, 1.5, 1)
    nt.links.new(mx.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = 1.0 if k == 2 else 3.2
    m = bpy.data.materials.new('m'); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = (base, base * 1.1, base * 1.25, 1); p.inputs['Metallic'].default_value = metal; p.inputs['Roughness'].default_value = rough
    p.inputs['Coat Weight'].default_value = coat; p.inputs['Coat Roughness'].default_value = .02; p.inputs['Specular IOR Level'].default_value = 0 if k == 0 else 1
    bpy.ops.mesh.primitive_uv_sphere_add(segments=256, ring_count=128, radius=1); o = bpy.context.object; o.data.materials.append(m); bpy.ops.object.shade_smooth()
    f = os.path.join(TMP, f'o{k}.png'); render(s, f); im = cv2.imread(f)[..., :3]
    yy, xx = np.mgrid[:PX, :PX]; d = np.hypot(xx - PX / 2 + .5, yy - PX / 2 + .5) / (PX / 2); t = np.minimum(1, .955 / np.maximum(d, 1e-6)); im = cv2.remap(im, ((xx - PX / 2 + .5) * t + PX / 2 - .5).astype('f4'), ((yy - PX / 2 + .5) * t + PX / 2 - .5).astype('f4'), cv2.INTER_LINEAR); ims.append(im)
cv2.imwrite(OUT, np.hstack(ims), [cv2.IMWRITE_WEBP_QUALITY, 96])
