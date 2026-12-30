const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const file=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const helper=file.slice(file.indexOf('function goremod_NotifyCharpleCut('),file.indexOf('gib_PhysBone_RAGDOLLS = {}'));
const skeleton=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/skeleton.lua'),'utf8');
const spawn=skeleton.slice(skeleton.indexOf('function goremod_SkeletonEnabled('),skeleton.indexOf('function goremod_MarkSkeletonBone('));
const source=`
function IsValid(v) return type(v)=="table" end
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
local sent=0
local owner={SetNWBool=function(self,key,value) if key=="LambdaGore_DebugCharple" then self.marked=value end end,
 GetPos=function() return "origin" end}
function owner:GetClass() return "prop_ragdoll" end
function owner:GetAngles() return "angles" end
function owner:DeleteOnRemove(entity) self.cleanup=entity end
function owner:SetNWEntity(_,entity) self.networkSkeleton=entity end
function owner:SetNWString(key,value) self[key]=value end
local created=0
local model={}
for _,method in ipairs({"SetPos","SetAngles","Spawn","SetSolid","SetMoveType","SetLocalPos","SetLocalAngles"}) do model[method]=function() end end
function model:SetModel(value) self.mesh=value end
function model:GetModel() return self.mesh end
function model:SetSkin(value) self.skin=value end
function model:SetMaterial(value) self.material=value end
function model:LookupBone() return nil end
function model:SetParent(value) self.parent=value end
function model:AddEffects(value) self.effect=value end
EF_BONEMERGE=1
ents={Create=function(class) assert(class=="prop_dynamic_override") created=created+1 return model end}
${spawn}
net={Start=function(name) assert(name=="LambdaGore_CharpleOnCut") end,
 WriteEntity=function(entity) assert(entity==owner) end,SendPVS=function(position) assert(position=="origin") sent=sent+1 end}
${helper}
goremod_NotifyCharpleCut(owner)
assert(owner.marked==true and sent==1)
assert(created==1 and model.parent==owner and model.effect==EF_BONEMERGE)
assert(model.mesh=="models/player/skeleton.mdl" and model.skin==2 and model.goremod_ignore_dismemberment)
assert(model.material=="models/flesh")
assert(owner.cleanup==model and owner.networkSkeleton==model)
goremod_SpawnBonemergeSkeleton(owner)
assert(created==1,"Repeated cuts must reuse the server skeleton")
goremod_NotifyCharpleCut({goremod_ignore_dismemberment=true})
goremod_NotifyCharpleCut(nil)
assert(sent==1,"Protected debug entities must never request another Charple")
skeletonSettings.chance=0
goremod_NotifyCharpleCut(owner,{dmg_type=0})
goremod_NotifyCharpleCut(owner,{dmg_type=DMG_SLASH})
assert(sent==1,"Failed rolls and slash damage must not notify clients")
goremod_NotifyCharpleCut(owner,{dmg_type=DMG_BLAST})
assert(sent==2 and created==1,"Explosions must notify even at zero chance, reusing the existing skeleton")
goremod_NotifyCharpleCut(owner,{dmg_type=DMG_SHOCK})
assert(sent==3 and model.material=="models/charple/charple1_sheet" and owner.goremod_skeleton_charred,
 "Shock damage must apply Charple material to an already existing skeleton")
goremod_NotifyCharpleCut(owner,{dmg_type=DMG_ACID})
assert(sent==4 and model.material=="" and owner.LambdaGore_SkeletonMaterial=="__native" and not owner.goremod_skeleton_charred,
 "Acid must replace an existing shock appearance with native skeleton materials")
skeletonSettings.enabled=false
goremod_NotifyCharpleCut(owner,{dmg_type=DMG_SHOCK})
assert(sent==4,"The experimental switch must override guaranteed damage types")
print("OK: successful cut sends persistent marker and immediate Charple spawn event; protected entities excluded")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
