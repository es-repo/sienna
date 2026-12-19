"""Build Sienna, or render a PNG offline using the same shader through Clang."""
import argparse
import base64
import re
import shutil
import subprocess
import tempfile
import sys
from pathlib import Path

from shadertoy.gpu import optimize

ROOT = Path(__file__).resolve().parent
PARTS = ['core', 'anatomy', 'studio', 'eyes', 'hair', 'surface', 'lens']


def source():
    return '\n'.join((ROOT / (name + '.glsl')).read_text() for name in PARTS)


def clang(src):
    # Clang's vector extension has GLSL swizzles but defaults to double precision.
    src = re.sub(r'(?<![\w.])(\d+\.\d*|\.\d+)(?![\w.])', r'\1f', src)
    src = re.sub(r'\b(?:inout|out) (\w+) (\w+)', r'\1 &\2', src)
    return re.sub(r'\bin (vec\d|float) ', r'\1 ', src)


def linker():
    if shutil.which('wasm-ld'):
        return ['wasm-ld']
    sysroot = subprocess.check_output(['rustc', '--print', 'sysroot'], text=True).strip()
    return [next(Path(sysroot).glob('lib/rustlib/*/bin/rust-lld')), '-flavor', 'wasm']


def package(temp, compile_cmd):
    (temp / 'sound.inc').write_text(clang((ROOT / 'SiennaSound.glsl').read_text()))
    subprocess.run(compile_cmd + ['--target=wasm32', '-c', '-fno-exceptions', '-fno-rtti',
                   '-DSIENNA_VIEWER', '-DMODE=materialMode', '-DAA=1', '-o', temp / 'cpu.o'], check=True)
    subprocess.run(linker() + ['--no-entry', '--allow-undefined', '--strip-all',
                   '--export=pixels', '--export=render', '--export=soundSamples',
                   '--export=faceValues', '--export=sampleExpression',
                   '--export=soundLength', '--export=renderSound', temp / 'cpu.o',
                   '-o', temp / 'portrait.wasm'], check=True)
    binary = base64.b64encode((temp / 'portrait.wasm').read_bytes()).decode('ascii')
    shader = source()
    (ROOT / 'Sienna.glsl').write_text(shader)
    html = (ROOT / 'viewer.html').read_text()
    (ROOT / 'index.html').write_text(html.replace('/*GLSL*/', optimize(shader, shading_modes=True)).replace('/*WASM*/', binary))
    subprocess.run([sys.executable, ROOT / 'shadertoy' / 'build.py'], check=True)


def preview(temp, compile_cmd, args):
    defines = ['-D' + key for key in args.define]
    subprocess.run(compile_cmd + defines + ['-o', temp / 'draw'], check=True)
    w, h = args.size
    with subprocess.Popen([temp / 'draw', str(w), str(h)], stdout=subprocess.PIPE) as proc:
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
                        '-s', f'{w}x{h}', '-i', '-', '-frames:v', '1', args.render],
                       stdin=proc.stdout, check=True)
        if proc.wait():
            raise RuntimeError('Renderer failed')


def motion(temp, compile_cmd, output):
    """Demonstrate two independently controllable expressions with idle motion."""
    exe = temp / 'motion'
    subprocess.run(compile_cmd + ['-DSIENNA_VIEWER', '-DMODE=materialMode', '-DAA=1',
                                  '-o', exe], check=True)
    w, h, fps = 648, 864, 24
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
           '-s', f'{w}x{h}', '-framerate', str(fps), '-i', '-', '-vf', 'scale=540:720:flags=lanczos',
           '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', output]
    with subprocess.Popen(cmd, stdin=subprocess.PIPE) as video:
        for frame in range(8 * fps):
            t = frame / fps
            u = max(0., min(1., (t - .65) / 2.8, (8. - t) / 2.4))
            smile = u * u * (3. - 2. * u)
            # Raise the brows in anticipation, then let them settle into the smile.
            v = max(0., min(1., (t - .2) / 1.27, (3.38 - t) / 1.59))
            brows = .92 * v * v * (3. - 2. * v)
            video.stdin.write(subprocess.check_output([exe, str(w), str(h), '-.39', '.032',
                                                       '1.13', '0', '0', str(smile), str(t), str(brows)]))
        video.stdin.close()
        if video.wait():
            raise RuntimeError('Video encoding failed')


def gallery(temp, compile_cmd):
    """Render the inspection sheets using the interactive camera."""
    exe = temp / 'gallery'
    subprocess.run(compile_cmd + ['-DSIENNA_VIEWER', '-DMODE=materialMode', '-DAA=2',
                                  '-o', exe], check=True)
    shots = [
        ('Gaze.png', 324, 396, 1.63, 0, [0.] * 5),
        ('Mouth.png', 312, 416, 1.41, 0, [0.] * 5),
        ('Brows.png', 344, 450, 1.33, 0, [0.] * 5),
        ('Torso.png', 464, 500, .80, 0, [0., .58, 1.570796, 2.60]),
        ('Expressions.png', 340, 450, 1.23, 0, [-.289] * 5),
        ('Angles.png', 428, 564, 1.17, 0, [-1.570796, -.72, 0, .72, 1.570796]),
        ('Clay.png', 460, 584, 1.19, 1, [-1.570796, 0, .493, 1.570796]),
        ('Sculpt.png', 408, 524, 1.225, 3, [-1.570796, 0, 1.570796, 2.35, 3.141593]),
    ]
    for name, w, h, zoom, material, angles in shots:
        expressions = [0., .25, .5, .75, 1.] if name == 'Expressions.png' else [1.] * len(angles)
        brows = [0.] * len(angles)
        if name == 'Brows.png':
            brows = [-1., -.5, 0., .5, 1.]
            expressions = [.24] * len(angles)
        controls = [[] for _ in angles]
        if name == 'Gaze.png':
            expressions = [.24] * len(angles)
            controls = [['-1'] + ['0'] * 8 + [str(x), str(y)]
                        for x, y in [(-1, 0), (0, -1), (0, 0), (0, 1), (1, 0)]]
        if name == 'Mouth.png':
            expressions = [0., 0., 1., 1., 1.]
            controls = [[str(m)] for m in [0., .9, 0., .55, 1.]]
        frames = [subprocess.check_output([exe, str(w), str(h), str(angle), '0',
                                           str(zoom), str(material), '0', str(smile), '0', str(lift), *extra])
                  for angle, smile, lift, extra in zip(angles, expressions, brows, controls)]
        stride = 3 * w
        rows = (frame[i:i+stride] for i in range(0, stride * h, stride) for frame in frames)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
                        '-s', f'{w * len(angles)}x{h}', '-i', '-', '-frames:v', '1', ROOT / name],
                       input=b''.join(rows), check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group()
    target.add_argument('--motion', help='Render a short MP4 demonstration')
    target.add_argument('--render', help='Write a PNG instead of building the HTML and GLSL')
    target.add_argument('--gallery', action='store_true', help='Rebuild the portrait, clay and sculpt sheets')
    parser.add_argument('--size', type=int, nargs=2, default=(600, 900))
    parser.add_argument('-D', dest='define', action='append', default=[])
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(folder)
        (tmp / 'portrait.inc').write_text(clang(source()))
        command = ['clang++', '-std=c++17', '-O3', '-ffast-math', '-I', tmp, ROOT / 'runtime.cpp']
        if options.gallery:
            gallery(tmp, command)
        elif options.motion:
            motion(tmp, command, options.motion)
        elif options.render:
            preview(tmp, command, options)
        else:
            package(tmp, command)
