const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const read=name=>fs.readFileSync(path.resolve(__dirname,'../lua',name),'utf8');
const functions=read('gore_mod/function.lua'),hooks=read('gore_mod/hook.lua'),spray=read('effects/goremod_blood_spray/init.lua');
const bloodRule=functions.slice(functions.indexOf('function goremod_ShouldSuppressBlood('),functions.indexOf('function goremod_NotifyCharpleCut('));
const gib=functions.slice(functions.indexOf('function gore_mod_gib_PhysBone('),functions.indexOf('function noob_gore_TransferBones('));
const bloodHook=hooks.slice(hooks.indexOf('hook.Add( "noob_gore_make_limb_blood"'),hooks.indexOf('hook.Add( "noob_gore_make_gore_sound"'));
const sprayGuard=spray.slice(spray.indexOf('local function SourceTransform('),spray.indexOf('    if not attachment then'));
const normalize=s=>s.replace(/!=/g,'~=').replace(/!(?!=)/g,'not ').replace(/&&/g,'and');
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
function Vector(x,y,z) return {x=x,y=y,z=z} end
${bloodRule}
assert(goremod_ShouldSuppressBlood({}, {dmg_type=DMG_SHOCK}))
assert(goremod_ShouldSuppressBlood({}, {stunstick=true}))
assert(goremod_ShouldSuppressBlood({}, {no_blood=true}))
assert(goremod_ShouldSuppressBlood({goremod_shock_death=true}, {dmg_type=2}))
assert(not goremod_ShouldSuppressBlood({}, {dmg_type=2}) and not goremod_ShouldSuppressBlood({},nil))
local particles,gibs,sprays=0,0,0
function ParticleEffect() particles=particles+1 end
local limbBlood
hook={Call=function(name) if name=="noob_gore_on_gib_destroid" then gibs=gibs+1 end end,
 Add=function(_,_,callback) limbBlood=callback end}
gib_PhysBone_RAGDOLLS={}
function goremod_BeginBodyBoneCut() return {} end
function goremod_RecordBodyCutBone() end
function goremod_FinishBodyBoneCut() end
function goremod_ShouldExposeSkeleton() return false end
function goremod_GetSlicePhysBone() return 0 end
function gore_mod_colideBone() end
local function body()
 return {LookupBone=function() return 6 end,GetBonePosition=function() return Vector(0,0,70) end,
  GetAngles=function() return {} end,ManipulateBoneScale=function() end,GetPhysicsObjectNum=function() return {} end,
  GetChildBones=function() return {} end,EntIndex=function() return 1 end}
end
${normalize(gib)}
gore_mod_gib_PhysBone(body(),"head",{dmg_type=DMG_SHOCK,slice=false})
assert(particles==0 and gibs==1,"Shock should fragment the head without blood impact particles")
gore_mod_gib_PhysBone(body(),"head",{dmg_type=2,slice=false})
assert(particles==2 and gibs==2,"Ordinary dismemberment must retain its blood particles")
local charred=body() charred.goremod_shock_death=true
gore_mod_gib_PhysBone(charred,"head",{dmg_type=2,slice=false})
assert(particles==2 and gibs==3,"A charred shock corpse must remain bloodless")
function GetConVar() return {GetBool=function() return true end} end
function EffectData()
 local effect={}
 for _,name in ipairs({"SetEntity","SetFlags","SetDamageType","SetMagnitude","SetRadius","SetOrigin","SetStart","SetNormal"}) do effect[name]=function() end end
 return effect
end
util={Effect=function(name) assert(name=="goremod_blood_spray") sprays=sprays+1 end}
${bloodHook}
local attachment={anchor=5,bone=6,position={},offset={},direction={}}
limbBlood(body(),"head",attachment,{dmg_type=DMG_SHOCK})
limbBlood(charred,"head",attachment)
assert(sprays==0,"Shock cuts and charred corpses must never start wound blood streams")
limbBlood(body(),"head",attachment,{dmg_type=2})
assert(sprays==1,"Ordinary wounds must still produce blood streams")
${sprayGuard}
 return "unexpected"
end
local stopped={GetNWBool=function(_,name) assert(name=="LambdaGore_ShockDeath") return true end}
local _,_,state=SourceTransform(stopped,{})
assert(state=="removed","Existing blood streams must stop once their source becomes a shock corpse")
print("OK: bloodless shock/stunstick wounds, preserved ordinary blood, bloodless charred bodies and stopped existing wound streams")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
