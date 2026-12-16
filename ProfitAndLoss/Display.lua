local _, ns = ...
local Display = {}
ns.Display = Display

function Display.Money(copper, signed)
    local amount = math.floor(math.abs(copper))
    local gold = math.floor(amount / 10000)
    local silver = math.floor(amount / 100) % 100
    local coins = amount % 100
    local prefix = copper < 0 and "-" or (signed and copper > 0 and "+" or "")
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "|cffe0bd70g|r" end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. "|cffb8bec9s|r" end
    parts[#parts + 1] = coins .. "|cffb88b6ac|r"
    return prefix .. table.concat(parts, " ")
end

function Display.Duration(seconds)
    seconds = math.floor(seconds)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds / 60) % 60
    if hours > 0 then return string.format("%dh %02dm", hours, minutes) end
    return string.format("%02d:%02d", minutes, seconds % 60)
end
