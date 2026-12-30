-- These are kinda ugly, you probably want to change them:
local particles = {
    "decals/goremod_trail",
}

-- Use these, but shaderless i guess, or maybe use more of a "stain" rather than a "splat":
local decals = {
    "decals/Blood1",
    "decals/Blood3",
    "decals/Blood4",
    "decals/Blood5",
    "decals/Blood6",
    "decals/Blood2",
    "decals/Blood3",
}

-- Particle:
local particle_length_random = {min=100,max=100}
local particle_start_lengt_mult = 0.1
local particle_scale = 0.4

local particle_gravity = 1050
local particle_force = 200
local particle_pulsate_max_force = 100
local particle_pulsate_speed_mult = 8

local particle_reps_stream = 180
local particle_reps_burst = 150

local particle_fps = 60
local particle_lifetime = 5

local stream_particle_lifetime = 5
local burst_particle_lifetime = 5

-- Decal:
local decal_scale = 0.2

-- Sound:
local drip_sounds = {
    "bloodsplashing/drip_1.wav",
    "bloodsplashing/drip_2.wav",
    "bloodsplashing/drip_3.wav",
    "bloodsplashing/drip_4.wav",
    "bloodsplashing/drip_5.wav",    
    "bloodsplashing/drips_1.wav",
    "bloodsplashing/drips_2.wav",
    "bloodsplashing/drips_3.wav",
    "bloodsplashing/drips_4.wav",
    "bloodsplashing/drips_5.wav",
    "bloodsplashing/drips_6.wav",
    "bloodsplashing/spatter_grass_1.wav",
    "bloodsplashing/spatter_grass_2.wav",
    "bloodsplashing/spatter_grass_3.wav",
    "bloodsplashing/spatter_hard_1.wav",
    "bloodsplashing/spatter_hard_2.wav",
    "bloodsplashing/spatter_hard_3.wav",
    "bloodsplashing/drip_lowpass_1.wav",
    "bloodsplashing/drip_lowpass_2.wav",
    "bloodsplashing/drip_lowpass_3.wav",
    "bloodsplashing/drip_lowpass_4.wav",
    "bloodsplashing/drip_lowpass_5.wav",
}

local sound_level = 70

local squrt_sounds = {
    "squirting/artery_squirt_1.wav",
    "squirting/artery_squirt_2.wav",
    "squirting/artery_squirt_3.wav",
    "squirting/artery_squirt_3.wav",
    "squirting/artery_squirt_2.wav",
    "squirting/artery_squirt_1.wav",
    "squirting/artery_squirt_2.wav",
    "squirting/artery_squirt_2.wav",
    "squirting/artery_squirt_3.wav",
    "squirting/artery_squirt_1.wav",
    "squirting/artery_squirt_3.wav",
    "squirting/artery_squirt_2.wav",
}
local sound_level2 = 35

-- Impact:
local impact_chance = 1 -- 1 in x

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Function to get limb multiplier (CLIENT-SIDE)
local function GetLimbMultiplier(boneName)
    if CLIENT and GetLimbMultiplierForBone then
        return GetLimbMultiplierForBone(boneName)
    end
    return 1
end

local material_sets = {}
local function make_materials(tbl)
    -- Material handles are reusable; avoid resolving them for every wound.
    local key = table.concat(tbl, "|")
    if material_sets[key] then return material_sets[key] end
    local materials = {}

    for _,v in ipairs(tbl) do
        local imat = Material(v)
        table.insert(materials, imat)
    end
    
    material_sets[key] = materials
    return materials
end

