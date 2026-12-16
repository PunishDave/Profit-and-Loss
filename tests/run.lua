-- Run from the repository root: lua5.1 tests/run.lua
local ns = {}
assert(loadfile("ProfitAndLoss/Ledger.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Display.lua"))("ProfitAndLoss", ns)
local L, D = ns.Ledger, ns.Display
local checks = 0
local function equal(actual, expected, context)
    checks = checks + 1
    assert(actual == expected, (context or "check") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local s = L.New(50000, 100)
L.Record(s, 62503) -- Loot / vendor sale.
L.Record(s, 54003) -- Repair / purchase.
L.Record(s, 54003) -- Duplicate money event.
equal(s.income, 12503, "income")
equal(s.spent, 8500, "spending")
equal(L.Net(s), 4003, "net matches wallet change")
equal(L.Rate(s, 3700), 4003, "hourly net")
equal(L.Rate(s, 100), 0, "no division by zero")
local saved = L.Snapshot(s, 700)
local resumed = L.Restore(saved, 54503, 5) -- GetTime can restart; exclude loading time.
equal(resumed.income, 13003, "reload reconciles wallet")
equal(L.Elapsed(resumed, 65), 660, "reload keeps active elapsed time")
equal(L.Net(resumed), 4503, "reload preserves net")
equal(saved.income, 12503, "snapshot is independent")
L.Record(resumed, 0)
equal(L.Net(resumed), -50000, "spending down to zero")
equal(L.Rate(resumed, 3605), -42857, "negative rate rounds towards zero")
equal(L.Restore({ income = "broken" }, 100, 5).income, 0, "invalid saved session")
equal(L.Restore(nil, 100, 5).lastMoney, 100, "missing saved session")
equal(L.Restore({ income = 0/0, spent = 0, lastMoney = 0, elapsed = 0 }, 100, 5).lastMoney, 100, "NaN saved session")
equal(D.Duration(0), "00:00")
equal(D.Duration(3599), "59:59")
equal(D.Duration(3600), "1h 00m")
equal(D.Duration(360000), "100h 00m")
local function plain(value) return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
equal(plain(D.Money(0, true)), "0c")
equal(plain(D.Money(12345, true)), "+1g 23s 45c")
equal(plain(D.Money(-99, true)), "-99c")
equal(plain(D.Money(10000000000)), "1000000g 0s 0c")

-- Exercise the actual addon event handlers and user actions with a small UI double.
local widgets, money, now, popup = {}, 50000, 100
local Widget = {}
Widget.__index = Widget
local function widget(name)
    local object = setmetatable({ scripts = {}, shown = true, name = name }, Widget)
    widgets[#widgets + 1] = object
    if name then _G[name] = object end
    return object
end
for _, method in ipairs({ "SetSize", "SetFrameStrata", "SetClampedToScreen", "SetMovable", "EnableMouse",
    "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetHeight", "RegisterForDrag",
    "StartMoving", "StopMovingOrSizing", "SetTextColor", "SetColorTexture", "SetNormalFontObject",
    "SetHighlightFontObject", "SetWidth", "SetJustifyH", "SetWordWrap" }) do
    Widget[method] = function() end
end
function Widget:SetPoint(...) self.point = { ... } end
function Widget:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
function Widget:ClearAllPoints() self.point = nil end
function Widget:SetText(value) self.text = value end
function Widget:SetFont(_, size) self.fontSize = size end
function Widget:GetStringWidth() return #plain(self.text or "") * self.fontSize * 0.5 end
function Widget:CreateFontString() return widget() end
function Widget:CreateTexture() return widget() end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:RegisterEvent(name) self[name] = true end
function Widget:UnregisterEvent(name) self[name] = nil end
function Widget:Show()
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown end
function Widget:SetShown(value) if value then self:Show() else self:Hide() end end
CreateFrame = function(_, name) return widget(name) end
GetMoney = function() return money end
GetTime = function() return now end
strtrim = function(value) return value:match("^%s*(.-)%s*$") end
STANDARD_TEXT_FONT, CANCEL = "font.ttf", "Cancel"
StaticPopupDialogs, SlashCmdList, UIParent = {}, {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
StaticPopup_Show = function(key) popup = key end
GameTooltip = { SetOwner = function() end, SetText = function() end, AddLine = function() end,
    Show = function() end, Hide = function() end }

local function loadAddon()
    assert(loadfile("ProfitAndLoss/Addon.lua"))("ProfitAndLoss", ns)
    -- First widget created on each load is the event frame.
    for i = #widgets, 1, -1 do
        if widgets[i].ADDON_LOADED then return widgets[i] end
    end
    error("missing event frame")
end
local function fire(frame, event, ...) frame.scripts.OnEvent(frame, event, ...) end
local handler = loadAddon()
fire(handler, "ADDON_LOADED", "SomeOtherAddon")
equal(ProfitAndLossDB, nil, "ignore unrelated addon load")
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(plain(ProfitAndLossWindow.net.text), "0c", "login baseline")
money, now = 70000, 700
fire(handler, "PLAYER_MONEY")
equal(plain(ProfitAndLossWindow.net.text), "+2g 0s 0c", "live profit")
fire(handler, "PLAYER_ENTERING_WORLD", false, false)
equal(plain(ProfitAndLossWindow.net.text), "+2g 0s 0c", "zone change keeps session")
SlashCmdList.PROFITANDLOSS("hide")
equal(ProfitAndLossWindow:IsShown(), false, "hide")
money = 55000
fire(handler, "PLAYER_MONEY")
SlashCmdList.PROFITANDLOSS("show")
equal(plain(ProfitAndLossWindow.net.text), "+50s 0c", "tracking while hidden")
fire(handler, "PLAYER_LOGOUT")
equal(ProfitAndLossDB.session.elapsed, 600, "snapshot on logout or reload")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
now = 900
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(plain(ProfitAndLossWindow.net.text), "+50s 0c", "actual reload handler restores")
equal(ProfitAndLossWindow.time.text, "10:00", "reload excludes load time")
SlashCmdList.PROFITANDLOSS("reset")
equal(popup, "PROFITANDLOSS_RESET", "reset opens confirmation")
equal(plain(ProfitAndLossWindow.net.text), "+50s 0c", "reset does not clear before acceptance")
StaticPopupDialogs[popup].OnAccept()
equal(plain(ProfitAndLossWindow.net.text), "0c", "accept reset")
equal(ProfitAndLossWindow.time.text, "00:00", "reset timer")
SlashCmdList.PROFITANDLOSS("lock")
equal(ProfitAndLossDB.locked, true)
SlashCmdList.PROFITANDLOSS("unlock")
equal(ProfitAndLossDB.locked, false)
SlashCmdList.PROFITANDLOSS("hide")
SlashCmdList.PROFITANDLOSS("center")
equal(ProfitAndLossWindow:IsShown(), true, "center recovers window")
money = 58000
fire(handler, "PLAYER_MONEY")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(plain(ProfitAndLossWindow.net.text), "0c", "fresh login discards previous session")
print(string.format("Passed %d checks (ledger, formatting, and addon lifecycle).", checks))
