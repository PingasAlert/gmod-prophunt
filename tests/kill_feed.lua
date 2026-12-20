-- Lua 5.4. Exercise the real GameNotice layout before DNotify stacks the rows.
local root="addons/prophunt_original/gamemodes/fretta/gamemode/"
local gm,ui,classes,hooks,receive={},{},{},{},{}
local sw,sh=640,480
local sizes={suicide={54,36},weapon_smg1={87.5,48},grenade_ar2={24,48},bad={0,0}}
local icons,cam,matrix={},{},{}
function icons.Exists(name) return sizes[name]~=nil end
function icons.GetSize(name) return table.unpack(assert(sizes[name])) end
local active,painting,drawn
function matrix:Scale(v) self.scale=v end
function matrix:SetTranslation(v) self.offset=v end
function cam.PushModelMatrix(m) assert(not active) active=m end
function cam.PopModelMatrix() assert(active) active=nil end
function icons.Render(x,y,name)
    local w,h=icons.GetSize(name)
    local left,top=painting:LocalToScreen(0,0)
    local s,t=active.scale,active.offset
    assert(math.abs((x+left)*s.x+t.x-left)<0.01 and math.abs((y+top)*s.y+t.y-top)<0.01,"icon moved")
    assert(s.x==s.y and s.x>0 and w*s.x<=painting.w and h*s.y<=painting.h,"icon outside bounds")
    drawn=name
end
local function noop() end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent,x=0,y=0,w=0,h=0},{__index=classes[class] or ui})
    if p.Init then p:Init() end
    return p
end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:SetWide(w) self.w=w end
function ui:NoClipping(value) self.unclipped=value end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:LocalToScreen(x,y)
    if self.parent then return self.parent:LocalToScreen(x+self.x,y+self.y) end
    return x+self.x,y+self.y
