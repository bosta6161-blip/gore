include("gore_mod/convar.lua")
AddCSLuaFile("autorun/client/gore_mod_debug_charple.lua")
AddCSLuaFile("gore_mod/experimental_milk.lua")
include("gore_mod/client_gibs_server.lua")

util.AddNetworkString("LambdaGore_AddBlacklist")
util.AddNetworkString( "noob_gore_acid_efect" )
function goremod_do_ragdoll_gib_on_deafh(ragdoll,owner,dmg_data)
    if not IsValid(ragdoll) or not IsValid(owner) or not dmg_data then return end
    if owner.is_madness_combat_npc == true then return end
    if goremod_IsNPCBlacklisted(owner) then return end

    if goremod_model_gap_blacklist[ragdoll:GetModel()] then
        return
    end
    -- Existing live cuts must survive even when the final hit has no usable position.
    goremod_ApplyLiveMissingLimbs(ragdoll, owner)
    if goremod_TryLocalizedExplosion(ragdoll, dmg_data, true) then return end
    -- Shock deaths do not require a hit position or the normal killshot ratio.
    if goremod_TryShockDeathEffect(ragdoll, owner, dmg_data) then return end
    if not dmg_data.dmg_pos or dmg_data.dmg_pos == owner:GetPos() then
        return 
    end
    if !ragdoll.gib_bone then
        ragdoll.gib_bone = {} table.insert(gib_PhysBone_RAGDOLLS, ragdoll)
    end

    local damageType = dmg_data.dmg_type or 0
    dmg_data.dmg_total_damege = dmg_data.dmg_total_damege or 0
    -- Damage types are bit masks. Dissolve and saw hits can also carry crush;
    -- resolve special deaths before the generic high-damage explosion branch.
    if bit.band(damageType, DMG_DISSOLVE) ~= 0 or owner.isdissolverd then
        if GetConVar("goremod_dissolve_efect_EXPEREMENTAL"):GetBool() then
            ragdoll.nogap, ragdoll.no_limb, ragdoll.no_gibs = true, true, true
            for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
                local phys = ragdoll:GetPhysicsObjectNum(i)
                if IsValid(phys) then phys:EnableGravity(true) end
            end
            local ashPos = ragdoll:GetBonePosition(0) or ragdoll:GetPos()
            timer.Simple(2, function() goremod_make_dust(ragdoll, ashPos) end)
        end
        return
    elseif (owner.goremod_is_slice_inhalf or (bit.band(damageType, DMG_CRUSH) ~= 0 and bit.band(damageType, DMG_SLASH) ~= 0))
        and owner:LookupBone("ValveBiped.Bip01_Spine2") ~= nil and GetConVar("goremod_sawblade_slice_EXPEREMENTAL"):GetBool()then
        -- Do not overwrite the caller's original damage record.
        dmg_data = table.Copy(dmg_data)
        dmg_data.slice = true 
        dmg_data.dmg_force = Vector(0,0,16000)
        ragdoll:EmitSound( "ambient/machines/slicer" .. math.random(1,4) .. ".wav", 120, 100, 1, CHAN_AUTO ) -- Same as below
        gore_mod_dismember_limb(ragdoll,"ValveBiped.Bip01_Spine2",dmg_data) 
    elseif bit.band(damageType, DMG_ACID) ~= 0 and owner:LookupBone("ValveBiped.Bip01_Spine") ~= nil and GetConVar("goremod_acid_efect_EXPEREMENTAL"):GetBool() then
        goremod_SetSkeletonAppearance(ragdoll, dmg_data)
        timer.Simple(1, function()
            if not IsValid(ragdoll) then return end
            ragdoll:SetRenderMode(RENDERMODE_TRANSCOLOR)
            local skeleton = gore_mod_bonemerge_prop(ragdoll,"models/player/skeleton.mdl")
            if IsValid(skeleton) then
                skeleton:SetMaterial("") skeleton:SetSkin(2)
                goremod_HideSkeletonFeet(skeleton)
            end
            ragdoll:SetColor(Color(255, 255, 255, 0))
            ragdoll.nogap = true 
            ragdoll.no_limb = true 
            ragdoll.no_gibs = true 
            for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
                local colide = ragdoll:GetPhysicsObjectNum( i )
                ParticleEffect("blood_impact_green_01",colide:GetPos(), ragdoll:GetAngles(), self)     
            end
            EmitSound( "npc/antlion/antlion_shoot1.wav",ragdoll:GetPos() )
        end)
    elseif bit.band(damageType, DMG_BLAST) ~= 0 or (bit.band(damageType, DMG_CRUSH) ~= 0 and dmg_data.dmg_total_damege > 100) then
        if GetConVar("goremod_npc_explode_type"):GetInt() == 1 then
            gore_mod_gib_ragdolll(ragdoll,dmg_data.dmg_force,true,dmg_data)
        end
    elseif owner:IsOnFire() and GetConVar("goremod_burned_corpse_effect_EXPEREMENTAL"):GetBool() and owner:LookupBone("ValveBiped.Bip01_Spine") ~= nil then --fire efect
        ragdoll:SetRenderMode(RENDERMODE_TRANSCOLOR)

        ragdoll:SetMaterial("models/charple/charple1_sheet") -- set material		
        gore_mod_bonemerge_prop(ragdoll,"models/player/charple.mdl")
        ragdoll:Ignite(15,5)
        ragdoll:SetColor(Color(255, 255, 255, 255))
        ragdoll.nogap = true 
        ragdoll.no_limb = true 
        ragdoll.no_gibs = true 
        local alpha = 255
        
        timer.Simple(3, function()

            if not IsValid(ragdoll) then return end

            local timerName = "PropFadeOut_" .. ragdoll:EntIndex()
            timer.Create(timerName, 0.05, 100, function()
                if not IsValid(ragdoll) then timer.Remove(timerName) return end

                alpha = math.max(alpha - 3, 0)
                ragdoll:SetColor(Color(255, 255, 255, alpha))

                if alpha <= 0 then
                    timer.Remove(timerName)
                end
            end)
        end)     
    else
        dmg_data.slice = false  
        if dmg_data.dmg_force == nil  then
            return 
        end

        local PhysicsBone
        if table.HasValue( gore_mod_slice_damege,dmg_data.dmg_type) then
            PhysicsBone = gore_mod_GetClosestPhysBone_on_ragdoll(ragdoll,dmg_data.dmg_pos) --get hit physbone
        else
            PhysicsBone = gore_mod_GetClosestPhysBone(ragdoll,dmg_data).PhysicsBone
        end
        if not PhysicsBone or PhysicsBone < 0 then return end
        local bone = ragdoll:TranslatePhysBoneToBone(PhysicsBone)
        if not bone or bone < 0 then return end
        local bone_name = ragdoll:GetBoneName( bone ) 	
        if not isstring(bone_name) or bone_name == "" or bone_name == "__INVALIDBONE__" then return end

        if GetConVar("goremod_debug"):GetBool() then
            print(bone_name.."is hit")
        end

        local maxHealth = ragdoll.gore_mod_boneHealth[PhysicsBone]
        local killshot_ratio = GetConVar("goremod_killshot_dismember_ratio"):GetFloat()
        local isKillshotDismember = maxHealth and killshot_ratio > 0 and dmg_data.dmg_total_damege >= (maxHealth * killshot_ratio)

        if maxHealth then
            ragdoll.gore_mod_boneHealth[PhysicsBone] = maxHealth - dmg_data.dmg_total_damege
        end

        if GetConVar("goremod_debug"):GetBool() then
            print(bone_name.." killshot dmg "..dmg_data.dmg_total_damege.."/".. (maxHealth or -1) .." (needs ".. ((maxHealth or 0) * killshot_ratio) ..")")
        end

        if isKillshotDismember and ragdoll.gib_bone[PhysicsBone] ~= PhysicsBone then 
            if table.HasValue( gore_mod_slice_damege,dmg_data.dmg_type) or bone_name == "ValveBiped.Bip01_Spine2" then
                dmg_data.slice = true 
            else
                if not goremod_ShouldSuppressBlood(ragdoll, dmg_data) then ParticleEffect("blood_advisor_puncture", ragdoll:GetBonePosition(bone), ragdoll:GetAngles(), self) end
            end
            gore_mod_dismember_limb(ragdoll,bone_name,dmg_data) 
        end
    end
