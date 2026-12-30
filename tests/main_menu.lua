-- Run with Lua 5.4. Exercise the Prop Hunt welcome and F1 callbacks without drawing.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H,P,U = 1,2,1001
local w,h,now = 640,480,0
local round,start = 3,0
local limit,left = 600,125
local voting,voted,classes,pKey,cKey = true,false,{"Prop"},true,true
local flags = {InRound=false,IsEndOfGame=false,InGamemodeVote=false,PH_MapVoteAvailable=true}
local votingEnabled=true
local me = {id=U}
function me:Team() return self.id end
function me:Alive() return not self.dead end
function me:IsObserver() return self.observer or false end
function me:GetNWBool(name) assert(name=="WantsVote") return voted end

local events = {}
local function record(name) events[#events+1]=name end
local function expect(result)
    local actual=table.concat(events,",")
    assert(actual==result,"expected ["..result.."], got ["..actual.."]")
    events={}
end

local ui={}
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent,children={},x=0,y=0,w=0,h=0},{__index=ui})
    if parent then table.insert(parent.children,p) end
    return p
end
function ui:Close() self.removed=true if self.OnClose then self:OnClose() end end
function ui:Remove() self.removed=true end
function ui:Clear() self.children={} end
function ui:GetVBar() return self end
function ui:SetScroll(offset) self.scroll=offset end
function ui:MakePopup() self.popup=true end
function ui:Think() self.baseThink=true end
function ui:SetSkin(s) self.skin=s end
function ui:SetText(s) self.text=s end
function ui:GetText() return self.text or "" end
function ui:SetFont(font) self.font=font end
function ui:GetFont() return self.font end
function ui:SetAutoStretchVertical(v) self.stretch=v end
function ui:SetContentAlignment(a) self.alignment=a end
function ui:SetDark(dark) self.dark=dark end
function ui:SetDefaultNumber(code) self.default=code end
function ui:GetValue() return self.value or 0 end
function ui:SetValue(code)
    self.value=code
    self:OnChange(code)
end
function ui:SetEnabled(on) self.disabled=not on end
function ui:IsEnabled() return not self.disabled end
function ui:SetVisible(on) self.hidden=not on end
function ui:SetIcon(icon)
    self.icon=icon
    if self.class=="DButton" and icon and not self.m_Image then self.m_Image=create("DImage",self) end
end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetSize(x,y) self.w,self.h=x,y end
function ui:SetWide(x) self.w=x end
function ui:SetTall(y) self.h=y end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:GetX() return self.x end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:Center() self:SetPos(math.floor((w-self.w)/2),math.floor((h-self.h)/2)) end
function ui:SetParent(parent) self.parent=parent end
function ui:GetPanel() return self.panel end
function ui:GetActiveTab() return self.active end
function ui:SetFadeTime(seconds) self.fadeTime=seconds end
function ui:SetTooltip(text) self.tooltip=text end
function ui:SetMouseInputEnabled(on) self.mouse=on end
function ui:GetItems() return self.items end
function ui:AddSheet(name,panel,icon)
    panel.parent=self
    self[name]=panel
    local tab=create("DTab",self)
    tab.panel=panel
    function tab:DoClick() self.parent:SetActiveTab(self) end
    tab:SetText(name)
    if icon then tab.Image=create("DImage",tab) end
    self.active=self.active or tab
    local sheet={Name=name,Panel=panel,Tab=tab}
    self.items=self.items or {}
    table.insert(self.items,sheet)
    return sheet
end
function ui:SetActiveTab(tab)
    if self.active==tab then return end
    if self.OnActiveTabChanged then self:OnActiveTabChanged(self.active,tab) end
    self.active=tab
end
local function noop() end
for method in ("SetTitle SetTextInset SetBright SetImage SetBackgroundColor PerformLayout InvalidateLayout SetTextColor " ..
    "SetScreenLock SetWrap Dock DockMargin DockPadding " ..
    "SetKeyboardInputEnabled SetFOV SetCamPos SetLookAt SetModel GetEntity " ..
    "SetPlaceholderText SetUpdateOnType SetMultiSelect SetHideHeaders SetHeaderHeight " ..
    "SetDataHeight"):gmatch("%S+") do ui[method]=noop end
function ui:SetSortable(on) self.sortable=on end
function ui:GetSortable() return self.sortable~=false end
function ui:AddColumn() return {Header={DoClickInternal=noop}} end
function ui:SetChecked(on) self.checked=on end

