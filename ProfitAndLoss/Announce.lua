local _, ns = ...
local Announce = {}
ns.Announce = Announce

Announce.defaults = {
    profit = "I've earned {gold} gold today.",
    loss = "I've lost {gold} gold today.",
    zero = "I've broken even today.",
}
local channels = { solo = "SAY", party = "PARTY", raid = "RAID" }

function Announce.ValidContext(context)
    return channels[context] ~= nil
end

function Announce.ValidateText(text, kind)
    if not Announce.defaults[kind] then return nil, "Choose a profit, debt, or break-even message." end
    if type(text) ~= "string" then return nil, "Enter an announcement message." end
    text = text:match("^%s*(.-)%s*$")
    if #text == 0 or #text > 200 or text:find("%c") then
        return nil, "Use a shorter message on a single line."
    end
    if kind ~= "zero" and not text:find("{gold}", 1, true) then
        return nil, "Include {gold} for the gold amount."
    end
    return text
end

function Announce.Restore(saved)
    saved = type(saved) == "table" and saved or {}
    local options = {}
    for kind, default in pairs(Announce.defaults) do
        local text = saved[kind]
        -- Keep the original custom message as the profit message on upgrade.
        if kind == "profit" and text == nil then text = saved.text end
        options[kind] = Announce.ValidateText(text, kind) or default
    end
    for context in pairs(channels) do
        options[context] = type(saved[context]) ~= "boolean" or saved[context]
    end
    return options
end

function Announce.Gold(copper)
    local amount = math.floor(math.abs(copper))
    if amount == 0 then return "0" end
    local whole = string.format("%.0f", math.floor(amount / 10000))
    local fraction = amount % 10000
    if fraction ~= 0 then whole = whole .. "." .. string.format("%04d", fraction):gsub("0+$", "") end
    return (copper < 0 and "-" or "") .. whole
end

function Announce.Format(options, copper)
    if type(copper) ~= "number" or not (math.abs(copper) < math.huge) then
        return nil, "The session balance is unavailable."
    end
    local amount = math.floor(math.abs(copper))
    local kind = amount == 0 and "zero" or (copper < 0 and "loss" or "profit")
    local template, message = Announce.ValidateText(options[kind], kind)
    if not template then return nil, message end
    message = template:gsub("{gold}", function() return Announce.Gold(amount) end)
    if #message > 255 then return nil, "Announcement is too long; shorten the message." end
    return message
end

function Announce.Channel(inRaid, inGroup, inInstanceGroup, options)
    local context = inRaid and "raid" or (inGroup and "party" or "solo")
    if not options[context] then return nil, context end
    if context ~= "solo" and inInstanceGroup then return "INSTANCE_CHAT", context end
    return channels[context], context
end
