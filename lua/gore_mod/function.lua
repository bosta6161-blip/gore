if CLIENT then return end

local ENT = FindMetaTable("Entity")
include("gore_mod/cut_bones.lua")
include("gore_mod/skeleton.lua")
include("gore_mod/skeleton_pose.lua")
include("gore_mod/hidden_limb_physics.lua")
util.AddNetworkString( "noob_gore_gib_npc_bone" )
util.AddNetworkString( "noob_gore_aids" )
util.AddNetworkString( "goremod_ThinkFlinch" )
util.AddNetworkString("LambdaGore_CharpleOnCut")

function goremod_ShouldSuppressBlood(entity, damage)
    if entity and entity.goremod_shock_death then return true end
    if not damage then return false end
    return damage.no_blood == true or damage.stunstick == true
        or bit.band(tonumber(damage.dmg_type) or 0, DMG_SHOCK) ~= 0
end

function goremod_NotifyCharpleCut(entity, damage)
    if not IsValid(entity) or entity.goremod_ignore_dismemberment then return end
    if not goremod_ShouldExposeSkeleton(damage, entity) then return end
    goremod_SetSkeletonAppearance(entity, damage)
    goremod_SpawnBonemergeSkeleton(entity)
    entity:SetNWBool("LambdaGore_DebugCharple", true)
    net.Start("LambdaGore_CharpleOnCut")
    net.WriteEntity(entity)
    net.SendPVS(entity:GetPos())
end

gib_PhysBone_RAGDOLLS = gib_PhysBone_RAGDOLLS or {}
limb_ragdoll_count = limb_ragdoll_count or {}
goremod_gib_count = goremod_gib_count or {}
gore_mod_slice_damege = {
	1,
	4,
	1024
}
function gore_mod_GetClosestPhysBone(ragdoll,dmg_data)
	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	end
    local tr = util.TraceLine({
        start = dmg_data.dmg_pos,
        endpos = dmg_data.dmg_pos + dmg_data.dmg_force:GetNormalized() * 256,
        mask = MASK_SHOT,
        filter = function(ent) return ent == ragdoll end
    })
	-- O trace pode atingir o mundo ou um osso removido; use apenas ossos ativos.
	local hit = tr and tr.PhysicsBone
	local bone = hit and ragdoll:TranslatePhysBoneToBone(hit)
	if not tr or tr.Entity ~= ragdoll or not hit or hit < 0
		or ragdoll.gib_bone[hit] == hit
		or (ragdoll.goremod_bone_to_ignore and ragdoll.goremod_bone_to_ignore[bone] == bone) then
		tr = tr or {}
		tr.PhysicsBone = gore_mod_GetClosestPhysBone_on_ragdoll(ragdoll, dmg_data.dmg_pos)
	end
	return tr
end
function gore_mod_GetClosestPhysBone_on_ragdoll(ragdoll,pos)
	if not IsValid(ragdoll) or not pos then return nil end
	local closest_distance = math.huge
	local closest_bone
    local closestSkeleton = math.huge

	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	end
	if !ragdoll.goremod_bone_to_ignore then
		ragdoll.goremod_bone_to_ignore = {} 
	end
	for i=0, ragdoll:GetPhysicsObjectCount()-1 do
		local bone = ragdoll:TranslatePhysBoneToBone(i)
        if goremod_IsExposedSkeletonPhysics(ragdoll, i) then
            local physics = ragdoll:GetPhysicsObjectNum(i)
            if IsValid(physics) then closestSkeleton = math.min(closestSkeleton, physics:GetPos():DistToSqr(pos)) end
        end
		
		if bone and bone >= 0 and ragdoll.gib_bone[i] ~= i and ragdoll.goremod_bone_to_ignore[bone] ~= bone then
			local phys = ragdoll:GetPhysicsObjectNum(i)
			
			if IsValid(phys) and pos then
				local distance = phys:GetPos():DistToSqr(pos)
				
				if distance < closest_distance then
					closest_distance = distance
					closest_bone = i
				end
			end
		end
	end
    if closestSkeleton <= closest_distance then return nil end
	return closest_bone
end
function gore_mod_colideBone(ragdoll, phys_bone)
    if not IsValid(ragdoll) or not isnumber(phys_bone) or phys_bone < 0
        or phys_bone % 1 ~= 0 or phys_bone >= ragdoll:GetPhysicsObjectCount() then return end
    goremod_ApplyRagdollBonePhysics(ragdoll, phys_bone)
end

local function IsRemovedPhysBone(ragdoll, physBone)
	if not IsValid(ragdoll) or not ragdoll:IsRagdoll() or not physBone or physBone < 0 then return false end
    if goremod_IsExposedSkeletonPhysics(ragdoll, physBone) then return false end
	if ragdoll.gib_bone and ragdoll.gib_bone[physBone] == physBone then return true end
	local bone = ragdoll:TranslatePhysBoneToBone(physBone)
	if not bone or bone < 0 then return false end
	return (ragdoll.goremod_bone_to_ignore and ragdoll.goremod_bone_to_ignore[bone] == bone)
		or (ragdoll.slice_gib and ragdoll.slice_gib[bone] ~= bone) or false
end

hook.Add("PhysgunPickup", "LambdaGore_IgnoreRemovedBones", function(ply, ent)
	if not IsValid(ply) or not IsValid(ent) or not ent:IsRagdoll() then return end
	if not ent.gib_bone and not ent.goremod_bone_to_ignore and not ent.slice_gib then return end
	local trace = ply:GetEyeTrace()
	if trace.Entity == ent and IsRemovedPhysBone(ent, trace.PhysicsBone) then return false end
	-- NÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â£o retorne true: permissÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Âµes de outros addons continuam sendo respeitadas.
end)

