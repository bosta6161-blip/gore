
-- Copy visual state from the source ragdoll/NPC. Skin + material + bodygroups
-- are what preserve the "face" and clothing appearance on a detached limb.
local function LambdaGoreCopyVisualState(source, target)
    if not IsValid(source) or not IsValid(target) then return end

    target:SetSkin(source:GetSkin())
    target:SetColor(source:GetColor())
    target:SetMaterial(source:GetMaterial())



    for _, group in ipairs(source:GetBodyGroups()) do
        target:SetBodygroup(group.id, source:GetBodygroup(group.id))
    end

    -- Flex weights are useful for face/body expressions on models that use
    -- facial flexes instead of a skin texture.
    for i = 0, math.min(source:GetFlexNum() - 1, target:GetFlexNum() - 1) do
        target:SetFlexWeight(i, source:GetFlexWeight(i))
    end
end

-- Registro próprio: modelos clientside precisam de remoção explícita.
local limbModels = {}
local pendingLimbs = setmetatable({}, {__mode = "k"})
local CreateLimb
local nextLimbUpdate = 0

local function WatchLimb(parent, bone)
    local knownCut = isstring(bone) and bone ~= ""
    if IsValid(parent) and (knownCut or parent:GetClass() == "prop_ragdoll") then
        local pending = pendingLimbs[parent] or {expires = CurTime() + 10}
        if knownCut then pending.bone = bone end
        pendingLimbs[parent] = pending
    end
end

local function UpdateLimbVisibility(entry)
    local distance = GetConVar("goremod_client_limb_distance")
    local shadows = GetConVar("goremod_client_limb_shadows")
    local maxDistance = distance and math.max(0, distance:GetFloat()) or 2500
    local hidden = not entry.ready or entry.parent:IsDormant()
        or EyePos():DistToSqr(entry.parent:GetPos()) > maxDistance * maxDistance
    entry.model:SetNoDraw(hidden)
    entry.model:DrawShadow(not hidden and (not shadows or shadows:GetBool()))
end

local function PruneLimbModels()
    for i = #limbModels, 1, -1 do
        local entry = limbModels[i]
        if not IsValid(entry.model) or not IsValid(entry.parent) then
            if IsValid(entry.model) then entry.model:Remove() end
            table.remove(limbModels, i)
        end
    end
    local cv = GetConVar("goremod_client_limb_max")
    local limit = cv and math.max(0, cv:GetInt()) or 32
    while #limbModels > limit do
        local entry = table.remove(limbModels, 1)
        if IsValid(entry.model) then entry.model:Remove() end
    end
    return limit
end

hook.Add("Think", "LambdaGore_UpdateClientLimbs", function()
    if CurTime() < nextLimbUpdate then return end
    nextLimbUpdate = CurTime() + 0.25
    PruneLimbModels()
    for parent, pending in pairs(pendingLimbs) do
        if not IsValid(parent) or CurTime() > pending.expires then
            pendingLimbs[parent] = nil
        elseif not parent:IsDormant() then
            local bone = pending.bone or parent:GetNWString("LambdaGore_LimbBone", "")
            if bone ~= "" and CreateLimb(nil, bone, parent) then pendingLimbs[parent] = nil end
        end
    end
    for _, entry in ipairs(limbModels) do
        UpdateLimbVisibility(entry)
    end
end)

