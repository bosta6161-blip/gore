-- One bounded updater per realm; local gibs never become server entities.
local active, count, pending, generation = {}, 0, 0, 0
local nextUpdate, nextVisual, visualQueue = 0, 0, {}
local MAX_ACTIVE = 32
local down = Vector(0, 0, -1)
local TRAIL_LIFETIME = 6

local function StopTrail(state)
    local trail = state.trail
    state.trail = nil
    if IsValid(trail) then trail:Remove() end
end

local function StartTrail(gib, state)
    if gib.goremod_no_blood then StopTrail(state) return end
    if not SERVER or state.trailAttempted then return end
    state.trailAttempted = true
    local color = state.yellow and Color(200, 175, 15, 210) or Color(135, 8, 5, 210)
    local trail = util.SpriteTrail(gib, 0, color, false, 1.3, 0, TRAIL_LIFETIME,
        0.5 / 1.3, "trails/smoke.vmt")
    if IsValid(trail) then
        state.trail = trail
        gib:DeleteOnRemove(trail)
    end
end

local function Enabled()
    local cv, main = GetConVar("goremod_gibs_wall_slide"), GetConVar("goremod_enable")
    return (not cv or cv:GetBool()) and (not main or main:GetBool())
end

local function StaticWall(tr)
    return tr.Hit and not tr.StartSolid and not tr.HitSky and math.abs(tr.HitNormal.z) < 0.35
        and (tr.HitWorld or (IsValid(tr.Entity) and tr.Entity:GetMoveType() == MOVETYPE_NONE))
end

local function TraceWall(pos, normal, gib)
    local args = {start = pos + normal * 6, endpos = pos - normal * 6, mask = MASK_SOLID, filter = gib}
    local tr = util.TraceLine(args)
    if not StaticWall(tr) then
        -- CollisionData normals can face into the wall. Use the trace's
        -- actual surface normal, not that collision normal, after attaching.
        args.start, args.endpos = args.endpos, args.start
        tr = util.TraceLine(args)
    end
    if StaticWall(tr) then return tr end
end

local function Release(gib, state)
    if not active[gib] then return end
    active[gib], count = nil, count - 1
    StopTrail(state)
    if SERVER then
        if IsValid(gib) then
            local clear = EffectData()
            clear:SetEntity(gib)
            clear:SetOrigin(state.contact)
            clear:SetFlags(4) -- Clear this gib's local fallback trail too.
            util.Effect("goremod_gib_wall_trail", clear)
        end
    else
        goremod_ClearGibWallTrails(gib)
    end
    if not IsValid(gib) then return end
    gib.goremod_wall_cooldown = CurTime() + 1
    local phys = gib:GetPhysicsObject()
    if IsValid(phys) then
        phys:EnableMotion(true)
        phys:Wake()
        if not phys:HasGameFlag(FVPHYSICS_PLAYER_HELD) then
            phys:SetVelocity(down * state.speed + state.normal * 2)
        end
    end
end

local function Clear()
    generation = generation + 1
    for gib, state in pairs(active) do Release(gib, state) end
    visualQueue = {}
end

local function Place(gib, phys, state)
    local pos = state.contact + state.normal * state.offset
    phys:SetPos(pos)
    gib:SetPos(pos)
end

function goremod_TryStickSmallGib(gib, data, yellow)
    if not Enabled() or not IsValid(gib) or active[gib] or gib.goremod_wall_pending
        or (gib.goremod_wall_cooldown or 0) > CurTime() or count + pending >= MAX_ACTIVE
        or data.Speed < 50 or data.DeltaTime <= 0.1 or math.abs(data.HitNormal.z) >= 0.35
        or gib:BoundingRadius() > 8 then return false end
    local phys = gib:GetPhysicsObject()
    if not IsValid(phys) or not phys:IsMotionEnabled() or phys:HasGameFlag(FVPHYSICS_PLAYER_HELD) then return false end
    local pos = Vector(data.HitPos.x, data.HitPos.y, data.HitPos.z)
    local normal = data.HitNormal:GetNormalized()
    local queuedGeneration = generation
    gib.goremod_wall_pending = true
    pending = pending + 1
    -- Never freeze or reposition a VPhysics body inside PhysicsCollide.
    timer.Simple(0, function()
        pending = pending - 1
        if IsValid(gib) then gib.goremod_wall_pending = nil end
        if queuedGeneration ~= generation or not Enabled() or not IsValid(gib) or active[gib] then return end
        local currentPhys = gib:GetPhysicsObject()
        if not IsValid(currentPhys) or not currentPhys:IsMotionEnabled()
            or currentPhys:HasGameFlag(FVPHYSICS_PLAYER_HELD) then return end
        local tr = TraceWall(pos, normal, gib)
        if not tr then return end
        local state = {contact = tr.HitPos, normal = tr.HitNormal, wall = tr.Entity, world = tr.HitWorld,
            offset = math.Clamp(gib:BoundingRadius() * 0.35, 0.5, 2.5),
            slideAt = CurTime() + 1, lastUpdate = CurTime(), stopAt = CurTime() + 11,
            speed = 0, yellow = yellow == true, lastMark = tr.HitPos, nextMark = 0}
        active[gib], count = state, count + 1
        currentPhys:SetVelocity(vector_origin)
        currentPhys:AddAngleVelocity(-currentPhys:GetAngleVelocity())
        currentPhys:EnableMotion(false)
        Place(gib, currentPhys, state)
    end)
    return true