hook.Add("OnPhysgunFreeze", "LambdaGore_DontFreezeRemovedBones", function(_, phys, ent)
	if not IsValid(phys) or not IsValid(ent) or not ent:IsRagdoll() then return end
	if not ent.gib_bone and not ent.goremod_bone_to_ignore and not ent.slice_gib then return end
	for i = 0, ent:GetPhysicsObjectCount() - 1 do
		if ent:GetPhysicsObjectNum(i) == phys then
			if IsRemovedPhysBone(ent, i) then return false end
			return
		end
	end
end)

function gore_mod_gib_PhysBone(ragdoll,bone_name,dmg_data,cut_state)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return false end
    if not IsValid(ragdoll) or not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then return end
    local bone_id = ragdoll:LookupBone(bone_name)
    if not bone_id or bone_id <= 0 then return end
    local top_cut = cut_state == nil
    if top_cut then cut_state = goremod_BeginBodyBoneCut(ragdoll, bone_id) or false end
    dmg_data = dmg_data or {}
    if top_cut and dmg_data.goremod_skeleton_allowed == nil then
        dmg_data.goremod_skeleton_allowed = goremod_ShouldExposeSkeleton(dmg_data, ragdoll)
    end
    if top_cut then dmg_data.goremod_skeleton_exposed = false end
    if top_cut and dmg_data.goremod_skeleton_allowed then goremod_PlanSkeletonExposure(ragdoll, bone_id, dmg_data) end
    if top_cut and dmg_data.goremod_skeleton_allowed and goremod_CaptureSkeletonPose then goremod_CaptureSkeletonPose(ragdoll, bone_id) end
    if goremod_CaptureGapPose then goremod_CaptureGapPose(ragdoll, bone_name, dmg_data) end
    if !ragdoll.gib_bone then ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll) end
    local noBlood = goremod_ShouldSuppressBlood(ragdoll, dmg_data)
    if not noBlood then ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone_id), ragdoll:GetAngles(), ragdoll) end
    if ragdoll.goremod_is_ragdoll_limb then
        -- Limb rendering belongs to the client; keep server bone transforms
        -- intact for pose capture, wound caps and subsequent tool cuts.
        ragdoll.goremod_bone_to_ignore = ragdoll.goremod_bone_to_ignore or {}
        ragdoll.goremod_bone_to_ignore[bone_id] = bone_id
    else
        ragdoll:ManipulateBoneScale(bone_id, Vector(0, 0, 0))
    end
    goremod_RecordBodyCutBone(cut_state, bone_id)
    if dmg_data.goremod_skeleton_allowed and goremod_MarkSkeletonBone(ragdoll, bone_id, dmg_data) then
        dmg_data.goremod_skeleton_exposed = true
    end
    -- Helpers can alias their parent's physics index. Only an exact physical
    -- joint owns constraints/collisions; its visual descendants still collapse.
    local PhysBone = goremod_GetSlicePhysBone(ragdoll, bone_id)
    local ObjectNum = isnumber(PhysBone) and PhysBone >= 0 and ragdoll:GetPhysicsObjectNum(PhysBone)
			
    -- Render bones do not always have a physics object. Still hide their
    -- descendants, but only spawn chunks/remove constraints for valid physics.
    if IsValid(ObjectNum) and ragdoll.gib_bone[PhysBone] ~= PhysBone then
        if dmg_data.slice == false then
            hook.Call("noob_gore_on_gib_destroid", nil, ragdoll, bone_name, dmg_data)
            if not noBlood then ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone_id), ragdoll:GetAngles(), ragdoll) end
        end
        ragdoll.gib_bone[PhysBone] = PhysBone
		--print(PhysBone.."is gib")
        gore_mod_colideBone(ragdoll,PhysBone)
    end


    local children = ragdoll:GetChildBones(bone_id)
	for _, child in ipairs(children) do  --no more shit code
		local bone_children_name = ragdoll:GetBoneName(child)
		gore_mod_gib_PhysBone(ragdoll,bone_children_name,dmg_data,cut_state)
	end
    if top_cut then
        if cut_state then goremod_FinishBodyBoneCut(ragdoll, cut_state) end
        if dmg_data.goremod_skeleton_allowed and dmg_data.goremod_skeleton_exposed then
            goremod_NetworkSkeletonBones(ragdoll)
            goremod_NotifyCharpleCut(ragdoll, dmg_data)
        end
    end
end
function noob_gore_TransferBones( ragdoll1, ragdoll2 ) -- Transfers the bones of one entity to a ragdoll's physics bones (modified version of some of RobotBoy655's code)
	if !IsValid( ragdoll1 ) or !IsValid( ragdoll2 ) then return end
	for i = 0, ragdoll2:GetPhysicsObjectCount() - 1 do
		local bone = ragdoll2:GetPhysicsObjectNum( i )
		local bone2 = not ragdoll1:IsNPC() and ragdoll1:GetPhysicsObjectNum( i )
        -- Initialize the complete connected skeleton once at spawn. Skipping
        -- hidden bodies here would stretch joints toward the model's rest pose.
		if IsValid(bone) then
            local pos, ang
            if IsValid(bone2) then
                pos, ang = bone2:GetPos(), bone2:GetAngles()
            else
                local sourceBone = ragdoll2:TranslatePhysBoneToBone(i)
                if isnumber(sourceBone) and sourceBone >= 0 then pos, ang = ragdoll1:GetBonePosition(sourceBone) end
            end
			if ( pos ) then bone:SetPos( pos,true ) end
			if ( ang ) then bone:SetAngles( ang ) end
		end
	end
end

