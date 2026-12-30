-- Move bones on the native networked ragdoll after its skeleton is built.
-- The server owns physics, hidden masks and each wound's surviving anchor.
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
local CUT_CHUNK_SIZE, MAX_CUT_CHUNKS = 180, 512
local DrawNativeLimb

local function ValidBone(entity, bone)
    local name = entity:GetBoneName(bone)
    return isstring(name) and name ~= "" and name ~= "__INVALIDBONE__"
end

local function ValidPosition(position)
    return position and position.x == position.x and position.y == position.y and position.z == position.z
        and math.abs(position.x) < math.huge and math.abs(position.y) < math.huge and math.abs(position.z) < math.huge
end

local function RemoveCallback(entity, state, keepRender)
    if state.callback ~= nil and IsValid(entity) then
        entity:RemoveCallback("BuildBonePositions", state.callback)
        entity:InvalidateBoneCache()
    end
    state.callback = nil
    if state.renderAttached and not keepRender then
        if IsValid(entity) and entity.RenderOverride == DrawNativeLimb then entity.RenderOverride = state.previousRender end
        state.renderAttached, state.previousRender = nil, nil
    end
end

local function Clear()
    for entity, state in pairs(watched) do RemoveCallback(entity, state) end
    watched = setmetatable({}, {__mode = "k"})
end
LambdaGoreLimbBones = {Shutdown = function() running = false Clear() end}

local function FiniteNumber(value)
    return isnumber(value) and value == value and math.abs(value) < 1000000
end

local function BoneIndex(value, count)
    return isnumber(value) and value >= 0 and value < count and value == math.floor(value)
end

local function ReadBodyCuts(entity, state, model, count)
    local header = entity:GetNWString("LambdaGore_BodyCutsHeader", "")
    if header == "" then return nil, "" end
    if state.bodyHeader == header and state.bodyModel == model and state.bodyCount == count then
        return state.bodyData, header
    end
    -- NW fields may arrive in different packets. Never apply half a snapshot
    -- or reuse an old wound anchor while a more proximal cut is arriving.
    local key = header .. ":" .. model .. ":" .. count
    if state.bodyRetryKey == key and CurTime() < state.bodyRetryAt then return nil, "" end
    state.bodyRetryKey, state.bodyRetryAt = key, CurTime() + 0.1
    local revision, chunks, checksum = header:match("^(%d+)/(%d+)/(%d+)$")
    chunks = tonumber(chunks)
    if not revision or not chunks or chunks < 1 or chunks > MAX_CUT_CHUNKS then return nil, "" end
    local parts = {}
    for i = 1, chunks do
        local part = entity:GetNWString("LambdaGore_BodyCuts" .. i, "")
        if #part == 0 or #part > CUT_CHUNK_SIZE or (i < chunks and #part ~= CUT_CHUNK_SIZE) then return nil, "" end
        parts[i] = part
    end
    local payload = table.concat(parts)
    if util.CRC(payload) ~= checksum then return nil, "" end
    local data = util.JSONToTable(payload)
    if not istable(data) or data.model ~= model or data.count ~= count or not istable(data.groups)
        or #data.groups > MAX_BONES then return nil, "" end
    local owners = {}
    for _, group in ipairs(data.groups) do
        if not istable(group) or not BoneIndex(group[1], count) or not FiniteNumber(group[2])
            or not FiniteNumber(group[3]) or not FiniteNumber(group[4]) or not istable(group[5])
            or #group[5] > MAX_BONES then return nil, "" end
        for _, bone in ipairs(group[5]) do
            if not BoneIndex(bone, count) or bone == group[1] or owners[bone] then return nil, "" end
            owners[bone] = true
        end
    end
    for _, group in ipairs(data.groups) do
        if owners[group[1]] then return nil, "" end
    end
    state.bodyHeader, state.bodyModel, state.bodyCount, state.bodyData = header, model, count, data
    return data, header
end

