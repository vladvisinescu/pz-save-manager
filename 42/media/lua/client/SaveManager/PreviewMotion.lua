-- Pick once per displayed save. Repaints, asset retries and rotation keep it.
SaveManagerPreviewMotion={}
local A=SaveManagerPreviewMotion
function A.apply(model,save)
    if model.saveManagerMotionFolder~=save.folder then
        model.saveManagerMotionFolder=save.folder
        model.saveManagerGesture=ZombRand(3)+1
    end
    model.avatarPanel:setVariable("SaveManagerPreviewGesture",model.saveManagerGesture*1.0)
end
return A
