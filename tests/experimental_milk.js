const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const milkSource=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/experimental_milk.lua'),'utf8');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
math.Clamp=function(v,a,b) return math.max(a,math.min(b,v)) end
math.Round=function(v) return math.floor(v+0.5) end
math.Rand=function(a,b) return (a+b)/2 end
function ScrH() return 1080 end
function FrameTime() return 1/60 end
TOP=1 MOUSE_LEFT=1 CHAN_AUTO=0
local imageAvailable,soundAvailable=true,true
file={Exists=function(name,realm)
 assert(realm=="GAME")
 if name=="materials/expie/expie_chud.png" or name=="materials/expie/milky.png" or name=="materials/expie/dune.png" then return imageAvailable end
 if name=="sound/milk/squeakytoy.wav" then return soundAvailable end
 return false
end}
function Material(name) return {path=name} end
local painted,material
surface={SetMaterial=function(value) material=value.path end,SetDrawColor=function() end,
 DrawTexturedRectRotated=function(x,y,w,h,angle)
  assert(w>0 and h>0 and math.abs(angle)<=30)
  painted={w=w,h=h,angle=angle}
 end}
local panel={} panel.__index=panel
function panel:Dock(value) self.dock=value end
function panel:SetTall(value) self.height=value end
function panel:SetSize(w,h) self.width,self.height=w,h end
function panel:SetPos(x,y) self.x,self.y=x,y end
function panel:GetWide() return self.width end
function panel:SetText(value) self.text=value end
function panel:SetDrawBackground(value) self.background=value end
function panel:SetCursor(value) self.cursor=value end
function panel:Remove()
 self.valid=false
 for _,child in ipairs(self.children) do child:Remove() end
 if self.OnRemove then self:OnRemove() end
end
vgui={Create=function(class,parent)
 local value=setmetatable({class=class,children={}},panel)
 if parent then parent.children[#parent.children+1]=value end
 return value
end}
local player={EmitSound=function(self,name) self.lastSound=name self.sounds=(self.sounds or 0)+1 end}
function LocalPlayer() return player end
local channels,deferred={},nil
local function station()
 local value={}
 function value:SetPlaybackRate(rate) assert(rate>=0.75 and rate<=1.35) self.rate=rate end
 function value:SetVolume(volume) assert(volume==1) end
 function value:Play() self.played=true end
 function value:Stop() self.stopped=true end
 channels[#channels+1]=value return value
end
sound={PlayFile=function(name,flags,callback)
 assert(name=="sound/milk/squeakytoy.wav" and flags=="noplay noblock")
 if deferred~=nil then deferred=callback else callback(station()) end
end}
SERVER=true
assert(load([==[${milkSource}]==]))()
assert(goremod_AddExperimentalMilk==nil,"The easter egg must remain entirely clientside")
SERVER=false
assert(load([==[${milkSource}]==]))()
local canvas=vgui.Create("DPanel")
local milk=goremod_AddExperimentalMilk(canvas)
assert(#canvas.children==2 and canvas.children[1].height>=3000,"The creature must be hidden several screens below the settings")
canvas.children[2]:PerformLayout(400)
assert(milk.cursor=="hand" and milk.background==false)
milk:Paint(360,340)
assert(material=="expie/expie_chud.png")
local initialW,initialH=painted.w,painted.h
for index,path in ipairs({"expie/dune.png","expie/milky.png"}) do
 local creature=canvas.children[2].children[index+1]
 creature:Paint(360,340) assert(material==path)
 creature:OnMousePressed(MOUSE_LEFT) creature:Think()
 assert(creature.voices and #creature.voices==1)
end
channels={}
milk:Paint(360,340)
milk:OnMousePressed(2) assert(#channels==0)
milk:OnMousePressed(MOUSE_LEFT) milk:Paint(360,340)
assert(#channels==1 and channels[1].played and painted.w>initialW and painted.h<initialH,
 "Clicking must squeak, squash vertically and stretch horizontally")
for _=1,200 do milk:OnMousePressed(MOUSE_LEFT) milk:Think() milk:Paint(360,340) end
assert(#milk.voices==8,"Click spam must keep a bounded number of active audio voices")
for _=1,600 do milk:Think() end
milk:Paint(360,340)
assert(math.abs(painted.w-initialW)<0.01 and math.abs(painted.h-initialH)<0.01,"The spring animation must settle back to normal")
canvas:Remove()
for _,voice in ipairs(milk.voices) do assert(voice.stopped,"Closing the page must stop its audio") end
imageAvailable=false soundAvailable=false
local placeholder=goremod_AddExperimentalMilk(vgui.Create("DPanel"))
placeholder:Paint(360,340)
assert(material=="icon16/bug.png","Missing user assets must show a safe placeholder rather than an error texture")
placeholder:OnMousePressed(MOUSE_LEFT)
assert(player.lastSound=="buttons/button15.wav")
soundAvailable=true deferred=false
placeholder:OnMousePressed(MOUSE_LEFT)
local callback=deferred
placeholder:Remove()
local late=station() callback(late)
assert(late.stopped and not late.played,"A delayed sound callback must not play after the page closes")
print("OK: client-only hidden easter egg, click squash/squeak, spam limits, audio cleanup, settling animation and missing-asset fallback")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
