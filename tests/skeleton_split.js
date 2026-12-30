const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" end
function isnumber(v) return type(v)=="number" end
local names={[0]='pelvis',[1]='upper_torso',[2]='head',[3]='arm',[4]='leg',[5]='forearm'}
local children={[0]={1,4},[1]={2,3},[3]={5}}
local function body()
 local entity={model='same.mdl',network={}}
 function entity:GetModel() return self.model end
 function entity:GetBoneCount() return 6 end
 function entity:GetBoneName(bone) return names[bone] end
 function entity:GetChildBones(bone) return children[bone] or {} end
 function entity:LookupBone(name) for bone,value in pairs(names) do if value==name then return bone end end end
 function entity:SetNWString(name,value) self.network[name]=value end
 function entity:SetNWBool(name,value) self.network[name]=value end
 return entity
end
${fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/skeleton.lua'),'utf8')}
local spawns,collisions=0,{}
function goremod_SpawnBonemergeSkeleton(entity) spawns=spawns+1 entity.spawned=true end
function goremod_GetSlicePhysBone(_,bone) return bone end
function gore_mod_colideBone(entity,index)
 assert(not entity.goremod_skeleton_bones[index],"Skeleton collision must be disabled only after ownership leaves the source")
 collisions[index]=true
end
local original,target=body(),body()
original.goremod_skeleton_model='same.mdl'
original.goremod_skeleton_bones={[2]=true,[3]=true,[4]=true}
original.goremod_skeleton_missing={[5]=true}
original.goremod_skeleton_material='models/flesh'
assert(goremod_TransferSkeletonBones(original,target,1))
assert(original.goremod_skeleton_bones[4] and not original.goremod_skeleton_bones[2] and not original.goremod_skeleton_bones[3],
 "The lower body must retain only its own skeleton after a torso split")
assert(target.goremod_skeleton_bones[2] and target.goremod_skeleton_bones[3] and not target.goremod_skeleton_bones[4],
 "Head/arm skeletons must move with the detached upper body, without copying the lower body's leg")
assert(target.goremod_skeleton_missing[5] and not target.goremod_skeleton_missing[2],
 "Original missing bones must survive transfer without treating every moved bone as missing on the target")
assert(original.network.LambdaGore_SkeletonMask=='01' and target.network.LambdaGore_SkeletonMask=='c0')
assert(original.network.LambdaGore_SkeletonMissing=='e2' and target.network.LambdaGore_SkeletonMissing=='02',
 "The old body must explicitly exclude the detached subtree from parent expansion")
assert(collisions[1] and collisions[2] and collisions[3] and collisions[5] and not collisions[4],
 "The old hidden physics bodies must lose skeleton collision while the retained leg stays untouched")
assert(spawns==1 and target.spawned and target.network.LambdaGore_DebugCharple and target.network.LambdaGore_SkeletonMaterial=='models/flesh')
local wrong=body() wrong.model='different.mdl'
assert(not goremod_TransferSkeletonBones(original,wrong,4) and original.goremod_skeleton_bones[4])
assert(not goremod_TransferSkeletonBones(body(),body(),1) and spawns==1,
 "A plain cut must not generate a skeleton when there was none before")
local shocked,skullPart=body(),body()
shocked.goremod_skeleton_model='same.mdl' shocked.goremod_skeleton_bones={[2]=true}
shocked.goremod_skeleton_material='models/charple/charple1_sheet' shocked.goremod_shock_death=true
assert(goremod_TransferSkeletonBones(shocked,skullPart,1))
assert(skullPart.goremod_shock_death and skullPart.network.LambdaGore_ShockDeath and skullPart.network.LambdaGore_SkeletonHeadOnly,
 "A transferred shock skull must retain its independent option and head-only appearance")
print("OK: split skeleton ownership, retained/missing masks, old collision cleanup, appearance preservation and no skeleton creation from plain cuts")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
