local trails = {}
local stockTrail = Material("trails/smoke")
local MAX_TRAILS, LIFETIME, FADE_TIME = 256, 6, 2

function goremod_ClearGibWallTrails(source)
    for i = #trails, 1, -1 do
        if trails[i].source == source then table.remove(trails, i) end
    end
end

function goremod_GibWallTrail(start, finish, normal, yellow, source, decalOnly)
    if IsValid(source) and source.goremod_no_blood then return end
    local delta = finish - start
    if delta:LengthSqr() < 0.01 or delta:LengthSqr() > 256 * 256 then return end
    if not decalOnly and (source == nil or IsValid(source)) then
        -- Client-only props cannot own a serverside env_spritetrail. Use the
        -- same stock material with the engine beam renderer locally instead.
        local offset = normal * 0.15
        if #trails >= MAX_TRAILS then table.remove(trails, 1) end
        trails[#trails + 1] = {a = start + offset, b = finish + offset,
            expires = CurTime() + LIFETIME, yellow = yellow == true, source = source}
    end
    local enabled = GetConVar("goremod_blood_do_decal")
    if not enabled or enabled:GetBool() then
        util.Decal(yellow and "YellowBlood" or "Blood", finish + normal * 2, finish - normal * 4, source)
    end
end

hook.Add("PostDrawTranslucentRenderables", "LambdaGore_DrawGibWallTrails", function(depth, skybox)
    if depth or skybox then return end
    local now, eye = CurTime(), EyePos()
    for i = #trails, 1, -1 do
        local trail = trails[i]
        if now >= trail.expires or (trail.source ~= nil and not IsValid(trail.source)) then
            table.remove(trails, i)
        elseif eye:DistToSqr(trail.a) <= 1800 * 1800 then
            render.SetMaterial(stockTrail)
            local alpha = math.Clamp((trail.expires - now) / FADE_TIME, 0, 1)
            local color = trail.yellow and Color(200, 175, 15, math.floor(210 * alpha))
                or Color(135, 8, 5, math.floor(210 * alpha))
            local width = 1.3 * math.Clamp((trail.expires - now) / LIFETIME, 0, 1)
            render.DrawBeam(trail.a, trail.b, width, 0, 1, color)
        end
    end
end)
hook.Add("PreCleanupMap", "LambdaGore_ClearGibWallTrails", function() trails = {} end)
