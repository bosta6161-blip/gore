-- An intact under-skin layer, bone-merged directly to the original body.
local previous = LambdaGoreCharpleDebug
if previous and previous.Clear then previous.Clear() end
local enabled = CreateClientConVar("goremod_debug_charple", "1", false, false,
    "Show the intact charple layer beneath dismembered flesh.")
if previous and not previous.automatic then enabled:SetBool(true) end
local entries, nextScan = {}, 0
local candidates = setmetatable({}, {__mode = "k"})
local shockHeadPoses = setmetatable({}, {__mode = "k"})
local unit = Vector(1, 1, 1)
local function ExperimentalEnabled(owner)
    local cv = GetConVar("goremod_skeleton_EXPEREMENTAL")
    if cv ~= nil and cv:GetBool() then return true end
    local shock = GetConVar("goremod_shock_death_EXPEREMENTAL")
    return shock ~= nil and shock:GetBool()
        and (owner == nil or owner:GetNWBool("LambdaGore_ShockDeath", false))
end
hook.Remove("PostDrawOpaqueRenderables", "LambdaGore_DebugCharple")

local function Remove(entry)
    if IsValid(entry.model) then
        if entry.poseCallback ~= nil then entry.model:RemoveCallback("BuildBonePositions", entry.poseCallback) end
        entry.model.RenderOverride = nil
        if entry.serverModel then entry.model:SetNoDraw(true) else entry.model:Remove() end
    end
end
local function Clear()
    for owner, entry in pairs(entries) do Remove(entry) entries[owner] = nil end
end
LambdaGoreCharpleDebug = {Clear = Clear, automatic = true}

local function HasLayer(owner)
    -- A cut mask alone is not permission: that cut may have failed its chance
    -- roll or been made with slash damage.
    return owner:GetNWBool("LambdaGore_DebugCharple", false)
end
local function Watch(owner)
    if IsValid(owner) and not owner.goremod_ignore_dismemberment
        and (owner:GetClass() == "prop_ragdoll" or owner:IsNPC()) then candidates[owner] = true end
end