end
function ui:SetText(s) self.text=s end
function ui:SetTextColor(c) self.color=c end
function ui:SizeToContents()
    if self.class=="DLabel" then self:SetSize(#self.text*8,15) end
end
function ui:InvalidateLayout(now) if now then self:PerformLayout() end end
function ui:GetItems() return self.rows end
function ui:Shuffle()
    local y=0
    for _,row in ipairs(self.rows) do
        row:SetPos(self.w-row.w,y)
        y=y+row.h+4
    end
end
function ui:AddItem(row)
    self.rows=self.rows or {}
    self.rows[#self.rows+1],self.last=row,row
    self:Shuffle()
end
for method in ("ApplySchemeSettings SetSkin SetAlignment SetLife ParentToHUD SetFont SetContentAlignment"):gmatch("%S+") do
    ui[method]=noop
end
function gm:GetTeamNumColor(id) return id end
local me={Name=function() return "Taylor" end}
local env=setmetatable({
    GM=gm,GAMEMODE=gm,LocalPlayer=function() return me end,
    ScrW=function() return sw end,ScrH=function() return sh end,IsValid=function(p) return p~=nil end,
    hook={Add=function(event,_,fn) hooks[event]=fn end},CreateClientConVar=noop,
    net={Receive=function(name,fn) receive[name]=fn end},
    Derma_Hook=noop,derma={DefineControl=function(name,_,p) classes[name]=setmetatable(p,{__index=ui}) end},
    string=setmetatable({Left=function(s,n) return s:sub(1,n) end},{__index=string}),
    killicon=icons,vgui={Create=create},cam=cam,Vector=function(x,y) return {x=x,y=y} end,
    Matrix=function() return setmetatable({},{__index=matrix}) end
},{__index=_G})
function env.include(name)
    local f=assert(io.open(root..name))
    local code=f:read("a")
    f:close()
    code=code:gsub("/%*.-%*/",""):gsub("//","--"):gsub("!=","~=")
             :gsub("!([%a_(])","not %1"):gsub("&&"," and "):gsub("||"," or ")
    assert(load(code,"@"..name,"t",env))()
end
env.include("cl_deathnotice.lua")

local function notice(attacker,weapon,victim)
    local feed=env.g_DeathNotify
    local prev=feed.last
    gm:AddDeathNotice(attacker,1,weapon,victim,2)
    local row=feed.last
    assert(row.x>=0 and row.x+row.w==feed.w and row.h>0,"notice off screen")
    if prev then assert(prev.y+prev.h<row.y,"stacked rows overlap") end
    local right=0
    drawn=nil
    for _,item in ipairs(row.Items) do
        assert(item.x>right and item.w>0 and item.h>0,"empty or overlapping content")
        assert(item.y>0 and item.y+item.h<row.h,"vertical overflow")
        assert(math.abs(2*item.y+item.h-row.h)<=1,"content not centered inside the notice")
        if item.isKillIcon then
            assert(item.unclipped,"icon source clipped before scaling")
            painting=item
            item:Paint()
        end
        right=item.x+item.w
    end
    if sizes[weapon] and sizes[weapon][1]>0 then assert(drawn==weapon and not active,"icon render") end
    assert(row.w-right==row.Items[1].x,"uneven outer padding")
    return row
end

for _,resolution in ipairs({{640,480},{1920,1080}}) do
    sw,sh=table.unpack(resolution)
    hooks.InitPostEntity()
    local kill=notice("Morgan","weapon_smg1","Taylor")
    assert(kill.m_bHighlight and #kill.Items==3)
    assert(kill.Items[1].color==1 and kill.Items[3].color==2)
    local solo=notice(nil,"suicide","Taylor")
    assert(#solo.Items==2 and solo.Items[2].text=="Taylor","phantom attacker")
    assert(#notice("Taylor","suicide","Taylor").Items==2,"duplicate suicide name")
    local unknown=notice("Morgan","missing","Avery")
    assert(unknown.Items[2].text=="killed","unknown weapon fallback")
    assert(notice("Morgan","bad","Avery").Items[2].text=="killed","missing icon dimensions")
    local long=notice(("M"):rep(48),"grenade_ar2",("W"):rep(48))
    local oldWidth=long.w
    sw,sh=sw==640 and 1920 or 640,sh==480 and 1080 or 480
    hooks.OnScreenSizeChanged()
    assert(long.x>=0 and long.x+long.w==sw-25 and oldWidth~=long.w,"stale layout after resizing")
    painting=long.Items[2]
    painting:Paint()
end

-- Older senders put the victim first on the wire. The feed shows the attacker first.
local function player(name,id)
    return {Name=function() return name end,Team=function() return id end}
end
local packet={player("Taylor",2),"weapon_smg1",player("Morgan",1)}
local function read() return table.remove(packet,1) end
env.net.ReadEntity,env.net.ReadString=read,read
receive.PlayerKilledByPlayer()
local items=env.g_DeathNotify.last.Items
assert(items[1].text=="Morgan" and items[1].color==1 and items[3].text=="Taylor" and items[3].color==2)
packet={player("Taylor",2),"missing","trigger_hurt"}
receive.PlayerKilled()
items=env.g_DeathNotify.last.Items
assert(items[1].text=="#trigger_hurt" and items[1].color==-1 and items[3].text=="Taylor")
packet={"npc_zombie","weapon_smg1",player("Morgan",1)}
receive.PlayerKilledNPC()
items=env.g_DeathNotify.last.Items
assert(items[1].text=="Morgan" and items[2].isKillIcon and items[3].text=="#npc_zombie")
packet={"npc_zombie","weapon_smg1","npc_combine_s"}
receive.NPCKilledNPC()
items=env.g_DeathNotify.last.Items
assert(items[1].text=="#npc_combine_s" and items[2].isKillIcon and items[3].text=="#npc_zombie")
gm:AddPlayerAction({IsValid=function() return true end,GetClass=function() return "prop_physics" end})
items=env.g_DeathNotify.last.Items
assert(#items==1 and items[1].text=="prop_physics","duplicated entity text")
print("PASS kill feed icon bounds, centered names, stack spacing, long names and missing weapons")
