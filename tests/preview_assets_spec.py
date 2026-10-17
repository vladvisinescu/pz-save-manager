"""Check exported idle loops for stable feet, finite transforms and closed seams."""
from pathlib import Path
import math
import re
import xml.etree.ElementTree as ET

media = Path('42/media')
for path in sorted((media/'anims_X/Bob').glob('SaveManagerRelaxedIdle*.x')):
    text = path.read_text()
    assert text.startswith('xof 0303txt 0032')
    assert text.count('{') == text.count('}')
    clip = re.search(r'^AnimationSet (\w+) {', text, re.M)
    assert clip and clip[1] == path.stem
    node = ET.parse(media/'AnimSets/player-avatar/idle'/f'{path.stem}.xml').getroot()
    assert node.findtext('m_AnimName') == path.stem
    assert node.findtext('m_Looped') == 'true'
    tracks = re.findall(r'Animation\s*{\s*{\s*(\w+)\s*}(.*?)\n }', text[clip.start():], re.S)
    assert len(tracks) > 40
    changing = set()
    duration = None
    for bone, body in tracks:
        for channel, count, keys in re.findall(r'AnimationKey \w+\s*{\s*(\d+);\s*(\d+);(.*?)\n  }', body, re.S):
            frames = re.findall(r'(\d+);\d+;([^;]+);;', keys)
            assert len(frames) == int(count)
            times = [int(t) for t, _ in frames]
            values = [tuple(map(float, v.split(','))) for _, v in frames]
            assert times[0] == 0 and all(a < b for a, b in zip(times, times[1:]))
            duration = times[-1] if duration is None else duration
            assert times[-1] == duration
            assert all(math.isfinite(v) for frame in values for v in frame)
            assert values[0] == values[-1], (bone, 'loop seam')
            if channel == '0':
                assert all(abs(sum(v*v for v in q)-1) < 1e-6 for q in values)
            if any(frame != values[0] for frame in values):
                changing.add(bone)
                assert channel == '0', 'No root movement or animated scaling'
            if any(part in bone for part in ('Pelvis','Thigh','Calf','Foot','Toe')) or bone in ('Dummy01','Bip01'):
                assert all(frame == values[0] for frame in values), (bone, 'feet/root must remain stable')
    assert changing == {'Bip01_Spine','Bip01_Spine1','Bip01_Neck','Bip01_Head'}
    assert 7 <= duration/4800 <= 10
print('Custom idle animation seams, skeleton tracks, stable feet and quaternion checks passed')
