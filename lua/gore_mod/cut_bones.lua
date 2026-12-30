-- Server-owned render cuts. Physics stays on the server; clients collapse only
-- the exact removed bones to their nearest surviving parent.
if CLIENT then return end

local MAX_BONES, CHUNK_SIZE, MAX_CHUNKS = 1024, 180, 512
local function Finite(value)
    return isnumber(value) and value == value and math.abs(value) < math.huge
end

local function ValidPosition(value)
    return value and Finite(value.x) and Finite(value.y) and Finite(value.z)
end

local function ValidBone(entity, bone, count)
    if not isnumber(bone) or bone % 1 ~= 0 or bone < 0 or bone >= count then return false end
    local name = entity:GetBoneName(bone)
    return isstring(name) and name ~= "" and name ~= "__INVALIDBONE__"
end

local function KeptBone(entity, bone, count)
    if not ValidBone(entity, bone, count) then return false end
    if entity.slice_gib and entity.slice_gib[bone] ~= bone then return false end
    if entity.goremod_is_ragdoll_limb and entity.goremod_bone_to_ignore
        and entity.goremod_bone_to_ignore[bone] == bone then return false end
    local scale = entity:GetManipulateBoneScale(bone)
    return ValidPosition(scale) and scale:LengthSqr() > 0.000001
end

local function OffsetComponent(value)
    if not Finite(value) or math.abs(value) >= 1000000 then return end
    local rounded = math.Round(value, 4)
    if math.abs(rounded) < 1000000 then return rounded end
end

function goremod_BeginBodyBoneCut(entity, root)
    if not IsValid(entity) then return end
    local count = math.min(entity:GetBoneCount(), MAX_BONES)
    if not KeptBone(entity, root, count) then return end
    -- Recreated native limbs inherit old cuts. Do not recapture their already
    -- removed roots from the relocated hidden physics skeleton.
    for _, group in ipairs(entity.goremod_body_cut_groups or {}) do
        if group.bones[root] then return end
    end
    -- No pose or physics object is needed to identify a surviving parent.
    local anchor = entity:GetBoneParent(root)
    local found = false
    for _ = 1, count do
        if not isnumber(anchor) or anchor < 0 or anchor == root then break end
        if KeptBone(entity, anchor, count) then found = true break end
        anchor = entity:GetBoneParent(anchor)
    end
    if not found then return end
    -- Collapse to the surviving parent itself, including nonphysical parents.
    -- A saved wound offset leaves removed helpers away from that parent.
    return {root = root, anchor = anchor, offset = Vector(0, 0, 0),
        physicsFrame = false, count = count, model = entity:GetModel(), bones = {}}
end

function goremod_RecordBodyCutBone(cut, bone)
    if istable(cut) and isnumber(bone) and bone % 1 == 0 and bone >= 0 and bone < cut.count then
        cut.bones[bone] = true
    end
end

function goremod_NetworkBodyBoneCuts(entity)
    if not IsValid(entity) then return false end
    local count = math.min(entity:GetBoneCount(), MAX_BONES)
    local payloadGroups, owned = {}, {}
    for _, group in ipairs(entity.goremod_body_cut_groups or {}) do
        if KeptBone(entity, group.anchor, count) and ValidPosition(group.offset) then
            local x, y, z = OffsetComponent(group.offset.x), OffsetComponent(group.offset.y), OffsetComponent(group.offset.z)
            if x ~= nil and y ~= nil and z ~= nil then
                local bones = {}
                for bone = 0, count - 1 do
                    if group.bones[bone] and bone ~= group.anchor and not owned[bone]
                        and ValidBone(entity, bone, count) then
                        bones[#bones + 1], owned[bone] = bone, true
                    end
                end
                if #bones > 0 then
                    payloadGroups[#payloadGroups + 1] = {group.anchor, x, y, z, bones, group.physicsFrame == true}
                end
            end
        end
    end
    local payload = util.TableToJSON({model = entity:GetModel(), count = count, groups = payloadGroups})
    if not isstring(payload) or #payload == 0 or #payload > CHUNK_SIZE * MAX_CHUNKS then return false end
    if payload == entity.goremod_body_cut_payload then return true end
    local chunks = math.ceil(#payload / CHUNK_SIZE)
    for index = 1, chunks do
        entity:SetNWString("LambdaGore_BodyCuts" .. index, payload:sub((index - 1) * CHUNK_SIZE + 1, index * CHUNK_SIZE))
    end
    local revision = (entity.goremod_body_cut_revision or 0) + 1
    entity:SetNWString("LambdaGore_BodyCutsHeader", revision .. "/" .. chunks .. "/" .. util.CRC(payload))
    for index = chunks + 1, entity.goremod_body_cut_chunks or 0 do
        entity:SetNWString("LambdaGore_BodyCuts" .. index, "")
    end
    entity.goremod_body_cut_revision, entity.goremod_body_cut_chunks = revision, chunks
    entity.goremod_body_cut_payload = payload
    return true
end

function goremod_FinishBodyBoneCut(entity, cut)
    if not IsValid(entity) or not istable(cut) or entity:GetModel() ~= cut.model then return end
    local groups = entity.goremod_body_cut_groups or {}
    for index = #groups, 1, -1 do
        local group, any = groups[index], false
        for bone in pairs(group.bones) do
            if cut.bones[bone] then group.bones[bone] = nil else any = true end
        end
        if not any then table.remove(groups, index) end
    end
    local any = next(cut.bones) ~= nil
    if any then groups[#groups + 1] = cut end
    entity.goremod_body_cut_groups = groups
    if any then goremod_NetworkBodyBoneCuts(entity) end
end

function goremod_TransferBodyBoneCuts(source, target)
    if not IsValid(source) or not IsValid(target) or source:GetModel() ~= target:GetModel() or not target.slice_gib then return end
    local groups = {}
    for _, previous in ipairs(source.goremod_body_cut_groups or {}) do
        if target.slice_gib[previous.anchor] == previous.anchor then
            local bones = {}
            for bone in pairs(previous.bones) do
                if target.slice_gib[bone] == bone then bones[bone] = true end
            end
            if next(bones) then
                groups[#groups + 1] = {root = previous.root, anchor = previous.anchor,
                    offset = Vector(previous.offset.x, previous.offset.y, previous.offset.z),
                    physicsFrame = previous.physicsFrame, bones = bones}
            end
        end
    end
    target.goremod_body_cut_groups = groups
end
