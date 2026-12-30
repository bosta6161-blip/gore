function EFFECT:Init(data)
    local flags = data:GetFlags()
    if bit.band(flags, 4) ~= 0 then
        goremod_ClearGibWallTrails(data:GetEntity())
        return
    end
    goremod_GibWallTrail(data:GetStart(), data:GetOrigin(), data:GetNormal(),
        bit.band(flags, 1) ~= 0, data:GetEntity(), bit.band(flags, 2) ~= 0)
end
function EFFECT:Think() return false end
function EFFECT:Render() end
