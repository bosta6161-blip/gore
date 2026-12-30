include("gore_mod/live_limb_defs.lua")
local watched = setmetatable({}, {__mode = "k"})
-- Um callback por NPC, com uma ancoragem independente por osso oculto.
local function HideSeveredBones(ent, numbones)
    if ent.goremod_ignore_dismemberment or ent.goremod_uncut_bonemerge or ent:IsDormant() then return end
    if ent.goremod_hidden_groups_dirty or not ent.goremod_hidden_bone_groups then
        local groups = {}
        for bone, parent in pairs(ent.goremod_hidden_bone_parents or {}) do
            local group = groups[parent]
            if not group then
                local matrix = Matrix()
                matrix:SetScale(vector_origin)
                group = {bones = {}, matrix = matrix, target = Vector()}
                groups[parent] = group
            end
            group.bones[#group.bones + 1] = bone
        end
        ent.goremod_hidden_bone_groups, ent.goremod_hidden_groups_dirty = groups, false
    end
    local groups = ent.goremod_hidden_bone_groups
    -- Capture all surviving anchors before changing any hidden matrix.
    for parent, group in pairs(groups) do
        local matrix = ent:GetBoneMatrix(parent)
        local position = matrix and matrix:GetTranslation()
        group.ready = position ~= nil and position.x == position.x and position.y == position.y
            and position.z == position.z and math.abs(position.x) < math.huge
            and math.abs(position.y) < math.huge and math.abs(position.z) < math.huge
        if group.ready then
            group.target.x, group.target.y, group.target.z = position.x, position.y, position.z
        end
    end
    for _, group in pairs(groups) do
        if group.ready then
            group.matrix:SetTranslation(group.target)
            for _, bone in ipairs(group.bones) do
                if bone < numbones then
                    local name = ent:GetBoneName(bone)
                    if isstring(name) and name ~= "" and name ~= "__INVALIDBONE__" then
                        ent:SetBoneMatrix(bone, group.matrix)
                    end
                end
            end
        end
    end
end

local function EnsureCallback(ent)
    if ent.goremod_live_hide_handler == HideSeveredBones then return end
    if ent.goremod_hide_callback ~= nil then ent:RemoveCallback("BuildBonePositions", ent.goremod_hide_callback) end
    ent.goremod_hide_callback = ent:AddCallback("BuildBonePositions", HideSeveredBones)
    ent.goremod_live_hide_handler = HideSeveredBones
end

local function Watch(ent)
    if IsValid(ent) and not ent.goremod_ignore_dismemberment and (ent:IsNPC() or ent:IsNextBot()) then watched[ent] = true end
end

local function Sync(ent)
    if ent.goremod_ignore_dismemberment then return end
    local mask = ent:GetNWInt("LambdaGore_LiveCuts", 0)
    local model, count = ent:GetModel(), ent:GetBoneCount()
    if mask == 0 and ent.goremod_live_visual_mask == nil then return end
    local sameSkeleton = model == ent.goremod_live_visual_model and count == ent.goremod_live_visual_count
    if sameSkeleton and (mask == ent.goremod_live_visual_mask or (mask == 0 and ent.goremod_live_visual_mask == nil)) then return end
    -- NW values can arrive before the model/skeleton on a remote client.
    -- Do not mark this mask as applied until all referenced bones exist.
    if mask ~= 0 then
        if ent:GetBoneCount() <= 0 or ent:LookupBone("ValveBiped.Bip01_Spine") == nil then return end
        for _, group in ipairs(LambdaGoreLiveLimbs) do
            for joint, flag in ipairs(group.flags) do
                if bit.band(mask, flag) ~= 0 then
                    local bone = ent:LookupBone(group.bones[joint])
                    if bone == nil or bone < 0 then return end
                end
            end
        end
    end
    ent.goremod_live_visual_mask = mask
    ent.goremod_live_visual_model, ent.goremod_live_visual_count = model, count
    ent.gib_bone_to_hide, ent.goremod_hidden_bone_parents = {}, {}
    ent.goremod_hidden_groups_dirty = true
    for _, group in ipairs(LambdaGoreLiveLimbs) do
        for joint, flag in ipairs(group.flags) do
            if bit.band(mask, flag) ~= 0 then gib_npc_Bone_cl(ent, group.bones[joint]) end
        end
    end
    EnsureCallback(ent)
    ent:InvalidateBoneCache()
end

net.Receive( "noob_gore_gib_npc_bone", function()
    local ent = net.ReadEntity()
    local bone_id = net.ReadUInt(16)
	if not IsValid(ent) or bone_id >= ent:GetBoneCount() then
		return 
	end
	gib_npc_Bone_cl(ent,ent:GetBoneName(bone_id))
    Watch(ent)
    if ent.goremod_hidden_bone_parents then EnsureCallback(ent) end
end )
function gib_npc_Bone_cl(npc,bone_name,parent)
    if npc.goremod_ignore_dismemberment then return end
    local lookup = npc:LookupBone(bone_name)
    if lookup == nil or lookup < 0 then return end
    if npc:LookupBone("ValveBiped.Bip01_Spine") == nil then return end -- Check that this is a compatible Valve-style rig.
    if not npc.gib_bone_to_hide then npc.gib_bone_to_hide = {} end
    npc.goremod_hidden_bone_parents = npc.goremod_hidden_bone_parents or {}
    parent = parent or npc:GetBoneParent(lookup)
    if not parent or parent < 0 then return end
    local count = npc:GetBoneCount()
    local queue, visited = {lookup}, {[lookup] = true}
    for _, bone in ipairs(queue) do
        npc.gib_bone_to_hide[bone] = bone
        npc.goremod_hidden_bone_parents[bone] = parent
        for _, child in ipairs(npc:GetChildBones(bone) or {}) do
            if isnumber(child) and child >= 0 and child < count and not visited[child] then
                visited[child] = true
                queue[#queue + 1] = child
            end
        end
    end
    npc.goremod_hidden_groups_dirty = true
end

-- The event gives immediate feedback; the persistent mask also covers PVS
-- re-entry and clients joining after a limb was severed.
hook.Add("OnEntityCreated", "LambdaGore_LiveCutWatch", function(ent)
    timer.Simple(0, function() Watch(ent) end)
end)
hook.Add("NotifyShouldTransmit", "LambdaGore_LiveCutWatch", function(ent, transmitting)
    if transmitting then
        Watch(ent)
        if watched[ent] then Sync(ent) end
    end
end)
hook.Add("EntityRemoved", "LambdaGore_LiveCutWatch", function(ent) watched[ent] = nil end)
local nextSync = 0
hook.Add("Think", "LambdaGore_LiveCutSync", function()
    if CurTime() < nextSync then return end
    nextSync = CurTime() + 0.2
    for ent in pairs(watched) do
        if IsValid(ent) then
            if not ent:IsDormant() then Sync(ent) end
        else watched[ent] = nil end
    end
end)
timer.Simple(0, function()
    for _, ent in ipairs(ents.GetAll()) do Watch(ent) end
end)

