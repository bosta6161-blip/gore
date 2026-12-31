local ENT = FindMetaTable("Entity")

-- Server only. Accepts a render-bone ID or name (not a physics-bone ID).
-- Returns true for a bone with its own valid physics object;
-- false otherwise, including invalid inputs and helpers using parent physics.
function goremod_IsPhysBone(entity, bone)
    if not IsValid(entity) then return false end
    if isstring(bone) then bone = entity:LookupBone(bone) end
    if not isnumber(bone) or bone % 1 ~= 0 or bone < 0 or bone >= entity:GetBoneCount() then return false end
    local physBone = entity:TranslateBoneToPhysBone(bone)
    if not isnumber(physBone) or physBone % 1 ~= 0 or physBone < 0
        or physBone >= entity:GetPhysicsObjectCount() then return false end
    if entity:TranslatePhysBoneToBone(physBone) ~= bone
        or not IsValid(entity:GetPhysicsObjectNum(physBone)) then return false end
    return true
end

util.AddNetworkString( "noob_gore_gib_npc_bone" )
util.AddNetworkString( "noob_gore_aids" )
util.AddNetworkString( "goremod_ThinkFlinch" )

gib_PhysBone_RAGDOLLS = {}
limb_ragdoll_count = {}
goremod_gib_count = {}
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

	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	end
	if !ragdoll.goremod_bone_to_ignore then
		ragdoll.goremod_bone_to_ignore = {} 
	end
	for i=0, ragdoll:GetPhysicsObjectCount()-1 do
		local bone = ragdoll:TranslatePhysBoneToBone(i)
		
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
	return closest_bone
end
function gore_mod_colideBone(ragdoll,phys_bone)
	local colide = ragdoll:GetPhysicsObjectNum( phys_bone ) --get bone id
	if not IsValid(colide) then return end
	-- Um osso oculto não deve continuar interceptando o raio da Physics Gun.
	-- Se esse objeto já estiver sendo segurado, solte-o antes de desativá-lo.
	if colide:HasGameFlag(FVPHYSICS_PLAYER_HELD) then ragdoll:ForcePlayerDrop() end
	colide:SetContents(CONTENTS_EMPTY)
	colide:EnableCollisions(false)
	colide:SetMass(0)
	colide:EnableDrag(false )
	colide:SetMaterial("gmod_silent")
	colide:Sleep()
	colide:EnableMotion(false)
	colide:SetBuoyancyRatio(0)
	colide:AddGameFlag(1024) 
	colide:EnableGravity(false)
end

local function IsRemovedPhysBone(ragdoll, physBone)
	if not IsValid(ragdoll) or not ragdoll:IsRagdoll() or not physBone or physBone < 0 then return false end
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
	-- Não retorne true: permissões de outros addons continuam sendo respeitadas.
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

function gore_mod_gib_PhysBone(ragdoll,bone_name,dmg_data,visited)
    if not IsValid(ragdoll) or not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then return end
    local bone_id = ragdoll:LookupBone(bone_name)
    if not bone_id or bone_id <= 0 then return end
    local top = visited == nil
    visited = visited or {}
    if visited[bone_id] then return end
    visited[bone_id] = true
    dmg_data = dmg_data or {}
    ragdoll.goremod_removed_bones = ragdoll.goremod_removed_bones or {}
    ragdoll.goremod_removed_bones[bone_id] = true
    if goremod_CaptureGapPose then goremod_CaptureGapPose(ragdoll, bone_name, dmg_data) end
    if !ragdoll.gib_bone then ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll) end
	ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone_id), ragdoll:GetAngles(), ragdoll)
	ragdoll:ManipulateBoneScale(bone_id,Vector(0,0,0)) --scale the bone
    local PhysBone = ragdoll:TranslateBoneToPhysBone(bone_id)
    -- Render helpers can alias an intact parent's physics object.
    local exact = isnumber(PhysBone) and PhysBone >= 0 and PhysBone < ragdoll:GetPhysicsObjectCount()
        and ragdoll:TranslatePhysBoneToBone(PhysBone) == bone_id
    local object = exact and ragdoll:GetPhysicsObjectNum(PhysBone)
    if IsValid(object) and ragdoll.gib_bone[PhysBone] ~= PhysBone then
        if dmg_data.slice == false then
            hook.Call("noob_gore_on_gib_destroid", nil, ragdoll, bone_name, dmg_data)
        end
        ragdoll:RemoveInternalConstraint(PhysBone)
        ragdoll.gib_bone[PhysBone] = PhysBone
        gore_mod_colideBone(ragdoll, PhysBone)
    end

    local children = ragdoll:GetChildBones(bone_id)
	for _, child in ipairs(children) do  --no more shit code
		local bone_children_name = ragdoll:GetBoneName(child)
        gore_mod_gib_PhysBone(ragdoll,bone_children_name,dmg_data,visited)
	end
    if top then goremod_NetworkBodyBoneMask(ragdoll) end
