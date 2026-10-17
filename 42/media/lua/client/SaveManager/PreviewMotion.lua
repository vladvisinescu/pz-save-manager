-- Pick once per displayed save. Repaints, asset retries and rotation keep it.
SaveManagerPreviewMotion={}
local A=SaveManagerPreviewMotion
function A.apply(model,save,held)
    if model.saveManagerMotionFolder~=save.folder then
        model.saveManagerMotionFolder=save.folder
        model.saveManagerGesture=ZombRand(3)+1
    end
    model.avatarPanel:setVariable("SaveManagerPreviewRifle",held==true)
    model.avatarPanel:setVariable("SaveManagerPreviewGesture",held and 0.0 or model.saveManagerGesture*1.0)
end
return A
