local L = LambdaGoreLists
util.AddNetworkString("LambdaGoreLists_Request")
util.AddNetworkString("LambdaGoreLists_Response")
L.Lists, L.Active, L.Revision = {}, "default", 0
local root = "lambda_gore/custom_lists"
local ready = false
local compiled = {}
local precached = {}
local throttle = setmetatable({}, {__mode = "k"})

local function CanEdit(ply) return game.SinglePlayer() or ply:IsAdmin() end
local function ValidID(id) return isstring(id) and #id <= 32 and id:match("^[a-z][a-z0-9_]*$") end
local function Array3(value, angle)
    if not value then return nil end
    return angle and {value.p, value.y, value.r} or {value.x, value.y, value.z}
end

-- Other Lua addons can register a selectable, read-only preset through this API.
function L.RegisterList(id, definition)
    if not ValidID(id) or id == "default" then return false, "Invalid or reserved list ID." end
    if L.Lists[id] and not L.Lists[id].readonly then return false, "ID belongs to a saved custom list." end
    local clean, reason = L.Validate(definition)
    if not clean then return false, reason end
    L.Lists[id] = {definition = clean, readonly = true}
    if L.Active == id and L.Rebuild then L.Rebuild() end
    L.Revision = L.Revision + 1
    return true
end

