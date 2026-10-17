local A=dofile('42/media/lua/client/SaveManager/PreviewMotion.lua')
local picks=0
ZombRand=function(n) assert(n==3);picks=picks+1;return (picks-1)%3 end
local model={avatarPanel={setVariable=function(self,key,value) self[key]=value end}}
local save={folder='Sandbox/A'}
A.apply(model,save)
assert(picks==1 and model.avatarPanel.SaveManagerPreviewGesture==1)
A.apply(model,save)
assert(picks==1, 'Rebuilds must preserve the selected loop')
A.apply(model,{folder='Sandbox/B'})
assert(picks==2 and model.avatarPanel.SaveManagerPreviewGesture==2)
A.apply(model,save)
assert(picks==3 and model.avatarPanel.SaveManagerPreviewGesture==3)
print('Preview random idle selection and reuse checks passed')