function gore_mod_make_gibs(model,position,dmg_data,meat,options)
	dmg_data = dmg_data or {}
    options = options or {}
    if dmg_data.goremod_shock_head_gibs then
        options = table.Copy(options)
        options.material = "models/charple/charple1_sheet"
    end
	-- Neste modo nenhum fragmento fÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â­sico ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â© criado no servidor.
	local clientside = GetConVar("goremod_gibs_clientside")
	if clientside and clientside:GetBool() then
		goremod_QueueClientGib(model, position, dmg_data, meat, options)
		return
	end
    local ragdollGib = options.ragdoll == true
    local gib = ents.Create(ragdollGib and "prop_ragdoll" or "gore_mod_gib_chunk")
	if not IsValid(gib) then return end
    gib.goremod_no_blood = goremod_GibHasNoBlood(dmg_data)
	gib:SetModel(model)
	gib:SetPos(position)
	gib:SetAngles(options.angles or Angle(math.Rand(-180, 180), math.Rand(-180, 180), math.Rand(-180, 180)))
    if options.scale and options.scale ~= 1 then gib:SetModelScale(options.scale, 0) end
	gib:Spawn()	
	if not IsValid(gib) then return end
    if gib.goremod_no_blood and gib.SetBloodColor then gib:SetBloodColor(DONT_BLEED) end
    if ragdollGib then
        gib.goremod_custom_gib = true
        gib:AddCallback("PhysicsCollide", function(entity, data)
            if goremod_TryStickSmallGib then
                goremod_TryStickSmallGib(entity, data, entity.bloodColor_is_YELLOW)
            end
        end)
        gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
        table.insert(goremod_gib_count, gib)
        local fade = GetConVar("goremod_gib_fade_time"):GetFloat()
        if fade >= 0 and fade < 998 then SafeRemoveEntityDelayed(gib, fade) end
    end
    if options.skin then gib:SetSkin(options.skin) end
    local phys = gib:GetPhysicsObject()

    if IsValid(phys) and dmg_data then 
		
		local impulse = goremod_GetGibVelocity(dmg_data)
        phys:AddVelocity(impulse)
        phys:AddAngleVelocity(Vector(math.Rand(-200, 200), math.Rand(-200, 200), math.Rand(-200, 200)))

        -- Newly spawned chunks should immediately participate in physics.
        phys:Wake()
        if GetConVar("goremod_gib_blood_impulse") and GetConVar("goremod_gib_blood_impulse"):GetBool() then
            phys:AddVelocity(impulse:GetNormalized() * 4)
        end
    end   
	if dmg_data.bloodColor_is_YELLOW then
		gib.bloodColor_is_YELLOW = true 
    end
	if meat == true then gib:SetMaterial( "models/flesh" ) end
    if options.material ~= nil then gib:SetMaterial(options.material) end
end 

-- A render bone can map to its parent's physics object. Only an exact
-- round trip identifies a joint that can actually be sliced independently.
function goremod_GetSlicePhysBone(ragdoll, bone)
    if not IsValid(ragdoll) or not isnumber(bone) or bone < 0 or bone % 1 ~= 0 then return end
    local count = ragdoll:GetPhysicsObjectCount()
    local physBone = ragdoll:TranslateBoneToPhysBone(bone)
    if isnumber(physBone) and physBone >= 0 and physBone < count
        and ragdoll:TranslatePhysBoneToBone(physBone) == bone
        and IsValid(ragdoll:GetPhysicsObjectNum(physBone)) then return physBone end
    -- Some custom rigs have an incomplete render-to-physics lookup. The reverse
    -- mapping still identifies the actual owner; never accept a parent's alias.
    for index = 0, count - 1 do
        if ragdoll:TranslatePhysBoneToBone(index) == bone and IsValid(ragdoll:GetPhysicsObjectNum(index)) then
            return index
        end
    end
end

-- Accept a render bone index or name; parent physics mappings do not count.
function goremod_IsPhysBone(ragdoll, bone)
    if not IsValid(ragdoll) then return false end
    if isstring(bone) then bone = ragdoll:LookupBone(bone) end
    return goremod_GetSlicePhysBone(ragdoll, bone) ~= nil
end

