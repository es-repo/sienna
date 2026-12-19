"""Generate the visual passes from Sienna's canonical GLSL source."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
# Rows of 5-bit masks, from the baseline's opposite edge down.
alphabet = ' ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789%'+ '-+>'
glyphs = [
    [0]*6, [14,17,17,31,17,17],[30,17,30,17,17,30],[15,16,16,16,16,15],
    [30,17,17,17,17,30],[31,16,30,16,16,31],[31,16,30,16,16,16],
    [15,16,16,23,17,15],[17,17,31,17,17,17],[14,4,4,4,4,14],[7,2,2,2,18,12],
    [17,18,28,20,18,17],[16,16,16,16,16,31],[17,27,21,17,17,17],
    [17,25,21,19,17,17],[14,17,17,17,17,14],[30,17,17,30,16,16],
    [14,17,17,21,18,13],[30,17,30,20,18,17],[15,16,14,1,1,30],
    [31,4,4,4,4,4],[17,17,17,17,17,14],[17,17,17,17,10,4],
    [17,17,17,21,21,10],[17,10,4,4,10,17],[17,17,10,4,4,4],[31,2,4,8,16,31],
    [14,17,17,17,17,14],[4,12,4,4,4,14],[14,17,2,4,8,31],[30,1,6,1,17,14],
    [2,6,10,18,31,2],[31,16,30,1,17,14],[14,16,30,17,17,14],[31,1,2,4,8,8],
    [14,17,14,17,17,14],[14,17,17,15,1,14],[25,26,4,8,11,19],
    [0,0,31,0,0,0],[0,4,14,4,0,0],[8,4,2,2,4,8]]
assert len(alphabet)==len(glyphs)
masks=[sum(int(f'{row:05b}'[::-1],2)<<(5*i) for i,row in enumerate(g)) for g in glyphs]
font='const int FONT[%d]=int[]('%len(masks)+','.join(map(str,masks))+');\n'

def pack(m):
    text=m[1].ljust(15)
    values=[sum(alphabet.index(c)<<(6*j) for j,c in enumerate(text[i:i+5])) for i in (0,5,10)]
    return 'uvec3('+','.join(str(x)+'u' for x in values)+')'

def block(src,start,end):
    return src[src.index(start):src.index(end,src.index(start))]

core=(ROOT/'core.glsl').read_text()
shared=(block(core,'float sat(','float bell(')+block(core,'float hash(','float noise(')+
        block(core,'vec3 faceTarget(','void expression(')+block(core,'float glance(','// Steady-state'))
panel=re.sub(r'"([A-Z +>]+)"',pack,(HERE/'panel.glsl').read_text())
buf=shared+(HERE/'state.glsl').read_text()+font+panel
(HERE/'BufferA.glsl').write_text(buf)
src=(ROOT/'Sienna.glsl').read_text().replace('void mainImage(','void renderSienna(')
src=src.replace('iResolution.xy','renderSize.xy').replace('iResolution.y','renderSize.y')
scale=(HERE/'scale.glsl').read_text()
render=(HERE/'render.glsl').read_text().replace('// PORTRAIT',src)
(HERE/'BufferB.glsl').write_text(scale+render)
(HERE/'ImagePass.glsl').write_text(scale+(HERE/'image.glsl').read_text())
