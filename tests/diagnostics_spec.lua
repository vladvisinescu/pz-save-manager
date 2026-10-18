local now,logs=0,{}
getTimestampMs=function() return now end
local nativePrint=print
print=function(line) logs[#logs+1]=line end
local D=dofile('42/media/lua/client/SaveManager/Diagnostics.lua')
D.frame('menu');D.count('widgetsCreated');assert(#logs==0 and not D.enabled)
D.start('test label\n',10,5)
D.frame('menu');D.count('widgetsCreated');D.count('unknown')
now=5000;D.frame('menu')
assert(logs[#logs]:find('widgetsCreated=1',1,true))
assert(logs[#logs]:find('menuFrames=2',1,true))
assert(logs[#logs]:find('maxMenuGapMs=5000',1,true))
now=6000;D.frame('preview');D.count('avatarDraws');D.count('descriptorBuilds')
now=10000;D.frame('preview')
assert(not D.enabled and logs[#logs]:find('stop',1,true))
assert(logs[#logs]:find('avatarDraws=1',1,true) and logs[#logs]:find('descriptorBuilds=1',1,true))
local count=#logs;D.stop();D.frame('menu');D.count('avatarDraws');assert(#logs==count)
D.start('bounded',99999,1);assert(D.deadline==now+600000 and D.interval==5000)
D.stop();print=nativePrint
print('Diagnostics are opt-in, bounded, reset by window, and stop automatically')
