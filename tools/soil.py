"""Bake Swarmbound's periodic mineral surface maps. Run with Python 3, NumPy,
Pillow and SciPy from any directory. No external source images required.

albedo    RGB sunless clay, granite, quartz and dried fibres
relief    RG encoded slopes, B microsurface roughness
weather   R microheight, G ambient occlusion, B sporadic moss colonization

Godot selects full or half resolution at level load. Keep mipmaps enabled on
all maps, sampling as linear data. Loam and stone share the same mineral bed.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[1] / "godot/art/soil"
OUT.mkdir(parents=True, exist_ok=True)
N = 2048
rng = np.random.default_rng(38200)
y, x = np.indices((N, N), dtype=np.float32) / N


def noise(frequency):
    lattice = rng.standard_normal((frequency, frequency), dtype=np.float32)
    return map_coordinates(lattice, [y * frequency, x * frequency], mode="grid-wrap", order=1)


def lowpass(data, sigma):
    return gaussian_filter(data, sigma, mode="wrap")


def maps(name, *channels):
    pixels = np.stack(channels, axis=2)
    if name != "albedo":
        pixels = np.round(pixels * 31) / 31.
    image = Image.fromarray(np.clip(pixels * 255 + .5, 0, 255).astype('uint8'))
    for size in [N, N // 2]:
        # RGB relief is data. Avoid YUV chroma subsampling on the normals.
        path = OUT / f"{name}{size}.webp"
        image.resize((size, size), Image.Resampling.LANCZOS).save(
            path, lossless=name != 'albedo', quality=89, method=4)


def crust(count):
    # Warped Voronoi edges, interrupted where the soil has retained moisture.
    seeds = rng.uniform(0, 1, (count, 2))
    short = N // 4
    samples = np.stack([x[::4, ::4], y[::4, ::4]], axis=2).reshape(-1, 2)
    dist = cKDTree(seeds, boxsize=1).query(samples, k=2)[0]
    field = ((dist[:, 1] - dist[:, 0]) * N).reshape(short, short).astype('f')
    warp = lambda: .0019 * noise(46) + .0008 * noise(120) + .00033 * noise(380)
    edges = map_coordinates(field, [(y + warp())*short, (x + warp())*short], order=3, mode="grid-wrap")
    return np.exp(-np.maximum(edges, 0) * .32) * np.clip(noise(8)*.8 + .3, 0, 1)


def inclusions(number, length, thin):
    # Domed chips and twig-like curved fibres, distributed in small groups.
    shape, tint = np.zeros_like(x), np.zeros_like(x)
    for i in range(number):
        if i % 5 == 0:
            cx, cy = rng.integers(0, N, 2)
        ox, oy = rng.normal(0, 40, 2).astype(int)
        radius = length * (.16 + rng.random()**2)
        width = rng.uniform(.042, .09) if thin else rng.uniform(.42, .91)
        angle = rng.uniform(0, np.pi * 2)
        c, s = np.cos(angle), np.sin(angle)
        span = int(radius + 2)
        dy, dx = np.mgrid[-span:span+1, -span:span+1]
        u = (c * dx - s * dy)/radius
        v = (s * dx + c * dy)/radius - rng.uniform(-.18, .18)*u*u
        d = np.clip(1. - np.abs(u)**2.6 - (v/width)**2 * (1.0+.55*u), 0, 1)
        index = ((cy + oy + dy) % N, (cx + ox + dx) % N)
        shape[index] = np.maximum(shape[index], np.sqrt(d) * (.6 + radius/length*.4))
        tint[index] += np.minimum(d*4., 1.) * rng.uniform(-.22, .32)
    return shape, tint


brownian = noise(13)*.49 + noise(32)*.31 + noise(72)*.24 + noise(200)*.16
moisture = noise(5)*.65 + noise(15)*.46 + brownian + .17*noise(260)
grit = rng.standard_normal((N, N), dtype=np.float32)
chaff = noise(320)*.49 + noise(800)*.43 + grit*.22
crumbs = np.clip(noise(113)*.74 + brownian*.5 + chaff*.38, -.4, .56)
cracks = crust(240)
pebble, mineral = inclusions(3600, 19., False)
twig, fibre = inclusions(670, 34., True)
height = .46 + brownian*.13 + chaff*.064 + crumbs*.19 - cracks*.38
height += pebble*.43 + twig*.23
occlusion = np.clip(.97 + (height-lowpass(height, 5))*.87 - cracks*.24, .42, 1.)
moss = moisture*.54 + chaff*.27 + crumbs*.35 + .5
rough = .83 + crumbs*.18 + chaff*.09 - pebble*.26 - cracks*.15
dy, dx = np.gradient(np.pad(lowpass(height, .84), 1, mode="wrap"))
maps("relief", .5-2.15*dx[1:-1,1:-1], .5-2.15*dy[1:-1,1:-1], rough)
maps("weather", height, occlusion, moss)
clay = .048*brownian + .046*crumbs + .045*chaff + .016*grit - cracks*.13
clay += mineral*.64 + fibre*.57 + twig*.087
maps("albedo", .698 + clay - pebble*.057, .454 + clay + twig*.034, .283 + clay + pebble*.082)