function gore_mod_decap_ragdoll(ragdoll,bone_name,dmg_data)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return end
    if not IsValid(ragdoll) or not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then return end
    local bone_id = ragdoll:LookupBone(bone_name)
    if not bone_id or bone_id <= 0 then return end
    if ragdoll.goremod_split_limb_roots and ragdoll.goremod_split_limb_roots[bone_id] then return end
	if GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat() <= 0 then return end
    local living = ragdoll:IsNPC()
    local PhysBone = not living and goremod_GetSlicePhysBone(ragdoll, bone_id) or nil
    if not living and PhysBone == nil then return end

	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	end
	if !ragdoll.bonegap_for_limb then
		ragdoll.bonegap_for_limb = {}
	end
	-- Verifique antes de criar: tentativas repetidas deixavam entidades sem Spawn.
	if (not living and ragdoll.gib_bone[PhysBone] == PhysBone) or ragdoll.bonegap_for_limb[bone_id] == bone_id then return end
	local ragdollGIB = ents.Create("prop_ragdoll")
    if IsValid(ragdollGIB) and IsValid(ragdoll) and ragdoll.bonegap_for_limb[bone_id] ~= bone_id then
        ragdollGIB.goremod_is_ragdoll_limb = true
    	ragdollGIB:SetModel(ragdoll:GetModel())
    	ragdollGIB:SetPos(ragdoll:GetPos()) 
        ragdollGIB:SetAngles(ragdoll:GetAngles())
        -- Keep the native ragdoll hidden until its pose and cut mask are ready.
        ragdollGIB:SetNoDraw(true)
        -- Identify the separate limb in its initial network state. Clients
        -- must receive both masks before its first native model draw.
        ragdollGIB:SetNWInt("LambdaGore_ServerLimbCut", bone_id + 1)
        ragdollGIB:SetNWInt("LambdaGore_LimbRenderVersion", 1)
        ragdollGIB:SetSkin( ragdoll:GetSkin() )
		ragdollGIB:SetColor(ragdoll:GetColor())
    	ragdollGIB:Spawn()
        if not IsValid(ragdollGIB) then return end
        if goremod_GetSlicePhysBone(ragdollGIB, bone_id) == nil then ragdollGIB:Remove() return end
        -- Limb caps are created before ApplyCorpseEffects initializes blood.
        ragdollGIB.goremod_bloodColor_is_YELLOW = ragdoll.goremod_bloodColor_is_YELLOW == true
            or (ragdoll.GetBloodColor and ragdoll:GetBloodColor() == BLOOD_COLOR_YELLOW)

		if GetConVar("goremod_Disable_ragdoll_colision"):GetBool() then
			ragdollGIB:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        end

		ragdollGIB:SetMaterial(ragdoll:GetMaterial())
		for _, group in ipairs(ragdoll:GetBodyGroups()) do
			ragdollGIB:SetBodygroup(group.id, ragdoll:GetBodygroup(group.id))
		end

		gore_mod_slice_gib(ragdollGIB,bone_name)
		noob_gore_TransferBones( ragdoll, ragdollGIB )
        gore_mod_sigma_scale(ragdollGIB)
		ragdollGIB:SetRenderMode(ragdollGIB:GetColor().a < 255 and RENDERMODE_TRANSCOLOR or RENDERMODE_NORMAL)
		ragdollGIB:DrawShadow(false)
		ragdollGIB.goremod_is_ragdoll_limb = true 

		if dmg_data then
			local PhysBone = goremod_GetSlicePhysBone(ragdollGIB, bone_id)
			local PhysicsObject = ragdollGIB:GetPhysicsObjectNum( PhysBone )
            if IsValid(PhysicsObject) then
				PhysicsObject:EnableMotion(true)
				PhysicsObject:AddVelocity((dmg_data.dmg_force or vector_origin)/18 )
                PhysicsObject:Wake()
            end	
		end
		ragdollGIB.gib_bone = {}
        goremod_TransferBodyBoneCuts(ragdoll, ragdollGIB)
        goremod_NetworkLimbBoneMask(ragdollGIB)
        goremod_TransferSkeletonBones(ragdoll, ragdollGIB, bone_id)
        if ragdoll.goremod_gap_poses then ragdollGIB.goremod_gap_poses = table.Copy(ragdoll.goremod_gap_poses) end
		if ragdoll.bonegap_for_limb then
			ragdollGIB.bonegap_for_limb = table.Copy(ragdoll.bonegap_for_limb)
		end

		table.insert(gib_PhysBone_RAGDOLLS,ragdollGIB)
		table.insert(limb_ragdoll_count, ragdollGIB)
		if ragdoll.bonegap_for_limb then
			for boneid, v in pairs(ragdoll.bonegap_for_limb) do
				local bone_name2 = ragdoll:GetBoneName(boneid)
				if boneid ~= ragdollGIB:GetBoneParent(ragdollGIB.main_bone_sigma) and boneid ~= ragdollGIB.main_bone_sigma and ragdollGIB.slice_gib[boneid] == boneid then
					local dmg_data = {
						slice = true  
					}
					gore_mod_gib_PhysBone(ragdollGIB,bone_name2,dmg_data)
					hook.Call( "noob_gore_gap", nil,ragdollGIB,ragdollGIB:GetModel(),bone_name2) --call this hook to make cap based on bone name
				end
			end
		end
		hook.Call( "noob_gore_gap_limb", nil,ragdollGIB,ragdollGIB:GetModel(),bone_name) --call this hook to make cap based on bone name
		gore_mod_ApplyCorpseEffects(ragdollGIB) 
        gore_mod_sigma_scale(ragdollGIB) -- Include inherited cuts before showing the limb.
        goremod_NetworkBodyBoneCuts(ragdollGIB)
        goremod_NetworkLimbBoneMask(ragdollGIB)
        -- Reconcile hidden and exposed bodies after placement and skeleton transfer.
        goremod_DisableHiddenPhysics(ragdollGIB)
        gore_mod_ForcePhysBonePos2(ragdollGIB)
        ragdollGIB:SetNoDraw(false)
		
		
		--ParticleEffect("blood_advisor_puncture",ragdollGIB:GetBonePosition(ragdollGIB.main_bone_sigma), ragdoll:GetAngles(), self)  
		if GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat() < 998 then
			timer.Simple(GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat(), function()
				if IsValid(ragdollGIB) then
					ragdollGIB:Remove()
				end
			end)	
		end
        ragdoll.goremod_split_limb_roots = ragdoll.goremod_split_limb_roots or {}
        ragdoll.goremod_split_limb_roots[bone_id] = true
        return ragdollGIB
	end
end 


function goremod_gib_corpse_and_limbs(ragdoll,bone,dmg_data)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return 0 end
    -- Full corpses do not have main_bone_sigma; detached limbs do.
    bone = bone or ragdoll.main_bone_sigma or 0
    if not isnumber(bone) or bone % 1 ~= 0 or bone < 0 or bone >= ragdoll:GetBoneCount() then return 0 end
    dmg_data = dmg_data or {slice = true, dmg_force = vector_origin, dmg_total_damege = 0}
    -- Terminal fragmentation transfers existing skeletal pieces to its limbs.
    -- A full replacement skeleton here would duplicate the removed corpse.
    ragdoll.goremod_skeleton_no_full_remnant = true
    local main = ragdoll.main_bone_sigma or ragdoll:TranslatePhysBoneToBone(0)
    ragdoll.goremod_split_limb_roots = ragdoll.goremod_split_limb_roots or {}
    local split = ragdoll.goremod_split_limb_roots
    local visited, spawned = {}, 0
    local function Visit(parent)
        if visited[parent] then return end
        visited[parent] = true
        for _, child in ipairs(ragdoll:GetChildBones(parent) or {}) do
            if isnumber(child) and child >= 0 and child < ragdoll:GetBoneCount() and not visited[child] and not split[child] then
                local name = ragdoll:GetBoneName(child)
                local limb
                -- An extra model/root bone above the physical pelvis must not
                -- turn the whole corpse into one detached "limb".
                if child ~= main and goremod_IsPhysBone(ragdoll, child)
                    and isstring(name) and name ~= "" and name ~= "__INVALIDBONE__" then
                    limb = gore_mod_decap_ragdoll(ragdoll, name, dmg_data)
                end
                if IsValid(limb) then
                    split[child] = true
                    spawned = spawned + 1
                else
                    -- Missing caps, already-cut joints and unsupported helpers
                    -- must not prevent usable descendants from separating.
                    Visit(child)
                end
            end
        end
    end
    Visit(bone)
    return spawned
