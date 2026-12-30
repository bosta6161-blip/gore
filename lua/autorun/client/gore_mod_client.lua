-- Detached limbs use the native server ragdoll and replicated bone scales.
-- Client-only blood particles for the acid effect remain here.
net.Receive( "noob_gore_acid_efect", function( len, ply )
    local ent = net.ReadEntity()
	goremod_acid_cl(ent)
end )

function goremod_acid_cl(ent)
    if IsValid(ent) then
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
