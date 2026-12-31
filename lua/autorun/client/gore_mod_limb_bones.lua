-- Move bones on the native networked ragdoll after its skeleton is built.
-- The server owns physics and the persistent cut mask. No secondary model.
local previous = LambdaGoreLimbBones
if previous and type(previous.Shutdown) == "function" then previous.Shutdown() end

-- Retire earlier callbacks during Lua auto-refresh as well as a fresh restart.
local oldHooks = hook.GetTable()
for _, id in ipairs({"LambdaGore_ClearProceduralLimbs", "Ragdoll_GibsCleanup"}) do
    local cleanup = oldHooks.PreCleanupMap and oldHooks.PreCleanupMap[id]
    if type(cleanup) == "function" then cleanup() end
end
for event, ids in pairs({
    OnEntityCreated = {"LambdaGore_WatchProceduralLimbs", "LambdaGore_WatchLimbProxy"},
    NotifyShouldTransmit = {"LambdaGore_WatchProceduralLimbs", "LambdaGore_WatchLimbProxy"},
    Think = {"LambdaGore_UpdateProceduralLimbs", "LambdaGore_SampleLimbBonePose", "LambdaGore_UpdateClientLimbs"},
    PreCleanupMap = {"LambdaGore_ClearProceduralLimbs", "LambdaGore_ClearLimbBonePose", "Ragdoll_GibsCleanup"}
}) do
    for _, id in ipairs(ids) do hook.Remove(event, id) end
end

local watched = setmetatable({}, {__mode = "k"})
local running = true
local nextUpdate = 0
local MAX_BONES = 1024
local DrawNativeLimb

local function ValidBone(entity, bone)
    local name = entity:GetBoneName(bone)
    return isstring(name) and name ~= "" and name ~= "__INVALIDBONE__"
end

local function ValidPosition(position)
    return position and position.x == position.x and position.y == position.y and position.z == position.z
        and math.abs(position.x) < math.huge and math.abs(position.y) < math.huge and math.abs(position.z) < math.huge
end

local function RemoveCallback(entity, state)
    if state.callback ~= nil and IsValid(entity) then
        entity:RemoveCallback("BuildBonePositions", state.callback)
        entity:InvalidateBoneCache()
    end
    state.callback = nil
    if state.renderAttached then
        if IsValid(entity) and entity.RenderOverride == DrawNativeLimb then entity.RenderOverride = state.previousRender end
        state.renderAttached, state.previousRender = nil, nil
    end
end

local function Clear()
    for entity, state in pairs(watched) do RemoveCallback(entity, state) end
    watched = setmetatable({}, {__mode = "k"})
end
LambdaGoreLimbBones = {Shutdown = function() running = false Clear() end}

