const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua');
const read=file=>fs.readFileSync(path.join(root,file),'utf8');
const normalize=s=>s.replace(/!=/g,'~=').replace(/!(?!=)/g,'not ').replace(/&&/g,'and').replace(/\|\|/g,'or');
const hooks=read('gore_mod/hook.lua');
const spawn=hooks.slice(hooks.indexOf('hook.Add( "noob_gore_on_gib_destroid"'));
const source=`
function IsValid(v) return type(v)=="table" end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
function math.Clamp(v,a,b) return math.max(a,math.min(b,v)) end
function table.HasValue() return false end
local callbacks={}
hook={Add=function(event,_,fn) callbacks[event]=fn end}
local now=10
function CurTime() return now end
function GetConVar(name) return {GetBool=function() return name~="goremod_debug" end} end
function goremod_ShouldSuppressBlood() return false end
function goremod_IsStunstickDamage() return false end
function goremod_TryLocalizedExplosion() return false end
gib_PhysBone_RAGDOLLS={} goremod_model_gap_blacklist={} gore_mod_slice_damege={}
local force={Angle=function() return {} end,Length=function() return 100 end}
local damage={GetDamageType=function() return 2 end,GetDamagePosition=function() return {} end,
 GetDamageForce=function() return force end,GetDamage=function() return 10 end,IsDamageType=function() return false end}
local body={destructible_Corpse=true,gore_mod_boneHealth={[1]=1},gib_bone={},main_bone_sigma=5,
 IsRagdoll=function() return true end,GetModel=function() return "body.mdl" end,
 TranslatePhysBoneToBone=function() return 5 end,GetBoneName=function(_,bone) return bone==5 and "arm" or "pelvis" end,
 GetBonePosition=function() return {} end,GetAngles=function() return {} end,EmitSound=function() end,Remove=function() end}
function gore_mod_GetClosestPhysBone_on_ragdoll() return 1 end
function ParticleEffect() end
function goremod_CreateSkeletonRemnant() end
local split,fragments=0,0
function goremod_gib_corpse_and_limbs(ent)
 split=split+1
 assert(ent.goremod_is_gibbed,"Terminal destruction must be claimed before spawning")
 now=now+2
 callbacks.EntityTakeDamage(ent,damage)
end
hook.Call=function(_,_,_,name) fragments=fragments+1 assert(name=="arm","Detached limbs must not emit pelvis gibs") end
${normalize(read('gore_mod/damege.lua'))}
callbacks.EntityTakeDamage(body,damage)
now=now+10
callbacks.EntityTakeDamage(body,damage)
assert(split==1 and fragments==1,"Repeated/reentrant damage must not repeatedly split a destroyed limb")
local packs=0
function SpawnPackGibs(ent,bone,_,data)
 packs=packs+1
 callbacks.noob_gore_on_gib_destroid(ent,bone,data)
 return true
end
${normalize(spawn)}
local ent={LookupBone=function(_,name) return name=="arm" and 1 or 2 end}
callbacks.noob_gore_on_gib_destroid(ent,"arm",{})
callbacks.noob_gore_on_gib_destroid(ent,"arm",{})
callbacks.noob_gore_on_gib_destroid(ent,"hand",{})
assert(packs==2,"Each bone may fragment once, including recursive callbacks")
callbacks.noob_gore_on_gib_destroid({goremod_ignore_dismemberment=true},"arm",{})
assert(packs==2,"Protected Charple helpers must never generate gibs")
print("OK: repeated/reentrant limb damage, source-bone fragmentation guard and correct limb gib model")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