local function clock(t) return ("%02d:%02d"):format(math.floor(t/60),math.floor(t%60)) end
local function newClient(cookies, phrases)
    cookies=cookies or {}
    local saveSounds
    local gm={Name="Prop Hunt",Author="AMT",Website="https://example.org/repo",TeamBased=true,RoundBased=true,RoundLength=300,
        RoundPostLength=5,SelectClass=true,PHGuide={hunters="Lose 5 HP.",props="Hide for 30 seconds.",light="Flashlight"}}
    function gm:GetTimeLimit() return limit end
    local features, listeners = {}, {}
    function gm:FeatureEnabled(key) return features[key] ~= false end
    function gm:toggle(key, enabled)
        features[key] = enabled
        for _, listener in pairs(listeners) do listener(key,enabled) end
    end
    local preferences={}
    function gm:WhenMenuPreferencesReady(callback) return callback() end
    function gm:GetMenuPreference(key, fallback)
        if preferences[key]==nil then return fallback end
        return preferences[key]
    end
    function gm:SetMenuPreference(key, value) preferences[key]=value end
    function gm:GetGameTimeLeft() return left end
    function gm:CanEditServerSettings() return me.canEdit end
    function gm:AddServerSettingsTab(frame)
        assert(valid(frame.tabs) and not frame.settings)
        frame.settings=create("DPanel",frame.tabs)
        frame.settings.tab=frame.tabs:AddSheet("Server settings",frame.settings).Tab
    end
    function gm:AddTauntAccessTab(frame)
        assert(me.canEdit and frame.settings and not frame.joining)
        frame.tauntAccess=create("DPanel",frame.tabs)
        frame.tauntAccess.tab=frame.tabs:AddSheet("Taunt access",frame.tauntAccess).Tab
    end
    function gm:PropHuntTeamChoice() return true end
    function gm:ShowClassChooser(id) assert(id==me.id) record("classes") end
    function gm:ShowMapVote() record("ballot") end
    function gm:RequestTauntMenu() record("taunt request") end
    function gm:RequestPropSelector() record("selector request") end
    function gm:AddSpraysTab(frame)
        assert(not frame.joining and self:FeatureEnabled("sprays"))
        frame.sprays=create("DPanel",frame.tabs)
        frame.sprays.tab=frame.tabs:AddSheet("Moving Sprays",frame.sprays,"icon16/paintbrush.png").Tab
    end
    local env=setmetatable({
        CLIENT=true,GM=gm,GAMEMODE=gm,TEAM_HUNTERS=H,TEAM_PROPS=P,TEAM_UNASSIGNED=U,
        hook={Add=function(event,name,listener)
            if event=="PHFeatureChanged" then listeners[name]=listener end
            if event=="PHLanguageChanged" and name=="PH_MainMenu" then gm.refreshMenu=listener end
            if event=="PHContentChanged" and name=="PH_Dice" then gm.refreshDice=listener end
        end},
        IsValid=valid,vgui={Create=create},RunConsoleCommand=record,LocalPlayer=function() return me end,
        ScrW=function() return w end,ScrH=function() return h end,RealTime=function() return now end,
        CurTime=function() return now end,net={Receive=noop,Start=record,SendToServer=noop},
        concommand={Add=noop},timer={Simple=noop},
        GetGlobalInt=function(k, fallback)
            if k:match("^ph_gpoints_") then return fallback end
            assert(k=="RoundNumber") return round
        end,
        GetGlobalFloat=function(k) assert(k=="RoundStartTime") return start end,
        GetHostName=function() return "LAN Test" end,GetGlobalBool=function(k) return flags[k] end,
        GetConVar=function(k)
            if k=="fretta_voting_enabled" then return {GetBool=function() return votingEnabled end} end
            assert(k=="fretta_voting_gamemode")
            return {GetBool=function() return voting end}
        end,
        cookie={
            GetString=function(k) return cookies[k] end,
            Set=function(k,v) cookies[k]=v end
        },
        cvars={AddChangeCallback=function(key,fn,id)
            assert(key=="ph_menu_sounds" and id=="PH_MenuSounds")
            saveSounds=fn
        end},
        CreateClientConVar=function(k,default,archive,userinfo,help,min,max)
            if k=="ph_menu_sounds" then
                assert(default=="1" and not userinfo and min==0 and max==1)
                local enabled=true
                return {GetBool=function() return enabled end,SetBool=function(_,v)
                    enabled=v
                    if saveSounds then saveSounds() end
                end}
            end
            if k=="ph_sprays_bind" then
                local active=true
                return {GetBool=function() return active end,SetBool=function(_,v) active=v end}
            end
            if k=="ph_prop_use_hunter_model" then return {GetBool=function() return false end} end
            if k=="ph_propselector_p_bind" then
                return {GetBool=function() return pKey end,SetBool=function(_,v) pKey=v end}
            elseif k=="ulx_tauntmenu_c_bind" then
                return {GetBool=function() return cKey end,SetBool=function(_,v) cKey=v end}
            end
            local code=tonumber(default)
            return {GetInt=function() return code end,SetInt=function(_,v) code=v end}
        end,
        KEY_C=13,KEY_P=26,KEY_G=17,KEY_PAGEUP=76,KEY_PAGEDOWN=77,KEY_LAST=106,
        game={GetMap=function() return "gm_construct" end,MaxPlayers=function() return 16 end},
        player={GetCount=function() return 1 end},team={GetClass=function() return classes end,
            GetColor=function() return {r=100,g=150,b=250} end,
            GetName=function(id) return id==H and "Hunters" or "Props" end,NumPlayers=function() return 0 end},
        Vector=noop,player_manager={TranslatePlayerModel=noop},
        HUNTER_BLINDLOCK_TIME=30,HUNTER_START_HEALTH=100,HUNTER_SMG_GRENADES=1,
        HUNTER_FIRE_PENALTY=5,HUNTER_KILL_BONUS=10,TAUNT_DELAY=2,AUTO_TAUNT_DELAY=45,
        Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a or 255} end,
        input={GetKeyName=function(k) return ({[26]="p",[13]="c",[20]="j",[17]="g",[76]="pgup",[77]="pgdn"})[k] end,
            LookupKeyBinding=noop,IsKeyDown=noop,
            LookupBinding=function(k) return ({gm_showhelp="f1",gm_showteam="f2",
            ["+jump"]="j",["+attack"]="pgup",["+attack2"]="pgdn"})[k] end},
        FrameNumber=function() return now end,
        surface={PlaySound=noop,SetFont=noop,GetTextSize=function(s) return #s*6,14 end},util={ToMinutesSeconds=clock},
        math=setmetatable({Clamp=function(n,a,b) return math.max(a,math.min(n,b)) end},{__index=math})
    },{__index=_G})
    dofile("tests/support/localization.lua")(env,phrases)
    function gm:CreatePHLanguagePicker(parent) return create("DComboBox",parent) end
    assert(loadfile(root.."cl_derma.lua","t",env))()
    assert(loadfile(root.."cl_keybinds.lua","t",env))()
    assert(loadfile(root.."sh_dice.lua","t",env))()
    assert(loadfile(root.."cl_dice.lua","t",env))()
    assert(loadfile(root.."sh_shop.lua","t",env))()
    assert(loadfile(root.."cl_shop.lua","t",env))()
    assert(loadfile(root.."cl_player_models.lua","t",env))()
    assert(loadfile(root.."cl_main_menu.lua","t",env))()
    assert(loadfile(root.."cl_team_picker.lua","t",env))()
    env.GM=nil -- GMod clears the registration global before opening the first menu.
    local show=gm.ShowTeam
    function gm:ShowTeam() record("teams") show(self) end
    return gm,env
