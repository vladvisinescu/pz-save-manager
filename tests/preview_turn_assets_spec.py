"""Check the pivot/neutral-bridge contract that prevents a doubled root turn."""
from pathlib import Path
import xml.etree.ElementTree as ET

folder = Path('42/media/AnimSets/player-avatar/walk')
for side, value in [('Right', '1'), ('Left', '2')]:
    node = ET.parse(folder / f'SaveManagerTurn{side}.xml').getroot()
    assert node.findtext('m_AnimName') == f'Bob_IdleTurn90{side[0]}'
    assert node.findtext('m_Looped') == 'false'
    assert node.findtext('m_EarlyTransitionOut') == 'false'
    assert float(node.findtext('m_BlendOutTime')) == 0
    assert node.findtext('m_useDeferedRotation') == 'false'
    assert node.findtext('m_useDeferredMovement') == 'false'
    assert node.findtext('m_SyncTrackingEnabled') == 'false'
    assert node.findtext('m_TrackTimeToVariable') == 'SaveManagerTurnProgress'
    assert node.findtext('m_Conditions/m_Name') == 'SaveManagerTurn'
    assert node.findtext('m_Conditions/m_Value') == value

bridge = ET.parse(folder / 'SaveManagerTurnExit.xml').getroot()
assert bridge.findtext('m_AnimName') == 'Bob_Idle'
assert float(bridge.findtext('m_BlendTime')) == 0
assert float(bridge.findtext('m_BlendOutTime')) == 0.2
assert bridge.findtext('m_Conditions/m_Name') == 'SaveManagerTurn'
assert bridge.findtext('m_Conditions/m_Value') == '3'
assert not Path('42/media/actiongroups').exists(), 'Keep the installed avatar action group'
print('Native pivot selection, driven time, retained root rotation and neutral bridge contracts passed')
