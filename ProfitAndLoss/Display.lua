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
    local unitColor = ns.Theme.unitColor
    if gold > 0 then parts[#parts + 1] = gold .. unitColor .. "g|r" end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. unitColor .. "s|r" end
    parts[#parts + 1] = coins .. unitColor .. "c|r"
    return prefix .. table.concat(parts, " ")
end
