if SERVER then
    AddCSLuaFile("lambda_gore_lists/shared.lua")
    AddCSLuaFile("lambda_gore_lists/menu.lua")
    AddCSLuaFile("lambda_gore_lists/preview.lua")
    AddCSLuaFile("lambda_gore_lists/body_preview.lua")
    AddCSLuaFile("lambda_gore_lists/export.lua")
end
include("lambda_gore_lists/shared.lua")
if SERVER then
    include("lambda_gore_lists/server.lua")
else
    include("lambda_gore_lists/export.lua")
    include("lambda_gore_lists/body_preview.lua")
    include("lambda_gore_lists/preview.lua")
    include("lambda_gore_lists/menu.lua")
end
