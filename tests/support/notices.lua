-- Keep feature tests independent of the notice transport. Use the actual
-- English client formatter so they can assert on the text a player sees.
return function(gm, broadcast)
    local env = setmetatable({GM={}}, {__index=_G})
    dofile("tests/support/localization.lua")(env)
    function gm.PHNotice(pl, key, ...)
        local message = env.GM.PHText(key, ...)
        if pl then pl:ChatPrint(message) else broadcast(message) end
    end
    function gm.PHPropNotice(pl, reason) pl:ChatPrint(reason) end
end
