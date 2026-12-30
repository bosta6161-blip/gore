const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua');
const read=name=>fs.readFileSync(path.join(root,name),'utf8').replace(/^\uFEFF/,'');
const skeleton=read('gore_mod/skeleton.lua');
const policy=skeleton.slice(0,skeleton.indexOf('function goremod_SpawnBonemergeSkeleton('));
const server=read('autorun/server/gore_mod_server.lua');
const deathPrefix=server.slice(server.indexOf('function goremod_do_ragdoll_gib_on_deafh('),server.indexOf('    local damageType =')).replace(/!(?!=)/g,'not ');
const damageHook=server.slice(server.indexOf('hook.Add("EntityTakeDamage", "pai_do_reabilitado"'),server.indexOf('hook.Add("CreateEntityRagdoll", "Replace_shit_Ragdoll"'));
const corpseHook=server.slice(server.indexOf('hook.Add("CreateEntityRagdoll", "Replace_shit_Ragdoll"'),server.indexOf('hook.Add("OnEntityCreated"'));
const source=`
function IsValid(value) return type(value)=="table" and value.valid~=false end
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
DMG_DISSOLVE=67108864
DONT_BLEED=-1
local settings={goremod_enable=true,goremod_shock_death_EXPEREMENTAL=false,goremod_skeleton_EXPEREMENTAL=false}
function GetConVar(name) return {GetBool=function() return settings[name]==true end,GetFloat=function() return 0 end} end
${policy}
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec.__mul(a,b) return Vector(a.x*b,a.y*b,a.z*b) end
function vec:Angle() return angle_zero end
function VectorRand() return Vector(1,0,0) end
vector_origin=Vector() angle_zero={}
local timers,created={},0
timer={Create=function(name,interval,repetitions,callback)
 assert(interval==0.3 and repetitions==10)
 created=created+1 timers[name]={callback=callback,remaining=repetitions}
end,Remove=function(name) timers[name]=nil end}
local function pulse(name)
 local t=timers[name] assert(t,"Expected an active convulsion timer")
 t.callback()
 t.remaining=t.remaining-1
 if t.remaining==0 then timers[name]=nil end
end
function EffectData()
 local effect={}
 for _,field in ipairs({"Origin","Entity","Scale","Magnitude","Radius"}) do
  local key=field effect["Set"..key]=function(self,value) self[key]=value end
 end
 return effect
end
util={Effect=function(name,effect)
 assert(name=="TeslaHitBoxes" and effect.Scale==50 and effect.Magnitude==10 and effect.Radius==10)
 effect.Entity.sparks=(effect.Entity.sparks or 0)+1
end}
local function physics(moving)
 return {IsMotionEnabled=function() return moving end,Wake=function(self) self.awake=true end,
  AddVelocity=function(self,v) assert(v.x==320) self.impulses=(self.impulses or 0)+1 end}
end
local function corpse(id,head)
 local rag={head=head,physics={[0]=physics(true),[1]=physics(true),[2]={valid=false},[3]=physics(false)}}
 function rag:EntIndex() return id end
 function rag:GetModel() return "compatible.mdl" end
 function rag:SetNWBool(name,value) self[name]=value end
 function rag:SetNWInt(name,value) self[name]=value end
 function rag:SetMaterial(value) self.material=value end
 function rag:SetBloodColor(value) self.bloodColor=value end
 function rag:LookupBone(name)
  if name=="ValveBiped.Bip01_Head1" then return self.head end
  return self.limbBones and self.limbBones[name]
 end
 function rag:GetBonePosition() return Vector(0,0,70) end
 function rag:GetPos() return vector_origin end
 function rag:GetPhysicsObjectCount() return 4 end
 function rag:GetPhysicsObjectNum(index) return self.physics[index] end
 function rag:EmitSound(name) assert(name=="DoSpark") self.sounds=(self.sounds or 0)+1 end
 function rag:CallOnRemove(_,callback) self.onRemove=callback end
 return rag
end
local gibCalls,limbCalls,exposed,notified=0,0,0,0
function gore_mod_dismember_limb(rag,name,damage)
 if name~="ValveBiped.Bip01_Head1" then
  assert(rag.limbBones[name] and not damage.slice and damage.no_limb_falloff)
  assert(damage.goremod_shock_limb_gibs and damage.no_blood and goremod_ShouldExposeSkeleton(damage,rag))
  limbCalls=limbCalls+1 rag.explodedLimb=name
  return true
 end
 assert(name=="ValveBiped.Bip01_Head1" and not damage.slice)
 assert(damage.dmg_force.z>0,
  "The head explosion must retain an upward launch while allowing force tuning")
 assert(damage.goremod_shock_head_gibs,"The delayed head explosion must tag its fragments for Charple appearance and upward spread")
 assert(goremod_ShouldExposeSkeleton(damage,rag),"The shock option must reveal the skull with the general skeleton option off")
 gibCalls=gibCalls+1 rag.headDamage=damage
 return not rag.alreadyMissing
end
function goremod_ExposeSkeletonSubtree(rag,bone,damage)
 assert(bone==6 and goremod_ShouldExposeSkeleton(damage,rag)) exposed=exposed+1 return true
end
function goremod_NotifyCharpleCut() notified=notified+1 end
${read('gore_mod/shock_death.lua')}
local npc={IsNPC=function() return true end,IsPlayer=function() return false end,GetPos=function() return vector_origin end}
local rag=corpse(1,6)
assert(not goremod_TryShockDeathEffect(rag,npc,{dmg_type=DMG_SHOCK}) and created==0)
settings.goremod_shock_death_EXPEREMENTAL=true
assert(not goremod_TryShockDeathEffect(rag,npc,{dmg_type=2}),"An earlier nonlethal shock must not affect a later bullet death")
assert(not goremod_TryShockDeathEffect(rag,npc,{dmg_type=DMG_SHOCK+DMG_DISSOLVE}))
assert(not goremod_TryShockDeathEffect(rag,npc,{dmg_type=DMG_SHOCK+DMG_SLASH}))
assert(not goremod_TryShockDeathEffect(rag,{IsNPC=function() return false end},{dmg_type=DMG_SHOCK}))
assert(goremod_TryShockDeathEffect(rag,npc,{dmg_type=DMG_SHOCK+2}))
assert(rag.material=="models/charple/charple1_sheet" and rag.LambdaGore_ShockDeath and rag.bloodColor==DONT_BLEED and gibCalls==0)
assert(goremod_TryShockDeathEffect(rag,npc,{dmg_type=DMG_SHOCK}) and created==1 and gibCalls==0,
 "Repeated corpse callbacks must not duplicate head explosions or timers")
for _=1,4 do pulse("LambdaGore_ShockDeath_1") end
assert(gibCalls==0,"The head must remain intact during the first 1.2 seconds")
pulse("LambdaGore_ShockDeath_1")
assert(gibCalls==1,"The head must explode at the fifth pulse, after 1.5 seconds")
for _=6,10 do pulse("LambdaGore_ShockDeath_1") end
assert(gibCalls==1,"Later convulsions must not explode the head again")
assert(not timers.LambdaGore_ShockDeath_1 and rag.sparks==10 and rag.sounds==10)
assert(rag.physics[1].impulses==10 and not rag.physics[0].impulses and not rag.physics[3].impulses,
 "Only movable non-root bodies should convulse; frozen physics must stay frozen")
local missing=corpse(2,nil)
assert(goremod_TryShockDeathEffect(missing,npc,{dmg_type=DMG_SHOCK}) and gibCalls==1,
 "Models without a head bone still get texture and convulsions")
missing.onRemove() assert(not timers.LambdaGore_ShockDeath_2)
local removed=corpse(3,6)
goremod_TryShockDeathEffect(removed,npc,{dmg_type=DMG_SHOCK})
removed.valid=false pulse("LambdaGore_ShockDeath_3")
assert(not timers.LambdaGore_ShockDeath_3)
local stopped=corpse(4,6)
goremod_TryShockDeathEffect(stopped,npc,{dmg_type=DMG_SHOCK})
settings.goremod_shock_death_EXPEREMENTAL=false pulse("LambdaGore_ShockDeath_4")
assert(not timers.LambdaGore_ShockDeath_4 and not stopped.sparks)
settings.goremod_shock_death_EXPEREMENTAL=true
local previous=corpse(5,6) previous.alreadyMissing=true
goremod_TryShockDeathEffect(previous,npc,{dmg_type=DMG_SHOCK})
for _=1,5 do pulse("LambdaGore_ShockDeath_5") end
assert(exposed==1 and notified==1,"An already missing head must still expose its skull")
function goremod_GetSlicePhysBone(_,bone) return ({[7]=1,[8]=3})[bone] end
local limbRag=corpse(10,6)
limbRag.limbBones={['ValveBiped.Bip01_R_UpperArm']=7,['ValveBiped.Bip01_L_UpperArm']=8,['ValveBiped.Bip01_R_Thigh']=9}
limbRag.gib_bone={[1]=1}
goremod_TryShockDeathEffect(limbRag,npc,{dmg_type=DMG_SHOCK})
for _=1,4 do pulse("LambdaGore_ShockDeath_10") end
assert(limbCalls==0,"Shock must leave arms and legs intact before the head explosion")
pulse("LambdaGore_ShockDeath_10")
assert(limbCalls==0 and not limbRag.explodedLimb,"Shock must explode only the head, even when intact physical limbs exist")
for _=6,10 do pulse("LambdaGore_ShockDeath_10") end
goremod_TryShockDeathEffect(limbRag,npc,{dmg_type=DMG_SHOCK})
assert(limbCalls==0,"Later convulsions must not explode additional limbs")
local noLimbs=corpse(11,nil)
noLimbs.limbBones={['ValveBiped.Bip01_R_UpperArm']=7}
noLimbs.bonegap_for_limb={[7]=7}
goremod_TryShockDeathEffect(noLimbs,npc,{dmg_type=DMG_SHOCK})
for _=1,5 do pulse("LambdaGore_ShockDeath_11") end
assert(limbCalls==0,"Models without a head must not substitute an arm or leg explosion")
goremod_model_gap_blacklist={} gib_PhysBone_RAGDOLLS={}
function goremod_IsNPCBlacklisted() return false end
function goremod_ApplyLiveMissingLimbs() end
function goremod_TryLocalizedExplosion() return false end
${deathPrefix} end
local integrated=corpse(6,6)
goremod_do_ragdoll_gib_on_deafh(integrated,npc,{dmg_type=DMG_SHOCK})
assert(integrated.goremod_shock_death and timers.LambdaGore_ShockDeath_6,
 "Shock deaths must run before the ordinary pipeline rejects missing hit positions")
local stick={GetClass=function() return "weapon_stunstick" end}
local crowbar={GetClass=function() return "weapon_crowbar" end}
local attacker={active=stick,GetClass=function() return "player" end,GetActiveWeapon=function(self) return self.active end}
local info={kind=DMG_CLUB,inflictor=attacker}
function info:GetDamageType() return self.kind end
function info:GetInflictor() return self.inflictor end
function info:GetAttacker() return attacker end
function info:GetDamagePosition() return vector_origin end
function info:GetDamageForce() return vector_origin end
function info:GetDamage() return 100 end
assert(goremod_IsStunstickDamage(info),"Native stunstick damage uses CLUB with the attacker as inflictor")
info.inflictor=stick
assert(goremod_IsStunstickDamage(info),"Direct weapon inflictors must work too")
info.inflictor={GetClass=function() return "prop_physics" end}
assert(not goremod_IsStunstickDamage(info),"Holding a stunstick must not classify prop damage as shock")
info.inflictor=attacker attacker.active=crowbar
assert(not goremod_IsStunstickDamage(info),"Crowbars must remain ordinary CLUB damage")
attacker.active=stick info.kind=2
assert(not goremod_IsStunstickDamage(info),"Non-melee damage must not be mistaken for a stunstick hit")
local callbacks={}
hook={Add=function(event,_,callback) callbacks[event]=callback end}
game={SinglePlayer=function() return false end}
${damageHook}
${corpseHook}
function gore_mod_ApplyCorpseEffects() end
info.kind=DMG_CLUB
callbacks.EntityTakeDamage(npc,info)
assert(npc.goremod_stunstick_damage and npc.dmg_type==DMG_CLUB)
attacker.active=crowbar
local stunned=corpse(8,6)
callbacks.CreateEntityRagdoll(npc,stunned)
assert(not stunned.headDamage,"Stunstick deaths must also delay the head explosion")
for _=1,5 do pulse("LambdaGore_ShockDeath_8") end
assert(stunned.goremod_shock_death and bit.band(stunned.headDamage.dmg_type,DMG_SHOCK)~=0,
 "Stunstick recognition must survive weapon switches between hit and corpse creation")
assert(info.kind==DMG_CLUB,"The real damage type must not be changed")
info.kind=2 callbacks.EntityTakeDamage(npc,info)
assert(not npc.goremod_stunstick_damage)
local shot=corpse(9,6)
callbacks.CreateEntityRagdoll(npc,shot)
assert(not shot.goremod_shock_death,"A later bullet death must clear the stunstick marker")
settings.goremod_enable=false
assert(not goremod_TryShockDeathEffect(corpse(7,6),npc,{dmg_type=DMG_SHOCK}))
${read('gore_mod/config_schema.lua')}
local option=LambdaGoreConfig.byName.goremod_shock_death_EXPEREMENTAL
assert(option and option.default==0 and option.page=="experimental")
print("OK: opt-in shock deaths, mixed damage masks, independent skull, texture, bounded convulsions, cleanup, missing heads and death integration")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