end
function noob_gore_TransferBones( ragdoll1, ragdoll2 ) -- Transfers the bones of one entity to a ragdoll's physics bones (modified version of some of RobotBoy655's code)
	if !IsValid( ragdoll1 ) or !IsValid( ragdoll2 ) then return end
	for i = 0, ragdoll2:GetPhysicsObjectCount() - 1 do
		local bone = ragdoll2:GetPhysicsObjectNum( i )
		local bone2 = ragdoll1:GetPhysicsObjectNum( i )
		if ( IsValid( bone ) ) then
			local pos, ang
            local living = (ragdoll1.IsNPC and ragdoll1:IsNPC()) or (ragdoll1.IsNextBot and ragdoll1:IsNextBot())
            if not living and IsValid(bone2) then pos, ang = bone2:GetPos(), bone2:GetAngles()
            else
                local targetBone = ragdoll2:TranslatePhysBoneToBone(i)
                local name = ragdoll2:GetBoneName(targetBone)
                local sourceBone = isstring(name) and ragdoll1:LookupBone(name)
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
	-- Neste modo nenhum fragmento físico é criado no servidor.
	local clientside = GetConVar("goremod_gibs_clientside")
	if clientside and clientside:GetBool() then
		goremod_QueueClientGib(model, position, dmg_data, meat, options)
		return
	end
    local ragdollGib = options.ragdoll == true
    local gib = ents.Create(ragdollGib and "prop_ragdoll" or "gore_mod_gib_chunk")
	if not IsValid(gib) then return end
	gib:SetModel(model)
	gib:SetPos(position)
	gib:SetAngles(options.angles or Angle(math.Rand(-180, 180), math.Rand(-180, 180), math.Rand(-180, 180)))
    if options.scale and options.scale ~= 1 then gib:SetModelScale(options.scale, 0) end
	gib:Spawn()	
	if not IsValid(gib) then return end
    if ragdollGib then
        gib.goremod_custom_gib = true
        gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
        table.insert(goremod_gib_count, gib)
        local fade = GetConVar("goremod_gib_fade_time"):GetFloat()
        if fade >= 0 and fade < 998 then SafeRemoveEntityDelayed(gib, fade) end
    end
    if options.skin then gib:SetSkin(options.skin) end
    local phys = gib:GetPhysicsObject()

    if IsValid(phys) and dmg_data then 
		
		local impulse = Vector(math.Rand(-100, 100), math.Rand(-100, 100), math.Rand(10, 100)) + ((dmg_data.dmg_force or vector_origin) / 20)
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

local function LimbGapHook(event, entity, model, bone)
    -- Optional cap adapters must not strand a valid limb in SetNoDraw(true).
    local ok, message = pcall(hook.Call, event, nil, entity, model, bone)
    if not ok then ErrorNoHalt("[Lambda Gore] Limb cap: " .. tostring(message) .. "\n") end
end

