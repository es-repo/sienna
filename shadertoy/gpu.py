"""Shared GPU optimizations for Shadertoy and the standalone WebGL viewer."""
from pathlib import Path

HERE = Path(__file__).resolve().parent


def block(src,start,end):
    return src[src.index(start):src.index(end,src.index(start))]


def edit(src, old, new):
    if src.count(old)!=1:
        raise ValueError(f'Expected one match for {old[:45]}')
    return src.replace(old,new)


def optimize(src, *, shading_modes=False):
    # Keep a single distance-field call site. CPU rendering continues to
    # use the portable implementation in the original shader modules.
    # The strongest negative cap inset is -1.94. The three ridge
    # amplitudes sum to 6.43. Preserve the full 28-unit smooth join.
    src=edit(src,block(src,'float hair(vec3 p){','    float flow=v.x+'),(HERE/'hair-bounds.glsl').read_text())
    src=edit(src,'hair(hairPoint(h))','hair(hairPoint(h),hit.x)')
    src=edit(src,block(src,'vec2 hitTest(vec3 origin)','// A softened occluder'),(HERE/'trace.glsl').read_text())
    src=edit(src,'contact(p,modelDir(N))','cavityAO')
    src=edit(src,'contact(p,modelDir(n))','cavityAO')
    src=edit(src,'viewDir(normalAtScale(p,4.65))','wideN')
    src=edit(src,'viewDir(normalAt(pt))','detailed')
    src=edit(src,'vec3 picture(vec2 screen){',(HERE/'bounds.glsl').read_text()+'vec3 picture(vec2 screen){')
    src=edit(src,'vec2 hit=hitTest(origin);','vec2 hit=vec2(0.);\n    if(candidates(origin))hit=hitTest(origin);')
    # Keep the original dot products and their precision while hashing
    # all four corners of the noise cell together.
    src=edit(src,block(src,'float noise(vec2 p)','float grain('),(HERE/'noise.glsl').read_text())
    # The player always uses a single sample or the 2x2 grid in render.glsl.
    src=edit(src,'for(int i=0;i<samples;i++)for(int j=0;j<samples;j++){',
             'for(int tap=0;tap<samples*samples;tap++){\n        int i=tap>>1,j=tap&1;')
    if shading_modes:
        # Clay and Sculpt apply contact shadows even to non-skin materials.
        src=edit(src,'if(material>3.)return','if(MODE==0&&material>3.)return')
    return src
