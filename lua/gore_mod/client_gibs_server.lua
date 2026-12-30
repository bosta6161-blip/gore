-- Envia somente dados visuais. A física e as entidades ficam nos clientes.
util.AddNetworkString("LambdaGore_ClientGibs")
util.AddNetworkString("LambdaGore_ClientGibsV2")
util.AddNetworkString("LambdaGore_ClientGibsV3")
util.AddNetworkString("LambdaGore_ClientGibsV4")
util.AddNetworkString("LambdaGore_ClearClientGibs")

-- Burned fragments retain their bloodless state in either physics mode.
function goremod_GibHasNoBlood(damage)
    local kind = tonumber(damage.dmg_type) or 0
    return damage.no_blood == true or bit.band(kind, DMG_BURN) ~= 0 or bit.band(kind, DMG_SLOWBURN) ~= 0
end

-- Shared by server physics and queued client physics. Each fragment gets its
-- own direction, rather than an entire head sharing one sideways impulse.
function goremod_GetGibVelocity(damage)
    if damage.goremod_shock_head_gibs then
        local force = damage.dmg_force or Vector(0, 0, 350)
        local strength = math.min(force:Length(), 1200)
        local angle = math.Rand(0, math.pi * 2)
        local spread = math.Rand(0.35, 0.75) * strength
        return Vector(math.cos(angle) * spread, math.sin(angle) * spread, math.Rand(0.8, 1.2) * strength)
    end
    return Vector(math.Rand(-100, 100), math.Rand(-100, 100), math.Rand(10, 100))
        + ((damage.dmg_force or vector_origin) / 20)
end

local groups, pendingCount = {}, 0
local scheduled = false
local revision = 0
local lastMode
local precached = {}
local BATCH_SIZE = 32
-- Limit each flush as well as each message: thousands of chunks from one
-- explosion must not fill a remote client's reliable network buffer at once.
local MAX_GIBS_PER_FLUSH = 128
local Flush
local function Schedule(delay)
    if scheduled then return end
    scheduled = true
    local queuedRevision = revision
    timer.Simple(delay, function()
        if queuedRevision == revision then Flush() end
    end)
end

local function Limit()
    return math.Clamp(GetConVar("goremod_gib_limit"):GetInt(), 0, 6700)
end

local function Clear()
    groups, pendingCount, scheduled = {}, 0, false
    revision = revision + 1
    net.Start("LambdaGore_ClearClientGibs")
    net.Broadcast()
end

local function UpdateMode()
    local enabled = GetConVar("goremod_gibs_clientside"):GetBool()
    if enabled ~= lastMode then
        lastMode = enabled
        Clear()
        if enabled then
            for _, gib in ipairs(goremod_gib_count or {}) do
                if IsValid(gib) and gib.goremod_custom_gib then gib:Remove() end
            end
            -- Remove gibs antigos para liberar a física do servidor ao ativar.
            for _, gib in ipairs(ents.FindByClass("gore_mod_gib_chunk")) do
                if IsValid(gib) then gib:Remove() end
            end
        end
    end
    return enabled
end

Flush = function()
    scheduled = false
    if not UpdateMode() then return end
    local limit = Limit()
    local fade = GetConVar("goremod_gib_fade_time"):GetFloat()
    if limit == 0 or fade == 0 then groups, pendingCount = {}, 0 return end
    local budget = MAX_GIBS_PER_FLUSH
    for key, group in pairs(groups) do
        local first = group.first or 1
        while first <= #group.gibs and budget > 0 do
            local last = math.min(first + BATCH_SIZE - 1, #group.gibs, first + budget - 1)
            local appearance = group.custom or group.bloodless
            net.Start(group.bloodless and "LambdaGore_ClientGibsV4" or (group.custom and "LambdaGore_ClientGibsV3" or (group.scaled and "LambdaGore_ClientGibsV2" or "LambdaGore_ClientGibs")))
                net.WriteUInt(last - first + 1, 6)
                net.WriteUInt(limit, 13)
                net.WriteFloat(fade)
                net.WriteBool(true) -- Retain the existing packet layout.
                for i = first, last do
                    local gib = group.gibs[i]
                    net.WriteString(gib.model)
                    net.WriteVector(group.position)
                    net.WriteAngle(gib.angles)
                    net.WriteVector(gib.velocity)
                    net.WriteVector(gib.spin)
                    net.WriteBool(gib.yellow)
                    net.WriteBool(gib.meat)
                    if group.scaled or appearance then net.WriteFloat(gib.scale) end
                    if appearance then
                        net.WriteString(gib.material or "")
                        net.WriteUInt(gib.skin or 0, 8)
                        net.WriteBool(gib.ragdoll)
                    end
                    if group.bloodless then net.WriteBool(gib.noBlood) end
                end
            -- A local game has one recipient; do not depend on its PVS being
            -- ready during the first corpse/effect update after loading a map.
            if game.SinglePlayer() then net.Broadcast() else net.SendPVS(group.position) end
            local sent = last - first + 1
            budget, pendingCount = budget - sent, pendingCount - sent
            first = last + 1
        end
        if first > #group.gibs then
            groups[key] = nil
        elseif first > 1024 then
            -- A continuous source can append to the same position for many
            -- flushes. Discard sent rows instead of retaining them forever.
            local remaining = {}
            for i = first, #group.gibs do remaining[#remaining + 1] = group.gibs[i] end
            group.gibs, group.first = remaining, 1
        else
            group.first = first
        end
        if budget == 0 then break end
    end
    if pendingCount > 0 then Schedule(0.05) end
end

function goremod_QueueClientGib(model, position, damage, meat, options)
    options = options or {}
    local scale = options.scale or 1
    if not UpdateMode() then return end
    local limit = Limit()
    if limit == 0 or pendingCount >= limit or GetConVar("goremod_gib_fade_time"):GetFloat() == 0 then return end
    -- CreateClientProp precisa do modelo precacheado pelo servidor para a física.
    if not precached[model] then util.PrecacheModel(model) precached[model] = true end
    local key = position.x .. ":" .. position.y .. ":" .. position.z
    local group = groups[key]
    if not group then
        group = {position = Vector(position.x, position.y, position.z), gibs = {}}
        groups[key] = group
    end
    local velocity = goremod_GetGibVelocity(damage)
    if GetConVar("goremod_gib_blood_impulse"):GetBool() then velocity = velocity + velocity:GetNormalized() * 4 end
    group.gibs[#group.gibs + 1] = {
        model = model, scale = scale, angles = options.angles or Angle(math.Rand(-180, 180), math.Rand(-180, 180), math.Rand(-180, 180)),
        velocity = velocity, spin = Vector(math.Rand(-200, 200), math.Rand(-200, 200), math.Rand(-200, 200)),
        yellow = damage.bloodColor_is_YELLOW == true, meat = meat == true and options.material ~= "",
        material = options.material, skin = options.skin, ragdoll = options.ragdoll == true,
        noBlood = goremod_GibHasNoBlood(damage)
    }
    group.scaled = group.scaled or scale ~= 1
    group.custom = group.custom or options.material ~= nil or options.skin ~= nil or options.ragdoll == true
    group.bloodless = group.bloodless or group.gibs[#group.gibs].noBlood
    pendingCount = pendingCount + 1
    Schedule(0)
end

-- Verifica a troca inclusive quando a ConVar foi alterada pelo console.
timer.Create("LambdaGore_ClientGibMode", 0.1, 0, UpdateMode)
hook.Add("PreCleanupMap", "LambdaGore_ClearClientGibQueue", Clear)
