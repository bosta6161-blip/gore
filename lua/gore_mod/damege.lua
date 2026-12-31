hook.Add("EntityTakeDamage", "ççp", function(ragdoll, dmginfo)
	if GetConVar("goremod_enable"):GetBool() == true and  GetConVar("goremod_can_gib_ragdoll"):GetBool() == true then
		if ragdoll:IsRagdoll() and ragdoll.destructible_Corpse and ragdoll.gore_mod_boneHealth
            and CurTime() > (ragdoll.gib_start_delay or 0) and not goremod_model_gap_blacklist[ragdoll:GetModel()] and not ragdoll.vj_madness_destructible_Corpse then
            if !ragdoll.gib_bone then
		        ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
	        end
            local dmg_data = {
                dmg_type = dmginfo:GetDamageType(),
                dmg_pos = dmginfo:GetDamagePosition(),
                dmg_force = dmginfo:GetDamageForce(),
                dmg_dir = dmginfo:GetDamageForce():Angle(),
                dmg_total_damege = dmginfo:GetDamage(),
                slice = false 
            }
            -- Scale gore damage only, preserving DamageInfo for other addons.
            -- Mixed flags select one category instead of multiplying twice.
            local multiplierName
            if dmginfo:IsDamageType(DMG_BLAST) then
                multiplierName = "goremod_blast_damage_multiplier"
            elseif dmginfo:IsDamageType(DMG_BULLET) or dmginfo:IsDamageType(DMG_BUCKSHOT) then
                multiplierName = "goremod_bullet_damage_multiplier"
            elseif dmginfo:IsDamageType(DMG_CRUSH) then
                multiplierName = "goremod_crush_damage_multiplier"
            end
            if multiplierName then
                local multiplier = GetConVar(multiplierName)
                local value = multiplier and multiplier:GetFloat() or 1
                if value ~= value or value == math.huge or value == -math.huge then value = 1 end
                dmg_data.dmg_total_damege = dmg_data.dmg_total_damege * math.Clamp(value, 0, 10)
                if dmg_data.dmg_total_damege <= 0 then return end
            end
			local doDamege = true 

			if dmg_data.dmg_type == 1 and dmg_data.dmg_total_damege < 100 then
				doDamege = false    
			end 
            
			local dmg_force = dmginfo:GetDamage()
			local hit = gore_mod_GetClosestPhysBone_on_ragdoll(ragdoll,dmginfo:GetDamagePosition()) --get hit physbone
			if hit == nil or hit < 0 then
				return 
			end

			local bone = ragdoll:TranslatePhysBoneToBone(hit)
            if not isnumber(bone) or bone < 0 then return end
			local bone_name = ragdoll:GetBoneName( bone ) 	
            if not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then
				return 
			end
            if GetConVar("goremod_debug"):GetBool() then
                print(bone_name.."is hit")
            end

            local damageForce = dmg_data.dmg_force:Length()
            if ragdoll.gore_mod_boneHealth[hit] and doDamege == true then
				ragdoll.gore_mod_boneHealth[hit] = ragdoll.gore_mod_boneHealth[hit] - dmg_data.dmg_total_damege
                if GetConVar("goremod_debug"):GetBool() then
				    print(bone_name.." health"..ragdoll.gore_mod_boneHealth[hit])
                end
			end

			if ragdoll.gore_mod_boneHealth[hit] and ragdoll.gore_mod_boneHealth[hit] <= 0 and ragdoll.gib_bone[hit] ~= hit and (not ragdoll.goremod_bone_to_ignore or ragdoll.goremod_bone_to_ignore[bone] ~= bone) and doDamege == true then
                if table.HasValue( gore_mod_slice_damege,dmg_data.dmg_type) or bone_name == "ValveBiped.Bip01_Spine2" then
                    if dmg_data.dmg_type == 1 and GetConVar("goremod_DMG_CRUSH_slice_ragdoll"):GetBool() == false then
                        dmg_data.slice = false     
                    else
                        dmg_data.slice = true 
                    end
                    if bone_name == "ValveBiped.Bip01_Spine2" then
                        ragdoll.gib_start_delay = CurTime() + 1  --make damege imunit
                    end
                else
                    ParticleEffect("blood_advisor_puncture", ragdoll:GetBonePosition(bone), ragdoll:GetAngles(), ragdoll)
                end
                if bone == 0 then
                    if bone_name == "ValveBiped.Bip01_Pelvis" and not ragdoll.goremod_is_gibbed and not ragdoll.no_limb then
                        ragdoll.gib_start_delay = CurTime() + 1 --make damege imunit
                        ragdoll.goremod_is_gibbed = true 
                        hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,"ValveBiped.Bip01_Pelvis",dmg_data) --call this hook to make gibs based on bone name
                        gore_mod_decap_ragdoll(ragdoll,"ValveBiped.Bip01_Spine2",dmg_data)
                        gore_mod_decap_ragdoll(ragdoll,"ValveBiped.Bip01_R_Thigh",dmg_data)
                        gore_mod_decap_ragdoll(ragdoll,"ValveBiped.Bip01_L_Thigh",dmg_data)
                        ragdoll:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below
                        ragdoll:Remove()
                    else
                        gore_mod_gib_ragdolll(ragdoll,dmg_data.dmg_force,true )    
                    end
                elseif ragdoll.main_bone_sigma == bone then
                    ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone), ragdoll:GetAngles(), ragdoll)
                    gore_mod_gib_ragdolll(ragdoll,dmg_data.dmg_force)
                else
                    gore_mod_dismember_limb(ragdoll,bone_name,dmg_data) 
                end
			end
		end 
	end
end)
