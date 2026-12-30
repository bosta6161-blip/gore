const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const code=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const timers=code.slice(code.indexOf('timer.Create( "limb_bone_timer"'),code.indexOf('function goremod_DisableHiddenPhysics('));
const helpers=code.slice(code.indexOf('function goremod_DisableHiddenPhysics('),code.indexOf('function goremod_make_dust('));
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec.__add(a,b) return Vector(a.x+b.x,a.y+b.y,a.z+b.z) end
local callback,writes,limitReads=nil,0,{}
timer={Simple=function() end,Create=function(name,delay,repeats,fn)
 assert(name=="limb_bone_timer" and delay==1 and repeats==0,"Slices must use one shared one-second timer") callback=fn
end}
hook={Remove=function(event,name) assert(event=="Think" and name=="ForcePhysbonePositions_Think_sigma") end}
function GetConVar(name) limitReads[name]=(limitReads[name] or 0)+1 return {GetInt=function() return 1 end} end
local function physics(pos)
 local p={position=pos}
 function p:GetPos() self.reads=(self.reads or 0)+1 return self.position end
 function p:SetPos(value,teleport)
  assert(self.disconnected and teleport==true,"Only disconnected hidden bodies may be repositioned")
  self.position=value writes=writes+1
 end
 return p
end
local objects={}
for i=0,5 do objects[i]=physics(Vector()) end
objects[2].position=Vector(10,20,30)
local body={main_bone_sigma=20,slice_gib={[20]=20,[50]=50},hidden={[0]=true,[1]=true,[3]=true,[4]=true},exposed={[3]=true}}
function body:GetPhysicsObjectCount() return 6 end
function body:TranslatePhysBoneToBone(index) return index==4 and -1 or index*10 end
function body:GetPhysicsObjectNum(index) return objects[index] end
function goremod_GetSlicePhysBone(_,bone) return bone==20 and 2 or nil end
function goremod_IsHiddenPhysBone(owner,index) return owner.hidden[index] and not owner.exposed[index] end
function gore_mod_colideBone(owner,index)
 assert(index==0 or index==1 or (index==5 and owner.hidden[5]),"Main, visible, unmapped and exposed skeleton bodies must not be changed")
 objects[index].disconnected=true
end
local oldLimb={Remove=function(self) self.valid=false end}
local newLimb=body
limb_ragdoll_count={oldLimb,newLimb}
goremod_gib_count={}
gib_PhysBone_RAGDOLLS={{valid=false},body,{valid=false}}
${helpers}
${timers}
callback()
assert(#gib_PhysBone_RAGDOLLS==1 and gib_PhysBone_RAGDOLLS[1]==body,"Reverse cleanup must remove consecutive invalid entries without skipping a slice")
assert(#limb_ragdoll_count==1 and oldLimb.valid==false and limb_ragdoll_count[1]==newLimb)
assert(limitReads.goremod_sliced_ragdoll_limit==1,"The limb limit must be evaluated once per timer tick")
assert(writes==2 and objects[0].position.x==10 and objects[0].position.z==30 and objects[1].position.z==30)
assert(objects[2].position.z==30 and objects[3].position.z==0 and objects[5].position.z==0,"Visible/skeleton bodies must retain their positions")
objects[2].position=Vector(100,200,300)
callback()
assert(writes==4 and objects[0].position.z==300 and objects[1].position.z==300,"The offset must be relative to the current main body, never accumulated")
objects[1].valid=false
callback()
assert(writes==5,"An invalid hidden physics object must be skipped")
body.main_bone_sigma=nil
callback()
assert(writes==5,"Slices missing their main-bone mapping must be skipped safely")
body.main_bone_sigma=20
gib_PhysBone_RAGDOLLS={}
callback()
assert(writes==6,"The separate prop_ragdoll limb must still update if absent from the general damage registry")
-- The original corpse has no slice mask: its removed physical bodies must
-- still follow the nearest surviving ancestor on the same shared timer.
objects[1].valid=true
local corpse={hidden={[0]=true,[1]=true},exposed={}}
function corpse:GetPhysicsObjectCount() return 3 end
function corpse:GetPhysicsObjectNum(index) return objects[index] end
function corpse:TranslatePhysBoneToBone(index) return index*10 end
function corpse:TranslateBoneToPhysBone(bone) return bone/10 end
function corpse:GetBoneParent(bone) return bone<20 and bone+10 or -1 end
limb_ragdoll_count={} gib_PhysBone_RAGDOLLS={corpse}
objects[2].position=Vector(50,60,70)
callback()
assert(writes==8 and objects[0].position.z==70 and objects[1].position.z==70,
 "Removed corpse bodies must follow a surviving parent without a slice mask")
assert(objects[2].position.x==50,"The visible ancestor must remain untouched")
CLIENT=true
local clientTrap=setmetatable({}, {__index=function() error("Client must not access physical bones for teleporting") end})
gore_mod_ForcePhysBonePos2(clientTrap)
gore_mod_ForcePhysBonePos(clientTrap)
assert(writes==8,"The client must never teleport physical bones")
CLIENT=false
-- A later cut can hide a body still inside the original slice subtree.
body.hidden[5]=true
local beforeRecut=writes
objects[2].position=Vector(400,500,600)
gore_mod_ForcePhysBonePos2(body)
assert(writes==beforeRecut+3 and objects[5].position.z==600,
 "Hidden bodies removed by later cuts must follow the main body too")
assert(objects[2].position.z==600 and objects[3].position.z==0,
 "The main body and exposed skeleton physics must never be teleported")
print("OK: one-second slice timer, main physical body without an upward offset, exact hidden-body selection, skeleton exclusions, invalid cleanup and once-per-tick limits")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
