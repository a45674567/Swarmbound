"""Synthesize the botany atlas. Run python tools/tissue.py with numpy and Pillow.
RGB stores pigment variation, relief and roughness respectively.
"""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[1] / "godot" / "art"
rng = np.random.default_rng(713)
y,x = np.mgrid[0:1024,0:1024]/1024
v = (y-.5)*2


def grain(rows, cols):
    source = Image.fromarray(rng.normal(size=(rows,cols)).astype('float32'))
    return np.asarray(source.resize((1024,1024),Image.Resampling.BICUBIC))


def ridge(d, width):
    return np.exp(-(d/width)**2)


def pack(light, height, rough):
    return np.dstack(np.broadcast_arrays(light,height,rough))


# Opposing leaflets have staggered branching, tapering toward the rim.
d = abs(v)
a = d+.022*grain(10,11)
rib = ridge(v,.035-.018*x)
margin = ridge(d-.968,.036)
veins = np.zeros_like(x)
for start in np.arange(.08,.91,.097):
    offset = start+.026*np.sign(v)*np.sin(67*start)
    mid = offset+.17*a+.068*(a-.48)**2
    vein = ridge(x-mid, .009-.005*d)
    for i in [.25,.44,.67]:
        branch = mid+(a-i)*.23
        vein += (a>i)*ridge(x-branch,.004)*(1-d)*.48
    veins += vein
relief = .37*rib+.21*veins*(1-d*.88)+.08*margin
speckle = .02*grain(47,59)+.008*grain(297,332)
leaf = pack(.46+relief+speckle+.056*grain(9,9),.44+relief+speckle,.68-.51*relief+speckle)
blade = pack(.49+.18*rib+.021*grain(87,8)+.069*grain(31,2)+.05*margin,
             .49+.29*rib+.05*grain(38,4),.60-.2*rib+speckle)
stripe = np.sin((v+.08*x+.035*np.sin(x*5+v*7))*37)
silk = pack(.5+.048*stripe+.035*grain(116,4),.5+.15*stripe+.03*grain(164,9),.59+.07*stripe)
noise = grain(12,13)*.044+grain(173,113)*.025+grain(429,408)*.016
pores = pack(.49+noise,.45+noise,.61+1.1*noise)
tiles = np.vstack((np.hstack((leaf,blade)),np.hstack((silk,pores))))
atlas = Image.fromarray((np.clip(tiles,0,1)*255).astype('uint8'))
atlas.save(ART/"tissue.webp",quality=91)
atlas.resize((1024,1024),Image.Resampling.LANCZOS).save(ART/"tissue_small.webp",quality=91)