local function SpawnCollisionParticle(pos,shitColor)
    if math.random(1,4) == 1 then return end
    local emitter = ParticleEmitter(pos)

    if not emitter then return end

    local mist = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), pos)
    if mist then
        mist:SetVelocity(Vector(math.random(-5, 5), math.random(-5, 5), math.random(-5, 5)))
        mist:SetDieTime(math.Rand(2.2, 2.4))
        mist:SetStartAlpha(255)
        mist:SetEndAlpha(0)
        mist:SetStartSize(10 / 2)
        mist:SetEndSize(10)
        mist:SetRoll(1)
        mist:SetRollDelta(0)
        mist:SetAirResistance(1)
        mist:SetGravity(Vector(math.Rand(-20, 20), math.Rand(-20, 20), math.Rand(10, -10)))
        mist:SetColor(shitColor.r, shitColor.g, shitColor.b)
        mist:SetCollide(true)
    end
    emitter:Finish()
end
                    
local nextStreamID = 0

local min_strenght = 0.25

-- Replicated server ConVars may not exist on the client yet. Do not create
-- local ConVars with these names or cache a missing result: replication must
-- remain authoritative once the server values arrive.
local function BloodFloat(name, default)
    local cv = GetConVar(name)
    return cv and cv:GetFloat() or default
end

local function BloodBool(name, default)
    local cv = GetConVar(name)
    if cv then return cv:GetBool() end
    return default
end

local function SourceTransform(ent, attachment)
    if not IsValid(ent) then return nil, nil, "removed" end
    if ent:GetNWBool("LambdaGore_ShockDeath", false) then return nil, nil, "removed" end
    if ent:IsDormant() then return nil, nil, "removed" end
    if not attachment then return ent:GetPos(), ent:GetForward() * -1 end
    if attachment.anchor < 0 or attachment.anchor >= ent:GetBoneCount() then return end
    local scale = ent:GetManipulateBoneScale(attachment.anchor)
    if scale:LengthSqr() == 0 then return nil, nil, "removed" end
    local matrix = ent:GetBoneMatrix(attachment.anchor)
    if not matrix then return end
    if matrix:GetScale():LengthSqr() < 0.000001 then return nil, nil, "removed" end
    local angles = matrix:GetAngles()
    local position = LocalToWorld(attachment.offset, angle_zero, matrix:GetTranslation(), angles)
    local direction = Vector(attachment.direction.x, attachment.direction.y, attachment.direction.z)
    direction:Rotate(angles)
    direction:Normalize()
    return position, direction
end

function EFFECT:Init(data)
    local flags = data:GetFlags()
    local source = data:GetEntity()
    self.BloodFlags = flags
    self.SourceIndex = IsValid(source) and source:EntIndex() or nil
    self.SourceDeadline = CurTime() + 2
    if bit.band(flags, 128) ~= 0 then
        -- GetEntIndex is not exposed on CEffectData in every game build.
        -- Tracked effects carry the source index in a standard integer field.
        if type(data.GetDamageType) == "function" then
            local index = data:GetDamageType()
            if isnumber(index) and index > 0 and index <= 65535 and index == math.floor(index) then self.SourceIndex = index end
        end
        self.BloodAttachment = {anchor = math.floor(data:GetMagnitude() + 0.5), bone = math.floor(data:GetRadius() + 0.5),
            offset = data:GetStart(), direction = data:GetNormal(), position = data:GetOrigin()}
    end
    self.WaitingSource = self.SourceIndex ~= nil
    self:StartStream(source)
end

