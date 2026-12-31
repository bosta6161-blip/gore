include("gore_mod/live_limb_defs.lua")
local watched = setmetatable({}, {__mode = "k"})
-- Um callback por NPC, com uma ancoragem independente por osso oculto.
local function HideSeveredBones(ent, numbones)
	for i = 0, numbones - 1 do
		local parent = ent.goremod_hidden_bone_parents[i]
		if parent ~= nil then
			local mat = ent:GetBoneMatrix(i)
			local parentMat = ent:GetBoneMatrix(parent)
			if mat and parentMat then
				mat:Scale(vector_origin)
				mat:SetTranslation(parentMat:GetTranslation())
				ent:SetBoneMatrix(i, mat)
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
    if IsValid(ent) and (ent:IsNPC() or ent:IsNextBot()) then watched[ent] = true end
end

local function Sync(ent)
    local mask = ent:GetNWInt("LambdaGore_LiveCuts", 0)
    if mask == ent.goremod_live_visual_mask or (mask == 0 and ent.goremod_live_visual_mask == nil) then return end
    ent.goremod_live_visual_mask = mask
    ent.gib_bone_to_hide, ent.goremod_hidden_bone_parents = {}, {}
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
    local lookup = npc:LookupBone(bone_name)
    if lookup == nil or lookup < 0 then return end
    if npc:LookupBone("ValveBiped.Bip01_Spine") == nil then return end -- Check that this is a compatible Valve-style rig.
	if !npc.gib_bone_to_hide then npc.gib_bone_to_hide = {} end
    npc.goremod_hidden_bone_parents = npc.goremod_hidden_bone_parents or {}
    local bone_id = npc:LookupBone(bone_name) --get bone id from bone name
    parent = parent or npc:GetBoneParent(bone_id)
    if parent < 0 then return end
			
	npc.gib_bone_to_hide[bone_id] = bone_id
    npc.goremod_hidden_bone_parents[bone_id] = parent
    local children = npc:GetChildBones(bone_id)
    for k, v in pairs(children) do --no more shit code
		local bone_children_name = npc:GetBoneName( v )
        gib_npc_Bone_cl(npc,bone_children_name,parent)
    end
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
        if IsValid(ent) then Sync(ent) else watched[ent] = nil end
    end
end)
timer.Simple(0, function()
    for _, ent in ipairs(ents.GetAll()) do Watch(ent) end
end)