function gore_mod_decap_ragdoll(ragdoll,bone_name,dmg_data)
    if not IsValid(ragdoll) or not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then return false end
    local bone_id = ragdoll:LookupBone(bone_name)
    if not bone_id or bone_id <= 0 then return false end
	if GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat() <= 0 then return false end
    local living = (ragdoll.IsNPC and ragdoll:IsNPC()) or (ragdoll.IsNextBot and ragdoll:IsNextBot())
    local PhysBone = ragdoll:TranslateBoneToPhysBone(bone_id)
    if not living then
        if not isnumber(PhysBone) or PhysBone < 0 then return false end
        if PhysBone >= ragdoll:GetPhysicsObjectCount() or ragdoll:TranslatePhysBoneToBone(PhysBone) ~= bone_id
            or not IsValid(ragdoll:GetPhysicsObjectNum(PhysBone)) then return false end
    end

	if !ragdoll.gib_bone then
		ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	end
	if !ragdoll.bonegap_for_limb then
		ragdoll.bonegap_for_limb = {}
	end
	-- Verifique antes de criar: tentativas repetidas deixavam entidades sem Spawn.
	if (not living and ragdoll.gib_bone[PhysBone] == PhysBone) or ragdoll.bonegap_for_limb[bone_id] == bone_id then return false end
	local ragdollGIB = ents.Create("prop_ragdoll")
    if IsValid(ragdollGIB) and IsValid(ragdoll) then
    	ragdollGIB:SetModel(ragdoll:GetModel())
    	ragdollGIB:SetPos(ragdoll:GetPos())
        ragdollGIB:SetAngles(ragdoll:GetAngles())
        ragdollGIB:SetNoDraw(true) 
        ragdollGIB:SetSkin( ragdoll:GetSkin() )
		ragdollGIB:SetColor(ragdoll:GetColor())
    	ragdollGIB:Spawn()
        if not IsValid(ragdollGIB) then return false end
        -- Living NPCs often expose no ragdoll PhysObjs. Resolve the actual
        -- cut joint on the newly spawned ragdoll, where its physics exists.
        local cutBone = ragdollGIB:LookupBone(bone_name)
        local cutPhysics = isnumber(cutBone) and ragdollGIB:TranslateBoneToPhysBone(cutBone)
        if not isnumber(cutBone) or cutBone <= 0 or not isnumber(cutPhysics) or cutPhysics < 0
            or cutPhysics >= ragdollGIB:GetPhysicsObjectCount()
            or ragdollGIB:TranslatePhysBoneToBone(cutPhysics) ~= cutBone
            or not IsValid(ragdollGIB:GetPhysicsObjectNum(cutPhysics)) then
            ragdollGIB:Remove()
            return false
        end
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
        noob_gore_TransferBones(ragdoll, ragdollGIB)

        gore_mod_sigma_scale(ragdollGIB)
        ragdollGIB:SetRenderMode(ragdollGIB:GetColor().a < 255 and RENDERMODE_TRANSCOLOR or RENDERMODE_NORMAL)
        ragdollGIB:DrawShadow(true)
        ragdollGIB.goremod_is_ragdoll_limb = true

		if dmg_data then
			local PhysicsObject = ragdollGIB:GetPhysicsObjectNum(cutPhysics)
            if IsValid(PhysicsObject) then
				PhysicsObject:AddVelocity((dmg_data.dmg_force or vector_origin)/18 )
                PhysicsObject:Wake()
            end	
		end
		ragdollGIB.gib_bone = {}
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
					LimbGapHook("noob_gore_gap", ragdollGIB, ragdollGIB:GetModel(), bone_name2)
				end
			end
		end
		LimbGapHook("noob_gore_gap_limb", ragdollGIB, ragdollGIB:GetModel(), bone_name)
		gore_mod_ApplyCorpseEffects(ragdollGIB)
        goremod_NetworkLimbBoneMask(ragdollGIB)
        ragdollGIB:SetNoDraw(false) 
		
		
		--ParticleEffect("blood_advisor_puncture",ragdollGIB:GetBonePosition(ragdollGIB.main_bone_sigma), ragdoll:GetAngles(), self)  
		if GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat() < 998 then
			timer.Simple(GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat(), function()
				if IsValid(ragdollGIB) then
					ragdollGIB:Remove()
				end
			end)	
		end
		return ragdollGIB
	end
    return false
end 




function gore_mod_slice_gib(ragdoll,bone_name)
	local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name

	if !ragdoll.slice_gib then ragdoll.slice_gib = {} end
	if !ragdoll.goremod_bone_to_ignore then ragdoll.goremod_bone_to_ignore = {} end
	if ragdoll.slice_gib[bone_id] == bone_id then
		return 
	end
	ragdoll.slice_gib[bone_id] = bone_id
	ragdoll.main_bone_sigma = bone_id
	gore_mod_sigma_children(ragdoll,bone_id)

	local PhysBone = ragdoll:TranslateBoneToPhysBone(bone_id)
	ragdoll:RemoveInternalConstraint(PhysBone) --remove ragdoll Constraint
	for i=0, ragdoll:GetPhysicsObjectCount() - 1 do -- "ragdoll" being a ragdoll entity
		local bone = ragdoll:TranslatePhysBoneToBone(i)
		if ragdoll.slice_gib[bone] ~= bone then
			ragdoll:RemoveInternalConstraint(i) --remove ragdoll Constraint
			ragdoll.goremod_bone_to_ignore[bone] = bone
			--gore_mod_ForcePhysBonePos2(ragdoll)

			gore_mod_colideBone(ragdoll,i)
		end
	end