end

function gore_mod_slice_gib(ragdoll,bone_name)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return end
	if not IsValid(ragdoll) or not isstring(bone_name) then return end
	local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name
    if not bone_id or bone_id <= 0 then return end
    local PhysBone = goremod_GetSlicePhysBone(ragdoll, bone_id)
    if PhysBone == nil then return end

	if !ragdoll.slice_gib then ragdoll.slice_gib = {} end
	if !ragdoll.goremod_bone_to_ignore then ragdoll.goremod_bone_to_ignore = {} end
	if ragdoll.slice_gib[bone_id] == bone_id then
		return 
	end
	ragdoll.slice_gib[bone_id] = bone_id
	ragdoll.main_bone_sigma = bone_id
	gore_mod_sigma_children(ragdoll,bone_id)
    goremod_DetachLimbRoot(ragdoll, PhysBone)

	for i=0, ragdoll:GetPhysicsObjectCount() - 1 do -- "ragdoll" being a ragdoll entity
		local bone = ragdoll:TranslatePhysBoneToBone(i)
		if ragdoll.slice_gib[bone] ~= bone then
			ragdoll.goremod_bone_to_ignore[bone] = bone

			gore_mod_colideBone(ragdoll,i)
		end
	end
end
function gore_mod_sigma_children(ragdoll,bone_id)
    -- This mask describes the whole visual subtree, not just cuttable joints.
    -- Physics descendants can sit below helper/twist bones without physics;
    -- stopping there incorrectly classifies them as hidden and freezes them.
    for _, child in ipairs(ragdoll:GetChildBones(bone_id) or {}) do
        if isnumber(child) and child >= 0 and ragdoll.slice_gib[child] ~= child then
            ragdoll.slice_gib[child] = child
            gore_mod_sigma_children(ragdoll, child)
        end
    end
end