function L.Rebuild()
    compiled = {}
    local list = L.Lists[L.Active]
    if not list or L.Active == "default" then return end
    local exists = {}
    for _, row in ipairs(list.definition.rows) do
        if exists[row.model] == nil then exists[row.model] = file.Exists(row.model, "GAME") end
        if exists[row.model] then
            if not precached[row.model] then
                util.PrecacheModel(row.model)
                precached[row.model] = true
            end
            local scope = row.npc
            compiled[scope] = compiled[scope] or {}
            compiled[scope][row.kind] = compiled[scope][row.kind] or {}
            local byBone = compiled[scope][row.kind]
            byBone[row.bone] = byBone[row.bone] or {}
            byBone[row.bone][#byBone[row.bone] + 1] = row
        end
    end
end

local function Rows(scope, kind, bone)
    local group = compiled[scope]
    return group and group[kind] and group[kind][bone]
end
hook.Add("LambdaGore_GetGibDefinition", "LambdaGoreLists", function(ragdoll, bone)
    local rows = Rows(string.lower(ragdoll:GetModel()), "gib", bone) or Rows("", "gib", bone)
    if not rows then return end
    local result = {gibs = {}}
    local yellow = goremod_HasYellowBlood and goremod_HasYellowBlood(ragdoll) or ragdoll.goremod_bloodColor_is_YELLOW
    for _, row in ipairs(rows) do
        local material, skin = L.ResolveAppearance(row, yellow)
        result.gibs[#result.gibs + 1] = {model = row.model, count = {row.countMin, row.countMax},
            scale = {row.scaleMin, row.scaleMax}, random_angle = row.randomAngle,
            random_pos = row.randomPos, use_flesh_material = row.flesh, is_ragdoll = row.ragdoll, material = material, skin = skin}
    end
    return result
end)
local function EligibleCaps(rows, damage)
    if not rows then return end
    local cv = GetConVar("goremod_gap_damage_variation")
    if not cv or not cv:GetBool() then return rows end
    damage = damage or {}
    local amount = math.Clamp(tonumber(damage.dmg_total_damege or damage.dmg) or 0, 0, 100000)
    local damageType = tonumber(damage.dmg_type) or 0
    local flags = {bullet = DMG_BULLET, slash = DMG_SLASH, blast = DMG_BLAST, crush = DMG_CRUSH,
        burn = DMG_BURN, acid = DMG_ACID, shock = DMG_SHOCK}
    local specific, fallback = {}, {}
    for _, row in ipairs(rows) do
        local low, high, kind = row.damageMin or 0, row.damageMax or 100000, row.damageKind or "any"
        local flag = flags[kind]
        if amount >= low and amount <= high and (kind == "any" or (flag and bit.band(damageType, flag) ~= 0)) then
            local target = (low > 0 or high < 100000 or kind ~= "any") and specific or fallback
            target[#target + 1] = row
        end
    end
    if #specific > 0 then return specific end
    if #fallback > 0 then return fallback end
end
hook.Add("LambdaGore_GetGapDefinition", "LambdaGoreLists", function(ragdoll, bone, kind, existing, damage)
    local rows = Rows(string.lower(ragdoll:GetModel()), kind, bone)
    if not rows and existing then return end -- Preserve the core NPC-specific API.
    rows = rows or Rows("", kind, bone)
    rows = EligibleCaps(rows, damage)
    if not rows then return end
    local variation = GetConVar("goremod_custom_gap_variation")
    local row = rows[(not variation or variation:GetBool()) and math.random(#rows) or 1]
    local yellow = goremod_HasYellowBlood and goremod_HasYellowBlood(ragdoll) or ragdoll.goremod_bloodColor_is_YELLOW
    local material, skin, noYellowTint = L.ResolveAppearance(row, yellow)
    return {model = row.model, bonemerge = row.bonemerge, atCut = row.atCut,
        material = material, skin = skin, noYellowTint = noYellowTint,
        offset = Vector(unpack(row.offset)), localAng = Angle(unpack(row.angles)),
        capScale = Vector(unpack(row.size)), fem_offset = row.femaleOffset and Vector(unpack(row.femaleOffset))}
end)

local function DefaultList()
    local rows = {}
    for bone, data in pairs(goremod_CustomGibs or {}) do
        for _, gib in ipairs(data.gibs or {}) do
            local count = gib.count or 1
            rows[#rows + 1] = {kind = "gib", npc = "", bone = bone, model = string.lower(gib.model),
                countMin = istable(count) and count[1] or count, countMax = istable(count) and count[2] or count,
                scaleMin = 1, scaleMax = 1, randomAngle = true}
        end
    end
    for kind, definitions in pairs({gap = bone_name_togap or {}, limb = bone_name_togaplimb or {}}) do
        for bone, data in pairs(definitions) do
            if isstring(data) then data = {model = data, bonemerge = true} end
            rows[#rows + 1] = {kind = kind, npc = "", bone = bone, model = string.lower(data.model),
                bonemerge = data.bonemerge == true, offset = Array3(data.offset), angles = Array3(data.localAng, true),
                size = Array3(data.capScale), femaleOffset = Array3(data.fem_offset)}
        end
    end
    -- Original mode calls through to the core; this snapshot is provided for cloning.
    L.Lists.default = {readonly = true, definition = {name = "Lambda Gore (original)", rows = rows}}
end

local function Initialize()
    if ready then return end
    if not goremod_CustomGibs or not bone_name_togap then return end
    ready = true
    DefaultList()
    include("lambda_gore_lists/zippy_preset.lua")
    hook.Run("LambdaGoreLists_Register", L)
    file.CreateDir(root)
    local files = file.Find(root .. "/custom_*.json", "DATA")
    local loaded = 0
    for _, name in ipairs(files) do
        local id = name:sub(1, -6)
        if loaded < 16 and ValidID(id) and not L.Lists[id] then
            local raw = file.Read(root .. "/" .. name, "DATA")
            local definition = raw and #raw <= L.MaxBytes and util.JSONToTable(raw)
            local clean = definition and L.Validate(definition)
            if clean then L.Lists[id] = {definition = clean, readonly = false} loaded = loaded + 1 end
        end
    end
    local active = util.JSONToTable(file.Read(root .. "/selection.json", "DATA") or "{}")
    if active and L.Lists[active.id] then L.Active = active.id end
    L.Rebuild()
end
hook.Add("Initialize", "LambdaGoreLists_Init", Initialize)
timer.Simple(0, Initialize)

local function Reply(ply, id, message, requestID, success)
    local catalog = {}
    for key, list in pairs(L.Lists) do
        catalog[#catalog + 1] = {id = key, name = list.definition.name, readonly = list.readonly}
    end
    table.sort(catalog, function(a, b) return a.id < b.id end)
    id = L.Lists[id] and id or L.Active
    local list = L.Lists[id]
    local data = {id = id, catalog = catalog, definition = list and list.definition,
        readonly = not list or list.readonly, active = L.Active, revision = L.Revision,
        canEdit = CanEdit(ply), ready = ready, message = message, requestID = requestID, success = success ~= false}
    local packed = L.Pack(data)
    if not packed then return end
    net.Start("LambdaGoreLists_Response") net.WriteUInt(#packed, 16) net.WriteData(packed, #packed) net.Send(ply)
end

net.Receive("LambdaGoreLists_Request", function(length, ply)
    if not IsValid(ply) or length > L.MaxPacked * 8 + 64 then return end
    local now = CurTime()
    local action = net.ReadUInt(3)
    -- Keep malformed packets rate-limited without dropping a legitimate
    -- click immediately after a response (common on low-latency servers).
    if (throttle[ply] or 0) > now then return end
    local data = L.ReadPacket()
    if not data then throttle[ply] = now + 0.15 return end
    -- A small token bucket permits short editing bursts, then explicitly
    -- reports throttling rather than making the client wait for a timeout.
    local bucket = ply.LambdaGoreListsRate or {tokens = 8, time = now}
    bucket.tokens = math.min(8, bucket.tokens + math.max(0, now - bucket.time) * 4)
    bucket.time = now
    ply.LambdaGoreListsRate = bucket
    if bucket.tokens < 1 then
        throttle[ply] = now + 0.15
        Reply(ply, nil, "Too many requests. Wait a moment and retry.", data.requestID, false)
        return
    end
    bucket.tokens = bucket.tokens - 1
    if action ~= 0 and not CanEdit(ply) then
        Reply(ply, nil, "Only administrators can modify or select lists.", data.requestID, false)
        return
    end
    Initialize()
    local id, message, success = data.id, nil, false
    if not ready then Reply(ply, nil, "Lambda Gore core is missing or has not loaded.", data.requestID, false) return end
    if action == 0 then Reply(ply, id, nil, data.requestID) return end
    if action ~= 1 and data.revision ~= L.Revision then
        Reply(ply, id, "Lists changed on the server. Reload and try again.", data.requestID, false) return
    end
    if action == 1 then -- Selection is server-wide and persists across restarts.
        if not L.Lists[id] then message = "List no longer exists."
        else
            local path = root .. "/selection.json"
            local json = util.TableToJSON({id = id})
            file.Write(path, json)
            if file.Read(path, "DATA") ~= json then message = "Could not save the active list on the server."
            else
                L.Active = id L.Rebuild()
                message = "Active list: " .. L.Lists[id].definition.name .. ". Applies to new dismemberments."
                success = true
            end
        end
    elseif action == 2 or action == 3 then -- Save or create.
        local clean, reason = L.Validate(data.definition)
        if not clean then message = reason
        elseif action == 2 and (not L.Lists[id] or L.Lists[id].readonly) then message = "Clone a preset before editing it."
        else
            if action == 3 then
                local count = 0
                for _, list in pairs(L.Lists) do if not list.readonly then count = count + 1 end end
                if count >= 16 then message = "Maximum 16 custom lists. Delete an unused list first."
                else repeat id = "custom_" .. util.CRC(clean.name .. SysTime() .. math.random()) until not L.Lists[id] end
            end
            if not message then
                local path = root .. "/" .. id .. ".json"
                local json = util.TableToJSON(clean)
                file.Write(path, json)
                if file.Read(path, "DATA") ~= json then message = "Could not save the list on the server."
                else
                    L.Lists[id] = {readonly = false, definition = clean}
                    if L.Active == id then L.Rebuild() end
                    message = "List saved."
                    success = true
                end
            end
        end
    elseif action == 4 then
        if not L.Lists[id] or L.Lists[id].readonly then message = "Built-in presets cannot be deleted."
        else
            file.Delete(root .. "/" .. id .. ".json")
            if file.Exists(root .. "/" .. id .. ".json", "DATA") then
                Reply(ply, id, "Could not delete the list from the server.", data.requestID, false) return
            end
            L.Lists[id] = nil
            if L.Active == id then
                L.Active = "default" L.Rebuild()
                file.Write(root .. "/selection.json", util.TableToJSON({id = "default"}))
            end
            id, message = "default", "List deleted."
            success = true
        end
    end
    L.Revision = L.Revision + 1
    Reply(ply, id, message, data.requestID, success)
end)
