
-- IMPORTANT
-- =========
-- Set this to your file name without the ".lua" on the end
-- Sandbox tools use the filename for storing information and translations
local FileName = "bone_tool.lua"

TOOL.Name = "ragdoll gib tool"

TOOL.Category = "Poser"
if CLIENT then

	TOOL.Information = {

		{ name = "info"},
		{ name = "left" },
		{ name = "right" },
	}
	language.Add("tool.ragdoll_gib_tool.name", "Ragdoll gib tool")
	language.Add("tool.ragdoll_gib_tool.desc", "Dismember ragdolls and compatible NPCs. NPCs require Live Dismemberment enabled.")
	language.Add("tool.ragdoll_gib_tool.0", "Click a ragdoll or a compatible NPC arm or leg")
	language.Add( "tool.ragdoll_gib_tool.left", "Destroy a ragdoll or NPC limb" )
	language.Add( "tool.ragdoll_gib_tool.right", "Detach a ragdoll or NPC limb" )
end
if SERVER then

function TOOL:LeftClick(trace)
	local ent = trace.Entity
	if not IsValid(ent) then return false end
	if ent:IsNPC() or ent:IsNextBot() then 
		if not goremod_ToolLiveDismember then return false end
        return goremod_ToolLiveDismember(ent, trace.HitPos, false, self:GetOwner(), trace.HitGroup)
	end
	if IsValid(ent) and ent:IsRagdoll() then
		local dmg_data = {
			dmg_force = Vector(0,0,0),
			slice = false 
		}
		local hitposition = trace.HitPos --get HitPos from trace
		local hit = gore_mod_GetClosestPhysBone_on_ragdoll(ent,hitposition)
		if not hit then return false end
		local bone = ent:TranslatePhysBoneToBone(hit)
		local bone_name = ent:GetBoneName( bone ) 	
		gore_mod_dismember_limb(ent,bone_name,dmg_data) 

		ent:EmitSound('garrysmod/save_load'..math.random(1,3)..'.wav', 75, 100, 0.4) --make funny sound
	end
end

function TOOL:RightClick(trace)
	local ent = trace.Entity
	if not IsValid(ent) then return false end
	if ent:IsNPC() or ent:IsNextBot() then 
		if not goremod_ToolLiveDismember then return false end
        return goremod_ToolLiveDismember(ent, trace.HitPos, true, self:GetOwner(), trace.HitGroup)
	end
	if IsValid(ent) and ent:IsRagdoll() then
		local dmg_data = {
			dmg_force = Vector(0,0,0),
			slice = true  
		}
		local hitposition = trace.HitPos --get HitPos from trace
		local hit = gore_mod_GetClosestPhysBone_on_ragdoll(ent,hitposition)
		if not hit then return false end
		local bone = ent:TranslatePhysBoneToBone(hit)
		local bone_name = ent:GetBoneName( bone ) 	
		gore_mod_dismember_limb(ent,bone_name,dmg_data)
		ent:EmitSound('garrysmod/save_load'..math.random(1,3)..'.wav', 75, 100, 0.4) --make funny sound
	end
end
function TOOL:Reload(trace)
	local ent = trace.Entity
	if not IsValid(ent) then return false end
	if ent:IsNPC() or ent:IsNextBot() then 
		ent:EmitSound('phx/hmetal'..math.random(1,3)..'.wav', 75, 100, 0.4) --make metal sound
		return
	end
	if IsValid(ent) and ent:IsRagdoll() then
		gore_mod_gib_ragdolll(ent,Vector(0,0,0),true)
	end
end
end

-- This controls the part of the UI which shows options for this tool
function TOOL.BuildCPanel(panel)
    panel:AddControl("Header", {
		Text = "Ragdoll Gib Tool",
		Description = "Left click destroys a limb; right click detaches it. Living NPCs require Enable Gore and Live Dismemberment. Aim at an arm or leg joint. Reload only gibs ragdolls."
	}) 
end
function destroy_ragdoll_joints( ply, ent, data )
	if ( CLIENT ) then return end
    for k, v in pairs(data) do --no more shit code
		ent:RemoveInternalConstraint(v)
    end
	duplicator.StoreEntityModifier( ent, "RemoveInternalConstraint", data )
end