end
function gore_mod_sigma_children(ragdoll,bone_id)
    -- Keep the entire visual subtree, including helpers without physics.
    for _, child in ipairs(ragdoll:GetChildBones(bone_id) or {}) do
        if isnumber(child) and child >= 0 and ragdoll.slice_gib[child] ~= child then
            ragdoll.slice_gib[child] = child
            gore_mod_sigma_children(ragdoll, child)
        end
    end
end

function goremod_NetworkLimbBoneMask(ragdoll)
    if not IsValid(ragdoll) or not ragdoll.slice_gib or not isnumber(ragdoll.main_bone_sigma) then return end
    local mask, nibble = {}, 0
    local count = math.min(ragdoll:GetBoneCount(), 1024)
    for bone = 0, count - 1 do
        local scale = ragdoll:GetManipulateBoneScale(bone)
        if ragdoll.slice_gib[bone] ~= bone or scale:LengthSqr() < 0.000001 then nibble = nibble + 2 ^ (bone % 4) end
        if bone % 4 == 3 or bone == count - 1 then mask[#mask + 1] = string.format("%x", nibble) nibble = 0 end
    end
    ragdoll:SetNWInt("LambdaGore_ServerLimbCut", ragdoll.main_bone_sigma + 1)
    local encoded = table.concat(mask)
    ragdoll:SetNWString("LambdaGore_ServerLimbMask2", encoded:sub(181))
    ragdoll:SetNWString("LambdaGore_ServerLimbMask", encoded:sub(1, 180))
end

function gore_mod_sigma_scale(ragdoll)
	for i = 0, ragdoll:GetBoneCount()-1 do
		if ragdoll.slice_gib[i] ~= i then
			if type(ragdoll.ManipulateBoneJiggle) == "function" then ragdoll:ManipulateBoneJiggle(i, 2) end
            ragdoll:ManipulateBoneScale(i,Vector(0,0,0)) --scale the bone	
		end
	end
end
timer.Create( "limb_bone_timer",0.1, 0, function() 
	-- Limpeza reversa evita pular entradas; o limite vale uma vez por ciclo.
	for i = #limb_ragdoll_count, 1, -1 do
		if not IsValid(limb_ragdoll_count[i]) then table.remove(limb_ragdoll_count, i) end
	end
	local limit = math.max(0, GetConVar("goremod_sliced_ragdoll_limit"):GetInt())
	while #limb_ragdoll_count > limit do
		local oldest = table.remove(limb_ragdoll_count, 1)
		if IsValid(oldest) then oldest:Remove() end
	end
	-- O limite global de gibs não precisa ser recalculado por cada entidade.
	local gibLimit = math.max(0, GetConVar("goremod_gib_limit"):GetInt())
	while #goremod_gib_count > gibLimit do
		local oldest = table.remove(goremod_gib_count, 1)
		if IsValid(oldest) then oldest:Remove() end
	end
    for i = #gib_PhysBone_RAGDOLLS, 1, -1 do
		local ragdoll = gib_PhysBone_RAGDOLLS[i]
		if not IsValid(ragdoll) then
			table.remove(gib_PhysBone_RAGDOLLS, i)
		end
	end
end )

-- Retire the old physics relocation loop on auto-refresh too.
hook.Remove("Think", "ForcePhysbonePositions_Think_sigma")
-- Compatibility entry points: cuts now move render bones, never PhysObjs.
function gore_mod_ForcePhysBonePos() end
function gore_mod_ForcePhysBonePos2() end

function goremod_NetworkBodyBoneMask(entity)
    local mask, nibble = {}, 0
    local count = math.min(entity:GetBoneCount(), 1024)
    for bone = 0, count - 1 do
        if entity.goremod_removed_bones[bone] then nibble = nibble + 2 ^ (bone % 4) end
        if bone % 4 == 3 or bone == count - 1 then
            mask[#mask + 1] = string.format("%x", nibble) nibble = 0
        end
    end
    local encoded = table.concat(mask)
    entity:SetNWString("LambdaGore_BodyBoneMask2", encoded:sub(181))
    entity:SetNWString("LambdaGore_BodyBoneMask", encoded:sub(1,180))
    entity:SetNWString("LambdaGore_BodyBoneCRC", util.CRC(encoded))
end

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
function gore_mod_gib_ragdolll(ragdoll,force,Particle)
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
            dmg_force = force/2 + Vector(math.Rand(-3000, 3000), math.Rand(-3000, 3000), math.Rand(-3000, 3000))
        }
			
		if IsValid(phys) and boneid >= 0 and ragdoll:GetManipulateBoneScale(boneid) ~= vector_origin then
			ParticleEffect("blood_advisor_puncture",phys:GetPos(), ragdoll:GetAngles(), ragdoll)
			hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,bone_name,dmg_data) --call this hook to make gibs based on bone name
		end

	end
	ragdoll:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below


	SafeRemoveEntity(ragdoll)