-- Persistent, compact server mask also covers clients joining after the cut.
-- Split long masks to keep each NW string below its 199-character limit.
function goremod_NetworkLimbBoneMask(ragdoll)
    if not IsValid(ragdoll) or not ragdoll.slice_gib or not isnumber(ragdoll.main_bone_sigma) then return end
    local mask, nibble = {}, 0
    local count = math.min(ragdoll:GetBoneCount(), 1024)
    for bone = 0, count - 1 do
        local scale = ragdoll:GetManipulateBoneScale(bone)
        local removed = ragdoll.goremod_bone_to_ignore and ragdoll.goremod_bone_to_ignore[bone] == bone
        if ragdoll.slice_gib[bone] ~= bone or removed or scale:LengthSqr() < 0.000001 then
            nibble = nibble + 2 ^ (bone % 4)
        end
        if bone % 4 == 3 or bone == count - 1 then mask[#mask + 1] = string.format("%x", nibble) nibble = 0 end
    end
    local encoded = table.concat(mask)
    ragdoll:SetNWInt("LambdaGore_ServerLimbCut", ragdoll.main_bone_sigma + 1)
    ragdoll:SetNWString("LambdaGore_ServerLimbMask2", encoded:sub(181))
    ragdoll:SetNWString("LambdaGore_ServerLimbMask", encoded:sub(1, 180))
end

function gore_mod_sigma_scale(ragdoll)
    if not IsValid(ragdoll) or not ragdoll.slice_gib then return end
    -- Seed the initial rig with unused bones already hidden. The client
    -- matrix pass keeps them at the surviving limb afterwards.
    for bone = 0, ragdoll:GetBoneCount() - 1 do
        local removed = ragdoll.goremod_bone_to_ignore
            and ragdoll.goremod_bone_to_ignore[bone] == bone
        if ragdoll.slice_gib[bone] ~= bone or removed then
            ragdoll:ManipulateBoneScale(bone, Vector(0, 0, 0))
        end
    end
    goremod_NetworkLimbBoneMask(ragdoll)
end
timer.Create( "limb_bone_timer",1, 0, function() 
	-- Limpeza reversa evita pular entradas; o limite vale uma vez por ciclo.
	for i = #limb_ragdoll_count, 1, -1 do
		if not IsValid(limb_ragdoll_count[i]) then table.remove(limb_ragdoll_count, i) end
	end
	local limit = math.max(0, GetConVar("goremod_sliced_ragdoll_limit"):GetInt())
	while #limb_ragdoll_count > limit do
		local oldest = table.remove(limb_ragdoll_count, 1)
		if IsValid(oldest) then oldest:Remove() end
	end
	-- O limite global de gibs nÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â£o precisa ser recalculado por cada entidade.
	local gibLimit = math.max(0, GetConVar("goremod_gib_limit"):GetInt())
	while #goremod_gib_count > gibLimit do
		local oldest = table.remove(goremod_gib_count, 1)
		if IsValid(oldest) then oldest:Remove() end
	end
    -- The separately spawned prop_ragdoll limbs are the primary source.
    -- Deduplicate the general damage registry so each slice updates only once.
    local updated = {}
    for _, ragdoll in ipairs(limb_ragdoll_count) do
        if IsValid(ragdoll) and ragdoll.slice_gib then
            gore_mod_ForcePhysBonePos2(ragdoll)
            updated[ragdoll] = true
        end
    end
    for i = #gib_PhysBone_RAGDOLLS, 1, -1 do
        local ragdoll = gib_PhysBone_RAGDOLLS[i]
        if not IsValid(ragdoll) then table.remove(gib_PhysBone_RAGDOLLS, i)
        elseif not updated[ragdoll] then
            if ragdoll.slice_gib then gore_mod_ForcePhysBonePos2(ragdoll)
            else gore_mod_ForcePhysBonePos(ragdoll) end
            updated[ragdoll] = true
        end
    end
end)

-- Keep the legacy per-frame loop disabled. Both corpses and slices follow
-- their surviving bodies through the shared one-second server timer above.
hook.Remove("Think", "ForcePhysbonePositions_Think_sigma")

function goremod_DisableHiddenPhysics(ragdoll)
    if not IsValid(ragdoll) then return end
    ragdoll.goremod_removed_phys_cache = nil
    for index = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local bone = ragdoll:TranslatePhysBoneToBone(index)
        if (ragdoll.gib_bone and ragdoll.gib_bone[index] == index)
            or (ragdoll.slice_gib and ragdoll.slice_gib[bone] ~= bone) then
            gore_mod_colideBone(ragdoll, index)
        end
    end
end

-- Keep old callers compatible with the current hidden-body policy.
function gore_mod_ForcePhysBonePos(ragdoll)
    if CLIENT or not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return end
    if ragdoll.slice_gib then return gore_mod_ForcePhysBonePos2(ragdoll) end
    local visible, hidden = {}, {}
    for index = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local physics = ragdoll:GetPhysicsObjectNum(index)
        if IsValid(physics) then
            if goremod_IsHiddenPhysBone(ragdoll, index) then
                hidden[#hidden + 1] = index
            else visible[index] = physics end
        end
    end
    local fallback = next(visible)
    if fallback == nil then return end
    for _, index in ipairs(hidden) do
        local bone = ragdoll:TranslatePhysBoneToBone(index)
        local anchor, visited = nil, {}
        -- Follow render parents to the nearest surviving physical body.
        while isnumber(bone) and bone >= 0 and not visited[bone] do
            visited[bone] = true
            local parent = ragdoll:TranslateBoneToPhysBone(bone)
            if visible[parent] then anchor = visible[parent] break end
            bone = ragdoll:GetBoneParent(bone)
        end
        anchor = anchor or visible[fallback]
        gore_mod_colideBone(ragdoll, index)
        ragdoll:GetPhysicsObjectNum(index):SetPos(anchor:GetPos(), true)
    end
end
function gore_mod_ForcePhysBonePos2(ragdoll)
    if CLIENT then return end
    if not IsValid(ragdoll) or not ragdoll.slice_gib or not isnumber(ragdoll.main_bone_sigma) then return end
    local main = goremod_GetSlicePhysBone(ragdoll, ragdoll.main_bone_sigma)
    local parent = main ~= nil and ragdoll:GetPhysicsObjectNum(main)
    if not IsValid(parent) then return end
    local target = parent:GetPos()
    for index = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local bone = ragdoll:TranslatePhysBoneToBone(index)
        local physics = ragdoll:GetPhysicsObjectNum(index)
        -- Include hidden bodies from later cuts inside this limb as well as
        -- the unused outer skeleton. The shared policy excludes kept bodies
        -- and any exposed skeletal physics.
        if index ~= main and isnumber(bone) and bone >= 0
            and IsValid(physics) and goremod_IsHiddenPhysBone(ragdoll, index) then
            -- Disconnect/freeze the exact hidden body before teleporting it.
            -- Exposed skeleton bodies are rejected by the shared hidden policy.
            gore_mod_colideBone(ragdoll, index)
            physics:SetPos(target, true)
        end
    end
end

function goremod_RestoreTrackedRagdolls()
    local tracked, limbs = {}, {}
    for _, ragdoll in ipairs(gib_PhysBone_RAGDOLLS) do tracked[ragdoll] = true end
    for _, ragdoll in ipairs(limb_ragdoll_count) do limbs[ragdoll] = true end
    for _, ragdoll in ipairs(ents.FindByClass("prop_ragdoll")) do
        if IsValid(ragdoll) and not ragdoll.goremod_ignore_dismemberment
            and (ragdoll.slice_gib or ragdoll.gib_bone or ragdoll.goremod_bone_to_ignore) then
            if not tracked[ragdoll] then
                gib_PhysBone_RAGDOLLS[#gib_PhysBone_RAGDOLLS + 1] = ragdoll
                tracked[ragdoll] = true
            end
            if ragdoll.slice_gib and isnumber(ragdoll.main_bone_sigma) then
                ragdoll:DrawShadow(false)
                if not limbs[ragdoll] then
                    limb_ragdoll_count[#limb_ragdoll_count + 1] = ragdoll
                    limbs[ragdoll] = true
                end
                local root = goremod_GetSlicePhysBone(ragdoll, ragdoll.main_bone_sigma)
                if root ~= nil then goremod_DetachLimbRoot(ragdoll, root) end
                gore_mod_ForcePhysBonePos2(ragdoll)
            else goremod_DisableHiddenPhysics(ragdoll) end
        end
    end
end

-- Recover slices already on the map, including those lost by older reloads.
timer.Simple(0, goremod_RestoreTrackedRagdolls)

function goremod_make_dust(ragdoll, startPos)
	-- Dissolve can remove the entity before the delayed ash effect runs.
	if not startPos and IsValid(ragdoll) then startPos = ragdoll:GetBonePosition(0) or ragdoll:GetPos() end
	if not startPos then return end
    local downTrace = util.TraceLine({
        start = startPos,
        endpos = startPos - Vector(0, 0, 200),
        filter = IsValid(ragdoll) and ragdoll or nil
    })

    if downTrace.Hit then
        local gib = ents.Create("prop_dynamic")
		if not IsValid(gib) then return end
        gib:SetModel("models/mosi/fnv/props/effects/ashpile.mdl")
		gib:SetPos(downTrace.HitPos - Vector(0,0,0.7)) 
        local ang = downTrace.HitNormal:Angle()
        ang:RotateAroundAxis(ang:Right(), -90)
		gib:SetAngles(ang + Angle(0,math.Rand(-360, 360),0))
        gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
        gib:Spawn()
		

        timer.Simple(GetConVar("goremod_gib_fade_time"):GetFloat(), function()
			if IsValid(gib) then
				gib:Remove()
			end
		end)
	end
end
function gore_mod_gib_ragdolll(ragdoll,force,Particle,damage)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return end
	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {}
	end
	if ragdoll.goremod_is_gibbed then
		return 
	end
	ragdoll.goremod_is_gibbed = true 
	for i=0, ragdoll:GetPhysicsObjectCount() - 1 do -- "ragdoll" being a ragdoll entity
		local boneid = ragdoll:TranslatePhysBoneToBone(i)
		local bone_name = ragdoll:GetBoneName(boneid)
		local phys = ragdoll:GetPhysicsObjectNum(i)

		
		
		if force == nil then
			force = Vector(math.Rand(-100, 100), math.Rand(-100, 100), math.Rand(150, 250))
		end

		local dmg_data = {
            dmg_force = force/2 + Vector(math.Rand(-3000, 3000), math.Rand(-3000, 3000), math.Rand(-3000, 3000)),
            dmg_type = damage and damage.dmg_type,
            no_blood = goremod_ShouldSuppressBlood(ragdoll, damage)
        }
			
		if IsValid(phys) and boneid >= 0 and not IsRemovedPhysBone(ragdoll, i)
            and ragdoll:GetManipulateBoneScale(boneid) ~= vector_origin then
            if not dmg_data.no_blood then ParticleEffect("blood_advisor_puncture",phys:GetPos(), ragdoll:GetAngles(), ragdoll) end
			hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,bone_name,dmg_data) --call this hook to make gibs based on bone name
		end

	end
	ragdoll:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below


    goremod_CreateSkeletonRemnant(ragdoll, damage)
	SafeRemoveEntity(ragdoll)
end

local woundMaterial = "models/noob_dev2323/gibs/l4d/master_wound_cmapmaterial"
local yellowWoundMaterial = woundMaterial .. "_yellow"
local function GapMaterialPath(path)
    return string.lower(path or ""):gsub("\\", "/"):gsub("^materials/", ""):gsub("%.vmt$", "")
end

function goremod_ApplyGapDamageMaterial(gap, owner, boneName)
    if not IsValid(gap) or not IsValid(owner) then return false end
    boneName = boneName or gap.bonename_parent
    local pose = owner.goremod_gap_poses and owner.goremod_gap_poses[boneName]
    local damage = pose and pose.damageData
    local kind = tonumber(damage and damage.dmg_type) or 0
    local charred = owner.goremod_shock_death or (damage and damage.stunstick)
        or (owner.GetMaterial and GapMaterialPath(owner:GetMaterial()) == "models/charple/charple1_sheet")
        or bit.band(kind, DMG_SHOCK) ~= 0 or bit.band(kind, DMG_BURN) ~= 0 or bit.band(kind, DMG_SLOWBURN) ~= 0
    if not charred then return false end
    gap:SetMaterial("models/charple/charple1_sheet")
    gap:SetColor(Color(255, 255, 255, 255))
    return true
end

function goremod_ApplyGapBloodMaterial(gap, owner, boneName)
    if not IsValid(gap) or not IsValid(owner) then return false end
    if goremod_ApplyGapDamageMaterial(gap, owner, boneName) then return true end
    local yellow = owner.goremod_bloodColor_is_YELLOW == true
        or (owner.GetBloodColor and owner:GetBloodColor() == BLOOD_COLOR_YELLOW)
    if not yellow then return false end
    local matched = false
    local override = GapMaterialPath(gap:GetMaterial())
    if override == woundMaterial then
        gap:SetMaterial(yellowWoundMaterial)
        matched = true
    elseif override == yellowWoundMaterial then
        matched = true
    end
    for index, material in ipairs(gap:GetMaterials() or {}) do
        -- GetMaterials is one-based, while SetSubMaterial uses zero-based slots.
        local current = gap:GetSubMaterial(index - 1)
        local path = GapMaterialPath(current and current ~= "" and current or material)
        if path == woundMaterial then
            gap:SetSubMaterial(index - 1, yellowWoundMaterial)
            matched = true
        elseif path == yellowWoundMaterial then
            matched = true
        end
    end
    -- A dedicated yellow wound material must not tint clothing/bone slots.
    -- Keep the existing color fallback for gap models using other materials.
    if not matched then gap:SetColor(Color(255, 255, 0, 255)) end
    return matched
end

function goremod_AttachGapBonemerge(cap, owner)
    if not IsValid(cap) or not IsValid(owner) then return false end
    -- Configure after Spawn: prop_dynamic initialization can reset parenting.
    cap:SetParent(owner)
    cap:SetLocalPos(vector_origin)
    cap:SetLocalAngles(angle_zero)
    cap:SetMoveType(MOVETYPE_NONE)
    cap:SetNotSolid(true)
    cap:AddEffects(EF_BONEMERGE)
    cap:AddEffects(EF_PARENT_ANIMATES)
    cap:SetTransmitWithParent(true)
    return true
end

function gore_mod_bonemerge_prop(ragdoll,model,bone_name)
	if not IsValid(ragdoll) or not isstring(model) or not file.Exists(model, "GAME") then return end
    local cap = ents.Create("prop_dynamic")
    if not IsValid(cap) then return end
    cap:SetModel(model)
    cap:SetPos(ragdoll:GetPos())
    cap:SetAngles(ragdoll:GetAngles())
    cap:Spawn()
    if not IsValid(cap) then return end
    goremod_AttachGapBonemerge(cap, ragdoll)
    cap:Activate()
    cap:DrawShadow(false)
    cap.bonename_parent = bone_name
    cap.is_gap = bone_name ~= nil
    ragdoll.bonemerge_prop = cap
    ragdoll:DeleteOnRemove(cap)
    if bone_name then
        goremod_ApplyGapBloodMaterial(cap, ragdoll)
    elseif ragdoll.goremod_bloodColor_is_YELLOW then
        cap:SetColor( Color( 255, 255, 0, 255 ))
    end
    return cap
end


concommand.Add( "ngm_debug_print_ragdoll_table", function( ply, cmd, args )
    PrintTable(gib_PhysBone_RAGDOLLS)
end )
function gore_mod_dismember_limb(ragdoll,bone_name,dmg_data)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment then return false end
	if not IsValid(ragdoll) or not istable(dmg_data) or not isstring(bone_name)
        or bone_name == "" or bone_name == "__INVALIDBONE__" then return end
	local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name
	if not bone_id or bone_id <= 0 then return end
    if ragdoll.goremod_is_gibbed or (ragdoll.bonegap_for_limb and ragdoll.bonegap_for_limb[bone_id] == bone_id) then return false end
    local physical = goremod_GetSlicePhysBone(ragdoll, bone_id)
    if physical ~= nil and ragdoll.gib_bone and ragdoll.gib_bone[physical] == physical then return false end
    dmg_data.goremod_skeleton_allowed = goremod_ShouldExposeSkeleton(dmg_data, ragdoll)
    if dmg_data.slice == true and goremod_GetSlicePhysBone(ragdoll, bone_id) == nil then return end
    -- Capture the cut point while its bone still has its original pose.
    if goremod_CaptureGapPose then goremod_CaptureGapPose(ragdoll, bone_name, dmg_data) end
    local noBlood = goremod_ShouldSuppressBlood(ragdoll, dmg_data)
    local bloodAttachment = not noBlood and goremod_CaptureBoneBlood and goremod_CaptureBoneBlood(ragdoll, bone_name)
	if !ragdoll.bonegap_for_limb then
		ragdoll.bonegap_for_limb = {}
	end

	if dmg_data.slice == true and dmg_data.nogibs ~= true then
        if ragdoll.no_limb then return false end
        local limb = gore_mod_decap_ragdoll(ragdoll,bone_name,dmg_data)
        -- Never erase the source limb if spawning the detached copy failed.
        if not IsValid(limb) then return false end
        -- Existing exposed bones now belong to the detached ragdoll. A cut
        -- must not create a second skeleton on the original body's stump.
        dmg_data.goremod_skeleton_allowed = false
	else
		if not dmg_data.no_limb_falloff and math.Rand(0, 100) < GetConVar("goremod_limb_falling_off_when_dismembering_chance"):GetFloat() then
            if not noBlood then ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone_id), ragdoll:GetAngles(), ragdoll) end
			hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,bone_name,dmg_data) --call this hook to make gibs based on bone name 
			local sigma = ragdoll:GetChildBones(bone_id)
			for k, v in pairs(sigma) do --no more shit code
				local PhysBone = goremod_GetSlicePhysBone(ragdoll, v)
				-- GetChildBones returns numeric IDs; decap expects a bone name.
				local childName = ragdoll:GetBoneName(v)
				if PhysBone and PhysBone >= 0 and isstring(childName) and childName ~= "" and childName ~= "__INVALIDBONE__"
					and IsValid(ragdoll:GetPhysicsObjectNum(PhysBone)) then
					dmg_data.slice = true 
					gore_mod_decap_ragdoll(ragdoll,childName,dmg_data)
				end
			end
		end
	end
	ragdoll.bonegap_for_limb[bone_id] = bone_id
	gore_mod_gib_PhysBone(ragdoll,bone_name,dmg_data)

	hook.Call( "noob_gore_gap", nil,ragdoll,ragdoll:GetModel(),bone_name) --call this hook to make cap based on bone name
	hook.Call( "noob_gore_make_gore_sound", nil,ragdoll,bone_name) --call this hook to make sound on bone name
    if not noBlood then hook.Call("noob_gore_make_limb_blood", nil, ragdoll, bone_name, bloodAttachment, dmg_data) end
    if ragdoll.goremod_is_ragdoll_limb then goremod_NetworkLimbBoneMask(ragdoll) end
    return true
