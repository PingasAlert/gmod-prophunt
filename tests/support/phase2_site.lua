-- Find a flat, vacant spot near a player start, away from the other participant.
local t = PH2
if not t or not SERVER then return end

function t.Site(pl, mins, maxs, clearance)
    local filter = {pl,pl.ph_prop}
    for _,spawn in ipairs(ents.FindByClass("info_player_*")) do
        local start = spawn:GetPos()+Vector(0,0,30)
        local ground = util.TraceLine({start=start,endpos=start-Vector(0,0,100),filter=filter})
        if ground.HitWorld and ground.HitNormal.z>0.99 then
            local pos = ground.HitPos+Vector(0,0,clearance or 2)
            if not util.TraceHull({start=pos,endpos=pos,mins=mins,maxs=maxs,filter=filter}).Hit then
                return pos
            end
        end
    end
end
