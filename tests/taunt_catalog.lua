-- Run from the repository root with Lua 5.4.
local module = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_taunt_catalog.lua"
local root = "sound/phe_taunts/"
local function uint32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

local function page(flags, samples, data)
    return "OggS\0" .. string.char(flags) .. uint32(samples) .. uint32(0) .. "abcd"
        .. uint32(0) .. uint32(0) .. string.char(1, #data) .. data
end
local function header(rate)
    return page(2, 0, "\1vorbis" .. uint32(0) .. "\2" .. uint32(rate) .. string.rep("\0", 14))
end
local example = header(44100) .. page(4, 110250, "audio")

local function build(files, dirs, contents)
    local registered, closed, opened = {}, 0, 0
    local api = {}
    function api.Find(path, mount)
        assert(mount == "GAME" and path:sub(1, #root) == root and path:sub(-1) == "*")
        local folder = path:sub(#root + 1, -2)
        return files[folder], dirs[folder]
    end
    function api.Open(path, mode, mount)
        assert(mode == "rb" and mount == "GAME" and path:sub(1, #root) == root)
        local data = contents[path:sub(#root + 1)]
        if data == false then return end
        data = data or example
        opened = opened + 1
        local stream, pos, total = {}, 0, 0
        function stream:Size() return #data end
        function stream:Seek(offset) pos = offset end
        function stream:Read(n)
            total = total + n
            assert(n > 0 and total <= 58 + 65307 and pos + n <= #data, "unbounded read")
            pos = pos + n
            return data:sub(pos - n + 1, pos)
        end
        function stream:Close() closed = closed + 1 end
        return stream
    end
    local env = setmetatable({file = api, resource = {
        AddFile = function(path) registered[#registered + 1] = path end
    }}, {__index = _G})
    local chunk = assert(loadfile(module, "t", env))
    if setfenv then setfenv(chunk, env) end
    local list = chunk()
    assert(closed == opened and opened == #list and #registered == #list)
    local bytes = 0
    for i, item in ipairs(list) do
        assert(registered[i] == "sound/" .. item.path)
        bytes = bytes + #item.path + 4
    end
    assert(#list <= 512 and bytes <= 48 * 1024)
    return list
end

assert(#build({}, {}, {}) == 0)
local partial = build({[""] = {"partial.ogg"}}, {}, {["partial.ogg"] = example:sub(1, -2)})
assert(partial[1].duration == 0)
local list = build({
    [""] = {"Zulu.ogg", "a.ogg", "A.ogg", "bad.txt", "gone.ogg", ".ogg", "..", "../file.ogg",
        "dir\\file.ogg", "dir/file.ogg", "file.ogg.wav", "bad\n.ogg", "a:bad.ogg", "C.OGG"},
    ["clips/more/"] = {"one.ogg"}
}, {
    [""] = {".", "..", "clips", "../wrong", "x/y", "x\\y"},
    ["clips/"] = {"more"}
}, {
    ["gone.ogg"] = false,
    ["C.OGG"] = header(48000) .. string.rep("x", 200000) .. page(5, 12000, "data"),
    ["clips/more/one.ogg"] = "truncated",
    ["Zulu.ogg"] = header(0) .. page(4, 900, "audio")
})
assert(#list == 4)
assert(list[1].path == "phe_taunts/A.ogg" and list[1].duration == 2.5)
assert(list[2].path == "phe_taunts/C.OGG" and list[2].duration == 0.25)
assert(list[3].path == "phe_taunts/clips/more/one.ogg" and list[3].duration == 0)
assert(list[4].path == "phe_taunts/Zulu.ogg" and list[4].duration == 0)

local many = {}
for i = 600, 1, -1 do many[#many + 1] = ("%03d.ogg"):format(i) end
list = build({[""] = many}, {}, {})
assert(#list == 512 and list[512].path == "phe_taunts/512.ogg")
for i, name in ipairs(many) do many[i] = string.rep("a", 160) .. name end
list = build({[""] = many}, {}, {})
assert(#list == math.floor(48 * 1024 / (#list[1].path + 4)))
print("PASS taunt catalog, downloads, nested folders, Vorbis durations and payload limits")
