const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const read=name=>fs.readFileSync(path.resolve(__dirname,'../lua',name),'utf8');
const server=read('autorun/server/gore_mod_server.lua');
const deathPrefix=server.slice(server.indexOf('function goremod_do_ragdoll_gib_on_deafh('),server.indexOf('    local damageType =')).replace(/!(?!=)/g,'not ');
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
DMG_DISSOLVE=67108864
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
function table.Copy(t) local copy={} for k,v in pairs(t) do copy[k]=v end return copy end
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec:Distance(other) return math.sqrt((self.x-other.x)^2+(self.y-other.y)^2+(self.z-other.z)^2) end
function vec:Angle() return {} end
local mode,ratio=2,0.5
function GetConVar(name) return {GetInt=function() return mode end,GetFloat=function() return ratio end,
 GetBool=function() return name~="goremod_debug" end} end
local names={[0]="ValveBiped.Bip01_Pelvis",[1]="ValveBiped.Bip01_Spine2",[2]="ValveBiped.Bip01_R_UpperArm",[3]="ValveBiped.Bip01_R_Forearm",
 [4]="ValveBiped.Bip01_R_Hand",[5]="ValveBiped.Bip01_L_UpperArm",[6]="ValveBiped.Bip01_R_Thigh",[7]="ValveBiped.Bip01_Head1"}
local positions={[0]=0,[1]=0,[2]=8,[3]=14,[4]=18,[5]=55,[6]=65,[7]=75}
local parents={[0]=-1,[1]=0,[2]=1,[3]=2,[4]=3,[5]=1,[6]=0,[7]=1}
local function body()
 local rag={gore_mod_boneHealth={},gib_bone={},physics={},destructible_Corpse=true}
 for i=0,7 do rag.gore_mod_boneHealth[i]=40 rag.physics[i]={GetPos=function() return Vector(positions[i],0,0) end} end
 function rag:GetPhysicsObjectCount() return 8 end
 function rag:TranslatePhysBoneToBone(index) return index end
 function rag:GetPhysicsObjectNum(index) return self.physics[index] end
 function rag:GetBoneCount() return 8 end
 function rag:GetBoneName(bone) return names[bone] end
 function rag:GetBoneParent(bone) return parents[bone] end
 function rag:GetModel() return "compatible.mdl" end
 function rag:IsRagdoll() return true end
 function rag:Remove() error("Localized blast must never remove the whole body") end
 return rag
end
local cuts={}
function gore_mod_dismember_limb(rag,name,data)
 assert(name~="ValveBiped.Bip01_Pelvis" and name~="ValveBiped.Bip01_Spine2")
 assert(data.no_limb_falloff and data.slice==false)
 cuts[#cuts+1]={rag=rag,name=name,damage=data}
 return true
end
${read('gore_mod/blast_limbs.lua')}
local damage={dmg_type=DMG_BLAST,dmg_pos=Vector(),dmg_force=Vector(),dmg_total_damege=100}
local rag=body()
assert(goremod_TryLocalizedExplosion(rag,damage,false))
assert(#cuts==1 and cuts[1].name==names[2],"One nearby arm subtree must be cut once, without redundant forearm/hand cuts")
assert(rag.gore_mod_boneHealth[0]==40 and rag.gore_mod_boneHealth[1]==40 and rag.gore_mod_boneHealth[5]==40,
 "Torso and distant limbs must keep their health")
assert(rag.gore_mod_boneHealth[2]<rag.gore_mod_boneHealth[3] and rag.gore_mod_boneHealth[3]<rag.gore_mod_boneHealth[4],
 "Damage must diminish with distance from the explosion")
assert(damage.no_limb_falloff==nil and damage.slice==nil and damage.dmg_total_damege==100,
 "Localized gore must not mutate the shared damage record")
cuts={}
local weak=body()
local weakDamage=table.Copy(damage) weakDamage.dmg_total_damege=25
goremod_TryLocalizedExplosion(weak,weakDamage,false)
assert(#cuts==0 and weak.gore_mod_boneHealth[2]==15,"Existing corpses must respect limb health")
local fresh=body()
goremod_TryLocalizedExplosion(fresh,weakDamage,true)
assert(#cuts==1,"Fresh NPC deaths must use the killshot dismember ratio")
ratio=0 cuts={}
goremod_TryLocalizedExplosion(body(),damage,true)
assert(#cuts==0,"Zero killshot ratio must disable death-time dismemberment")
ratio=0.5
local removed=body() removed.gib_bone[2]=2 removed.gib_bone[3]=3 removed.gib_bone[4]=4
removed.main_bone_sigma=5 removed.goremod_bone_to_ignore={[6]=6} removed.slice_gib={[0]=0}
assert(goremod_TryLocalizedExplosion(removed,damage,false) and #cuts==0,
 "Removed limbs, ignored bones, detached roots and hidden outer bones must be excluded")
local missing=table.Copy(damage) missing.dmg_pos=nil
assert(goremod_TryLocalizedExplosion(body(),missing,false) and #cuts==0,"Missing blast origins must preserve the body")
mode=1 assert(not goremod_TryLocalizedExplosion(body(),damage,false))
mode=3 assert(not goremod_TryLocalizedExplosion(body(),damage,false))
mode=2
assert(not goremod_TryLocalizedExplosion(body(),{dmg_type=2},false))
assert(not goremod_TryLocalizedExplosion(body(),{dmg_type=DMG_BLAST+DMG_DISSOLVE},false))
goremod_model_gap_blacklist={} gib_PhysBone_RAGDOLLS={}
function goremod_IsNPCBlacklisted() return false end
function goremod_ApplyLiveMissingLimbs() end
function goremod_TryShockDeathEffect() error("Localized blast must intercept the full death pipeline") end
${deathPrefix} end
local owner={GetPos=function() return damage.dmg_pos end}
goremod_do_ragdoll_gib_on_deafh(body(),owner,damage)
assert(#cuts==1,"Localized death blasts must work even when the impact equals the NPC origin")
local callback
hook={Add=function(_,_,fn) callback=fn end}
function CurTime() return 10 end
function goremod_ShouldSuppressBlood() return false end
function goremod_IsStunstickDamage() return false end
${read('gore_mod/damege.lua').replace(/!(?!=)/g,'not ')}
local liveCorpse=body()
callback(liveCorpse,{GetDamageType=function() return DMG_BLAST end,GetDamagePosition=function() return Vector() end,
 GetDamageForce=function() return Vector() end,GetDamage=function() return 100 end})
assert(#cuts==2,"Explosions hitting existing ragdolls must use the same localized path")
${read('gore_mod/config_schema.lua')}
local option=LambdaGoreConfig.byName.goremod_npc_explode_type
assert(option.choices[2][1]==2 and option.default==1,"The new menu mode must preserve the existing default")
print("OK: localized blast selection/falloff, torso preservation, ancestor cut planning, health/killshot rules, excluded bones, and both death/corpse paths")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
