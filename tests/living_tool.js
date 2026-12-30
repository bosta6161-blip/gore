const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua');
const read=name=>fs.readFileSync(path.join(root,name),'utf8').replace(/^\uFEFF/,'');
const live=read('gore_mod/livedismenber.lua');
const helper=live.slice(live.indexOf('function goremod_DismemberLivingNPC('),live.indexOf('hook.Add("ScaleNPCDamage"'));
const source=`
CLIENT=false SERVER=true TOOL={}
HITGROUP_RIGHTARM,HITGROUP_LEFTARM,HITGROUP_RIGHTLEG,HITGROUP_LEFTLEG=4,5,6,7
DMG_GENERIC,DMG_SLASH=0,4
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
local vectors={} vectors.__index=vectors
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vectors) end
function vectors:DistToSqr(other) return (self.x-other.x)^2+(self.y-other.y)^2+(self.z-other.z)^2 end
vector_origin=Vector() angle_zero={}
local function band(a,b)
 local result,place=0,1
 for _=1,16 do
  if a%2>=1 and b%2>=1 then result=result+place end
  a,b,place=math.floor(a/2),math.floor(b/2),place*2
 end
 return result
end
bit={band=band,bor=function(a,b) return a+b-band(a,b) end,bnot=function(a) return 65535-a end}
${read('gore_mod/live_limb_defs.lua')}
local enabled=true
function GetConVar() return {GetBool=function() return enabled end} end
goremod_model_gap_blacklist={} gore_mod_npc_live_table={}
function goremod_IsNPCBlacklisted() return false end
hook={Run=function() end}
local destroyed,bleeding=0,0
local lastDamage
function destroy_npc_limb(_,_,damage) destroyed=destroyed+1 lastDamage=damage return true end
function goremod_DoBleed() bleeding=bleeding+1 end
local notifications=0
function goremod_NotifyCharpleCut() notifications=notifications+1 end
function goremod_ExposeSkeletonSubtree() return true end
function goremod_ShouldExposeSkeleton() return true end
${helper}
${read('weapons/gmod_tool/stools/ragdoll_gib_tool.lua')}
local names={}
for _,group in ipairs(LambdaGoreLiveLimbs) do for index,name in ipairs(group.bones) do names[name]=index end end
names['ValveBiped.Bip01_Spine']=0
local npc={IsNPC=function() return true end,IsRagdoll=function() return false end,
 Health=function() return 100 end,GetModel=function() return "npc.mdl" end,
 LookupBone=function(_,name) return names[name] end,GetBonePosition=function(_,bone) return Vector(bone,0,0) end,
 GetNWInt=function(self,key,default) return self[key] or default end,
 SetNWInt=function(self,key,value) self[key]=value end,
 DropWeapon=function(self) self.dropped=true end,SetEnemy=function() end,
 SetCurrentWeaponProficiency=function() end,SetSchedule=function() end}
function TOOL:GetOwner() return {} end
local trace={Entity=npc,HitPos=Vector(3,0,0),HitGroup=HITGROUP_RIGHTARM}
assert(TOOL:LeftClick(trace)==true and destroyed==1 and bleeding==1)
assert(npc.goremod_live_cuts.RightArm.joint==3 and npc.dropped and lastDamage.slice==false)
assert(TOOL:LeftClick(trace)==false and destroyed==1,"Repeated cuts cannot duplicate a missing hand")
trace.HitPos=Vector(2,0,0)
assert(TOOL:LeftClick(trace)==true and npc.goremod_live_cuts.RightArm.joint==2)
trace.HitGroup=HITGROUP_RIGHTLEG
assert(TOOL:RightClick(trace)==true and lastDamage.slice==true and lastDamage.dmg_force.z==1800)
assert(npc.goremod_live_cuts.RightLeg.joint==2 and npc.rightLegDestroid)
assert(notifications==3,"Each successful live cut must request the Charple overlay")
assert(TOOL:Reload(trace)==false,"Reload must not kill a living NPC")
trace.HitGroup=1
assert(TOOL:LeftClick(trace)==false,"Unsupported hitgroups must not cut a random limb")
enabled=false trace.HitGroup=HITGROUP_LEFTLEG
assert(TOOL:LeftClick(trace)==false)
print("OK: tool living NPC cuts, nearest joint, slice mode, progression, bleeding, masks and settings")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
