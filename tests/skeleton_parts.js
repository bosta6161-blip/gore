const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const skeleton=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/skeleton.lua'),'utf8');
const schema=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/config_schema.lua'),'utf8');
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" end
local partialChance=0
local ordinaryConVar=GetConVar
function GetConVar(name)
 if name=="goremod_skeleton_partial_chance" then return {GetFloat=function() return partialChance end} end
 return ordinaryConVar(name)
end
math.random=function() error("Partial skeletons must trim the distal end, not choose a random middle bone") end
vector_origin={x=0,y=0,z=0}
local names={[0]='ValveBiped.Bip01_Pelvis',[1]='ValveBiped.Bip01_R_UpperArm',[2]='ValveBiped.Bip01_R_Forearm',
 [3]='ValveBiped.Bip01_R_Hand',[4]='ValveBiped.Bip01_R_Finger0',[5]='ValveBiped.Bip01_R_Thigh',
 [6]='ValveBiped.Bip01_R_Calf',[7]='ValveBiped.Bip01_R_Foot',[8]='ValveBiped.Bip01_R_Toe0',
 [9]='ValveBiped.Bip01_Head1',[10]='head_helper',[11]='ValveBiped.Bip01_L_Foot',[12]='ValveBiped.Bip01_L_Toe0'}
local parents={[0]=-1,[1]=0,[2]=1,[3]=2,[4]=3,[5]=0,[6]=5,[7]=6,[8]=7,[9]=0,[10]=9,[11]=0,[12]=11}
local body={network={},scales={}}
function body:GetModel() return "compatible.mdl" end
function body:GetBoneCount() return 13 end
function body:GetBoneName(bone) return names[bone] end
function body:GetBoneParent(bone) return parents[bone] end
function body:LookupBone(name) for bone,value in pairs(names) do if value==name then return bone end end end
function body:GetChildBones(bone)
 local children={} for child,parent in pairs(parents) do if parent==bone then children[#children+1]=child end end return children
end
function body:SetNWString(name,value) self.network[name]=value end
function body:ManipulateBoneScale(bone,scale) self.scales[bone]=scale end
${skeleton}
local function resetBones() body.goremod_skeleton_bones={} body.goremod_skeleton_missing={} end
assert(goremod_ExposeSkeletonSubtree(body,1,{dmg_type=DMG_ACID}))
assert(body.goremod_skeleton_bones[1] and body.goremod_skeleton_bones[2] and body.goremod_skeleton_bones[3] and body.goremod_skeleton_bones[4],
 "Zero partial chance must reveal the full arm")
resetBones() partialChance=100
local partial={dmg_type=DMG_ACID}
assert(goremod_ExposeSkeletonSubtree(body,1,partial))
assert(body.goremod_skeleton_bones[1] and body.goremod_skeleton_bones[2] and not body.goremod_skeleton_bones[3] and not body.goremod_skeleton_bones[4],
 "A partial arm must retain the upper arm and forearm, hiding only the hand and fingers")
assert(body.network.LambdaGore_SkeletonMissing:sub(1,2)=="81","The client must hide the distal subtree, including finger helpers")
local rolls=skeletonSettings.rolls
for _=1,5 do assert(goremod_MarkSkeletonBone(body,2,partial) and not goremod_MarkSkeletonBone(body,3,partial)) end
assert(skeletonSettings.rolls==rolls,"Reusing the wound must never reroll its skeleton length")
resetBones() partialChance=50 skeletonSettings.roll=49
assert(goremod_ExposeSkeletonSubtree(body,5,{dmg_type=DMG_ACID}))
assert(body.goremod_skeleton_bones[5] and not body.goremod_skeleton_bones[6],"Partial legs must stop above the calf")
resetBones() skeletonSettings.roll=50
assert(goremod_ExposeSkeletonSubtree(body,5,{dmg_type=DMG_ACID}))
assert(body.goremod_skeleton_bones[5] and body.goremod_skeleton_bones[6] and not body.goremod_skeleton_bones[7] and not body.goremod_skeleton_bones[8],
 "A full leg must still exclude the foot and toes")
for _,bone in ipairs({7,8,11,12}) do assert(not goremod_MarkSkeletonBone(body,bone,{dmg_type=DMG_ACID})) end
partialChance=100 resetBones()
assert(goremod_ExposeSkeletonSubtree(body,9,{dmg_type=DMG_SHOCK}))
assert(body.goremod_skeleton_bones[9] and body.goremod_skeleton_bones[10],"Partial chance must not truncate the shock skull")
for _,kind in ipairs({DMG_BULLET, DMG_BUCKSHOT}) do
 resetBones()
 local shot={dmg_type=kind,goremod_skeleton_allowed=true}
 assert(not goremod_ExposeSkeletonSubtree(body,9,shot),"Gunfire must not reveal the skull or its helpers even after a successful chance roll")
 assert(not body.goremod_skeleton_bones[9] and not body.goremod_skeleton_bones[10])
 assert(goremod_MarkSkeletonBone(body,1,shot),"Gunfire must still allow skeleton wounds on other limbs")
end
for _,kind in ipairs({DMG_SHOCK,DMG_ACID,DMG_BURN,DMG_BLAST}) do
 resetBones()
 assert(goremod_ExposeSkeletonSubtree(body,9,{dmg_type=kind,goremod_skeleton_allowed=true}),"Non-bullet skull effects must remain available")
end
goremod_HideSkeletonFeet(body)
for _,bone in ipairs({7,8,11,12}) do assert(body.scales[bone]==vector_origin,"Native skeleton feet and toes must use scale zero") end
assert(not body.scales[6],"Hiding feet must preserve the calf")
${schema}
local setting=LambdaGoreConfig.byName.goremod_skeleton_partial_chance
assert(setting and setting.default==50 and setting.page=="experimental" and setting.min==0 and setting.max==100)
for _,name in ipairs({'goremod_skeleton_bullet_chance','goremod_skeleton_explosion_chance'}) do
 local slider=LambdaGoreConfig.byName[name]
 assert(slider and slider.page=="experimental" and slider.min==0 and slider.max==100)
end
assert(LambdaGoreConfig.byName.goremod_skeleton_explosion_chance.default==75)
print("OK: stable partial arms/legs, 0/50/100 percent boundaries, hidden feet/toes, native masks and full shock skulls")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