end

local woundMaterial = "models/noob_dev2323/gibs/l4d/master_wound_cmapmaterial"
local yellowWoundMaterial = woundMaterial .. "_yellow"
local function GapMaterialPath(path)
    return string.lower(path or ""):gsub("\\", "/"):gsub("^materials/", ""):gsub("%.vmt$", "")
end

function goremod_ApplyGapBloodMaterial(gap, owner)
    if not IsValid(gap) or not IsValid(owner) then return false end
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

function gore_mod_bonemerge_prop(ragdoll,model,bone_name)
	local npc_model = ragdoll:GetModel()
	local attachments = ragdoll:GetAttachments()
	local Attachment = nil
    for _, att in pairs( attachments ) do 
		Attachment = att.name 	
	end
	if Attachment == nil then
		return
	end
	ragdoll.bonemerge_prop = ents.Create("prop_dynamic") 
	ragdoll.bonemerge_prop:SetModel(model)
	ragdoll.bonemerge_prop:SetLocalPos(ragdoll:GetPos())
	ragdoll.bonemerge_prop:SetParent(ragdoll)
	ragdoll.bonemerge_prop:Fire("SetParentAttachment",Attachment)
	ragdoll.bonemerge_prop:Spawn()
	ragdoll.bonemerge_prop:Activate()
	ragdoll.bonemerge_prop:SetSolid(SOLID_NONE)
	ragdoll.bonemerge_prop:AddEffects(EF_BONEMERGE)
	ragdoll.bonemerge_prop.bonename_parent = bone_name
	ragdoll:DeleteOnRemove(ragdoll.bonemerge_prop)
    if bone_name then
        goremod_ApplyGapBloodMaterial(ragdoll.bonemerge_prop, ragdoll)
    elseif ragdoll.goremod_bloodColor_is_YELLOW then
        ragdoll.bonemerge_prop:SetColor( Color( 255, 255, 0, 255 ))
    end
end


concommand.Add( "ngm_debug_print_ragdoll_table", function( ply, cmd, args )
    PrintTable(gib_PhysBone_RAGDOLLS)
end )
function gore_mod_dismember_limb(ragdoll,bone_name,dmg_data)
	if not IsValid(ragdoll) or not istable(dmg_data) or not isstring(bone_name)
        or bone_name == "" or bone_name == "__INVALIDBONE__" then return end
	local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name
	if not bone_id or bone_id <= 0 then return end
    -- Capture the cut point while its bone still has its original pose.
    if goremod_CaptureGapPose then goremod_CaptureGapPose(ragdoll, bone_name, dmg_data) end
    local bloodAttachment = goremod_CaptureBoneBlood and goremod_CaptureBoneBlood(ragdoll, bone_name)
	if !ragdoll.bonegap_for_limb then
		ragdoll.bonegap_for_limb = {}
	end

	if dmg_data.slice == true and not ragdoll.no_limb and not dmg_data.nogibs == true then
        -- Zero lifetime intentionally disables detached limbs; a failed spawn
        -- while enabled must leave the source intact so the cut can be retried.
        if GetConVar("goremod_sliced_ragdoll_fade_time"):GetFloat() > 0
            and not IsValid(gore_mod_decap_ragdoll(ragdoll,bone_name,dmg_data)) then return false end
	else
		if math.Rand(0, 100) < GetConVar("goremod_limb_falling_off_when_dismembering_chance"):GetFloat() then
			ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone_id), ragdoll:GetAngles(), ragdoll)
			hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,bone_name,dmg_data) --call this hook to make gibs based on bone name 
			local sigma = ragdoll:GetChildBones(bone_id)
			for k, v in pairs(sigma) do --no more shit code
				local PhysBone = ragdoll:TranslateBoneToPhysBone(v)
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
	hook.Call( "noob_gore_make_limb_blood", nil,ragdoll,bone_name,bloodAttachment)
    if ragdoll.goremod_is_ragdoll_limb then goremod_NetworkLimbBoneMask(ragdoll) end
end

function gore_mod_ApplyCorpseEffects(ragdoll)
    if not IsValid(ragdoll) or ragdoll.destructible_Corpse then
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
