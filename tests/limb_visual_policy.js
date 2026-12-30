const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const code=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const helpers=code.slice(code.indexOf('function goremod_NetworkLimbBoneMask('),code.indexOf('timer.Create( "limb_bone_timer"'));
const source=`
function IsValid(v) return type(v)=="table" end
function isnumber(v) return type(v)=="number" end
function Vector(x,y,z) return {x=x,y=y,z=z} end
local body={scales={},main_bone_sigma=1,slice_gib={[1]=1,[2]=2},goremod_bone_to_ignore={[2]=2},network={}}
function body:GetBoneCount() return 4 end
function body:GetManipulateBoneScale() return {LengthSqr=function() return 3 end} end
function body:SetNWInt(k,v) self.network[k]=v end
function body:SetNWString(k,v) self.network[k]=v end
function body:ManipulateBoneScale(bone,scale) assert(scale.x==0 and scale.y==0 and scale.z==0) self.scales[bone]=scale end
function body:ManipulateBoneJiggle() error("Server must not change limb visual jiggle") end
${helpers}
gore_mod_sigma_scale(body)
assert(body.scales[0] and body.scales[2] and body.scales[3] and not body.scales[1],"Only unused and removed bones must scale to zero at spawn")
assert(body.network.LambdaGore_ServerLimbMask=="d","Outer bones and recut bones must be hidden even with intact server scales")
assert(body.network.LambdaGore_ServerLimbCut==2)
assert(body.network.LambdaGore_ServerLimbMask2=="")
print("OK: unused bones scale to zero at spawn, main bone preserved, explicit recut masks")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
