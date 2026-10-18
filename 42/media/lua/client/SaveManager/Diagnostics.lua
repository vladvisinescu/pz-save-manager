-- Explicit opt-in, bounded preview telemetry. No file writes, retained items,
-- event listeners, forced GC, or background work while disabled.
SaveManagerDiagnostics={enabled=false}
local D=SaveManagerDiagnostics
local keys={"menuFrames","avatarDraws","descriptorBuilds","widgetsCreated","submissions","appearanceRequests","animationEvents"}
local allowed={}
for _,key in ipairs(keys) do allowed[key]=true end
local function reset()
    D.counts={}
    for _,key in ipairs(keys) do D.counts[key]=0 end
    D.maxGap=0;D.lastFrame=nil
end
local function report(now,reason)
    local fields={"[SaveManager][perf]",D.label,reason,"state="..(D.state or "unknown"),
        "atMs="..string.format("%.0f",now),"elapsedMs="..math.floor(now-D.started),"windowMs="..math.floor(now-D.window),
        "maxMenuGapMs="..math.floor(D.maxGap)}
    for _,key in ipairs(keys) do fields[#fields+1]=key.."="..D.counts[key] end
    print(table.concat(fields," "))
    D.window=now;reset()
end
function D.start(label,seconds,interval)
    if D.enabled then D.stop() end
    D.label=tostring(label or "preview"):gsub("[^%w_%-]","_"):sub(1,48)
    local now=getTimestampMs()
    D.started=now;D.window=now
    D.deadline=now+math.max(10,math.min(600,tonumber(seconds) or 300))*1000
    D.interval=math.max(5,math.min(60,tonumber(interval) or 30))*1000
    D.state="unknown";reset();D.enabled=true
    print("[SaveManager][perf] "..D.label.." start; counters only, not native frame/GPU timings or heap measurements")
end
function D.stop()
    if not D.enabled then return end
    report(getTimestampMs(),"stop");D.enabled=false
end
function D.count(key)
    if D.enabled and allowed[key] then D.counts[key]=D.counts[key]+1 end
end
function D.frame(state)
    if not D.enabled then return end
    local now=getTimestampMs()
    if state~=D.state then report(now,"transition");D.state=state end
    D.counts.menuFrames=D.counts.menuFrames+1
    if D.lastFrame then D.maxGap=math.max(D.maxGap,now-D.lastFrame) end
    D.lastFrame=now
    if now>=D.deadline then D.stop()
    elseif now-D.window>=D.interval then report(now,"sample") end
end
return D
