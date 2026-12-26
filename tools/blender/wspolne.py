"""Wspolne funkcje skryptow wypiekajacych tekstury gry w Blenderze (Cycles, bez karty graficznej).
Potrzebne: pip install bpy numpy pillow opencv-python-headless scipy"""
import bpy, math, numpy as np
from mathutils import Vector

SUN = (-.5, .4, .78)            # jak NOON w scripts/sunmap.gd (Blender: x wschod, y polnoc, z gora)


def start(w, h, size, samples=64, transparent=False):
    """Pusta scena z kamera patrzaca prosto w dol; size = szerokosc kadru w jednostkach."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    cd = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cd); s.collection.objects.link(co); s.camera = co
    cd.type = 'ORTHO'; cd.ortho_scale = size; co.location = (0, 0, 20); cd.clip_end = 60
    s.render.engine = 'CYCLES'; c = s.cycles; c.device = 'CPU'; c.samples = samples; c.use_adaptive_sampling = True; c.adaptive_threshold = .03
    c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.max_bounces = 4; c.caustics_reflective = c.caustics_refractive = False
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = w, h, 100
    s.render.film_transparent = transparent; s.view_settings.view_transform = 'Standard'
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA' if transparent else 'RGB'
    return s


def light(s, sun=3.4, sky=.75, sky_col=(.62, .76, 1.0), angle=2.0):
    if sun:
        l = bpy.data.lights.new('s', 'SUN'); l.energy = sun; l.color = (1, .94, .84); l.angle = math.radians(angle)
        o = bpy.data.objects.new('s', l); o.rotation_euler = Vector(SUN).to_track_quat('Z', 'Y').to_euler(); s.collection.objects.link(o)
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (*sky_col, 1); b.inputs[1].default_value = sky


def mat(name, rough=.8, translucent=0., spec=.3):
    """Material z kolorem wierzcholkow (atrybut col, sRGB 0..1)."""
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; out = nt.nodes['Material Output']
    a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'col'; g = nt.nodes.new('ShaderNodeGamma'); g.inputs[1].default_value = 2.2
    nt.links.new(a.outputs[0], g.inputs[0]); nt.links.new(g.outputs[0], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough; p.inputs['Specular IOR Level'].default_value = spec
    if translucent:
        t = nt.nodes.new('ShaderNodeBsdfTranslucent'); nt.links.new(g.outputs[0], t.inputs[0]); x = nt.nodes.new('ShaderNodeMixShader'); x.inputs[0].default_value = translucent
        nt.links.new(p.outputs[0], x.inputs[1]); nt.links.new(t.outputs[0], x.inputs[2]); nt.links.new(x.outputs[0], out.inputs[0])
    return m


def mesh(s, name, co, fc, col, m, wrap=0., smooth=False):
    """Siatka z tablic numpy; col na wierzcholek. wrap > 0: 8 kopii dookola, zeby tekstura sie powtarzala bez szwow."""
    co = np.asarray(co, 'f4'); fc = np.asarray(fc, 'i4'); nf, k = fc.shape; me = bpy.data.meshes.new(name)
    me.vertices.add(len(co)); me.vertices.foreach_set('co', co.ravel()); me.loops.add(nf * k); me.loops.foreach_set('vertex_index', fc.ravel())
    me.polygons.add(nf); me.polygons.foreach_set('loop_start', np.arange(0, nf * k, k, dtype='i4')); me.update(calc_edges=True)
    if smooth: me.polygons.foreach_set('use_smooth', np.ones(nf, bool))
    c = np.ones((len(co), 4), 'f4'); c[:, :3] = np.clip(col, 0, 1); me.attributes.new('col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', c.ravel()); me.materials.append(m)
    os = []
    for dx in ((-1, 0, 1) if wrap else (0,)):
        for dy in ((-1, 0, 1) if wrap else (0,)):
            o = bpy.data.objects.new(name, me); o.location = (dx * wrap, dy * wrap, 0); s.collection.objects.link(o); os.append(o)
    return os


def quads(rng, c, nr, sz, asp=.6, along=None):
    """Listki: romby o srodkach c, normalnych nr i polowie dlugosci sz."""
    k = len(c); t = np.cross(nr, rng.normal(size=(k, 3))) if along is None else along
    t = t / (np.linalg.norm(t, axis=1, keepdims=True) + 1e-9); b = np.cross(nr, t); b /= np.linalg.norm(b, axis=1, keepdims=True) + 1e-9
    sz = np.broadcast_to(sz, k)[:, None]; t = t * sz; b = b * sz * asp
    return np.stack([c - t, c - b + t * .15, c + t, c + b + t * .15], 1).reshape(-1, 3), np.arange(k * 4).reshape(-1, 4)


def noise(n, beta, lo, hi, seed):
    """Szum okresowy o widmie 1/f^beta, srednia 0, odchylenie 1."""
    r = np.random.default_rng(seed); F = np.fft.rfft2(r.normal(size=(n, n))); fy = np.fft.fftfreq(n)[:, None] * n; fx = np.fft.rfftfreq(n)[None] * n
    f = np.hypot(fx, fy); F *= np.where((f >= lo) & (f <= hi), np.maximum(f, 1) ** -beta, 0); a = np.fft.irfft2(F, (n, n)); return (a - a.mean()) / a.std()


def render(s, path):
    s.render.filepath = path; bpy.ops.render.render(write_still=True)
