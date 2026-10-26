-- Menu-safe registry: never import a provider or gameplay module here.
SaveManagerAPI = SaveManagerAPI or {}
local API=SaveManagerAPI
API.API_VERSION="1.0.0"
local providers,count={},0
local function line(value,max)
    return type(value)=="string" and #value>0 and #value<=max and not value:find("[%z\r\n%c]")
end
local function integer(n,max) return type(n)=="number" and n>=1 and n<=max and n==math.floor(n) end
function API.getVersion() return API.API_VERSION end
function API.hasCapability(name) return name=="summaries.register" end
function API.getCapabilities() return {["summaries.register"]=true} end
function API.registerSummaryProvider(id,definition)
    if not line(id,80) or not id:match("^[%w][%w_.%-]+%.[%w_.%-]+$") or providers[id]
        or count>=8 or type(definition)~="table" or not line(definition.label,24)
        or not integer(definition.schemaVersion,65535) or type(definition.capture)~="function" then
        return false,"invalid_duplicate_or_limit"
    end
    local order=definition.order or 100
    if type(order)~="number" or order~=order or math.abs(order)>1000000 then return false,"invalid_order" end
    providers[id]={id=id,label=definition.label,schemaVersion=definition.schemaVersion,order=order,capture=definition.capture}
    count=count+1
    return true
end
function API.unregisterSummaryProvider(id)
    if not providers[id] then return false end
    providers[id]=nil;count=count-1;return true
end
-- Called only by the successful-save lifecycle, never by menu read/render.
function API._capture(player)
    local ordered={}
    for _,provider in pairs(providers) do ordered[#ordered+1]=provider end
    table.sort(ordered,function(a,b) return a.order==b.order and a.id<b.id or a.order<b.order end)
    local entries,omitted={},0
    for _,provider in ipairs(ordered) do
        local ok,value=pcall(provider.capture,player)
        if ok and value==nil then -- intentionally not applicable
        elseif ok and type(value)=="table" and getmetatable(value)==nil and line(value.text,64) then
            local valid=true
            for key in pairs(value) do if key~="text" then valid=false;break end end
            if valid then
                entries[#entries+1]={id=provider.id,label=provider.label,schemaVersion=provider.schemaVersion,
                    order=provider.order,text=value.text}
            else omitted=omitted+1 end
        else omitted=omitted+1 end
    end
    return entries,omitted
end
return API