local function UpdateVisibility(owner, entry)
    local model = entry.model
    -- NoDraw client models may not have built their skeleton yet. Do this
    -- before testing visibility, otherwise zero bones prevents the first draw
    -- and the layer never gets a chance to initialize.
    if (model:GetBoneCount() or 0) <= 0 then model:SetupBones() end
    if (owner:GetBoneCount() or 0) <= 0 then owner:SetupBones() end
    local count = owner:GetBoneCount() or 0
    local modelCount = model:GetBoneCount() or 0
    if count <= 0 or modelCount <= 0 then
        entry.visibleCount = 0
        entry.maskValid = false
        return
    end
    local mask = owner:GetNWString("LambdaGore_SkeletonMask", "") .. owner:GetNWString("LambdaGore_SkeletonMask2", "")
    local missing = owner:GetNWString("LambdaGore_SkeletonMissing", "") .. owner:GetNWString("LambdaGore_SkeletonMissing2", "")
    local networkModel = owner:GetNWString("LambdaGore_SkeletonModel", "")
    local headOnly = owner:GetNWBool("LambdaGore_SkeletonHeadOnly", false)
    local limbCut = owner:GetNWInt("LambdaGore_ServerLimbCut", 0)
    local limbMask = owner:GetNWString("LambdaGore_ServerLimbMask", "") .. owner:GetNWString("LambdaGore_ServerLimbMask2", "")
    local validLimbMask = #limbMask >= math.ceil(math.min(count, 1024) / 4) and limbMask:match("^[0-9a-f]+$") ~= nil
    local validMask = networkModel == owner:GetModel() and #mask >= math.ceil(math.min(count, 1024) / 4)
        and mask:match("^[0-9a-f]+$") ~= nil
    if validMask and entry.maskValid and entry.mask == mask and entry.missingMask == missing and entry.sourceCount == count and entry.modelCount == model:GetBoneCount() and entry.headOnly == headOnly and entry.limbCut == limbCut and entry.limbMask == limbMask then return end
    entry.limbCut, entry.limbMask = limbCut, limbMask
    entry.missingMask = missing
    entry.headOnly = headOnly
    if entry.modelCount ~= model:GetBoneCount() then entry.matrices = {} end
    entry.maskValid = validMask
    entry.mask, entry.sourceCount, entry.modelCount = mask, count, model:GetBoneCount()
    entry.visible, entry.excluded, entry.visibleCount = {}, {}, 0
    for bone = 0, model:GetBoneCount() - 1 do
        local candidate, source = bone, nil
        for _ = 1, model:GetBoneCount() do
            source = owner:LookupBone(model:GetBoneName(candidate))
            if source ~= nil and source >= 0 then break end
            candidate = model:GetBoneParent(candidate)
            if not candidate or candidate < 0 then break end
        end
        local exposed = false
        if source ~= nil and source >= 0 then
            local absent = tonumber(missing:sub(math.floor(source / 4) + 1, math.floor(source / 4) + 1), 16) or 0
            entry.excluded[bone] = bit.band(absent, 2 ^ (source % 4)) ~= 0
            if limbCut > 0 then
                local hidden = tonumber(limbMask:sub(math.floor(source / 4) + 1, math.floor(source / 4) + 1), 16) or 0
                entry.excluded[bone] = entry.excluded[bone] or not validLimbMask or bit.band(hidden, 2 ^ (source % 4)) ~= 0
            end
            if validMask then
                local digit = tonumber(mask:sub(math.floor(source / 4) + 1, math.floor(source / 4) + 1), 16) or 0
                exposed = bit.band(digit, 2 ^ (source % 4)) ~= 0
            else
                -- Compatibility with corpses cut before the updated mask loaded.
                exposed = owner.gib_bone_to_hide and owner.gib_bone_to_hide[source] ~= nil or false
                if not exposed and owner:GetNWInt("LambdaGore_ServerLimbCut", 0) == 0 then
                    local scale = owner:GetManipulateBoneScale(source)
                    exposed = scale and scale:LengthSqr() < 0.000001 or false
                end
            end
        end
        if entry.excluded[bone] then exposed = false end
        if headOnly and exposed then
            local ancestor, headBone = bone, false
            for _ = 1, model:GetBoneCount() do
                if model:GetBoneName(ancestor) == "ValveBiped.Bip01_Head1" then headBone = true break end
                ancestor = model:GetBoneParent(ancestor)
                if ancestor == nil or ancestor < 0 then break end
            end
            exposed = headBone
        end
        entry.visible[bone] = exposed
        if exposed then entry.visibleCount = entry.visibleCount + 1 end
    end
    -- Reveal one immediate parent for each exposed bone, without recursively
    -- exposing the entire spine up to the root.
    local parents = {}
    for bone, visible in pairs(entry.visible) do
        if visible and not headOnly then
            local parent = model:GetBoneParent(bone)
            if parent and parent >= 0 and not entry.excluded[parent] then parents[parent] = true end
        end
    end
    for parent in pairs(parents) do
        if not entry.visible[parent] then entry.visible[parent] = true entry.visibleCount = entry.visibleCount + 1 end
    end
    -- Apply this after parent expansion too, so old masks and a visible toe
    -- cannot make the foot reappear on an existing skeleton.
    for bone = 0, model:GetBoneCount() - 1 do
        local name = model:GetBoneName(bone) or ""
        if entry.visible[bone] and (name:match("^ValveBiped%.Bip01_[RL]_Foot") or name:match("^ValveBiped%.Bip01_[RL]_Toe")) then
            entry.visible[bone] = false
            entry.visibleCount = entry.visibleCount - 1
        end
    end
    entry.collapseParents = {}
    for bone = 0, model:GetBoneCount() - 1 do
        if not entry.visible[bone] then
            local parent = model:GetBoneParent(bone)
            for _ = 1, model:GetBoneCount() do
                if parent == nil or parent < 0 then break end
                if entry.visible[parent] then entry.collapseParents[bone] = parent break end
                parent = model:GetBoneParent(parent)
            end
        end
    end
