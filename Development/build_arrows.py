"""Generate original white/black arrow sprites with transparent padding."""
from pathlib import Path
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parent.parent/'Media'
N=4
def make(name,poly):
    im=Image.new("RGBA",(64*N,64*N),(0,0,0,0))
    d=ImageDraw.Draw(im)
    ps=[(int(x*N),int(y*N)) for x,y in poly]
    d.polygon(ps,fill=(255,255,255,255))
    d.line(ps+[ps[0]],fill=(16,20,26,255),width=3*N,joint="curve")
    im.resize((64,64),Image.Resampling.LANCZOS).save(ROOT/(name+".tga"))
make("ArrowSpear",[(32,7),(53,49),(32,39),(11,49)])
make("ArrowChevron",[(32,8),(55,32),(49,43),(32,26),(15,43),(9,32)])
make("ArrowKite",[(32,6),(51,36),(32,53),(13,36)])
im=Image.new("RGBA",(64*N,64*N),(0,0,0,0))
d=ImageDraw.Draw(im)
d.ellipse((16*N,16*N,48*N,48*N),fill=(16,20,26,255))
d.ellipse((19*N,19*N,45*N,45*N),fill=(255,255,255,255))
d.ellipse((25*N,25*N,39*N,39*N),fill=(16,20,26,255))
im.resize((64,64),Image.Resampling.LANCZOS).save(ROOT/"ArrowNear.tga")