function EFFECT:StartStream(ent)
    if not IsValid(ent) or ent:IsDormant() then return end
    if self.BloodAttachment and (self.BloodAttachment.anchor >= ent:GetBoneCount() or self.BloodAttachment.bone >= ent:GetBoneCount()) then return end
    self.WaitingSource = false
    local flags = self.BloodFlags or 0
    -- Materiais e cor pertencem a este efeito; timers simultâneos não os compartilham.
    local blood_water_color = Color(255, 23, 2)
    local decal_mats, particle_mats
    
    if bit.band(flags, 1) ~= 0 then
        local particles = {
            "decals/goremod_trail_yellow",
        }
        local decals = {
            "decals/yblood1",
            "decals/yblood2",
            "decals/yblood3",
            "decals/yblood4",
            "decals/yblood5",
            "decals/yblood6",
        }
        blood_water_color = Color(255, 255,0)
        decal_mats = make_materials(decals)
        particle_mats = make_materials(particles)
    else
                decal_mats = make_materials(decals)
        particle_mats = make_materials(particles)
    end

    -- Apply reps multiplier to particle count
    local reps_multiplier = math.max(0, BloodFloat("goremod_blood_stream_reps_multiplier", 1))
    self.reps = math.Clamp(math.floor((particle_reps_stream or 0) * reps_multiplier), 0, 1800)
    if self.reps == 0 then return end

    -- Get customizable values as LOCAL variables so they're captured in timer closure
    local size_mult = BloodFloat("goremod_stream_size", 1)
    local force_mult = BloodFloat("goremod_stream_force", 1)
    local spread_angle = BloodFloat("goremod_stream_spread", 5)
    local density = math.max(0.1, BloodFloat("goremod_stream_density", 1))
    
    -- NEW: Get bone name for limb multiplier
    local boneName = ""
    local sourceBone = self.BloodAttachment and self.BloodAttachment.bone or ent.bloodstream_lastdmgbone
    if isnumber(sourceBone) and sourceBone >= 0 and sourceBone < ent:GetBoneCount() then
        boneName = ent:GetBoneName(sourceBone) or ""
    end
    local limb_mult = GetLimbMultiplier(boneName)
    if limb_mult <= 0 then return end
    
    -- Apply limb multiplier ONLY to force and density (frequency)
    force_mult = force_mult * limb_mult
    density = density / limb_mult -- Divide density so higher multiplier = more frequent spurts
    
    -- Density now controls how often spurts happen (lower = more frequent)
    -- Convert density to delay: density 1 = normal, density 0.1 = very frequent, density 5 = very slow
    local spurt_delay = math.max(0.01, math.Rand(0.75, 2.5) * density / particle_fps)
    self.StreamDuration = self.reps * spurt_delay

    self.StartTime = CurTime()
    self.CurrentPos = SourceTransform(ent, self.BloodAttachment)
        or (self.BloodAttachment and self.BloodAttachment.position) or ent:GetPos()
    self.CurrentStrenght = 1
    self:UpdateExtraForce()

    -- Create unique timer name to prevent conflicts in multiplayer
    nextStreamID = nextStreamID + 1
    self.timername = "NextGen4BloodStreamTimer_" .. ent:EntIndex() .. "_" .. nextStreamID
    local emitter = ParticleEmitter(self.CurrentPos, false)

    if not emitter or self.reps <= 0 then
        if emitter then emitter:Finish() end
        return
    end

    -- Play squirt sound
    sound.Play(table.Random(squrt_sounds), self.CurrentPos, sound_level2, math.Rand(95, 105), BloodFloat("goremod_squirt_sound_volume", 1))

    -- Store self reference for timer callback
    local effect_self = self
    local reps = self.reps
    local sound_every = math.max(1, math.floor(reps / 12))
    local rep_index = 0
    local finished = false
    local function Finish()
        if not finished then finished = true emitter:Finish() end
    end

    timer.Create(self.timername, spurt_delay, reps, function()
        if not IsValid(ent) or not BloodBool("goremod_blood", true) then
            Finish()
            timer.Remove(effect_self.timername)
            return
        end
        rep_index = rep_index + 1
        local position, direction, reason = SourceTransform(ent, effect_self.BloodAttachment)
        if not position then
            if reason == "removed" then Finish() timer.Remove(effect_self.timername)
            elseif rep_index >= reps then Finish() end
            return
        end
        effect_self.CurrentPos = position
        if rep_index == 1 or rep_index % sound_every == 0 then
            sound.Play(table.Random(squrt_sounds), position, sound_level2, math.Rand(95, 105), BloodFloat("goremod_squirt_sound_volume", 1))
        end

        local length = math.Rand(particle_length_random.min, particle_length_random.max)

        local particle = emitter:Add(table.Random(particle_mats), position)
        -- Add pode falhar quando o cliente atinge o limite de partículas.
        if not particle then
            if rep_index >= reps then Finish() end
            return
        end
            
            -- Use default particle lifetime
            particle:SetDieTime(particle_lifetime * effect_self.CurrentStrenght)
            
            -- Apply size multiplier to particle size (NO limb multiplier)
            particle:SetStartSize(math.Rand(1.9, 3.8) * particle_scale * size_mult)
            particle:SetEndSize(0)
            particle:SetStartLength(length * particle_scale * particle_start_lengt_mult * size_mult)
            particle:SetEndLength(length * particle_scale * size_mult)
            
            particle:SetGravity(Vector(0, 0, -particle_gravity))
            
            -- Calculate base velocity with force multiplier (includes limb_mult)
            local base_velocity = direction * (particle_force + effect_self.ExtraForce) * effect_self.CurrentStrenght * force_mult
            
            -- Add spread/FOV to velocity
            if spread_angle > 0 then
                local spread_rad = math.rad(spread_angle)
                local random_pitch = math.Rand(-spread_rad, spread_rad)
                local random_yaw = math.Rand(-spread_rad, spread_rad)
                
                -- Create spread direction
                local basis = direction:Angle()
                local forward = direction
                local right = basis:Right()
                local up = basis:Up()
                
                -- Apply random angles for spread
                local spread_dir = forward + (right * math.sin(random_yaw)) + (up * math.sin(random_pitch))
                spread_dir:Normalize()
                
                -- Apply spread direction to velocity
                local velocity_magnitude = base_velocity:Length()
                base_velocity = spread_dir * velocity_magnitude
            end
            
            particle:SetVelocity(base_velocity)
            
            particle:SetCollide(true)
            particle:SetCollideCallback(function(_, pos, normal,hitnormal)
                if bit.band(util.PointContents(pos),CONTENTS_WATER) == CONTENTS_WATER and BloodBool("goremod_blood_do_decal", true) then
                    SpawnCollisionParticle(particle:GetPos(),blood_water_color)
                    particle:SetDieTime(0)
                elseif math.random(1, impact_chance) == 1 and (effect_self.CurrentStrenght or min_strenght) > 0.2 and BloodBool("goremod_blood_do_decal", true) then
                    -- Play blood drip sound
                    sound.Play(table.Random(drip_sounds), pos, sound_level, math.Rand(95, 105), BloodFloat("goremod_blood_sound_volume", 1))
                    
                    -- Apply size multiplier to decal size (NO limb multiplier)
                    local decal_size = decal_scale * size_mult
                    util.DecalEx(table.Random(decal_mats), Entity(0), pos, normal, Color(255, 255, 255), decal_size, decal_size)
                end
            end)

        if rep_index >= reps then Finish() end
    end)
end

function EFFECT:UpdateExtraForce()
    self.ExtraForce = particle_pulsate_max_force * (1 + math.sin(CurTime() * particle_pulsate_speed_mult))
end

function EFFECT:Think()
    if self.WaitingSource then
        if CurTime() >= self.SourceDeadline then self.WaitingSource = false return false end
        local source = self.SourceIndex and Entity(self.SourceIndex) or nil
        if not IsValid(source) then return true end
        self:StartStream(source)
        if self.WaitingSource then return true end
    end
	if not self.timername then return false end

    if timer.Exists(self.timername) then
        local lifetime = CurTime() - self.StartTime
        local dietime = math.max(0.05, self.StreamDuration)
        self.CurrentStrenght = math.Clamp(1 - (lifetime / dietime) * (1 - min_strenght), 0, 1)

        self:UpdateExtraForce()
        return true
    else
        return false
    end
end

function EFFECT:Render() end

