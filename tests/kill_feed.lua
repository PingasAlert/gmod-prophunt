-- Lua 5.4. Exercise the real GameNotice layout before DNotify stacks the rows.
local root="addons/prophunt_original/gamemodes/fretta/gamemode/"
local gm,ui,classes,hooks,receive={},{},{},{},{}
local skin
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
function ui:Remove() self.removed=true end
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
function ui:SetFontInternal(font) self.font=font end
function ui:ApplySchemeSettings()
    if self.class=="DLabel" then skin:SchemeGameNoticeLabel(self) end
end
function ui:SizeToContents()
    if self.class=="DLabel" then
        local size=tonumber(self.font:match("FRETTA_NOTIFY_(%d+)"))
        self:SetSize(math.ceil(#self.text*size/2),size+1)
    end
end
function ui:InvalidateLayout(now) if now then self:PerformLayout() end end
function ui:GetItems() return self.rows end
function ui:GetSpacing() return 4 end
function ui:Shuffle()
    local y=0
    for _,row in ipairs(self.rows) do
        if row and not row.removed then
            row:SetPos(self.w-row.w,y)
            y=y+row.h+self:GetSpacing()
        end
    end
end
function ui:AddItem(row)
    self.rows=self.rows or {}
    self.rows[#self.rows+1],self.last=row,row
    self:Shuffle()
end
for method in ("SetSkin SetAlignment SetLife ParentToHUD SetFont SetContentAlignment"):gmatch("%S+") do
    ui[method]=noop
end
function gm:GetTeamNumColor(id) return id end
local me={Name=function() return "Taylor" end}
local env=setmetatable({
    GM=gm,GAMEMODE=gm,LocalPlayer=function() return me end,
    ScrW=function() return sw end,ScrH=function() return sh end,IsValid=function(p) return p and not p.removed end,
    ScreenScale=function(n) return n*sw/640 end, Color=noop,Material=noop,DLabel={ApplySchemeSettings=noop},
    math=setmetatable({Clamp=function(n,a,b) return math.max(a,math.min(b,n)) end},{__index=math}),
    hook={Add=function(event,_,fn) hooks[event]=fn end},CreateClientConVar=noop,
    net={Receive=function(name,fn) receive[name]=fn end},
    Derma_Hook=noop,derma={DefineControl=function(name,_,p) classes[name]=setmetatable(p,{__index=ui}) end,
        DefineSkin=function(_,_,s) skin=s end},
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
env.include("skin.lua")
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

for _,resolution in ipairs(dofile("tests/support/display_sizes.lua")) do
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

-- In Garry's Mod, DNotify's animated SetPos records a target. The old position
-- must not linger during a resize or when space runs out above an announcement.
sw,sh=1920,1080
hooks.InitPostEntity()
local feed=env.g_DeathNotify
local burst={}
for i=1,7 do
    local row=notice("Hunter "..i,"weapon_smg1","Prop "..i)
    burst[i]=row
end
for _,row in ipairs(burst) do
    row.SetPosReal=ui.SetPos
    function row:SetPos(x,y) self.tx,self.ty=x,y end
    function row:GetPos() return self.tx,self.ty end
end
local function resize(w,h,count)
    sw,sh=w,h
    hooks.OnScreenSizeChanged()
    assert(feed==env.g_DeathNotify and feed.w==w-25,"recreated or stale feed")
    local bottom=gm:DeathNoticeBottom(math.floor((w+384)/2),math.floor(h/2)-82)
    assert(#feed.rows==count,"wrong number of notices at "..w.."x"..h)
    local y=0
    for i,row in ipairs(feed.rows) do
        assert(row==burst[#burst-count+i] and not row.removed,"wrong entry retired")
        assert(row.x+row.w==feed.w and row.y==y,"misaligned during resize")
        assert(row.Items[1].font=="FRETTA_NOTIFY_"..math.max(16,math.min(20,math.floor(w/64))))
        y=y+row.h+feed:GetSpacing()
    end
    return bottom
end
for _,size in ipairs({{1280,1024},{1280,800},{3440,1440},{3840,2160},{1152,864}}) do
    assert(resize(size[1],size[2],7)==0,"wide feed should not move the announcement")
end
assert(resize(640,480,4)==157,"newest four notices must leave room for the prompt")
assert(burst[1].removed and burst[3].removed and not burst[4].removed)
assert(resize(1920,1080,4)==0)

-- Five shorter text-only notices fit above the spectator controls. A sixth
-- that reaches into them should displace just the oldest valid row.
sw,sh=640,480
hooks.InitPostEntity()
feed=env.g_DeathNotify
feed.rows={false}
local first=notice("Morgan","missing","Avery")
for i=2,5 do notice("Morgan","missing","Avery") end
assert(gm:DeathNoticeBottom(512,168)==166 and not first.removed)
local newest=notice("Morgan","missing","Avery")
assert(gm:DeathNoticeBottom(512,168)==166 and first.removed and feed.rows[5]==newest)
-- A short entry beside the panel can stay below that height.
local short=notice(nil,"suicide","X")
assert(gm:DeathNoticeBottom(512,168)==166 and short.x>512 and #feed.rows==6)
-- When older notices expire mid-animation the last valid one can be well
-- below its destination. Moving it up alone should make enough room.
for i=1,4 do feed.rows[i]=false end
newest.y=180
assert(gm:DeathNoticeBottom(512,168)==50 and not newest.removed and newest.y==0)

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
