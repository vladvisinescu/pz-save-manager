local api=require "SaveManager_API"
if api.hasCapability("summaries.register") then
    api.registerSummaryProvider("SaveSummaryExample.camper",{
        label="Camper reserve",schemaVersion=1,order=50,
        capture=function(player)
            -- This code runs only during gameplay capture. Never import camper
            -- gameplay systems from the save browser or this module's top level.
            local camper=CamperVanUIAPI
            if not camper or not camper.hasCapability("telemetry.read") then return nil end
            local status=camper.getTelemetry(player)
            if not status then return nil end
            return {text=string.format("Generator %.1f L / water %.1f L",status.reserveFuel or 0,
                status.water and status.water.amount or 0)}
        end,
    })
end
