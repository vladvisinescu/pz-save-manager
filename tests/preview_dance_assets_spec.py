"""Verify the experimental clip returns to idle and never translates the root."""
from pathlib import Path
import math
import re
import xml.etree.ElementTree as ET
p = Path('42/media/anims_X/Bob/SaveManagerDancePrototype.x')
s = p.read_text()
assert s.startswith('xof 0303txt 0032') and s.count('{') == s.count('}')
start = s.index('AnimationSet SaveManagerDancePrototype')
tracks = re.findall(r'Animation\s*{\s*{\s*(\w+)\s*}(.*?)\n }', s[start:], re.S)
assert len(tracks) > 40
moving = set()
for bone, body in tracks:
    for channel, count, keys in re.findall(r'AnimationKey \w+\s*{\s*(\d+);\s*(\d+);(.*?)\n  }', body, re.S):
        frames = re.findall(r'(\d+);\d+;([^;]+);;', keys)
        assert len(frames) == int(count)
        values = [tuple(map(float, v.split(','))) for _, v in frames]
        assert frames[0][0] == '0' and int(frames[-1][0]) == 6*4800
        assert values[0] == values[-1], (bone, 'must return to idle')
        assert all(math.isfinite(v) for key in values for v in key)
        if channel == '0':
            assert all(abs(sum(v*v for v in q)-1) < 1e-6 for q in values)
            if 'UpperArm' in bone or 'Forearm' in bone:
                # Relative to standing idle, both arms must bend forward on
                # local Y, with no sideways elbow hinge or backward sweep.
                w,x,y,z = values[0]
                for W,X,Y,Z in values:
                    delta = (w*W+x*X+y*Y+z*Z, w*X-x*W-y*Z+z*Y,
                             w*Y+x*Z-y*W-z*X, w*Z-x*Y+y*X-z*W)
                    assert abs(delta[1]) < 1e-6 and abs(delta[3]) < 1e-6, bone
                    angle = math.degrees(2*math.atan2(delta[2],delta[0]))
                    assert -75 <= angle <= 1e-5, (bone, 'backward/overextended bend', angle)
        if any(v != values[0] for v in values):
            moving.add(bone)
            assert channel == '0' and bone not in ('Dummy01', 'Bip01')
        if bone in ('Dummy01', 'Bip01', 'Bip01_Pelvis', 'Bip01_Spine') or any(
            part in bone for part in ('Thigh', 'Calf', 'Foot', 'Toe')
        ):
            assert all(v == values[0] for v in values), (bone, 'feet and their ancestors must stay anchored')
assert {'Bip01_Spine1', 'Bip01_L_UpperArm', 'Bip01_R_UpperArm'} <= moving
# Verify actual ancestry: Bob's thighs descend from Spine, so testing only
# the named leg bones misses a moving parent that swings both feet in space.
parents, stack = {}, []
for line in s[:start].splitlines():
    match = re.match(r'\s*Frame\s+(\w+)\s*{', line)
    name = match[1] if match else None
    if name:
        parents[name] = next((p for p in reversed(stack) if p), None)
    for char in line:
        if char == '{': stack.append(name)
        elif char == '}' and stack: stack.pop()
assert parents['Bip01_L_Thigh'] == parents['Bip01_R_Thigh'] == 'Bip01_Spine'
for foot in ('Bip01_L_Foot', 'Bip01_R_Foot'):
    bone = foot
    while bone:
        assert bone not in moving, (foot, 'moving ancestor', bone)
        bone = parents[bone]
node = ET.parse('42/media/AnimSets/player-avatar/ext/SaveManagerDancePrototype.xml').getroot()
assert node.findtext('m_AnimName') == p.stem
assert node.findtext('m_Looped') == 'false'
assert float(node.findtext('m_SpeedScale')) == 1.06
assert node.findtext('m_Conditions/m_Name') == 'Ext'
assert node.findtext('m_Conditions/m_Value') == '77'
print('Dance skeleton, duration, idle endpoints, finite rotations and anchored pelvis/leg chains passed')