end
hook.Add("EntityTakeDamage", "pai_do_reabilitado",function(npc, dmginfo) --gib script
    if npc:IsNPC() then
        -- Single-player can create client-only corpses when Keep Corpses is off.
        -- Our CreateEntityRagdoll damage/gib pipeline needs a server ragdoll.
        -- Set this before lethal damage is processed, including the first hit.
        if game.SinglePlayer() and GetConVar("goremod_enable"):GetBool()
            and not npc.is_madness_combat_npc and not goremod_IsNPCBlacklisted(npc)
            and not goremod_model_gap_blacklist[npc:GetModel()] then
            npc:SetShouldServerRagdoll(true)
        end
        npc.dmg_pos = dmginfo:GetDamagePosition()
        npc.dmg_type = dmginfo:GetDamageType()
        npc.goremod_stunstick_damage = goremod_IsStunstickDamage(dmginfo)
        npc.dmg_force = dmginfo:GetDamageForce()
        npc.dmg_dir = dmginfo:GetDamageForce():Angle()
        npc.dmg_total_damege = dmginfo:GetDamage()
        if GetConVar("goremod_dissolve_efect_EXPEREMENTAL"):GetBool() then
            if dmginfo:IsDamageType(DMG_DISSOLVE) then
                npc.isdissolverd = true 
            else
                npc.isdissolverd = false  
            end
        end

        if GetConVar("goremod_sawblade_slice_EXPEREMENTAL"):GetBool() and dmginfo:IsDamageType(DMG_CRUSH) and dmginfo:IsDamageType(DMG_SLASH) then
            npc.goremod_is_slice_inhalf = true 
        else
            npc.goremod_is_slice_inhalf = false  
        end
    end
end)
hook.Add("CreateEntityRagdoll", "Replace_shit_Ragdoll", function(owner, ragdoll)
    -- Jogadores usam o bridge prÃ³prio, com o dano salvo em player_gore.lua.
    if not IsValid(owner) or not IsValid(ragdoll) or owner:IsPlayer() then return end
    if goremod_IsNPCBlacklisted(owner) then return end
    if GetConVar("goremod_enable"):GetBool() then
        -- Let the client settle the newborn ragdoll before showing live cuts.
        ragdoll:SetNWInt("LambdaGore_VisualWarmup", 1)
        if GetConVar("goremod_Disable_ragdoll_colision"):GetBool() then
            ragdoll:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        end
        local dmg_data = {
            dmg_type = owner.dmg_type,
            stunstick = owner.goremod_stunstick_damage == true,
            dmg_pos = owner.dmg_pos,
            dmg_force = owner.dmg_force,
            dmg_dir = owner.dmg_dir,
            dmg_total_damege = owner.dmg_total_damege,
            slice = false 
        }

        gore_mod_ApplyCorpseEffects(ragdoll)
        goremod_do_ragdoll_gib_on_deafh(ragdoll,owner,dmg_data)
    end
end)


hook.Add("OnEntityCreated", "On_shit_ent_is_created", function(ragdoll)
    if GetConVar("goremod_enable"):GetBool() then 
		if not GetConVar("goremod_can_gib_only_npc_corpse"):GetBool() and ragdoll:GetClass() == "prop_ragdoll" then
			timer.Simple(0, function()
				if IsValid(ragdoll) and not ragdoll.destructible_Corpse and not (goremod_npc_blacklist[string.lower(ragdoll:GetModel() or "")]) then
					gore_mod_ApplyCorpseEffects(ragdoll) 
				end
			end)
		end
	end
end)
include( "gore_mod/function.lua" )
include( "gore_mod/blast_limbs.lua" )
include( "gore_mod/shock_death.lua" )
include( "gore_mod/damege.lua" )
include( "gore_mod/giblist.lua" )
include( "gore_mod/hook.lua" )
include( "gore_mod/livedismenber.lua" )
include( "gore_mod/player_gore.lua" )
include( "gore_mod/npc_customization.lua" )