end

local function ApplySkeletonPose(model, entry)
    for bone, parent in pairs(entry.collapseParents or {}) do
        local matrix, anchor = entry.matrices[bone], entry.matrices[parent]
        if matrix and anchor then matrix:Set(anchor) matrix:SetScale(vector_origin) end
    end
    for bone, pose in pairs(entry.matrices) do model:SetBoneMatrix(bone, pose) end
end

local function ReadPhysicsPoses(owner, entry)
    local header = owner:GetNWString("LambdaGore_SkeletonPoseHeader", "")
    if header == "" or header == entry.poseHeader then return end
    if entry.poseRetryHeader == header and CurTime() < (entry.poseRetryAt or 0) then return end
    entry.poseRetryHeader, entry.poseRetryAt = header, CurTime() + 0.1
    local revision, chunks, checksum = header:match("^(%d+)/(%d+)/(%d+)$")
    chunks = tonumber(chunks)
    if not revision or not chunks or chunks < 1 or chunks > 512 then return end
    local parts = {}
    for index = 1, chunks do
        local part = owner:GetNWString("LambdaGore_SkeletonPose" .. index, "")
        if #part == 0 or #part > 180 or (index < chunks and #part ~= 180) then return end
        parts[index] = part
    end
    local payload = table.concat(parts)
    if util.CRC(payload) ~= checksum then return end
    local data = util.JSONToTable(payload)
    if not istable(data) or data.version ~= 2 or data.model ~= owner:GetModel() or data.count ~= owner:GetBoneCount()
        or not istable(data.poses) or #data.poses > 1024 then return end
    local poses = {}
    for _, row in ipairs(data.poses) do
        if not istable(row) or #row ~= 8 then return end
        for _, value in ipairs(row) do
            if not isnumber(value) or value ~= value or math.abs(value) >= 1000000 then return end
        end
        if row[1] % 1 ~= 0 or row[1] < 0 or row[1] >= data.count or poses[row[1]]
            or row[2] % 1 ~= 0 or row[2] < 0 or row[2] >= owner:GetPhysicsObjectCount() then return end
        poses[row[1]] = {physics = row[2], offset = Vector(row[3], row[4], row[5]), angles = Angle(row[6], row[7], row[8])}
    end
    entry.physicsPoses, entry.poseHeader = poses, header
end

-- Calibrate against the intact CLIENT render rig before the delayed shock cut.
-- A physics body's transform is not necessarily the render bone's transform;
-- zeroing their relative rotation can turn the skull down into the neck.
local function CaptureShockHeadPose(owner)
    if not owner:GetNWBool("LambdaGore_ShockDeath", false) or owner:IsNPC() or owner:IsDormant() then return end
    if HasLayer(owner) and owner:GetNWBool("LambdaGore_SkeletonHeadOnly", false) then return end
    local head = owner:LookupBone("ValveBiped.Bip01_Head1")
    if head == nil or head < 0 then return end
    local scale = owner:GetManipulateBoneScale(head)
    if not scale or scale:LengthSqr() < 0.000001 then return end
    local physicsIndex
    for index = 0, owner:GetPhysicsObjectCount() - 1 do
        if owner:TranslatePhysBoneToBone(index) == head then physicsIndex = index break end
    end
    local physics = physicsIndex ~= nil and owner:GetPhysicsObjectNum(physicsIndex)
    if not IsValid(physics) then return end
    owner:SetupBones()
    local poses = {}
    for bone = 0, owner:GetBoneCount() - 1 do
        local ancestor = bone
        for _ = 1, owner:GetBoneCount() do
            if ancestor == head then
                local matrix = owner:GetBoneMatrix(bone)
                if matrix and matrix:GetScale():LengthSqr() > 0.000001 then
                    local offset, angles = WorldToLocal(matrix:GetTranslation(), matrix:GetAngles(), physics:GetPos(), physics:GetAngles())
                    poses[bone] = {physics = physicsIndex, offset = offset, angles = angles}
                end
                break
            end
            ancestor = owner:GetBoneParent(ancestor)
            if ancestor == nil or ancestor < 0 then break end
        end
    end
    if not poses[head] then return end
    return {model = owner:GetModel(), poses = poses}