end
local function checkRow(f,...)
    local edge=0
    for _,p in ipairs({...}) do
        if p:IsVisible() then
            assert(p.w>0 and p.x>=edge and p.x+p.w<=f.w,"overlapping or clipped "..p:GetText())
            edge=p.x+p.w
        end
    end
end
local function refresh(gm,dt)
    local f=gm.PHMainMenu
    assert(valid(f) and f.class=="DFrame" and f.skin=="Default" and f.popup)
    now=now+(dt or 2)
    f:Think()
    assert(f.baseThink and f.w>0 and f.h>0 and f.x>=0 and f.y>=0 and f.x+f.w<=w and f.y+f.h<=h)
    assert(f.tabs.fadeTime==0, "a tab crossfade can draw the 3D model over Controls")
    local credits=f.tabs["Server rules"].children
    assert(credits[#credits-1].text:find(gm.Author,1,true) and credits[#credits].text:find(gm.Website,1,true))
    checkRow(f,f.mapIcon,f.map,f.vote,f.playerIcon,f.players,f.timeIcon,f.clock)
    assert(f.mapIcon:IsVisible()~=f.vote:IsVisible())
    if f.vote:IsVisible() then
        assert(f.vote.icon=="icon16/map.png" and f.vote.x==f.map.x+f.map.w+10)
        assert(f.vote.y+f.vote.h/2==f.map.y+f.map.h/2 and f.vote.y>=f.host.y+f.host.h)
        assert(f.vote.y+f.vote.h<=f.tabs.y and f.vote.w>=#f.vote:GetText()*6+28)
    end
    checkRow(f,f.host,f.language)
    local width=11
    for _,sheet in ipairs(f.tabs:GetItems()) do
        assert(sheet.Tab.tooltip==sheet.Name)
        width=width+#sheet.Tab:GetText()*6+31
    end
    assert(width<=f.tabs.w,"tabs exceed the available width")
    checkRow(f,f.shortcut,f.classButton,f.selector,f.taunts,f.teams,f.cancel)
    return f
end
local function visible(button) return valid(button) and button:IsVisible() end

-- The language hook runs once the new phrases and guide are ready. VGUI can
-- miss Think calls while the game menu is up, including between switches.
do
    local phrases={}
    local gm,env=newClient(nil,phrases)
    env.GetHostName=function() return string.rep("Long server name ",8) end
    local function switch(guide,short)
        local old=gm.PHMainMenu
        phrases["prophunt.common.guide"]=guide
        phrases["prophunt.menu.short.guide"]=short
        gm.PHGuide={hunters=guide.." H",props=guide.." P",light=guide.." L"}
        gm.refreshMenu()
        local f=gm.PHMainMenu
        assert(valid(f) and not valid(old) and f.joining==old.joining)
        local first=f.tabs:GetItems()[1]
        assert(first.Name==guide and first.Tab.tooltip==guide)
        assert(first.Tab:GetText()==(f.joining and guide or short))
        assert(f.hunters:GetText()==gm.PHGuide.hunters and f.props:GetText()==gm.PHGuide.props
            and f.light:GetText()==gm.PHGuide.light)
        assert(visible(f.language) and f.language.parent==f and f.language.w==172 and f.language.h==24)
        assert(f.language.y>=f.host.y and f.language.y+f.language.h<=f.host.y+f.host.h)
        assert(f.host.tooltip==env.GetHostName() and f.host.mouse)
        checkRow(f,f.host,f.language)
        return f
    end
    gm:ShowSplash()
    switch("Anleitung","Hilfe")
    local f=switch("Guía","Guía")
    assert(f.joining and not valid(gm.PHTeamPicker))
    expect("")
    f:Close()
    expect("seensplash,teams")
    me.canEdit=true
    gm:ShowHelp()
    f=refresh(gm)
    local settings,access=f.settings,f.tauntAccess
    settings.requested,settings.requestID=true,17
    access.requested,access.items=true,{{mask=3,saved=7}}
    f.tabs:SetActiveTab(access.tab)
    switch("Anleitung","Hilfe")
    f=switch("How to play","Help")
    assert(f.settings==settings and settings.requestID==17 and valid(settings))
    assert(f.tauntAccess==access and access.items[1].mask==3 and f.tabs:GetActiveTab()==access.tab)
    assert(refresh(gm,0)==f,"a language switch should not queue another rebuild")
    f:Close()
    gm.refreshMenu()
    assert(not gm.PHMainMenu)
    me.canEdit=false
    gm.CreatePHLanguagePicker=nil
    gm:ShowHelp()
    f=refresh(gm)
    assert(not f.language and f.host:GetWide()==f:GetWide()-28)
    f:Close()
    expect("")
end

-- Derma sees the wrapped text, while consumers of GetText see the whole
-- phrase. Hebrew starts at the right edge and Latin runs stay together.
do
    local gm,env=newClient()
    local text=gm.PHVisualText("א ב 100 HP ג ד\n\nGMod")
    gm.PHGuide.hunters=text
    gm:ShowHelp()
    local lbl=gm.PHMainMenu.hunters
    local calls=0
    env.surface.GetTextSize=function(s)
        calls=calls+1
        return utf8.len(s)*6,14
    end
    lbl:PerformLayout(38,14)
    assert(lbl:GetText()==text and lbl.alignment==6)
    assert(lbl.text=="   ב א\n100 HP\n   ד ג\n\nGMod",lbl.text)
    assert(not lbl.stretch and lbl:GetTall()>=5*14,"preserve all manually wrapped lines")
    calls=0
    lbl:PerformLayout(38,70)
    assert(calls==0,"auto-stretch must not measure the same text twice")
    lbl:PerformLayout(240,70)
    assert(lbl.text==text,"widening must discard the previous line breaks")
    assert(lbl:GetTall()>=3*14 and lbl:GetTall()<4*14)
    lbl:SetText("ד ג ב א")
    lbl:PerformLayout(38,14)
    assert(lbl.text==" ג ב א\n     ד")
    lbl:SetFont("DermaDefaultBold")
    env.surface.GetTextSize=function(s) return utf8.len(s)*8,14 end
    lbl:PerformLayout(38,14)
    assert(lbl.text==" ב א\n ד ג")
    lbl:SetText("English stays intact")
    env.surface.GetTextSize=function() error("LTR text must use native wrapping") end
    lbl:PerformLayout(38,14)
    assert(lbl.text=="English stays intact" and lbl.alignment==4 and lbl.stretch)
    gm.PHMainMenu:Close()
end

-- Model the left-button dispatch used by Derma, including tab changes.
do
    local cookies={}
    local gm,env=newClient(cookies)
    local sounds,frame={},1
    env.FrameNumber=function() return frame end
    env.surface.PlaySound=function(path) sounds[#sounds+1]=path end
    local function heard(path)
        assert(#sounds==(path and 1 or 0) and sounds[1]==path, table.concat(sounds,","))
        frame,sounds=frame+1,{}
    end
    local list=gm.PHDerma.Control("DListView")
    list:AddColumn("Price").Header:DoClickInternal()
    heard("ui/buttonclickrelease.wav")
    list:SetSortable(false)
    list:AddColumn("Status").Header:DoClickInternal()
    heard()
    gm:ShowHelp()
    heard("garrysmod/ui_click.wav")
    local f=gm.PHMainMenu
    gm:ShowHelp()
    local tab=f.tabs:GetItems()[2].Tab
    heard()
    tab:DoClickInternal()
    tab:DoClick()
    heard("ui/buttonclickrelease.wav")
    tab:DoClickInternal()
    tab:DoClick()
    gm:toggle("models",false)
    f:Think()
    heard()
    f=gm.PHMainMenu
    assert(f.menuSounds.checked and f.menuSounds:GetText()=="Menu sounds" and f.menuSounds.parent==f.tabs.Controls)
    f.menuSounds:OnChange(false)
    heard()
    assert(cookies.ph_menu_sounds=="0" and not newClient(cookies).PHDerma.MenuSounds:GetBool())
    f.cancel:DoClick()
    heard()
    gm:ShowHelp()
    f=refresh(gm)
    assert(not f.menuSounds.checked)
    for _,kind in ipairs({"open","close","click","select","team"}) do gm.PHDerma.Sound(kind) end
    f.resetKeys:DoClick()
    assert(not gm.PHDerma.MenuSounds:GetBool(),"resetting keys must not unmute the menus")
    heard()
    f.menuSounds:OnChange(true)
    heard("ui/buttonclickrelease.wav")
    assert(cookies.ph_menu_sounds=="1" and newClient(cookies).PHDerma.MenuSounds:GetBool())
    f.cancel:DoClick()
    heard("garrysmod/ui_return.wav")
end

-- Both ways out of the welcome menu must acknowledge the splash exactly once.
for _,close in ipairs({true,false}) do
    local gm=newClient()
    gm:InitPostEntity()
    local f=refresh(gm)
    gm:ShowHelp()
    assert(refresh(gm)==f and f.joining and f.teams:GetText()=="Choose Team")
    gm:OpenPointsShop()
    gm:OpenPlayerModels()
    assert(gm.PHMainMenu==f and not f.shop and not f.models and not f.sprays and #f.tabs:GetItems()==3)
    assert(not visible(f.vote) and not visible(f.cancel) and not visible(f.taunts) and not f.dice)
    expect("")
    if close then f:Close() else f.teams:DoClick() end
    assert(not valid(f))
    expect("seensplash,teams")
    gm:ShowHelp()
    f=refresh(gm)
    gm:ShowHelp()
    assert(refresh(gm)==f and not f.joining and not f.settings and f.teams:GetText()=="Change Team")
    assert(f.tabs["Roll the Dice"]==f.dice and f.dice.empty:IsVisible())
    assert(f.tabs["Points Shop"]==f.shop and #f.shop.rows==28 and not f.shop.requested)
    assert(f.shop.sheet.class=="DPropertySheet" and f.shop.sheet.fadeTime==0)
    assert(#f.shop.categories==5 and f.shop.sheet:GetActiveTab()==f.shop.categories[1] and f.shop.category.slot=="badge")
    assert(f.shop.categories[4]:GetText()=="Cosmetics" and f.shop.categories[4]:GetPanel()~=f.shop.page)
    assert(f.shop.categories[5]:GetText()=="Chat tags")
    assert(#f.dice.rows==0 and not f.dice.roll:IsEnabled())
    assert(#f.tabs:GetItems()==7 and f.models==f.tabs["Player Model"] and not f.models.pending)
    assert(f.sprays==f.tabs["Moving Sprays"] and not f.spraysButton and not f.modelsButton)
    assert(f.models.parent==f.tabs and f.sprays.parent==f.tabs)
    assert(f.host.font=="DermaLarge" and f.dice.title.dark and f.dice.title.font=="DermaDefaultBold")
    assert(f.dice.shortcuts.font=="DermaDefault" and f.models.count.dark and not f.models.count.font)
    assert(f.models.clear.text=="" and f.models.clear.icon=="icon16/cross.png" and f.models.clear.tooltip=="Clear search")
    assert(f.shop.cancel.text=="Cancel" and not f.shop.cancel.icon and not f.shop.cancel.tooltip)
    f.tabs.Controls.scroll=120
    gm:OpenPlayerModels()
    assert(f.tabs.active==f.models.tab and f.tabs.Controls.scroll==120 and f.models.pending)
    expect("PH_RequestModels")
    if close then f.cancel:DoClick() else f.teams:DoClick() end
    assert(not valid(f))
    expect(close and "" or "teams")
    gm:ShowHelp()
    f=refresh(gm)
    assert(f.binders.sprays:GetText()=="G")
    f.tabs:SetActiveTab(f.sprays.tab)
    assert(refresh(gm)==f and f.tabs.active==f.sprays.tab and not f.models.pending)
    expect("")
    f:Close()
end

-- F2 can preempt the welcome window. A vote must instead suppress both menus.
local join=newClient()
join:InitPostEntity()
join:ShowTeam()
assert(not valid(join.PHMainMenu) and valid(join.PHTeamPicker))
expect("teams,seensplash")
join=newClient()
join:InitPostEntity()
flags.InGamemodeVote=true
join.PHMainMenu:Think()
join:OpenPointsShop()
join:OpenPlayerModels()
join:ShowHelp()
join:ShowTeam()
assert(not valid(join.PHMainMenu) and not valid(join.PHTeamPicker))
expect("seensplash,ballot,teams")
flags.InGamemodeVote=false

-- A long roster name may truncate at 640px, but it must never push the
-- button into the player count. Keep the full name available on hover.
do
    local gm,env=newClient()
    local name="ph_"..string.rep("a",60)
    env.game.GetMap=function() return name end
    gm:ShowHelp()
    local f=refresh(gm)
    assert(f.map:GetText()==name and f.map.w<#name*6 and f.map.mouse and f.map.tooltip==name)
    w,h=1920,1080
    assert(refresh(gm,0).map.w>=#name*6 and not f.map.mouse)
    flags.InGamemodeVote=true
    f.vote:DoClick()
    f:Think()
    gm:ShowHelp()
    assert(not valid(f))
    expect("ballot")
    flags.InGamemodeVote=false
    w,h=640,480
end

-- -1 seconds remaining on a timed map is different from an unlimited map.
local gm,env=newClient()
gm:ShowHelp()
local f=refresh(gm)
local rows=f.tabs.Controls.children
assert(rows[#rows-3].children[1]:GetText()=="Spectating")
for i,expected in ipairs({{"Cycle camera mode","J"},{"Next player","PGUP"},{"Previous player","PGDN"}}) do
    local labels=rows[#rows-3+i].children
    assert(labels[1]:GetText()==expected[1] and labels[2]:GetText()==expected[2],"spectator binding mismatch")
end
assert(f.autoDelay:GetText()=="45 seconds" and f.manualDelay:GetText()=="2 seconds")
assert(f.clock:GetText()=="02:05 left")
assert(f.hunters:GetText()==gm.PHGuide.hunters)
local b=f.binders
assert(b.selector:GetText()=="P" and b.taunts:GetText()=="C")
assert(b.previous:GetText()=="Page Up" and b.next:GetText()=="Page Down")
assert(b.selector.parent.children[2]:GetText()=="!propselector" and b.taunts.parent.children[2]:GetText()=="!tauntmenu")
b.selector:SetValue(20)
assert(b.selector:GetText()=="J" and gm.PHKeys.Code("selector")==20)
b.taunts:SetValue(20)
assert(b.taunts:GetValue()==13 and f.keyHelp:GetText():find("already"),"duplicate key not reverted")
b.taunts:SetValue(0)
assert(not cKey and b.taunts:GetText()=="Disabled")
f.resetKeys:DoClick()
assert(pKey and cKey and b.selector:GetText()=="P" and b.taunts:GetText()=="C")
b.selector.Trapping=true
b.selector:SetText("Press a key")
refresh(gm)
assert(b.selector:GetText()=="Press a key","capture prompt overwritten")
b.selector.Trapping=false
env.input.LookupKeyBinding=function(k) if k==13 then return "+reload" end end
refresh(gm)
assert(b.taunts:GetText()=="C (in use)")
b.taunts.Trapping=true
b.taunts:SetValue(b.taunts:GetValue())
assert(cKey,"Escape while resolving a conflict disabled the Taunt Menu shortcut")
env.input.LookupKeyBinding=noop
refresh(gm)
assert(b.taunts:GetText()=="C")
gm.PHGuide={hunters="Lose 9 HP.",props="Hide for 25 seconds.",light="Light"}
env.AUTO_TAUNT_DELAY,env.TAUNT_DELAY=0,1
pKey,cKey=false,false
w,h,left=1920,1080,-1
assert(refresh(gm).clock:GetText()=="Ends after this round")
assert(f.autoDelay:GetText()=="Off" and f.manualDelay:GetText()=="1 second")
assert(f.hunters:GetText()==gm.PHGuide.hunters and f.props:GetText()==gm.PHGuide.props)
assert(b.selector:GetText()=="Disabled" and b.taunts:GetText()=="Disabled")
limit=-1
assert(refresh(gm).clock:GetText()=="No time limit")
flags.IsEndOfGame=true
assert(refresh(gm).clock:GetText()=="Game over")
flags.IsEndOfGame=false
w,h,limit,left=640,480,600,238
assert(refresh(gm).clock:GetText()=="03:58 left")

-- The vote can become unavailable after layout and before the click.
assert(visible(f.vote) and f.vote:IsEnabled())
assert(f.vote:GetText()=="Vote to start map vote" and not f.map.mouse)
flags.PH_MapVoteAvailable=false
f.vote:DoClick()
expect("")
assert(not visible(refresh(gm).vote),"one eligible map")
flags.PH_MapVoteAvailable=true
votingEnabled=false
assert(not visible(refresh(gm).vote),"master switch")
votingEnabled=true
refresh(gm)
local voteX,voteWidth=f.vote.x,f.vote.w
voted=true
f.vote:DoClick()
expect("")
assert(not refresh(gm).vote:IsEnabled())
assert(f.vote:GetText()=="Vote requested" and f.vote.x==voteX and f.vote.w==voteWidth)
voting,voted=false,false
assert(not visible(refresh(gm).vote))
voting=true
refresh(gm).vote:DoClick()
expect("voteforchange")
assert(not valid(f))

me.id=P
gm:ShowHelp()
f=refresh(gm)
assert(not visible(f.selector) and not visible(f.classButton))
classes,flags.InRound={"First","Second"},true
refresh(gm)
assert(visible(f.classButton) and visible(f.selector) and visible(f.vote) and visible(f.teams) and visible(f.cancel))
assert(visible(f.taunts))
-- Both button rows must fit on the first resized frame, before the periodic refresh.
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    assert(refresh(gm,0)==f and math.abs(2*f.x+f.w-w)<=1 and math.abs(2*f.y+f.h-h)<=1)
    assert(f.vote:GetText()=="Vote to start map vote" and f.classButton:GetText()=="Change Class")
end
f.classButton:DoClick()
expect("classes")
classes={"Prop"}
gm:ShowHelp()
f=refresh(gm)
assert(visible(f.selector))
me.id=H
f.selector:DoClick()
expect("")
assert(not visible(refresh(gm).selector))
assert(visible(f.taunts))
f.taunts:DoClick()
expect("taunt request")
gm:ShowHelp()
f=refresh(gm)
me.id,me.dead=P,true
f.taunts:DoClick()
expect("")
assert(not visible(refresh(gm).taunts))
assert(not visible(refresh(gm).selector))
me.dead,me.observer=false,true
assert(not visible(refresh(gm).selector))
me.observer=false
refresh(gm).selector:DoClick()
expect("selector request")
assert(not valid(f))

-- Keep the welcome flow free of admin controls, including for the host.
me.canEdit=true
gm:ShowSplash()
f=refresh(gm)
assert(f.joining and not f.settings and not f.tauntAccess and not f.dice and not f.shop)
f:Close()
expect("seensplash,teams")
gm:ShowHelp()
f=refresh(gm)
local settings=assert(f.settings)
assert(valid(f.tauntAccess) and valid(f.dice) and valid(f.shop))
assert(#f.tabs:GetItems()==9)
f.tabs:SetActiveTab(f.models.tab)
assert(f.tabs.active==f.models.tab and f.models.pending)
expect("PH_RequestModels")
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    assert(refresh(gm,0).settings==settings and valid(settings))
    assert(f.tabs:GetActiveTab()==f.models.tab)
    assert(f.models.tab:GetText()==(w<=800 and "Model" or "Player Model"))
    assert(f.sprays.tab:GetText()==(w<=800 and "Sprays" or "Moving Sprays"))
    assert(settings.tab:GetText()==(w<=800 and "Settings" or "Server settings"))
end
local access=f.tauntAccess
settings.requested,settings.pending,settings.requestID=true,true,17
access.requested,access.items=true,{{mask=3,saved=7}}
f.tabs:SetActiveTab(access.tab)
gm:toggle("shop",false)
f:Think()
assert(not valid(f))
f=gm.PHMainMenu
assert(not f.shop and f.tauntAccess==access and valid(access) and f.tabs:GetActiveTab()==access.tab)
assert(access.items[1].mask==3 and f.settings==settings and valid(settings) and settings.requestID==17)
f.tabs:SetActiveTab(settings.tab)
gm:toggle("shop",true)
f:Think()
f=gm.PHMainMenu
assert(f.shop and f.settings==settings and f.tabs:GetActiveTab()==settings.tab and settings.pending)
me.canEdit=false
f:Think()
assert(not valid(settings) and not gm.PHMainMenu,"access lost with settings open")
gm:ShowHelp()
assert(not refresh(gm).settings)

-- The Dice tab is public and uses the same choices as the server. The roll
-- action checks current state again when clicked, even between refreshes.
local d=gm.PHMainMenu.dice
-- The stock square becomes a die on both controls. Inactive tabs fade the
-- pips with the image, while the action button stays at full opacity.
local function checkDie(image,alpha)
    local pips={}
    function image:GetImageColor() return {a=alpha} end
    env.surface.SetDrawColor=function(_,_,_,a) assert(a==alpha) end
    env.surface.DrawRect=function(x,y,width,height)
        assert(x>=0 and y>=0 and x+width<=16 and y+height<=16)
        pips[x*16+y]=true
    end
    image:PaintOver(16,16)
    local count=0
    for _ in pairs(pips) do count=count+1 end
    assert(count==5)
    env.surface.SetDrawColor,env.surface.DrawRect=nil,nil
end
checkDie(d.tab.Image,155)
checkDie(d.roll.m_Image,255)
assert(#d.rows==26 and d.rows[5].name:GetText()=="Padded Shell")
assert(d.rows[7].name:GetText()=="Second Wind" and d.rows[7].role:GetText()=="Both")
assert(d.rows[9].name:GetText()=="Featherweight" and d.rows[9].role:GetText()=="Props")
assert(d.timing:GetText():find("12 seconds") and d.timing:GetText():find("60 seconds"))
assert(d.shortcuts:GetText():find("!rtd") and d.shortcuts:GetText():find("!roll"))
for _,width in ipairs({592,688}) do
    d:SetSize(width,280)
    d:PerformLayout(width,280)
    checkRow(d,d.title,d.shortcuts)
    checkRow(d,d.status,d.roll)
    assert(d.timing.y+d.timing.h<=d.list.y and d.list.y+d.list.h<=d.roll.y)
    assert(d.list.class=="DScrollPanel" and #d.rows*29>d.list.h)
    for _,line in ipairs(d.rows) do
        line:SetWide(d.list.w-16)
        line:PerformLayout(line.w)
        checkRow(line,line.icon,line.name,line.role,line.detail)
        assert(#line.detail:GetText()*7<=line.detail.w)
    end
end
me.id=H
refresh(gm)
assert(d.rows[5].name:GetText()=="Free Pass" and d.rows[6].name:GetText()=="Double Trouble")
assert(d.rows[9].name:GetText()=="Hot Shot" and d.rows[9].role:GetText()=="Hunters")
env.HUNTER_FIRE_PENALTY=0
refresh(gm)
assert(#d.rows==24 and d.roll:IsEnabled())
for _,entry in ipairs(gm.PHDice.effects) do gm.PHDice.Disabled[entry.name]=true end
gm.refreshDice()
assert(#d.rows==0 and d.empty:IsVisible() and not d.roll:IsEnabled())
assert(d.empty:GetText():find("No rolls") and not d.status:GetText():find("Ready"))
gm.PHDice.Disabled={}
gm.refreshDice()
assert(#d.rows==24 and not d.empty:IsVisible() and d.roll:IsEnabled())
local rollsHeard={}
env.surface.PlaySound=function(path) rollsHeard[#rollsHeard+1]=path end
start=now
d.roll:DoClick()
expect("")
assert(not d.roll:IsEnabled() and d.status:GetText():find("00:30"))
refresh(gm,30)
assert(d.roll:IsEnabled())
for _,field in ipairs({"observer","dead"}) do
    me[field]=true
    d.roll:DoClick()
    assert(not d.roll:IsEnabled())
    me[field]=false
end
flags.InRound=false
d.roll:DoClick()
assert(not d.roll:IsEnabled())
flags.InRound=true
gm.PHDiceState={round=round,index=1,team=H,deadline=now+12,nextRoll=now+60}
d.roll:DoClick()
expect("")
assert(not d.roll:IsEnabled() and d.status:GetText():find("Quick Feet") and d.status:GetText():find("01:00"))
round=round+1
me.id=P
refresh(gm,8)
assert(not d.status:GetText():find("Quick Feet") and d.status:GetText():find("00:52"))
refresh(gm,52)
assert(d.roll:IsEnabled())
assert(#rollsHeard==0,"blocked rolls and state updates should stay quiet")
d.roll:DoClick()
d.roll:DoClick()
assert(#rollsHeard==1 and rollsHeard[1]=="ui/buttonclickrelease.wav","one cue for an accepted roll")
env.surface.PlaySound=noop
expect("ph_rtd")
assert(not gm.PHMainMenu)
gm:ShowHelp()
local full=gm.PHMainMenu
gm:toggle("models",false)
full:Think()
local sprays=gm.PHMainMenu
assert(not valid(full) and sprays.sprays and not sprays.models and not sprays.tabs["Player Model"])
gm:toggle("models",true)
gm:toggle("sprays",false)
sprays:Think()
local models=gm.PHMainMenu
assert(models.models and not models.sprays and not models.tabs["Moving Sprays"] and not models.binders.sprays)
for _,name in ipairs({"dice","shop","taunts","selector","orbit","unstuck","flashlight"}) do
    gm:toggle(name,false)
end
models:Think()
local limited=gm.PHMainMenu
assert(not limited.dice and not limited.shop and not limited.manualDelay and not limited.autoDelay)
assert(not limited.selector:IsVisible() and not limited.taunts:IsVisible())
assert(not limited.binders.taunts and not limited.binders.selector and limited.binders.next)
limited.selector:DoClick()
limited.taunts:DoClick()
assert(gm.PHMainMenu==limited)
gm:toggle("shop",true)
limited:Think()
assert(gm.PHMainMenu.shop)
gm.PHMainMenu:Close()
gm:ShowSplash()
gm:toggle("taunts",true)
gm.PHMainMenu:Think()
assert(gm.PHMainMenu.joining and not valid(gm.PHTeamPicker) and gm.PHMainMenu.binders.taunts)
expect("")
print("PASS main menu, welcome, feature changes, F1, server settings, spectator bindings, voting, selectors, dice and shop")
