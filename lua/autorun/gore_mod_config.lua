if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("gore_mod/config_schema.lua")
end
include("gore_mod/config_schema.lua")
if SERVER then include("gore_mod/config_network.lua") end