local function Sync(entity, state)
    if entity.goremod_ignore_dismemberment then state.active, state.pending = false, false return end
    local main = entity:GetNWInt("LambdaGore_ServerLimbCut", 0) - 1
    local mask = entity:GetNWString("LambdaGore_ServerLimbMask", "")
        .. entity:GetNWString("LambdaGore_ServerLimbMask2", "")
    local model, count = entity:GetModel(), entity:GetBoneCount()
    local initialSnapshot = entity:GetNWInt("LambdaGore_LimbRenderVersion", 0) > 0
    state.active = false
    state.pending = main >= 0 or initialSnapshot
    if not isstring(model) or model == "" or not isnumber(count) or count <= 0 then return end
    local body, bodyHeader = ReadBodyCuts(entity, state, model, math.min(count, MAX_BONES))
    local limb = main >= 0 and main < count and #mask >= math.ceil(math.min(count, MAX_BONES) / 4)
        and mask:match("^[0-9a-f]+$") ~= nil
        and ValidBone(entity, main)
    local bodyExpected = initialSnapshot or entity:GetNWString("LambdaGore_BodyCutsHeader", "") ~= ""
    state.pending = ((main >= 0 or initialSnapshot) and not limb) or (bodyExpected and body == nil)
    state.active = (limb or body ~= nil) and not state.pending
    if not state.active then return end
    local physicsCount = entity:GetPhysicsObjectCount()
    if state.main == main and state.mask == mask and state.model == model and state.count == count
        and state.appliedBodyHeader == bodyHeader and state.physicsCount == physicsCount
        and (not state.retryBones or CurTime() < state.retryAt) then return end
    if initialSnapshot and (state.main ~= main or state.mask ~= mask
        or state.model ~= model or state.count ~= count or state.appliedBodyHeader ~= bodyHeader) then
        state.preparedFrame = nil
        state.needsPreparedFrame = true
    end
    state.main, state.mask, state.model, state.count = main, mask, model, count
    state.physicsCount, state.retryBones, state.retryAt = physicsCount, false, CurTime() + 0.25
    state.appliedBodyHeader = bodyHeader
    state.bones, state.groups = {}, {}
    state.mainPhysics = nil
    local valid = {}
    for i = 0, physicsCount - 1 do
        local bone = entity:TranslatePhysBoneToBone(i)
        if isnumber(bone) and bone >= 0 then
            if bone == main then state.mainPhysics = i end
        end
    end
    for bone = 0, math.min(count, MAX_BONES) - 1 do
        valid[bone] = ValidBone(entity, bone)
        if not valid[bone] then state.retryBones = true end
    end
    local assignments = {}
    local removed = {}
    local resolvedParents = {}
    local function SurvivingParent(bone)
        local path, parent = {}, bone
        local anchor = false
        for _ = 1, math.min(count, MAX_BONES) do
            local cached = resolvedParents[parent]
            if cached ~= nil then anchor = cached break end
            path[#path + 1] = parent
            parent = entity:GetBoneParent(parent)
            if not isnumber(parent) or parent < 0 or parent >= count then break end
            if valid[parent] and not removed[parent] then anchor = parent break end
        end
        for _, child in ipairs(path) do resolvedParents[child] = anchor end
        return anchor
    end
    for _, source in ipairs(body and body.groups or {}) do
        for _, bone in ipairs(source[5]) do removed[bone] = true end
    end
    if limb then
        for bone = 0, math.min(count, MAX_BONES) - 1 do
            local digit = tonumber(mask:sub(math.floor(bone / 4) + 1, math.floor(bone / 4) + 1), 16)
            if bit.band(digit, 2 ^ (bone % 4)) ~= 0 then removed[bone] = true end
        end
    end
    -- Body cuts override the detached limb's outer hidden mask. A hand removed
    -- later must follow its forearm stump, not the limb's original shoulder.
    for _, source in ipairs(body and body.groups or {}) do
        if valid[source[1]] then
            local byParent = {}
            for _, bone in ipairs(source[5]) do
                if valid[bone] then
                    -- Resolve the hierarchy on this native client skeleton.
                    -- Old snapshots also used a wound offset/physics ancestor;
                    -- neither is the actual surviving parent requested here.
                    local parent = SurvivingParent(bone)
                    if parent and valid[parent] and not removed[parent] then
                        local group = byParent[parent]
                        if not group then
                            group = {anchor = parent, bones = {}}
                            byParent[parent] = group
                            state.groups[#state.groups + 1] = group
                        end
                        assignments[bone] = group group.bones[#group.bones + 1] = bone
                    end
                end
            end
        end
    end
    local outer = {anchor = main, physics = state.mainPhysics, bones = {}}
    for bone = 0, math.min(count, MAX_BONES) - 1 do
        if limb then
            local nibble = tonumber(mask:sub(math.floor(bone / 4) + 1, math.floor(bone / 4) + 1), 16)
            local collapse = bit.band(nibble, 2 ^ (bone % 4)) ~= 0
            -- The server mask alone decides which bones were removed.
            if bone ~= main and valid[bone] and collapse and not assignments[bone] then
                assignments[bone] = outer
                outer.bones[#outer.bones + 1] = bone
            end
        end
        if assignments[bone] then state.bones[#state.bones + 1] = bone end
    end
    if #outer.bones > 0 then state.groups[#state.groups + 1] = outer end
end

local function MoveHiddenBones(entity)
    local state = watched[entity]
    if not running or not state or not IsValid(entity) or entity.goremod_ignore_dismemberment
        or entity.goremod_uncut_bonemerge or entity:IsDormant() then return end
    -- Re-cuts can update the mask between Think ticks. Read it before touching
    -- matrices so kept bones are never moved using an outdated mask.
    Sync(entity, state)
    if not state.active then return end
    -- Capture every intact anchor before writing any collapsed matrix.
    for _, group in ipairs(state.groups) do
        group.targetValid = false
        local anchor = entity:GetBoneMatrix(group.anchor)
        local position = anchor and anchor:GetTranslation()
        local angles = group.offset and anchor and anchor:GetAngles()
        if group.physicsFrame then
            -- Physics and render bone frames can differ. Wait for the matching
            -- object instead of interpreting its saved offset in another frame.
            position, angles = nil, nil
            if group.physics ~= nil then
                local physics = entity:GetPhysicsObjectNum(group.physics)
                if IsValid(physics) then position, angles = physics:GetPos(), physics:GetAngles() end
            end
        elseif not group.offset and not ValidPosition(position) and group.physics ~= nil then
            local physics = entity:GetPhysicsObjectNum(group.physics)
            if IsValid(physics) then position = physics:GetPos() end
        end
        if ValidPosition(position) then
            if group.offset then
                if angles then position = LocalToWorld(group.offset, angle_zero, position, angles)
                else position = nil end
            end
            if ValidPosition(position) then
                local target = group.target or Vector()
                target.x, target.y, target.z = position.x, position.y, position.z
                group.target, group.targetValid = target, true
            end
        end
    end
    -- Do not multiply an existing procedural matrix by zero: NaN * 0 is NaN.
    -- A fresh finite matrix also covers valid procedural bones with no matrix
    -- returned by GetBoneMatrix in the current skeleton build.
    local complete = true
    for _, group in ipairs(state.groups) do
        if group.targetValid then
            local collapsed = group.collapsed
            if not collapsed then
                collapsed = Matrix()
                collapsed:SetScale(vector_origin)
                group.collapsed = collapsed
            end
            collapsed:SetTranslation(group.target)
            for _, bone in ipairs(group.bones) do
                -- Preserve the per-build LOD check; hidden skeletons can change.
                if ValidBone(entity, bone) then entity:SetBoneMatrix(bone, collapsed) end
            end
        else
            complete = false
        end
    end
    if complete then state.applyRevision = (state.applyRevision or 0) + 1 end
end

local function RenderLimb(entity, state, flags)
    Sync(entity, state)
    if state.pending then return end
    -- Native prop_ragdoll can skip BuildBonePositions entirely. Rebuild here,
    -- then write the matrices explicitly just before the native model draw.
    -- SetupBones is outside the bone callback, so this cannot recurse through it.
    local revision = state.applyRevision
    entity:SetupBones()
    -- SetupBones can invoke our callback itself. Only use the native-ragdoll
    -- fallback when that build did not already apply the hidden matrices.
    if state.applyRevision == revision then MoveHiddenBones(entity) end
    -- Never draw an intermediate native rig: its hidden physical bodies may
    -- already be parked above the limb while their render masks/anchors lag.
    if state.pending or (state.active and #state.bones > 0 and state.applyRevision == revision) then return end
    if state.birthFrame == FrameNumber() then
        if state.needsPreparedFrame and state.preparedFrame == nil then
            state.preparedFrame = FrameNumber()
            entity:InvalidateBoneCache()
        end
        return
    end
    if state.needsPreparedFrame then
        local frame = FrameNumber()
        if state.preparedFrame == nil then state.preparedFrame = frame end
        -- Every render pass in the preparation frame stays hidden. Force a
        -- fresh native pose on the next frame instead of drawing cached bones
        -- built before the complete cut snapshot was received.
        if state.preparedFrame == frame then
            entity:InvalidateBoneCache()
            return
        end
        state.needsPreparedFrame = nil
    end
    if type(state.previousRender) == "function" then state.previousRender(entity, flags)
    else entity:DrawModel(flags) end
end

DrawNativeLimb = function(entity, flags)
    if not IsValid(entity) then return end
    local state = watched[entity]
    if not running or not state then entity:DrawModel(flags) return end
    if state.rendering then return end
    state.rendering = true
    local ok, message = pcall(RenderLimb, entity, state, flags)
    state.rendering = false
    if not ok and not state.renderError then
        state.renderError = true
        ErrorNoHalt("[Lambda Gore] Native limb rendering: " .. tostring(message) .. "\n")
    end
end

local function Watch(entity)
    if not running or not IsValid(entity) or entity.goremod_ignore_dismemberment then return end
    local class = entity:GetClass()
    if (class == "prop_ragdoll" or class == "C_BaseEntity" or class == "") and not watched[entity] then
        -- OnEntityCreated can run before any of the limb NW fields arrive.
        -- Guard this native entity's birth frame even when it looks ordinary.
        watched[entity] = {expires = CurTime() + 10, bones = {}, birthFrame = FrameNumber()}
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
    Sync(entity, state)
    if (state.active and #state.bones > 0) or state.pending or state.birthFrame == FrameNumber() then
        if state.pending then RemoveCallback(entity, state, true)
        elseif state.active and #state.bones > 0 and state.callback == nil then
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
    -- Install the pending-draw guard immediately, not one frame later.
    Watch(entity)
    if watched[entity] and entity:GetClass() == "prop_ragdoll" then Update(entity, watched[entity]) end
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
hook.Add("EntityNetworkedVarChanged", "LambdaGore_NativeLimbBones", function(entity, name)
    if not isstring(name) or (name ~= "LambdaGore_BodyCutsHeader" and name ~= "LambdaGore_ServerLimbCut"
        and name ~= "LambdaGore_ServerLimbMask" and name ~= "LambdaGore_ServerLimbMask2"
        and name ~= "LambdaGore_LimbRenderVersion") then return end
    -- A mask can arrive between drawing and Think; guard that frame directly.
    Watch(entity)
    if watched[entity] then
        watched[entity].expires = CurTime() + 10
        Update(entity, watched[entity])
    end
end)
hook.Add("EntityRemoved", "LambdaGore_NativeLimbBones", function(entity)
    local state = watched[entity]
    if state then RemoveCallback(entity, state) watched[entity] = nil end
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
