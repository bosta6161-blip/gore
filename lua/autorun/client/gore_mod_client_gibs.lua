-- Props exclusivos do cliente: sem Use, dano ou entidades físicas no servidor.
local gibs = {}
local nextUpdate = 0
local lastLimit = 500

local function RemoveAt(index)
    local entry = table.remove(gibs, index)
    if IsValid(entry.entity) then entry.entity:Remove() end
end

local function Clear()
    for i = #gibs, 1, -1 do RemoveAt(i) end
end

local function Prune(limit)
    for i = #gibs, 1, -1 do
        local entry = gibs[i]
        if not IsValid(entry.entity) or (entry.expires and CurTime() >= entry.expires) then RemoveAt(i) end
    end
    while #gibs > limit do RemoveAt(1) end
end

local function OnCollide(gib, data)
    if IsValid(gib) and goremod_TryStickSmallGib then
        goremod_TryStickSmallGib(gib, data, gib.goremod_yellow)
    end
    if not IsValid(gib) or gib.goremod_no_blood then return end
    if not IsValid(gib) or data.Speed <= 30 or data.DeltaTime <= 0.1 or CurTime() < (gib.goremod_next_impact or 0) then return end
    gib.goremod_next_impact = CurTime() + 0.15
    local yellow = gib.goremod_yellow
    ParticleEffect(yellow and "blood_impact_antlion_worker_01" or "blood_impact_red_01_goop", data.HitPos, gib:GetAngles(), gib)
    if math.random(1, 8) ~= 1 then return end
    sound.Play("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", data.HitPos, 75, 100, 1)
    local decals = GetConVar("goremod_blood_do_decal")
    if decals and decals:GetBool() and gib:GetModel() ~= "models/props_junk/watermelon01_chunk02a.mdl" then
        util.Decal(yellow and "YellowBlood" or "Blood", data.HitPos + data.HitNormal * 2, data.HitPos - data.HitNormal * 4, gib)
    end
end

local function ReceiveGibs(hasScale, hasAppearance, hasBloodless)
    local count = net.ReadUInt(6)
    local limit = math.Clamp(net.ReadUInt(13), 0, 6700)
    local fade = net.ReadFloat()
    local wake = net.ReadBool()
    lastLimit = limit
    Prune(limit)
    for _ = 1, count do
        -- Leia todos os campos mesmo quando o limite impede criar o prop.
        local model = net.ReadString()
        local position = net.ReadVector()
        local angles = net.ReadAngle()
        local velocity = net.ReadVector()
        local spin = net.ReadVector()
        local yellow = net.ReadBool()
        local meat = net.ReadBool()
        local scale = hasScale and math.Clamp(net.ReadFloat(), 0.1, 8) or 1
        local material = hasAppearance and net.ReadString() or nil
        local skin = hasAppearance and net.ReadUInt(8) or nil
        local ragdollGib = hasAppearance and net.ReadBool() or false
        local noBlood = hasBloodless and net.ReadBool() or false
        if limit > 0 and fade ~= 0 and file.Exists(model, "GAME") then
            while #gibs >= limit do RemoveAt(1) end
            local gib = ragdollGib and ClientsideRagdoll(model) or ents.CreateClientProp(model)
            if IsValid(gib) then
                gib.goremod_no_blood = noBlood
                if noBlood and gib.SetBloodColor then gib:SetBloodColor(DONT_BLEED) end
                if ragdollGib then
                    -- Client ragdolls move through their physics objects; SetPos
                    -- alone leaves the rendered skeleton at its spawn origin.
                    local origin, rotation = gib:GetPos(), gib:GetAngles()
                    for i = 0, gib:GetPhysicsObjectCount() - 1 do
                        local part = gib:GetPhysicsObjectNum(i)
                        if IsValid(part) then
                            local pos, ang = WorldToLocal(part:GetPos(), part:GetAngles(), origin, rotation)
                            pos, ang = LocalToWorld(pos * scale, ang, position, angles)
                            part:SetPos(pos) part:SetAngles(ang)
                            part:AddVelocity(velocity) part:AddAngleVelocity(spin) part:Wake()
                        end
                    end
                    gib:SetNoDraw(false) gib:DrawShadow(true)
                else
                    gib:SetPos(position)
                    gib:SetAngles(angles)
                end
                if scale ~= 1 then gib:SetModelScale(scale, 0) end
                gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
                if meat then gib:SetMaterial("models/flesh") end
                if material ~= nil and material ~= "" then gib:SetMaterial(material) end
                if skin then gib:SetSkin(skin) end
                if not ragdollGib then gib:Spawn() end
                if IsValid(gib) then
                    local phys = gib:GetPhysicsObject()
                    if IsValid(phys) then
                        if not ragdollGib then
                            phys:AddVelocity(velocity)
                            phys:AddAngleVelocity(spin)
                        end
                        if wake then phys:Wake() end
                        gib.goremod_yellow = yellow
                        gib:AddCallback("PhysicsCollide", OnCollide)
                        gibs[#gibs + 1] = {entity = gib, expires = fade >= 0 and fade < 998 and (CurTime() + fade) or nil}
                    else
                        -- Modelos sem malha física não ficam acumulados na cena.
                        gib:Remove()
                    end
                end
            end
        end
    end
end
net.Receive("LambdaGore_ClientGibs", function() ReceiveGibs(false) end)
net.Receive("LambdaGore_ClientGibsV2", function() ReceiveGibs(true) end)
net.Receive("LambdaGore_ClientGibsV3", function() ReceiveGibs(true, true) end)
net.Receive("LambdaGore_ClientGibsV4", function() ReceiveGibs(true, true, true) end)

hook.Add("Think", "LambdaGore_MaintainClientGibs", function()
    if CurTime() < nextUpdate then return end
    nextUpdate = CurTime() + 0.1
    local cv = GetConVar("goremod_gib_limit")
    Prune(cv and math.Clamp(cv:GetInt(), 0, 6700) or lastLimit)
end)
net.Receive("LambdaGore_ClearClientGibs", Clear)
hook.Add("PreCleanupMap", "LambdaGore_RemoveClientGibs", Clear)
hook.Add("ShutDown", "LambdaGore_ShutdownClientGibs", Clear)