end

local function DrawLayer(owner, entry, flags, captureOnly)
    if not IsValid(owner) or not ExperimentalEnabled(owner) or entry.drawing or owner:IsDormant() then return end
    local fallback = (owner:GetNWBool("LambdaGore_ShockDeath", false) or owner:GetNWBool("LambdaGore_ShockSkeleton", false))
        and "models/charple/charple1_sheet" or "models/flesh"
    local material = owner:GetNWString("LambdaGore_SkeletonMaterial", fallback)
    if material == "__native" then material = "" end
    if entry.material ~= material then
        entry.model:SetMaterial(material)
        entry.material = material
    end
    UpdateVisibility(owner, entry)
    ReadPhysicsPoses(owner, entry)
    entry.drawing = true
    local saved = entry.scales
    local previousRender = entry.model.RenderOverride
    local previousScope = owner.goremod_uncut_bonemerge
    local liveNPC = owner:IsNPC()
    -- Server ragdolls have no client PhysObj instances. Rebuild their intact
    -- render pose locally instead of looking up physics that only exists on
    -- the server. Scope the operation to this hidden-layer draw and restore
    -- every flesh scale before returning to the engine.
    local nativePose = liveNPC or owner:GetPhysicsObjectCount() == 0
    if nativePose then owner.goremod_uncut_bonemerge = true end
    local function Unscale(bone)
        local scale = owner:GetManipulateBoneScale(bone)
        if scale and scale:LengthSqr() < 0.000001 then
            saved[bone] = Vector(scale.x, scale.y, scale.z)
            owner:ManipulateBoneScale(bone, unit)
        end
    end
    local ok, message = pcall(function()
        if nativePose then for bone = 0, owner:GetBoneCount() - 1 do Unscale(bone) end end
        owner:InvalidateBoneCache()
        owner:SetupBones()
        -- Never derive exposed ragdoll bones from a flesh matrix that has
        -- already been collapsed to its wound anchor.
        for bone = 0, entry.model:GetBoneCount() - 1 do
            local source = owner:LookupBone(entry.model:GetBoneName(bone))
            local native = source ~= nil and source >= 0 and owner:GetBoneMatrix(source)
            local calibrated = shockHeadPoses[owner]
            local headPose = calibrated and calibrated.model == owner:GetModel()
                and owner:GetNWBool("LambdaGore_SkeletonHeadOnly", false) and calibrated.poses[source]
            local captured = entry.visible[bone] and (headPose or (entry.physicsPoses and entry.physicsPoses[source]))
            local physics = captured and owner:GetPhysicsObjectNum(captured.physics)
            if captured and IsValid(physics) then
                local position, angles = LocalToWorld(captured.offset, captured.angles, physics:GetPos(), physics:GetAngles())
                local pose = entry.matrices[bone] or Matrix()
                pose:SetTranslation(position)
                pose:SetAngles(angles)
                local size = owner.GetModelScale and owner:GetModelScale() or 1
                pose:SetScale(Vector(size, size, size))
                entry.matrices[bone] = pose
            elseif native then
                local pose = entry.matrices[bone] or Matrix()
                pose:Set(native)
                if entry.visible[bone] then
                    -- A freshly cut head can still have a zero scale in the
                    -- body's cached matrix. Never inherit that hidden scale.
                    if nativePose and native:GetScale():LengthSqr() < 0.000001 then
                        local size = owner.GetModelScale and owner:GetModelScale() or 1
                        pose:SetScale(Vector(size, size, size))
                    end
                else pose:SetScale(vector_origin) end
                entry.matrices[bone] = pose
            else entry.matrices[bone] = nil end
        end
        entry.model:InvalidateBoneCache()
        entry.model:SetupBones()
        ApplySkeletonPose(entry.model, entry)
        if not captureOnly then
            -- This call starts in PostDrawOpaqueRenderables, outside the
            -- entity's native draw. Do not dispatch our RenderOverride again:
            -- its recursion guard would suppress the actual model rendering.
            entry.model.RenderOverride = nil
            entry.model:DrawModel()
        end
    end)
    -- Restore even if a model/addon raises an error while drawing the layer.
    if IsValid(entry.model) then entry.model.RenderOverride = previousRender end
    if IsValid(owner) and nativePose then
        for bone, scale in pairs(saved) do owner:ManipulateBoneScale(bone, scale) saved[bone] = nil end
        owner.goremod_uncut_bonemerge = previousScope
        owner:InvalidateBoneCache()
    end
    entry.drawing = false
    entry.failure = not ok and tostring(message) or nil
    if not ok and entry.lastError ~= message then
        entry.lastError = message
        ErrorNoHalt("[Lambda Gore] Charple layer: " .. tostring(message) .. "\n")
    end
    if ok and not captureOnly then entry.draws = (entry.draws or 0) + 1 end
    if not captureOnly and not entry.reportedDraw then
        entry.reportedDraw = true
        print("[Lambda Gore] Primeiro desenho do esqueleto: servidor=" .. tostring(entry.serverModel) .. ", ossos=" .. tostring(entry.model:GetBoneCount()) .. ", resultado=" .. tostring(entry.failure or "OK"))
    end
