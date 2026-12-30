if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("gore_mod/gib_wall_slide.lua")
    AddCSLuaFile("gore_mod/gib_wall_visuals.lua")
else
    include("gore_mod/gib_wall_visuals.lua")
end
include("gore_mod/gib_wall_slide.lua")
