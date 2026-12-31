-- Native detached limbs render themselves; retire the old clone renderer.
local cleanup = hook.GetTable().PreCleanupMap
cleanup = cleanup and cleanup.Ragdoll_GibsCleanup
if type(cleanup) == "function" then cleanup() end
for event, ids in pairs({Think = {"LambdaGore_UpdateClientLimbs"},
    OnEntityCreated = {"LambdaGore_WatchLimbProxy"},
    NotifyShouldTransmit = {"LambdaGore_WatchLimbProxy"},
    PreCleanupMap = {"Ragdoll_GibsCleanup"}}) do
    for _, id in ipairs(ids) do hook.Remove(event, id) end
end
-- Ignore an event already queued by an older server version during refresh.
net.Receive("noob_gore_benemerge", function() end)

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
