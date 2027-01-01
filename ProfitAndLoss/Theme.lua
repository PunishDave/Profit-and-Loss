local _, ns = ...

-- Shared palettes use only media supplied by WoW.
local Theme = {
    font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
    fontFlags = "",
    defaultScale = 0.75,
    minScale = 0.25,
    maxScale = 2,
    width = 280,
    sessionHeight = 206,
    historyHeight = 306,
    compactWidth = 160,
    compactHeight = 40,
    -- Shared game tooltips keep WoW's own background.
    tooltipText = { 0.95, 0.95, 0.95 },
    tooltipAccent = { 0.09, 0.52, 0.82 },
    tooltipUnitColor = "|cffb8b8b8",
    backdrop = {
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    },
}
ns.Theme = Theme

local palettes = {
    dark = {
        background = { 0.10, 0.10, 0.10, 1 },
        header = { 0.065, 0.065, 0.065, 1 },
        inset = { 0.055, 0.055, 0.055, 1 },
        border = { 0, 0, 0, 1 },
        separator = { 0.22, 0.22, 0.22, 1 },
        button = { 0.14, 0.14, 0.14, 1 },
        hover = { 0.19, 0.19, 0.19, 1 },
        selected = { 0.16, 0.16, 0.16, 1 },
        accent = { 0.09, 0.52, 0.82, 1 },
        text = { 0.95, 0.95, 0.95 },
        muted = { 0.80, 0.80, 0.80 },
        dim = { 0.70, 0.70, 0.70 },
        gain = { 0.51, 0.85, 0.51 },
        loss = { 0.96, 0.48, 0.48 },
        unitColor = "|cffb8b8b8",
        accentColor = "|cff1785d1",
    },
    light = {
        background = { 0.93, 0.93, 0.93, 1 },
        header = { 0.86, 0.87, 0.88, 1 },
        inset = { 0.98, 0.98, 0.98, 1 },
        border = { 0.62, 0.65, 0.68, 1 },
        separator = { 0.76, 0.78, 0.80, 1 },
        button = { 0.87, 0.89, 0.91, 1 },
        hover = { 0.81, 0.86, 0.90, 1 },
        selected = { 0.82, 0.88, 0.93, 1 },
        accent = { 0.035, 0.38, 0.63, 1 },
        text = { 0.11, 0.12, 0.14 },
        muted = { 0.24, 0.27, 0.31 },
        dim = { 0.33, 0.36, 0.40 },
        gain = { 0.14, 0.42, 0.20 },
        loss = { 0.68, 0.16, 0.16 },
        unitColor = "|cff545c66",
        accentColor = "|cff0961a1",
    },
}
local bindings = {}

function Theme.Bind(widget, method, role)
    bindings[#bindings + 1] = { widget = widget, method = method, role = role }
    widget[method](widget, unpack(Theme[role]))
end

function Theme.Panel(frame, role)
    frame:SetBackdrop(Theme.backdrop)
    Theme.Bind(frame, "SetBackdropColor", role)
    Theme.Bind(frame, "SetBackdropBorderColor", "border")
end

function Theme.Set(name)
    local palette = palettes[name]
    if not palette then return false end
    if Theme.name == name then return true end
    Theme.name = name
    for role, value in pairs(palette) do Theme[role] = value end
    -- Only repaint on a theme change; no per-frame work or window rebuilds.
    for _, binding in ipairs(bindings) do
        binding.widget[binding.method](binding.widget, unpack(Theme[binding.role]))
    end
    return true
end

Theme.Set("dark")