end

local function Create(owner)
    local serverModel = owner:GetNWBool("LambdaGore_ServerSkeleton", false)
    local model
    if serverModel then
        model = owner:GetNWEntity("LambdaGore_BonemergeSkeleton")
    else
        model = ClientsideModel("models/player/skeleton.mdl", RENDERGROUP_OPAQUE)
    end
    if not IsValid(model) then return end
    print("[Lambda Gore] Esqueleto recebido no cliente: " .. tostring(model) .. ", servidor=" .. tostring(serverModel))
    model:SetSkin(2)
    model.goremod_ignore_dismemberment = true
    model.no_gibs, model.no_limb, model.nogap = true, true, true
    model:SetParent(owner)
    model:SetLocalPos(vector_origin)
    model:SetLocalAngles(angle_zero)
    model:AddEffects(EF_BONEMERGE)
    -- Draw explicitly after opaque bodies: attached client models can be
    -- culled with their parent's collapsed flesh bounds.
    model:SetNoDraw(true)
    model:DrawShadow(false)
    model:SetRenderOrigin(owner:GetPos())
    local mins, maxs = owner:WorldSpaceAABB()
    model:SetRenderBoundsWS(mins, maxs)
    model:SetupBones()
    local entry = {model = model, serverModel = serverModel, ownerModel = owner:GetModel(), scales = {}, matrices = {}, visible = {}}
    entry.poseCallback = model:AddCallback("BuildBonePositions", function(entity)
        if entry.drawing then ApplySkeletonPose(entity, entry) end
    end)
    model.RenderOverride = function(_, flags) DrawLayer(owner, entry, flags) end
    -- Diagnostic: show all bones, including parts still covered by flesh.
    DrawLayer(owner, entry, 0, true)
    return entry
end

hook.Add("PostDrawOpaqueRenderables", "LambdaGore_DebugCharple", function(depth, skybox)
    if depth or skybox or not enabled:GetBool() or not ExperimentalEnabled() then return end
    for owner, entry in pairs(entries) do
        if IsValid(owner) and IsValid(entry.model) then DrawLayer(owner, entry, 0) end
    end
end)

