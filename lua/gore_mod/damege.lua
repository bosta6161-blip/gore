hook.Add("EntityTakeDamage", "goremod_damege_69", function(ragdoll, dmginfo)
	if GetConVar("goremod_enable"):GetBool() == true and  GetConVar("goremod_can_gib_ragdoll"):GetBool() == true then
		if not ragdoll.goremod_ignore_dismemberment and ragdoll:IsRagdoll() and not ragdoll.goremod_is_gibbed and ragdoll.destructible_Corpse and ragdoll.gore_mod_boneHealth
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
            dmg_data.no_blood = goremod_ShouldSuppressBlood(ragdoll, dmg_data)
                or goremod_IsStunstickDamage(dmginfo)
            if goremod_TryLocalizedExplosion(ragdoll, dmg_data, false) then return end
            -- Scale gore's damage record only; other addons keep the original
            -- DamageInfo. Fall damage uses its original amount.
            if dmginfo:IsDamageType(DMG_CRUSH) and not dmginfo:IsDamageType(DMG_FALL) then
                local multiplier = GetConVar("goremod_crush_damage_multiplier")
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
                    if not dmg_data.no_blood then ParticleEffect("blood_advisor_puncture", ragdoll:GetBonePosition(bone), ragdoll:GetAngles(), ragdoll) end
                end
                if bone == 0 then
                    if bone_name == "ValveBiped.Bip01_Pelvis" and not ragdoll.goremod_is_gibbed and not ragdoll.no_limb then
                        ragdoll.gib_start_delay = CurTime() + 1 --make damege imunit
                        ragdoll.goremod_is_gibbed = true 

                        goremod_gib_corpse_and_limbs(ragdoll,0,dmg_data)

                        hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,ragdoll:GetBoneName(0),dmg_data) --call this hook to make gibs based on bone name
                        ragdoll:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below
                        goremod_CreateSkeletonRemnant(ragdoll, dmg_data)
                        ragdoll:Remove()
                    else
                        gore_mod_gib_ragdolll(ragdoll,dmg_data.dmg_force,true,dmg_data )
                    end
                elseif ragdoll.main_bone_sigma == bone then
                    -- Claim terminal destruction before creating any children;
                    -- physics/damage callbacks can re-enter during spawning.
                    ragdoll.goremod_is_gibbed = true
                    ragdoll.gib_start_delay = CurTime() + 1
                    if not dmg_data.no_blood then ParticleEffect("blood_impact_red_01_goop", ragdoll:GetBonePosition(bone), ragdoll:GetAngles(), ragdoll) end
                    goremod_gib_corpse_and_limbs(ragdoll,ragdoll.main_bone_sigma,dmg_data)

                    hook.Call( "noob_gore_on_gib_destroid", nil,ragdoll,bone_name,dmg_data)
                    ragdoll:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below
                    goremod_CreateSkeletonRemnant(ragdoll, dmg_data)
                    ragdoll:Remove()
                else
                    gore_mod_dismember_limb(ragdoll,bone_name,dmg_data) 
                end
			end
		end 
	end
end)