local function Sync(entity, state)
    local main = entity:GetNWInt("LambdaGore_ServerLimbCut", 0) - 1
    local mask = entity:GetNWString("LambdaGore_ServerLimbMask", "") .. entity:GetNWString("LambdaGore_ServerLimbMask2", "")
    local model, count = entity:GetModel(), entity:GetBoneCount()
    local body = entity:GetNWString("LambdaGore_BodyBoneMask", "") .. entity:GetNWString("LambdaGore_BodyBoneMask2", "")
    local checksum = entity:GetNWString("LambdaGore_BodyBoneCRC", "")
    local physicsCount = entity:GetPhysicsObjectCount()
    -- Fast path precedes CRC, pattern validation and bone-name queries. Keep
    -- polling the cheap metadata so re-cuts still apply on the very next draw.
    if state.inputMain == main and state.inputMask == mask and state.inputModel == model
        and state.inputCount == count and state.inputBody == body and state.inputCRC == checksum
        and state.inputPhysics == physicsCount and (not state.retryBones or CurTime() < state.retryAt) then return end
    state.inputMain, state.inputMask, state.inputModel, state.inputCount = main, mask, model, count
    state.inputBody, state.inputCRC, state.inputPhysics = body, checksum, physicsCount
    state.active = false
    if not isstring(model) or model == "" or not isnumber(count) or count <= 0 then return end
    local size = math.ceil(math.min(count, MAX_BONES) / 4)
    if #body ~= size or not body:match("^[0-9a-f]+$")
        or util.CRC(body) ~= checksum then body = "" end
    local limb = main >= 0 and main < count and #mask >= size
        and mask:match("^[0-9a-f]+$") ~= nil
        and ValidBone(entity, main)
    state.active = limb or body ~= ""
    if not state.active then
        state.retryBones = main >= 0 and main < count and not ValidBone(entity, main)
        state.retryAt = CurTime() + 0.25
        return
    end
    if state.main == main and state.mask == mask and state.model == model and state.count == count
        and state.body == body and state.physicsCount == physicsCount and (not state.retryBones or CurTime() < state.retryAt) then return end
    state.main, state.mask, state.model, state.count = main, mask, model, count
    state.physicsCount, state.retryBones, state.retryAt = physicsCount, false, CurTime() + 0.25
    state.body, state.bones, state.targets, state.groups = body, {}, {}, {}
    state.mainPhysics = nil
    local valid = {}
    for i = 0, physicsCount - 1 do
        local bone = entity:TranslatePhysBoneToBone(i)
        if isnumber(bone) and bone >= 0 then
            if bone == main then state.mainPhysics = i end
        end
    end
    local groupsByTarget = {}
    for bone = 0, math.min(count, MAX_BONES) - 1 do
        valid[bone] = ValidBone(entity, bone)
        if not valid[bone] then state.retryBones = true end
    end
    local removed, bodyRemoved = {}, {}
    for bone = 0, math.min(count, MAX_BONES) - 1 do
        local index = math.floor(bone / 4) + 1
        local flag = 2 ^ (bone % 4)
        local outer = limb and bit.band(tonumber(mask:sub(index, index), 16), flag) ~= 0
        local inner = body ~= "" and bit.band(tonumber(body:sub(index, index), 16), flag) ~= 0
        removed[bone], bodyRemoved[bone] = outer or inner, inner
    end
    for bone = 0, math.min(count, MAX_BONES) - 1 do
        -- The server mask alone decides which bones were removed. Procedural
        -- bones and their children inside the kept limb must stay untouched.
        if valid[bone] and removed[bone] then
            local target = limb and main or nil
            if bodyRemoved[bone] then
                target = entity:GetBoneParent(bone)
                for _ = 1, math.min(count, MAX_BONES) do
                    if not isnumber(target) or target < 0 or target >= count then target = nil break end
                    if valid[target] and not removed[target] then break end
                    target = entity:GetBoneParent(target)
                end
                if target and (not valid[target] or removed[target]) then target = nil end
                -- Native ragdolls can expose names/count before their client
                -- parent hierarchy exists. Retry instead of caching no targets.
                if not target then state.retryBones = true end
            end
            if target and target ~= bone then
                state.bones[#state.bones + 1] = bone
                state.targets[bone] = target
                local group = groupsByTarget[target]
                if not group then
                    local matrix = Matrix()
                    matrix:SetScale(vector_origin)
                    group = {target = target, bones = {}, matrix = matrix}
                    groupsByTarget[target] = group
                    state.groups[#state.groups + 1] = group
                end
                group.bones[#group.bones + 1] = bone
            end
        end
    end
end

local function MoveHiddenBones(entity)
    local state = watched[entity]
    if not running or not state or state.settingUp or not IsValid(entity) or entity:IsDormant() then return end
    -- Re-cuts can update the mask between Think ticks. Read it before touching
    -- matrices so kept bones are never moved using an outdated mask.
    Sync(entity, state)
    if not state.active then return end
    -- Snapshot surviving anchors first. Moving hidden parents must not change
    -- the target of another removed chain during this skeleton build.
    for _, group in ipairs(state.groups) do
        local target = group.target
        group.position = nil
        local matrix = entity:GetBoneMatrix(target)
        local position = matrix and matrix:GetTranslation()
        if not ValidPosition(position) and target == state.main and state.mainPhysics ~= nil then
            local physics = entity:GetPhysicsObjectNum(state.mainPhysics)
            if IsValid(physics) then position = physics:GetPos() end
        end
        if ValidPosition(position) then group.position = position end
    end
    -- Do not multiply an existing procedural matrix by zero: NaN * 0 is NaN.
    -- Reuse one finite zero-scale matrix per anchor. This also covers valid
    -- procedural bones with no matrix in the current skeleton build.
    for _, group in ipairs(state.groups) do
        if group.position then
            group.matrix:SetTranslation(group.position)
            for _, bone in ipairs(group.bones) do
                -- LOD bone names can disappear without changing the model.
                if ValidBone(entity, bone) then entity:SetBoneMatrix(bone, group.matrix) end
            end
        end
    end
end

local function DrawPrevious(entity, state, flags)
    if type(state.previousRender) == "function" then state.previousRender(entity, flags)
    else entity:DrawModel(flags) end
end

local function RenderLimb(entity, state, flags)
    -- Native prop_ragdoll can skip BuildBonePositions entirely. Rebuild here,
    -- then write the matrices explicitly just before the native model draw.
    -- SetupBones is outside the bone callback, so this cannot recurse through it.
    state.settingUp = true
    entity:SetupBones()
    state.settingUp = false
    MoveHiddenBones(entity)
    -- Native ragdolls can re-enter RenderOverride from DrawModel. Temporarily
    -- remove our wrapper so the recursion guard cannot swallow the mesh draw.
    local override = entity.RenderOverride
    entity.RenderOverride = nil
    local ok, message = pcall(DrawPrevious, entity, state, flags)
    entity.RenderOverride = override
    if not ok then error(message) end
end

DrawNativeLimb = function(entity, flags)
    if not IsValid(entity) then return end
    local state = watched[entity]
    if not running or not state then entity:DrawModel(flags) return end
    if state.rendering then return end
    state.rendering = true
    local ok, message = pcall(RenderLimb, entity, state, flags)
    state.settingUp = false
    state.rendering = false
    if not ok and not state.renderError then
        state.renderError = true
        ErrorNoHalt("[Lambda Gore] Native limb rendering: " .. tostring(message) .. "\n")
    end
end

local function Watch(entity)
    if not running or not IsValid(entity) then return end
    local class = entity:GetClass()
    if (class == "prop_ragdoll" or class == "C_BaseEntity" or class == "") and not watched[entity] then
        watched[entity] = {expires = CurTime() + 10, bones = {}}
    end
end

local function Update(entity, state)
    if not running then return end
    if entity:GetClass() ~= "prop_ragdoll" then
        state.active = false
        RemoveCallback(entity, state)
        if CurTime() > state.expires then watched[entity] = nil end
        return
    end
    if (not state.renderAttached or (state.retryBones and CurTime() >= state.retryAt))
        and entity:GetNWString("LambdaGore_BodyBoneMask", "") ~= "" then
        -- Outside BuildBonePositions: asking for parents before SetupBones can
        -- return -1 for every bone on a newly networked native ragdoll.
        entity:SetupBones()
    end
    Sync(entity, state)
    if state.active and #state.bones > 0 then
        if state.callback == nil then
            state.callback = entity:AddCallback("BuildBonePositions", MoveHiddenBones)
            entity:InvalidateBoneCache()
        end
        if not state.renderAttached then
            state.previousRender = entity.RenderOverride
            state.renderAttached = true
            entity.RenderOverride = DrawNativeLimb
        end
    else
        RemoveCallback(entity, state)
        if not state.active and CurTime() > state.expires then watched[entity] = nil end
    end
end

hook.Add("OnEntityCreated", "LambdaGore_NativeLimbBones", function(entity)
    timer.Simple(0, function()
        Watch(entity)
        if watched[entity] then Update(entity, watched[entity]) end
    end)
end)
hook.Add("NotifyShouldTransmit", "LambdaGore_NativeLimbBones", function(entity, transmitting)
    if transmitting then
        Watch(entity)
        if watched[entity] then Update(entity, watched[entity]) end
    end
end)
hook.Add("EntityRemoved", "LambdaGore_NativeLimbBones", function(entity)
    local state = watched[entity]
    if state then RemoveCallback(entity, state) watched[entity] = nil end
end)
hook.Add("EntityNetworkedVarChanged", "LambdaGore_NativeLimbBones", function(entity, name)
    if name ~= "LambdaGore_BodyBoneCRC" and name ~= "LambdaGore_BodyBoneMask"
        and name ~= "LambdaGore_BodyBoneMask2" and name ~= "LambdaGore_ServerLimbCut"
        and name ~= "LambdaGore_ServerLimbMask" and name ~= "LambdaGore_ServerLimbMask2" then return end
    -- Several mask fields usually change in the same packet. Coalesce them
    -- into one deferred update without losing the final snapshot.
    Watch(entity)
    local state = watched[entity]
    if not state or state.updateQueued then return end
    state.updateQueued = true
    timer.Simple(0, function()
        if not running or not IsValid(entity) or watched[entity] ~= state then return end
        state.updateQueued = false
        state.expires = CurTime() + 10
        Update(entity, state)
    end)
end)
hook.Add("Think", "LambdaGore_NativeLimbBones", function()
    if CurTime() < nextUpdate then return end
    nextUpdate = CurTime() + 0.1
    for entity, state in pairs(watched) do
        if not IsValid(entity) then watched[entity] = nil
        elseif not entity:IsDormant() then Update(entity, state) end
    end
end)
hook.Add("PreCleanupMap", "LambdaGore_NativeLimbBones", Clear)
timer.Simple(0, function()
    for _, entity in ipairs(ents.FindByClass("prop_ragdoll")) do
        Watch(entity)
        if watched[entity] then Update(entity, watched[entity]) end
    end
end)
