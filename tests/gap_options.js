const fs=require('fs');
const path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'..','lua');
const read=name=>fs.readFileSync(path.join(root,name),'utf8');
const hooks=read('gore_mod/hook.lua');
const capHooks=hooks.slice(hooks.indexOf('local function gore_mod_sigma_children_gib'),hooks.indexOf('hook.Add( "noob_gore_make_limb_blood"')).replace(/!ragdoll/g,'not ragdoll');
const functions=read('gore_mod/function.lua');
const bonemerge=functions.slice(functions.indexOf('function goremod_AttachGapBonemerge('),functions.indexOf('concommand.Add( "ngm_debug_print_ragdoll_table"'));
const source=`
local mode=0
function IsValid(v) return type(v)=="table" end
function isstring(v) return type(v)=="string" end
function Vector() return {} end
function Angle() return {} end
vector_origin,angle_zero={},{}
EF_BONEMERGE,EF_PARENT_ANIMATES=1,512
file={Exists=function() return true end}
local callbacks={}
hook={Add=function(event,_,fn) callbacks[event]=fn end}
function GetConVar() return {GetBool=function() return true end,GetInt=function() return mode end} end
goremod_model_gap_blacklist={}
bone_name_togap={arm={bonemerge=true,model="lambda_body.mdl"}}
bone_name_togaplimb={arm="lambda_limb.mdl"}
local custom,zippy,original=0,0,0
function goremod_CreateCustomListCap() custom=custom+1 return true end
function goremod_CreateZippyGap() if mode==1 then zippy=zippy+1 return true end return false end
local last
ents={Create=function()
 original=original+1
 local cap={}
 for _,name in ipairs({"Activate","SetSolid","DrawShadow","SetPos","SetAngles","SetMoveType","SetNotSolid"}) do cap[name]=function() end end
 function cap:Spawn() self.spawned=true self.parent=nil end
 function cap:AddEffects(flag) self.flags=self.flags or {} self.flags[flag]=true end
 function cap:SetTransmitWithParent(value) self.transmit=value end
 function cap:SetModel(v) self.model=v end
 function cap:SetParent(v) assert(self.spawned,"Parenting must occur after Spawn") self.parent=v end
 function cap:SetLocalPos(v) self.position=v end
 function cap:SetLocalAngles(v) self.angles=v end
 last=cap return cap
end}
function goremod_ApplyGapBloodMaterial() end
local body={GetModel=function() return "npc.mdl" end,LookupBone=function() return 1 end,
 GetChildBones=function() return {} end,GetBoneParent=function() return 0 end,
 GetBonePosition=function() return {},{} end,DeleteOnRemove=function() end,
 GetPos=function() return {} end,GetAngles=function() return {} end}
${bonemerge}
${capHooks}
callbacks.noob_gore_gap(body,"npc.mdl","arm")
assert(original==1 and custom==0 and zippy==0)
assert(last.parent==body and last.position==vector_origin and last.angles==angle_zero)
assert(last.model=="lambda_body.mdl" and last.is_gap==true)
assert(last.flags[EF_BONEMERGE] and last.flags[EF_PARENT_ANIMATES] and last.transmit==true)
callbacks.noob_gore_gap_limb(body,"npc.mdl","arm")
assert(original==2 and last.model=="lambda_limb.mdl")
mode=1
callbacks.noob_gore_gap(body,"npc.mdl","arm")
callbacks.noob_gore_gap_limb(body,"npc.mdl","arm")
assert(zippy==2 and custom==0 and original==2)
mode=2
callbacks.noob_gore_gap(body,"npc.mdl","arm")
callbacks.noob_gore_gap_limb(body,"npc.mdl","arm")
assert(custom==2 and original==2)
body.nogap=true mode=0
callbacks.noob_gore_gap_limb(body,"npc.mdl","arm")
assert(original==2)
print("OK: Original/Zippy/Custom gap selection, detached caps, attachment-free bonemerge and nogap")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