hook.Add("Think", "LambdaGore_DebugCharple", function()
    if not enabled:GetBool() or not ExperimentalEnabled() then if next(entries) then Clear() end return end
    if CurTime() < nextScan then return end
    nextScan = CurTime() + 0.25
    for owner, entry in pairs(entries) do
        if not IsValid(owner) then Remove(entry) entries[owner] = nil
        elseif not IsValid(entry.model) or entry.ownerModel ~= owner:GetModel() then Remove(entry) entries[owner] = nil
        elseif not entry.serverModel and owner:GetNWBool("LambdaGore_ServerSkeleton", false) then Remove(entry) entries[owner] = nil
        else
            entry.model:SetRenderOrigin(owner:GetPos())
            local mins, maxs = owner:WorldSpaceAABB()
            entry.model:SetRenderBoundsWS(mins, maxs)
        end
    end
    for owner in pairs(candidates) do
        if not IsValid(owner) then candidates[owner] = nil
        else
            if not shockHeadPoses[owner] or shockHeadPoses[owner].model ~= owner:GetModel() then
                shockHeadPoses[owner] = CaptureShockHeadPose(owner)
            end
            if HasLayer(owner) and not owner:IsDormant() and not entries[owner] then entries[owner] = Create(owner) end
        end
    end
end)
net.Receive("LambdaGore_CharpleOnCut", function()
    local owner = net.ReadEntity()
    enabled:SetBool(true)
    nextScan = 0
    timer.Simple(0, function()
        if not IsValid(owner) or owner.goremod_ignore_dismemberment then return end
        if not ExperimentalEnabled(owner) or not HasLayer(owner) then return end
        Watch(owner)
        if not entries[owner] and not owner:IsDormant() then entries[owner] = Create(owner) end
    end)
end)
hook.Add("EntityRemoved", "LambdaGore_DebugCharple", function(owner)
    local entry = entries[owner]
    if entry then entries[owner] = nil Remove(entry) end
    candidates[owner] = nil
    shockHeadPoses[owner] = nil
end)
hook.Add("PreCleanupMap", "LambdaGore_DebugCharple", Clear)
hook.Add("ShutDown", "LambdaGore_DebugCharple", Clear)
hook.Add("OnEntityCreated", "LambdaGore_DebugCharple", function(owner) timer.Simple(0, function() Watch(owner) end) end)
hook.Add("NotifyShouldTransmit", "LambdaGore_DebugCharple", function(owner, transmitting) if transmitting then Watch(owner) end end)
timer.Simple(0, function() for _, owner in ipairs(ents.GetAll()) do Watch(owner) end end)
concommand.Add("goremod_charple_status", function()
    print("[Lambda Gore] Camada Charple ativa: " .. tostring(enabled:GetBool()))
    local total = 0
    for owner, entry in pairs(entries) do
        if IsValid(owner) then
            total = total + 1
            UpdateVisibility(owner, entry)
            local poseCount = 0
            for _ in pairs(entry.physicsPoses or {}) do poseCount = poseCount + 1 end
            print("[Lambda Gore] " .. owner:GetModel() .. ": " .. (entry.failure or "bonemerge no corpo original") .. ", desenhos=" .. (entry.draws or 0) .. ", ossos expostos=" .. (entry.visibleCount or 0) .. ", mascara=" .. tostring(entry.maskValid))
            print("[Lambda Gore] Ossos corpo=" .. tostring(owner:GetBoneCount()) .. ", esqueleto=" .. tostring(IsValid(entry.model) and entry.model:GetBoneCount()) .. ", dormente=" .. tostring(owner:IsDormant()) .. ", dados=" .. tostring(entry.mask))
            print("[Lambda Gore] Poses fisicas=" .. poseCount .. ", snapshot=" .. tostring(entry.poseHeader or "aguardando"))
            local calibrated = shockHeadPoses[owner]
            print("[Lambda Gore] Encaixe visual da cabeca=" .. tostring(calibrated ~= nil))
        end
    end
    print("[Lambda Gore] Camadas criadas=" .. total)
    local player = LocalPlayer()
    local target = IsValid(player) and player:GetEyeTrace().Entity
    if IsValid(target) then
        print("[Lambda Gore] Alvo=" .. target:GetClass() .. ", modelo=" .. tostring(target:GetModel()) .. ", camada=" .. tostring(HasLayer(target)) .. ", imune=" .. tostring(target.goremod_ignore_dismemberment))
        print("[Lambda Gore] Mascara servidor=" .. target:GetNWString("LambdaGore_SkeletonMask", "") .. target:GetNWString("LambdaGore_SkeletonMask2", "") .. ", modelo mascara=" .. target:GetNWString("LambdaGore_SkeletonModel", ""))
    end
end)
