"""Build the opt-in preview dance on the installed character rig.

Use the native idle's first pose and skeleton as the compatible bind reference;
all animated offsets below are authored here. Never alter the installed assets.
"""
from pathlib import Path
import math
import re
import sys

SOURCE = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / 'Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media/anims_X/Bob/Bob_Idle.x'
DEST = Path(__file__).resolve().parents[1] / '42/media/anims_X/Bob'
src = SOURCE.read_text()
start = re.search(r'^AnimationSet Bob_Idle\s*{', src, re.M).start()
prefix = '\n'.join(line.rstrip() for line in src[:start].splitlines()) + '\n'
# Keep the source rig, mesh skin weights, transforms and ticks-per-second.
assert re.search(r'AnimTicksPerSecond\s*{\s*4800;', prefix)
tracks = re.findall(r'Animation\s*{\s*{\s*(\w+)\s*}(.*?)\n }', src[start:], re.S)
assert len(tracks) > 40

def multiply(a, b):
    w,x,y,z = a
    W,X,Y,Z = b
    return (w*W-x*X-y*Y-z*Z, w*X+x*W+y*Z-z*Y,
            w*Y-x*Z+y*W+z*X, w*Z+x*Y-y*X+z*W)

def rotation(axis, degrees):
    half = math.radians(degrees) / 2
    q = [math.cos(half), 0., 0., 0.]
    q[axis+1] = math.sin(half)
    return q

def animate(bone, base, phase, variant):
    # Six-second, four-beat stationary groove. Fade in/out from native idle.
    t = phase / (2*math.pi)
    envelope = math.sin(math.pi*t)**2
    beat = math.sin(phase*4)
    bounce = math.sin(phase*8)
    arm_beat = math.sin(phase*4-0.3)
    # PZ's imported Bob rig parents BOTH thighs to Bip01_Spine, not Pelvis.
    # Keep that shared lower-spine ancestor fixed as well as pelvis/legs.
    # Start upper-body motion at Spine1, which has no leg descendants.
    offsets = {
        'Bip01_Spine1': [(0, 6*beat), (2, -4*beat), (1, 3*bounce)],
        'Bip01_Neck': [(2, 3*beat)],
        'Bip01_Head': [(1, -5*bounce), (0, -5*beat)],
        # Native Bob_EmoteClap02 relative to idle confirms that BOTH shoulders
        # and elbows flex forward around negative local Y. Mirroring Z bends
        # the forearms sideways/behind the back on this imported rig.
        'Bip01_L_UpperArm': [(1, -32-20*arm_beat)],
        'Bip01_R_UpperArm': [(1, -32+20*arm_beat)],
        'Bip01_L_Forearm': [(1, -55+18*arm_beat)],
        'Bip01_R_Forearm': [(1, -55-18*arm_beat)],
    }
    q = base
    for axis, degrees in offsets.get(bone, []):
        q = multiply(q, rotation(axis, degrees*envelope))
    length = math.sqrt(sum(v*v for v in q))
    return [v/length for v in q]

DEST.mkdir(parents=True, exist_ok=True)
for variant, seconds in enumerate((6,), 1):
    name = 'SaveManagerDancePrototype'
    end_tick = round(seconds*4800)
    output = [prefix, f'AnimationSet {name} {{\n']
    for bone, body in tracks:
        output.append(f' Animation {{\n  {{ {bone} }}\n')
        for channel, kind, width in [('R',0,4), ('S',1,3), ('T',2,3)]:
            match = re.search(r'AnimationKey '+channel+r'\s*{\s*\d+;\s*\d+;\s*0;\d+;([^;]+);;', body)
            assert match, (bone, channel)
            base = [float(v) for v in match[1].split(',')]
            moving = channel == 'R' and bone not in {'Dummy01', 'Bip01'}
            count = 121 if moving else 2
            output.append(f'  AnimationKey {channel} {{\n   {kind};\n   {count};\n')
            for i in range(count):
                progress = i/(count-1)
                # Force identical boundary poses to avoid a loop seam.
                phase = 0. if i == count-1 else progress*2*math.pi
                value = animate(bone, base, phase, variant) if channel == 'R' else base
                sep = ';;;' if i == count-1 else ';;,'
                output.append(f'   {round(progress*end_tick)};{width};'+','.join(f'{v:.8f}' for v in value)+sep+'\n')
            output.append('  }\n')
        output.append(' }\n')
    output.append('}\n')
    (DEST / (name+'.x')).write_text(''.join(output))
    print(name, seconds, 'seconds')
