local _, ns = ...

-- A standalone flat dark skin. All media ships with WoW; ElvUI is not required.
ns.Theme = {
    font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
    fontFlags = "",
    defaultScale = 0.75,
    minScale = 0.25,
    maxScale = 2,
    width = 280,
    sessionHeight = 224,
    historyHeight = 328,
    background = { 0.10, 0.10, 0.10, 1 },
    header = { 0.065, 0.065, 0.065, 1 },
    inset = { 0.055, 0.055, 0.055, 1 },
    border = { 0, 0, 0, 1 },
    separator = { 0.22, 0.22, 0.22, 1 },
    button = { 0.14, 0.14, 0.14, 1 },
    hover = { 0.19, 0.19, 0.19, 1 },
    selected = { 0.16, 0.16, 0.16, 1 },
    accent = { 0.09, 0.52, 0.82 },
    text = { 0.95, 0.95, 0.95 },
    muted = { 0.80, 0.80, 0.80 },
    dim = { 0.70, 0.70, 0.70 },
    gain = { 0.51, 0.85, 0.51 },
    loss = { 0.96, 0.48, 0.48 },
    unitColor = "|cffb8b8b8",
    accentColor = "|cff1785d1",
    backdrop = {
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    },
}