CreateLimb = function(ent, bonename, ragdoll_parent)
	if not IsValid(ragdoll_parent) or PruneLimbModels() == 0 then
		return false
	end
	-- Uma retransmissão não deve criar uma segunda cópia do mesmo membro.
	for _, entry in ipairs(limbModels) do
		if entry.parent == ragdoll_parent then return true end
	end
    -- A valid network entity can still have no model on its first client tick.
    -- Capture one return value, validate it, and let the pending queue retry.
    local model = ragdoll_parent:GetModel()
    if not isstring(model) or model == "" then return false end
	local ragdoll = ClientsideModel(model)
	if not IsValid(ragdoll) then return false end
	ragdoll:SetNoDraw(true)
	ragdoll:DrawShadow( true )

    if IsValid(ragdoll_parent) then
        LambdaGoreCopyVisualState(ragdoll_parent, ragdoll)
    end
    if IsValid(ent) then
        -- The source gap entity can carry a newer material/bodygroup state.
        LambdaGoreCopyVisualState(ent, ragdoll)
    end
    -- Place it at the physics parent before parenting, so its render bounds
    -- do not remain at the world origin and get culled from the camera.
    ragdoll:SetPos(ragdoll_parent:GetPos() + Vector(0,-10000,0))
    ragdoll:SetAngles(ragdoll_parent:GetAngles())
    ragdoll:SetParent(ragdoll_parent)
    ragdoll:SetLocalPos(vector_origin)
    ragdoll:SetLocalAngles(angle_zero)
    ragdoll:SetRenderMode(ragdoll:GetColor().a < 255 and RENDERMODE_TRANSCOLOR or RENDERMODE_NORMAL)
    ragdoll:AddEffects(EF_BONEMERGE)
    ragdoll:SetLOD(0)
	ragdoll_parent:SetupBones()
	ragdoll:SetupBones()
    ragdoll.main_bone = ragdoll:LookupBone(bonename)
    if ragdoll.main_bone == nil then ragdoll:Remove() return false end
    ragdoll.is_a_ragdoll_gib = true
    ragdoll.slice_gib = {[ragdoll.main_bone] = ragdoll.main_bone}
    sigma_children2(ragdoll, ragdoll.main_bone)
    ragdoll:AddCallback("BuildBonePositions", GibCallback)
    ragdoll:InvalidateBoneCache()
    ragdoll:SetupBones()
    -- Only expose the model after the cut mask and callback are installed.
    local entry = {model = ragdoll, parent = ragdoll_parent, ready = true}
    limbModels[#limbModels + 1] = entry
    PruneLimbModels()
    if IsValid(ragdoll) then UpdateLimbVisibility(entry) end
    return true
end

net.Receive("noob_gore_benemerge", function()
    local source = net.ReadEntity()
    local bone = net.ReadString()
    local parent = net.ReadEntity()
    if not CreateLimb(source, bone, parent) then WatchLimb(parent, bone) end
end)

-- Persistent tags recover limbs when the event arrived before the entity,
-- and when joining a server or re-entering its visibility area later.
hook.Add("OnEntityCreated", "LambdaGore_WatchLimbProxy", function(ent)
    timer.Simple(0, function() WatchLimb(ent) end)
end)
hook.Add("NotifyShouldTransmit", "LambdaGore_WatchLimbProxy", function(ent, transmitting)
    if transmitting then WatchLimb(ent) end
end)
timer.Simple(0, function()
    for _, ent in ipairs(ents.FindByClass("prop_ragdoll")) do WatchLimb(ent) end
end)

-- hook.Add("CreateClientsideRagdoll", "CreateClientsideRagdoll_Ent", function( ent, rag )
-- 	local main_bone = 6
-- 	rag.is_a_ragdoll_gib = true 
--     rag.slice_gib = {} 
-- 	rag.main_bone = main_bone
-- 	rag.slice_gib[main_bone] = main_bone
--     sigma_children2(rag,main_bone)
--     local PhysBone = rag:TranslateBoneToPhysBone(main_bone)
-- 	for i=0, rag:GetPhysicsObjectCount() - 1 do -- "ragdoll" being a ragdoll entity
-- 		local bone = rag:TranslatePhysBoneToBone(i)
-- 		if rag.slice_gib[bone] ~= bone then
-- 
-- 		end
-- 	end
-- 	rag:AddCallback("BuildBonePositions",GibCallback)
-- 	--rag:Remove()
-- end)

function colideBone2(ragdoll,phys_bone)
	local colide = ragdoll:GetPhysicsObjectNum( phys_bone ) --get bone id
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
function sigma_children2(ragdoll,bone_id) --get children bones
	local children = ragdoll:GetChildBones(bone_id)
	for _, child in ipairs(children) do  --no more shit code

		ragdoll.slice_gib[child] = child
		sigma_children2(ragdoll,child)
	end
end

function GibCallback(myself, boneCount)
    if not IsValid(myself:GetParent()) then myself:Remove() return end
    local mainMatrix = myself.main_bone and myself:GetBoneMatrix(myself.main_bone)
    if not mainMatrix then return end
    local Pos = mainMatrix:GetTranslation()
    for i = 0, boneCount - 1 do
        if myself.slice_gib[i] ~= i and myself.main_bone ~= nil then
            local mat = myself:GetBoneMatrix(i)
            if not mat then continue end

            mat:Scale(vector_origin)
            mat:SetTranslation(Pos)
            myself:SetBoneMatrix(i, mat)
        end
    end
	if not myself:GetParent():IsValid() then
		myself:SetNoDraw(false)
		myself:Remove() 
		return 
	end
end

hook.Add("PreCleanupMap", "Ragdoll_GibsCleanup", function()
    for _, entry in ipairs(limbModels) do
        if IsValid(entry.model) then entry.model:Remove() end
    end
    limbModels = {}
    pendingLimbs = setmetatable({}, {__mode = "k"})
end)


net.Receive( "noob_gore_acid_efect", function( len, ply )
    local ent = net.ReadEntity()
	goremod_acid_cl(ent)
end )

function goremod_acid_cl(ent)
    if ent:IsValid() then 
        local boneCount = ent:GetBoneCount()
        -- Um emissor por efeito, em vez de um emissor por partícula.
        local emitter = ParticleEmitter(ent:GetPos())
        if not emitter then return end

		for i = 0, boneCount - 1 do
			local pos = ent:GetBonePosition(i)

			if pos then
				for i=1,math.random(1,5) do
					
					if emitter then
						local particle = emitter:Add("effects/blood2", pos)

						if particle then
							particle:SetDieTime( 6 )

							particle:SetStartAlpha( math.random( 200, 255 ) )
							particle:SetColor(0,255,0)
							particle:SetStartSize(math.Rand(1, 2.5))

							particle:SetEndAlpha( 0 )
							particle:SetEndSize( 1 )
							particle:SetVelocityScale(true)
							particle:SetLighting( true)

							particle:SetGravity( Vector( 0, 0, -350 ) )
							particle:SetVelocity(Vector( math.random(-40,40), math.random(-40,40), math.random(50,140) ))
							particle:SetCollide( true )	
							particle:SetCollideCallback(function(_, pos, normal,hitnormal)
								if bit.band(util.PointContents(pos),CONTENTS_WATER) == CONTENTS_WATER then
									particle:SetDieTime(0)
								end
							end)
						end 

					end
				end
			end
		end
        emitter:Finish()
	end
end 





/*
gore_mod_bone = gore_mod_bone or {}
function noob_gore_applySpringFlinch(entID, boneIndex, rotTarget, duration)
	gore_mod_bone[entID] = gore_mod_bone[entID] or {}
	if gore_mod_bone[entID][boneIndex] then
		local cur = gore_mod_bone[entID][boneIndex]
	end
end
local function findBone(ent, names)
	for _, name in ipairs(names) do
		local idx = ent:LookupBone(name)
		if idx and idx >= 0 then return idx end
	end
	return -1
end
net.Receive("goremod_ThinkFlinch", function()
	local ent = net.ReadEntity()
    local bonename = net.ReadString()
	print("penisxx")
	if not ent:IsValid() then
		return 
	end

	local entID = ent:EntIndex()
	print("penisxx")
	ent:ManipulateBoneAngles(ent:LookupBone(bonename), Angle(160,0,0))
	noob_gore_applySpringFlinch(entID,ent:LookupBone(bonename),Angle(160,0,0), 0.80)
end)
hook.Add("EntityRemoved", "PNF_CleanFlinches", function(ent)
	if gore_mod_bone[ent:EntIndex()] then gore_mod_bone[ent:EntIndex()] = nil end
end)
hook.Add("Think", "goremod_ThinkFlinch", function()
	for entID, bones in pairs(gore_mod_bone) do
		local ent = Entity(entID)
		for boneIndex, bonesTable in pairs(bones) do
			ent:ManipulateBoneAngles(boneIndex,Angle(160,0,0))
		end
	end
end)
*/
