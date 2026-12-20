-- Lua 5.4. Match private server replies to the requesting F1 tab.
local root = "addons/prophunt_original/"
local gm, me, timers, packet, input, receive = {}, {}, {}
function me:IsSuperAdmin() return self.super end
function me:IsListenServerHost() return self.host end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, LocalPlayer=function() return me end,
    IsValid=function(p) return p and not p.removed end,
    timer={Simple=function(delay,fn) assert(delay>0) timers[#timers+1]=fn end},
    net={}
}, {__index=_G})
function env.include(name) return assert(loadfile(root.."lua/"..name,"t",env))() end
local net=env.net
function net.Receive(name,fn) assert(name=="PH_SettingsResult") receive=fn end
function net.Start(name) packet={name=name} end
function net.WriteUInt(value,bits)
    assert(bits==(#packet<2 and 32 or 16))
    packet[#packet+1]=value
end
function net.SendToServer() packet.sent=true end
function net.ReadUInt(width)
    assert(width==(#input>9 and 32 or 16))
    return table.remove(input,1)
end
function net.ReadBool() return table.remove(input,1) end
net.ReadString=net.ReadBool
assert(loadfile(root.."gamemodes/prop_hunt/gamemode/cl_settings_requests.lua","t",env))()
local function open()
    local panel={count=0}
    function panel:SettingsResult(ok,msg,data,version)
        self.count=self.count+1
        self.ok,self.msg,self.data,self.version=ok,msg,data,version
    end
    gm.PHMainMenu={settings=panel}
    return panel
end
local function reply(id,ok,penalty)
    input={id,ok,ok and "" or "Settings changed.",7,penalty or 3,2,360,25,5,20,130,0,0}
    receive()
end
local old=open()
assert(not gm:RequestServerSettings(old) and not packet)
me.host=true
assert(gm:RequestServerSettings(old))
assert(packet.sent and packet.name=="PH_SettingsOpen" and #packet==1)
local initial=packet[1]
assert(not gm:RequestServerSettings(old),"duplicate request while waiting")
me.host,me.super=false,true
local panel=open()
assert(not gm:RequestServerSettings(old) and gm:RequestServerSettings(panel))
local current=packet[1]
reply(initial,true)
timers[1]()
assert(old.count==0 and panel.count==0,"closed panel or new panel received an old reply")
reply(current,true)
timers[2]()
assert(panel.count==1 and panel.ok and panel.version==7 and panel.data.hunterHealth==130)
local draft=panel.data
draft.hide=360
assert(not gm:RequestServerSettings(panel,draft,7))
draft.hide=30
assert(gm:RequestServerSettings(panel,draft,7))
assert(packet.sent and packet.name=="PH_SettingsApply")
assert(table.concat(packet,",",2)=="7,3,2,360,30,5,20,130,0,0")
reply(packet[1],false)
assert(panel.count==2 and not panel.ok and panel.msg=="Settings changed." and panel.data.hide==25)
assert(gm:RequestServerSettings(panel))
local missed=packet[1]
timers[3]() -- late timer for a completed Apply
assert(panel.count==2)
timers[4]()
assert(panel.count==3 and not panel.ok and not panel.data)
assert(gm:RequestServerSettings(panel))
reply(missed,true)
assert(panel.count==3,"late reply replaced a newer request")
reply(packet[1],true,999)
assert(not panel.ok and not panel.data and panel.count==4)
assert(not gm:RequestServerSettings(panel,draft,7,true),"map save must not send edits")
assert(not gm:RequestServerSettings(panel,nil,nil,true),"map save needs a revision")
assert(gm:RequestServerSettings(panel,nil,7,true))
assert(packet.sent and packet.name=="PH_SettingsSaveMap" and #packet==2 and packet[2]==7)
assert(not gm:RequestServerSettings(panel,nil,7,true),"duplicate map save")
reply(packet[1],false)
assert(panel.count==5 and not panel.ok and panel.version==7 and panel.data.hide==25)
assert(gm:RequestServerSettings(panel,nil,0,true))
assert(packet[2]==0 and #packet==2,"initial revision must be valid")
reply(packet[1],true)
assert(panel.count==6 and panel.ok and panel.version==7)
assert(gm:RequestServerSettings(panel))
me.super=false
reply(packet[1],true)
assert(panel.count==6 and not gm:RequestServerSettings(panel) and not gm:RequestServerSettings(open(),nil,7,true))
print("PASS private settings requests, field order, map save packets, permissions, late replies and timeouts")
