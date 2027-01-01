local _, ns = ...
local Display = {}
ns.Display = Display

function Display.Money(copper, signed, unitColor)
    local amount = math.floor(math.abs(copper))
    local gold = math.floor(amount / 10000)
    local silver = math.floor(amount / 100) % 100
    local coins = amount % 100
    local prefix = copper < 0 and "-" or (signed and copper > 0 and "+" or "")
    local parts = {}
    unitColor = unitColor or ns.Theme.unitColor
    if gold > 0 then parts[#parts + 1] = gold .. unitColor .. "g|r" end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. unitColor .. "s|r" end
    parts[#parts + 1] = coins .. unitColor .. "c|r"
    return prefix .. table.concat(parts, " ")
end

-- Only used if full coin precision cannot fit the available screen width.
-- The ~ marker makes rounding explicit; tooltips always retain the exact value.
function Display.CompactMoney(copper, signed)
    local gold = math.abs(copper) / 10000
    local prefix = copper < 0 and "-" or (signed and copper > 0 and "+" or "")
    local suffix = ""
    if gold >= 1000000000 then gold, suffix = gold / 1000000000, "b"
    elseif gold >= 1000000 then gold, suffix = gold / 1000000, "m"
    elseif gold >= 1000 then gold, suffix = gold / 1000, "k"
    elseif gold < 1 then return Display.Money(copper, signed) end
    local value = string.format("%.1f", gold):gsub("%.0$", "")
    return "~" .. prefix .. value .. suffix .. ns.Theme.unitColor .. "g|r"
end

function Display.Layout(history, requiredWidth, screenWidth, screenHeight, parentScale, userScale, compact)
    local theme = ns.Theme
    local height = compact and theme.compactHeight or (history and theme.historyHeight or theme.sessionHeight)
    local minimumWidth = compact and theme.compactWidth or theme.width
    -- Ignore invalid zero-size measurements during display transitions.
    screenWidth, screenHeight = math.max(32, screenWidth), math.max(32, screenHeight)
    parentScale = math.max(0.01, parentScale)
    -- Compensate for small global UI scales instead of shrinking the text.
    -- Respect larger global scales and the user's saved size preference.
    local scale = math.max(1, 1 / parentScale) * userScale
    scale = math.min(scale, (screenHeight - 16) / height, (screenWidth - 16) / minimumWidth)
    local width = math.min(math.max(minimumWidth, math.ceil(requiredWidth)), (screenWidth - 16) / scale)
    return width, height, scale
end
