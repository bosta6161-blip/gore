const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const file=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const mapping=file.slice(file.indexOf('function goremod_GetSlicePhysBone('),file.indexOf('function gore_mod_decap_ragdoll('));
const split=file.slice(file.indexOf('function goremod_gib_corpse_and_limbs('),file.indexOf('function gore_mod_slice_gib('));
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
vector_origin={}
${mapping}
${split}
local reverse={[0]=1,[1]=3,[2]=4,[3]=5}
local tree={[0]={1},[1]={2,5},[2]={3},[3]={4},[4]={},[5]={}}
local names={[0]="wrapper",[1]="pelvis",[2]="helper",[3]="arm",[4]="hand",[5]="leg"}
local body={GetPhysicsObjectCount=function() return 4 end,
 TranslateBoneToPhysBone=function() return 0 end,
 TranslatePhysBoneToBone=function(_,index) return reverse[index] end,
 GetPhysicsObjectNum=function() return {} end,
 GetBoneCount=function() return 6 end,GetChildBones=function(_,bone) return tree[bone] end,
 GetBoneName=function(_,bone) return names[bone] end,LookupBone=function(_,name)
  for index,value in pairs(names) do if value==name then return index end end
 end}
assert(goremod_GetSlicePhysBone(body,3)==1,"Reverse map must recover custom rig physical joints")
assert(goremod_IsPhysBone(body,2)==false,"Helpers aliasing pelvis must not count as physical")
assert(goremod_IsPhysBone(body,"arm")==true)
local requested={}
function gore_mod_decap_ragdoll(_,name,data)
 assert(type(data)=="table")
 requested[#requested+1]=name
 return {}
end
assert(goremod_gib_corpse_and_limbs(body,0)==2)
assert(requested[1]=="arm" and requested[2]=="leg","Wrapper root must not spawn the whole pelvis/body")
assert(goremod_gib_corpse_and_limbs(body,0)==0,"Repeated splitting must not spawn duplicate ragdoll limbs")
body.goremod_split_limb_roots=nil
requested={}
function gore_mod_decap_ragdoll(_,name)
 requested[#requested+1]=name
 if name=="arm" then return nil end
 return {}
end
assert(goremod_gib_corpse_and_limbs(body,0)==2)
assert(requested[1]=="arm" and requested[2]=="hand" and requested[3]=="leg",
 "A failed proximal joint must not prevent valid descendants from spawning")
tree[4]={0}
body.goremod_split_limb_roots=nil
assert(goremod_gib_corpse_and_limbs(body,0)==2,"Malformed bone cycles must terminate")
assert(goremod_gib_corpse_and_limbs(body,99)==0)
print("OK: custom rig reverse mapping, wrapper roots, failed joints, valid descendants and cycle guard")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
