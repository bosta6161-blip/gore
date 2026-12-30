const fs=require('fs');
const path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const tool=fs.readFileSync(path.resolve(__dirname,'../lua/weapons/gmod_tool/stools/ragdoll_gib_tool.lua'),'utf8').replace(/^\uFEFF/,'');
const functions=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const helper=functions.slice(functions.indexOf('function goremod_gib_corpse_and_limbs('),functions.indexOf('function gore_mod_slice_gib('));
const dismember=functions.slice(functions.indexOf('function gore_mod_dismember_limb('),functions.indexOf('function gore_mod_ApplyCorpseEffects(')).replace(/!=/g,'~=').replace(/!(?!=)/g,'not ');
const source=`
TOOL={} CLIENT=false SERVER=true
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
function istable(v) return type(v)=="table" end
function Vector(x,y,z) return {x=x,y=y,z=z} end
vector_origin,angle_zero={},{}
DMG_SLASH,DMG_GENERIC=4,0
local enabled=true
function GetConVar() return {GetBool=function() return enabled end} end
goremod_model_gap_blacklist={}
local prepared,cuts,gibbed=0,0,0
function gore_mod_ApplyCorpseEffects() prepared=prepared+1 end
function gore_mod_dismember_limb(ent,name,data)
 cuts=cuts+1
 assert(name=="arm" and data.dmg_pos=="hit" and data.dmg_total_damege==100)
 ent.lastDamage=data
end
function gore_mod_gib_ragdolll() gibbed=gibbed+1 end
function goremod_CreateSkeletonRemnant() end
function goremod_ShouldExposeSkeleton() return false end
function goremod_ShouldSuppressBlood() return false end
function goremod_gib_corpse_and_limbs(ent,bone,data) assert(bone==0 and data.dmg_pos=="hit") gibbed=gibbed+1 end
hook={Call=function(_,_,_,_,data) assert(data.dmg_pos=="hit") end}
function gore_mod_GetClosestPhysBone_on_ragdoll() return 1 end
local body={IsRagdoll=function() return true end,IsNPC=function() return false end,
 IsNextBot=function() return false end,GetModel=function() return "body.mdl" end,
 GetPhysicsObjectCount=function() return 2 end,GetPhysicsObjectNum=function() return {} end,
 TranslatePhysBoneToBone=function(_,bone) return bone==0 and 0 or 5 end,
 GetBoneName=function(_,bone) return bone==0 and "root" or "arm" end,EmitSound=function() end,Remove=function() end}
${tool}
local trace={Entity=body,HitPos="hit",PhysicsBone=1}
assert(TOOL:LeftClick(trace)==true and cuts==1 and body.lastDamage.slice==false)
assert(TOOL:RightClick(trace)==true and cuts==2 and body.lastDamage.slice==true)
assert(body.lastDamage.dmg_force.z==1800,"Right click must give the severed limb a separating impulse")
trace.PhysicsBone=99
assert(TOOL:LeftClick(trace)==true and cuts==3)
trace.PhysicsBone=0
assert(TOOL:RightClick(trace)==false and cuts==3)
assert(TOOL:LeftClick(trace)==true and gibbed==1)
assert(TOOL:Reload(trace)==true and gibbed==2)
assert(TOOL:LeftClick({})==false)
enabled=false
assert(TOOL:Reload(trace)==false and gibbed==2)
enabled=true goremod_model_gap_blacklist['body.mdl']=true
assert(TOOL:LeftClick(trace)==false)
CLIENT=true
local before=prepared
assert(TOOL:LeftClick(trace)==true and prepared==before and cuts==3)
print("OK: tool trace targeting, slice/destroy metadata, root, reload, invalid targets and client prediction")
${helper}
local detached=0
function goremod_IsPhysBone(_,bone) return bone==2 end
function gore_mod_decap_ragdoll(_,name,data)
 assert(name=="physical" and type(data)=="table" and data.dmg_force==vector_origin)
 detached=detached+1
end
local corpse={GetBoneCount=function() return 3 end,
 TranslatePhysBoneToBone=function() return 0 end,
 GetChildBones=function(_,bone) assert(type(bone)=="number") return bone<2 and {bone+1} or {} end,
 GetBoneName=function(_,bone) return bone==2 and "physical" or "helper" end}
goremod_gib_corpse_and_limbs(corpse,nil)
assert(detached==1,"A whole corpse must default to render bone zero and pass damage recursively")
corpse.main_bone_sigma=1
goremod_gib_corpse_and_limbs(corpse,nil)
assert(detached==2)
goremod_gib_corpse_and_limbs(corpse,-1)
goremod_gib_corpse_and_limbs(corpse,99)
goremod_gib_corpse_and_limbs(nil,nil)
assert(detached==2)
print("OK: missing root index, detached limb root, helper traversal, damage propagation and invalid indices")
${dismember}
local hidden=0
local spawnResult
function gore_mod_decap_ragdoll() return spawnResult end
function goremod_GetSlicePhysBone() return 1 end
function gore_mod_gib_PhysBone() hidden=hidden+1 end
hook.Call=function() end
function body:LookupBone() return 5 end
body.bonegap_for_limb=nil
assert(gore_mod_dismember_limb(body,"arm",{slice=true})==false and hidden==0,
 "A failed detached-limb spawn must not remove the original")
spawnResult={}
assert(gore_mod_dismember_limb(body,"arm",{slice=true})==true and hidden==1)
body.no_limb=true
assert(gore_mod_dismember_limb(body,"arm",{slice=true})==false and hidden==1)
print("OK: successful separation, failed-spawn protection and no-limb restriction")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
