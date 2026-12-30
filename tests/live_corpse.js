const fs = require('fs');
const path = require('path');
const {lua, lauxlib, lualib, to_luastring, to_jsstring} = require(process.env.BUILDMOD_TEST_RUNTIME);
const root = path.resolve(__dirname, '..', 'lua');
const read = name => fs.readFileSync(path.join(root, name), 'utf8');
const live = read('gore_mod/livedismenber.lua');
const transfer = live.slice(live.indexOf('function goremod_ApplyLiveMissingLimbs('), live.indexOf('local nextCrippleUpdate'));
const server = read('autorun/server/gore_mod_server.lua');
const deathPrefix = server.slice(server.indexOf('function goremod_do_ragdoll_gib_on_deafh('), server.indexOf('    local damageType ='));
const corpseHook = server.slice(server.indexOf('hook.Add("CreateEntityRagdoll", "Replace_shit_Ragdoll"'), server.indexOf('hook.Add("OnEntityCreated"'));
const source = `
function IsValid(v) return type(v)=="table" and v.valid~=false end
LambdaGoreLiveLimbs={{id="LeftArm"},{id="RightLeg"}}
local hidden,gaps=0,0
hook={Run=function(name) assert(name=="noob_gore_gap") gaps=gaps+1 end}
function gore_mod_gib_PhysBone(body,bone,data)
 assert(data.slice==true and data.nogibs==true)
 hidden=hidden+1
end
${transfer}
local body={LookupBone=function(_,name) if name=="arm" then return 5 end if name=="leg" then return 9 end end,
 GetModel=function() return "model" end, SetCollisionGroup=function() end,SetNWInt=function(self,key,value) self[key]=value end}
local owner={goremod_live_cuts={LeftArm={bone="arm",joint=2},RightLeg={bone="leg",joint=3}},
 IsPlayer=function() return false end,GetPos=function() return "origin" end}
goremod_ApplyLiveMissingLimbs(body,owner)
assert(hidden==2 and gaps==2 and body.bonegap_for_limb[5]==5 and body.bonegap_for_limb[9]==9)
goremod_ApplyLiveMissingLimbs(body,owner)
assert(hidden==2 and gaps==2,"Repeated corpse processing must not duplicate cuts or gaps")
goremod_model_gap_blacklist={}
gib_PhysBone_RAGDOLLS={}
function goremod_IsNPCBlacklisted() return false end
function goremod_TryShockDeathEffect() return false end
function goremod_TryLocalizedExplosion() return false end
${deathPrefix.replace(/!ragdoll/g, 'not ragdoll')} end
body.goremod_applied_live_cuts={}
goremod_do_ragdoll_gib_on_deafh(body,owner,{dmg_pos="origin"})
assert(hidden==4,"Live cuts must transfer even when death position equals owner origin")
body.goremod_applied_live_cuts={}
goremod_do_ragdoll_gib_on_deafh(body,owner,{})
assert(hidden==6,"Live cuts must transfer when death damage has no position")
local callback
function hook.Add(_,_,fn) callback=fn end
function GetConVar() return {GetBool=function() return true end} end
function gore_mod_ApplyCorpseEffects() end
COLLISION_GROUP_WEAPON=11
local calls=0
function goremod_do_ragdoll_gib_on_deafh(body,owner,data)
 calls=calls+1
 goremod_ApplyLiveMissingLimbs(body,owner)
end
${corpseHook}
body.goremod_applied_live_cuts={}
owner.dmg_pos="hit position"
callback(owner,body)
assert(body.LambdaGore_VisualWarmup==1,"NPC corpse spawns must enable the brief client visual warmup")
assert(calls==1 and hidden==8,"Normal NPC death must invoke the cut-transfer pipeline")
callback(owner,body)
assert(hidden==8)
print("OK: NPC death bridge, live cuts, invalid death positions and duplicate processing")
`;
const L=lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
