-- Run from the repository root: lua5.1 tests/run.lua
local ns = {}
assert(loadfile("ProfitAndLoss/Ledger.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Display.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/History.lua"))("ProfitAndLoss", ns)
local L, D = ns.Ledger, ns.Display
local checks = 0
local function equal(actual, expected, context)
    checks = checks + 1
    assert(actual == expected, (context or "check") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local s = L.New(50000)
L.Record(s, 62503) -- Loot / vendor sale.
L.Record(s, 54003) -- Repair / purchase.
L.Record(s, 54003) -- Duplicate money event.
equal(s.income, 12503, "income")
equal(s.spent, 8500, "spending")
equal(L.Net(s), 4003, "net matches wallet change")
local saved = L.Snapshot(s)
local resumed = L.Restore(saved, 54503)
equal(resumed.income, 13003, "reload reconciles wallet")
equal(L.Net(resumed), 4503, "reload preserves net")
equal(saved.income, 12503, "snapshot is independent")
L.Record(resumed, 0)
equal(L.Net(resumed), -50000, "spending down to zero")
equal(L.Restore({ income = "broken" }, 100).income, 0, "invalid saved session")
equal(L.Restore(nil, 100).lastMoney, 100, "missing saved session")
equal(L.Restore({ income = 0/0, spent = 0, lastMoney = 0 }, 100).lastMoney, 100, "NaN saved session")
local function plain(value) return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
equal(plain(D.Money(0, true)), "0c")
equal(plain(D.Money(12345, true)), "+1g 23s 45c")
equal(plain(D.Money(-99, true)), "-99c")
equal(plain(D.Money(10000000000)), "1000000g 0s 0c")

-- The calendar double uses civil dates, independent of the test machine's date.
local serverDate = { year = 2026, month = 12, monthDay = 26, hour = 12, minute = 0 }
C_DateAndTime = {
    GetCurrentCalendarTime = function() return serverDate end,
    AdjustTimeByDays = function(day, offset)
        local adjusted = os.date("*t", os.time({ year = day.year, month = day.month,
            day = day.monthDay + offset, hour = 12 }))
        return { year = adjusted.year, month = adjusted.month, monthDay = adjusted.day,
            hour = day.hour, minute = day.minute }
    end,
}
local H = ns.History
local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end
local history, days = H.Roll(nil, serverDate)
equal(count(history), 7, "exactly seven dates")
equal(#days, 7, "seven visible rows")
equal(days[1].key, "2026-12-26", "newest date first")
equal(days[7].key, "2026-12-20", "six previous days")
equal(H.Total(history), 0, "zero-activity days")
H.Record(history, "2026-12-26", 20000)
H.Record(history, "2026-12-26", -35000)
H.Record(history, "2026-12-26", 0)
equal(history["2026-12-26"].income, 20000, "daily gross income")
equal(history["2026-12-26"].spent, 35000, "daily gross spending")
equal(H.Total(history), -15000, "seven-day debt")
H.Record(history, "2026-12-20", 99999)
history = H.Roll(history, { year = 2026, month = 12, monthDay = 27 })
equal(count(history), 7, "rolling window stays bounded")
equal(history["2026-12-20"], nil, "eighth date expires")
equal(H.Total(history), -15000, "expired date excluded from total")
history["2026-12-28"] = { income = 100000, spent = 0 }
history = H.Roll(history, { year = 2026, month = 12, monthDay = 27 })
equal(history["2026-12-28"], nil, "future dates removed")
history = H.Roll(history, { year = 2027, month = 1, monthDay = 15 })
equal(H.Total(history), 0, "long absence expires all old totals")
history, days = H.Roll({}, { year = 2027, month = 1, monthDay = 2 })
equal(days[7].key, "2026-12-27", "year boundary")
history, days = H.Roll({}, { year = 2028, month = 3, monthDay = 1 })
equal(days[2].key, "2028-02-29", "leap day")
history, days = H.Roll({}, { year = 2027, month = 3, monthDay = 1 })
equal(days[2].key, "2027-02-28", "ordinary February")
history, days = H.Roll({}, { year = 2026, month = 3, monthDay = 30 })
equal(days[7].key, "2026-03-24", "calendar dates across DST")
history = H.Roll({ ["2026-12-26"] = { income = -10, spent = math.huge },
    ["2026-12-25"] = "broken" }, serverDate)
equal(H.Total(history), 0, "invalid saved history repaired")

-- Exercise the actual addon event handlers and user actions with a small UI double.
local widgets, money, popup = {}, 50000
local tickers = {}
C_Timer = { NewTicker = function(interval, callback)
    equal(interval, 60, "one lightweight calendar check per minute")
    tickers[#tickers + 1] = callback
    return { Cancel = function() end }
end }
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
equal(count(ProfitAndLossDB.history), 7, "initialize history for existing settings")
money = 70000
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
equal(ProfitAndLossDB.history["2026-12-26"].income, 20000, "hidden daily income")
equal(ProfitAndLossDB.history["2026-12-26"].spent, 15000, "hidden daily spending")
fire(handler, "PLAYER_LOGOUT")
equal(ProfitAndLossDB.session.income, 20000, "snapshot on logout or reload")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(plain(ProfitAndLossWindow.net.text), "+50s 0c", "actual reload handler restores")
equal(H.Total(ProfitAndLossDB.history), 5000, "reload does not double count history")
SlashCmdList.PROFITANDLOSS("history")
equal(ProfitAndLossWindow.activeTab, "history", "history command selects tab")
equal(ProfitAndLossWindow.sessionView:IsShown(), false, "history hides session")
equal(ProfitAndLossWindow.historyView:IsShown(), true, "history panel visible")
equal(plain(ProfitAndLossWindow.historyRows[1].net.text), "+50s 0c", "daily net row")
equal(plain(ProfitAndLossWindow.historyTotal.text), "+50s 0c", "seven-day footer")
ProfitAndLossWindow.historyRows[1].scripts.OnEnter(ProfitAndLossWindow.historyRows[1])
ProfitAndLossWindow.tabs.session.scripts.OnClick()
equal(ProfitAndLossWindow.activeTab, "session", "click selects session tab")
SlashCmdList.PROFITANDLOSS("reset")
equal(popup, "PROFITANDLOSS_RESET", "reset opens confirmation")
equal(plain(ProfitAndLossWindow.net.text), "+50s 0c", "reset does not clear before acceptance")
StaticPopupDialogs[popup].OnAccept()
equal(plain(ProfitAndLossWindow.net.text), "0c", "accept reset")
equal(H.Total(ProfitAndLossDB.history), 5000, "session reset preserves history")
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
equal(H.Total(ProfitAndLossDB.history), 8000, "fresh login preserves daily history")
-- No money event at midnight: the calendar check still rolls all seven rows.
SlashCmdList.PROFITANDLOSS("history")
serverDate = { year = 2026, month = 12, monthDay = 27, hour = 0, minute = 0 }
tickers[#tickers]()
equal(ProfitAndLossWindow.historyRows[1].day.key, "2026-12-27", "idle midnight rolls today")
equal(plain(ProfitAndLossWindow.historyRows[1].net.text), "0c", "new day starts at zero")
equal(plain(ProfitAndLossWindow.historyRows[2].net.text), "+80s 0c", "prior day retains net")
money = 38000
fire(handler, "PLAYER_MONEY")
fire(handler, "PLAYER_MONEY")
equal(ProfitAndLossDB.history["2026-12-27"].spent, 20000, "midnight spending counted once")
equal(ProfitAndLossDB.history["2026-12-26"].spent, 15000, "prior date unchanged")
equal(plain(ProfitAndLossWindow.historyTotal.text), "-1g 20s 0c", "negative seven-day footer")
-- Reconcile money arriving during UI reload, once only.
fire(handler, "PLAYER_LOGOUT")
money = 39000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(ProfitAndLossDB.history["2026-12-27"].income, 1000, "reload reconciles daily wallet change")
fire(handler, "PLAYER_MONEY")
equal(ProfitAndLossDB.history["2026-12-27"].income, 1000, "post-reload event not double counted")
-- Hidden and idle: retention still expires, including across an offline gap.
SlashCmdList.PROFITANDLOSS("hide")
serverDate = { year = 2027, month = 1, monthDay = 10, hour = 12, minute = 0 }
tickers[#tickers]()
equal(count(ProfitAndLossDB.history), 7, "hidden window retains exactly seven dates")
equal(ProfitAndLossDB.history["2026-12-27"], nil, "hidden calendar check expires old data")
equal(H.Total(ProfitAndLossDB.history), 0, "expired totals are removed")
print(string.format("Passed %d checks (ledger, formatting, and addon lifecycle).", checks))