end

function gore_mod_ApplyCorpseEffects(ragdoll)
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment or ragdoll.destructible_Corpse then
        return 
    end
    local root_health_mult = GetConVar("goremod_root_bone_health_multiplier"):GetFloat()
    local health_mult = GetConVar("goremod_limb_health_multiplier"):GetFloat()

	ragdoll.destructible_Corpse = true
    ragdoll.gore_mod_boneHealth = {}
	ragdoll.gib_start_delay = CurTime() + 1
	ragdoll.goremod_bone_to_ignore = ragdoll.goremod_bone_to_ignore or {}
    for i = 0, ragdoll:GetPhysicsObjectCount()-1 do
        local phys = ragdoll:GetPhysicsObjectNum(i)
        if IsValid(phys) then
            ragdoll.gore_mod_boneHealth[i] = phys:GetSurfaceArea()*0.25 * (( i == 0 && root_health_mult ) or health_mult)
        end
    end
	local surfaceProp = ragdoll:GetBoneSurfaceProp(0)
	if surfaceProp == "alienflesh" or surfaceProp == "antlion" or surfaceProp == "zombieflesh" then
		ragdoll.goremod_bloodColor_is_YELLOW = true 
	end	
	ragdoll:CallOnRemove("Remove_ragdoll_from_the_table_shit", function()
        table.RemoveByValue(gib_PhysBone_RAGDOLLS, ragdoll) --remove ragdoll on the table
    end)
end


/*
concommand.Add( "killyourself", function( ply, cmd, args )
	concommand.Add( "killyourself", function( ply, cmd, args )
		local tr = ply:GetEyeTrace()
		local ent = tr.Entity

		if IsValid(ent) then
			net.Start( "goremod_ThinkFlinch" )
				net.WriteEntity(ent)
				net.WriteString("ValveBiped.Bip01_Head1")
			net.Broadcast()
		end
	end )
end )
*/