end

local function Trail(gib, state)
    if gib.goremod_no_blood then return end
    local now = CurTime()
    if state.queued or #visualQueue >= MAX_ACTIVE or now < state.nextMark
        or state.lastMark:DistToSqr(state.contact) < 9 then return end
    state.queued = true
    visualQueue[#visualQueue + 1] = {gib = gib, state = state}
end

local function SendTrail(gib, state)
    if gib.goremod_no_blood then StopTrail(state) return end
    state.nextMark = CurTime() + 0.12
    if SERVER then
        local effect = EffectData()
        effect:SetStart(state.lastMark)
        effect:SetOrigin(state.contact)
        effect:SetNormal(state.normal)
        effect:SetEntity(gib)
        -- Bit 1 is yellow; bit 2 means the native trail already supplies the
        -- visual, so the client effect must place decals only (no double trail).
        effect:SetFlags((state.yellow and 1 or 0) + (IsValid(state.trail) and 2 or 0))
        util.Effect("goremod_gib_wall_trail", effect)
    else
        goremod_GibWallTrail(state.lastMark, state.contact, state.normal, state.yellow, gib)
    end
    state.lastMark = state.contact
end

hook.Add("Think", "LambdaGore_UpdateWallGibs", function()
    local now = CurTime()
    if now < nextUpdate then return end
    nextUpdate = now + 1 / 30
    if not Enabled() then
        if count > 0 or pending > 0 then Clear() end
        return
    end
    for gib, state in pairs(active) do
        if not IsValid(gib) then
            Release(gib, state)
        else
            local phys = gib:GetPhysicsObject()
            if not IsValid(phys) or phys:HasGameFlag(FVPHYSICS_PLAYER_HELD) or now >= state.stopAt then
                Release(gib, state)
            else
                local dt = math.Clamp(now - math.max(state.lastUpdate, state.slideAt), 0, 0.075)
                state.lastUpdate = now
                if now >= state.slideAt then
                    local direction = (down - state.normal * down:Dot(state.normal)):GetNormalized()
                    local oldSpeed = state.speed
                    state.speed = math.min(24, state.speed + 18 * dt)
                    -- Average speed makes the start gentler and movement less
                    -- dependent on the server/client update interval.
                    local distance = (oldSpeed + state.speed) * 0.5 * dt
                    local tr = TraceWall(state.contact + direction * distance, state.normal, gib)
                    if not tr or tr.HitWorld ~= state.world or (not state.world and tr.Entity ~= state.wall)
                        or tr.HitNormal:Dot(state.normal) < 0.8 then
                        Release(gib, state)
                    else
                        state.contact, state.normal = tr.HitPos, tr.HitNormal
                        Place(gib, phys, state)
                        StartTrail(gib, state)
                        Trail(gib, state)
                    end
                end
            end
        end
    end
    -- FIFO gives every sliding gib a turn without a burst of effects for all
    -- 32 fragments on the same frame. Keep effects at 20 Hz even though
    -- movement updates more often: at most 40 segments per second.
    if now >= nextVisual then
        nextVisual = now + 0.05
        for _ = 1, 2 do
            local item = table.remove(visualQueue, 1)
            if not item then break end
            item.state.queued = nil
            if active[item.gib] == item.state and IsValid(item.gib) then SendTrail(item.gib, item.state) end
        end
    end
end)
hook.Add("PreCleanupMap", "LambdaGore_ReleaseWallGibs", Clear)
hook.Add("ShutDown", "LambdaGore_ShutdownWallGibs", Clear)
if SERVER then
    local function PlayerTakesGib(_, ent)
        if active[ent] then Release(ent, active[ent]) end
    end
    hook.Add("PhysgunPickup", "LambdaGore_ReleaseStuckGib", PlayerTakesGib)
    hook.Add("GravGunOnPickedUp", "LambdaGore_ReleaseGrabbedGib", PlayerTakesGib)
    hook.Add("OnPhysgunFreeze", "LambdaGore_ReleaseBeforeFreezeGib", function(_, _, ent)
        if active[ent] then Release(ent, active[ent]) end
    end)
end
