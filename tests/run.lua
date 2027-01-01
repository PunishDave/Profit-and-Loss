-- Run from the repository root: lua5.1 tests/run.lua
local ns = {}
assert(loadfile("ProfitAndLoss/Ledger.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Theme.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Display.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Announce.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/History.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Settings.lua"))("ProfitAndLoss", ns)
assert(loadfile("ProfitAndLoss/Minimap.lua"))("ProfitAndLoss", ns)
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
equal(resumed.income, 12503, "restore keeps earned income")
equal(L.Net(resumed), 4003, "restore rebases wallet without inventing a transaction")
equal(resumed.lastMoney, 54503, "restore uses the loaded wallet as baseline")
equal(saved.income, 12503, "snapshot is independent")
L.Record(resumed, 0)
equal(L.Net(resumed), -50500, "genuine spending down to zero still counts")
equal(L.Restore({ income = "broken" }, 100).income, 0, "invalid saved session")
equal(L.Restore(nil, 100).lastMoney, 100, "missing saved session")
equal(L.Restore({ income = 0/0, spent = 0, lastMoney = 0 }, 100).lastMoney, 100, "NaN saved session")
local function plain(value) return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
equal(plain(D.Money(0, true)), "0c")
equal(plain(D.Money(12345, true)), "+1g 23s 45c")
equal(plain(D.Money(-99, true)), "-99c")
equal(plain(D.Money(10000000000)), "1000000g 0s 0c")
equal(plain(D.CompactMoney(12340000, true)), "~+1.2kg", "compact amounts are marked approximate")
equal(plain(D.CompactMoney(-12340000, true)), "~-1.2kg", "compact loss retains sign")
equal(plain(D.CompactMoney(99, true)), "+99c", "small amounts keep exact copper")
local layoutWidth, layoutHeight, layoutScale = D.Layout(false, 200, 1920, 1080, 1, 1)
equal(layoutWidth, 280, "readable base width")
equal(layoutHeight, 206, "session layout reserves space for larger text")
equal(layoutScale, 1, "default scale")
layoutWidth, layoutHeight, layoutScale = D.Layout(true, 390, 3000, 1687.5, 0.64, 1)
equal(layoutWidth, 390, "long totals widen the layout")
equal(math.floor(layoutScale * 0.64 * 100 + 0.5), 100, "global UI scale cannot make default text tiny")
layoutWidth, layoutHeight, layoutScale = D.Layout(true, 1000, 320, 480, 1, 2)
equal(layoutWidth * layoutScale <= 304.001, true, "layout fits a narrow screen")
equal(layoutHeight * layoutScale <= 464.001, true, "layout fits a short screen")
layoutWidth, layoutHeight, layoutScale = D.Layout(true, 1000, 0, 0, 0, 1)
equal(layoutScale > 0 and layoutScale < math.huge, true, "display transitions cannot produce an invalid scale")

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

-- CSV retains exact copper precision, correction provenance, and all seven days.
history, days = H.Roll({}, serverDate)
history["2026-12-26"] = { income = 12345, spent = 20000, openingNet = 40000 }
history["2026-12-25"] = { income = 0, spent = 1 }
local csv, filename = H.Export(history, days)
equal(filename, "ProfitAndLoss-2026-12-20-to-2026-12-26.csv", "export filename covers the seven dates")
equal(csv:find("2026%-12%-26,1%.2345,2%.0000,4%.0000,3%.2345\r\n") ~= nil, true, "export preserves repaired net and precision")
equal(csv:find("2026%-12%-25,0%.0000,0%.0001,0%.0000,%-0%.0001\r\n") ~= nil, true, "export preserves a one-copper loss")
equal(csv:find("TOTAL,1%.2345,2%.0001,4%.0000,3%.2344\r\n") ~= nil, true, "export includes correct grand total")
local _, exportLines = csv:gsub("\r\n", "")
equal(exportLines, 9, "CSV has header, seven dates, and total")
equal(history["2026-12-26"].income, 12345, "export does not modify stored income")
equal(history["2026-12-26"].spent, 20000, "export does not modify stored spending")
local roundX, roundY = ns.MinimapButton.Offset(45, 140, 140, false)
local squareX, squareY = ns.MinimapButton.Offset(45, 140, 140, true)
equal(math.abs(roundX * roundX + roundY * roundY - 79 * 79) < 0.001, true, "minimap button follows a round edge")
equal(math.abs(squareX - 79) < 0.001 and math.abs(squareY - 79) < 0.001, true, "minimap button follows square corners")

-- Exercise the actual addon event handlers and user actions with a small UI double.
local widgets, money, popup = {}, 50000
local walletReads = 0
local canReadWallet = true
local groupType = "solo"
local instanceGroup, chatLocked, chatFailure = false, false, false
local sentMessages, localMessages = {}, {}
LE_PARTY_CATEGORY_INSTANCE = 2
IsInGroup = function(category)
    if category == LE_PARTY_CATEGORY_INSTANCE then return instanceGroup end
    return groupType ~= "solo"
end
IsInRaid = function() return groupType == "raid" end
C_ChatInfo = {
    InChatMessagingLockdown = function() return chatLocked end,
    SendChatMessage = function(message, channel)
        if chatFailure then error("simulated chat restriction") end
        sentMessages[#sentMessages + 1] = { text = message, channel = channel }
    end,
}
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
    "SetHighlightFontObject", "SetWidth", "SetJustifyH", "SetWordWrap", "SetFrameLevel", "RegisterForClicks",
    "SetTexture", "SetTexCoord", "SetMultiLine", "SetAutoFocus", "SetMaxLetters", "SetCursorPosition",
    "SetHighlightTexture", "SetAllPoints", "AddMaskTexture", "SetDesaturated", "SetVertexColor" }) do
    Widget[method] = function() end
end
function Widget:SetPoint(...) self.point = { ... } end
function Widget:SetFrameStrata(value) self.strata = value end
function Widget:GetFrameStrata() return self.strata or "MEDIUM" end
function Widget:SetFrameLevel(value) self.frameLevel = value end
function Widget:SetToplevel(value) self.topLevel = value end
function Widget:Raise()
    local level = self:GetFrameLevel()
    for _, other in ipairs(widgets) do
        if other:GetFrameStrata() == self:GetFrameStrata() then level = math.max(level, other:GetFrameLevel()) end
    end
    self:SetFrameLevel(level + 1)
end
function Widget:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
function Widget:ClearAllPoints() self.point = nil end
function Widget:SetText(value) self.text = value end
function Widget:SetBackdropColor(...) self.backdropColor = { ... } end
function Widget:SetBackdropBorderColor(...) self.backdropBorderColor = { ... } end
function Widget:SetTextColor(...) self.textColor = { ... } end
function Widget:SetColorTexture(...) self.colorTexture = { ... } end
function Widget:SetVertexColor(...) self.vertexColor = { ... } end
function Widget:StartMoving() self.moving = true end
function Widget:StopMovingOrSizing() self.moving = false end
function Widget:GetText() return self.text or "" end
function Widget:GetNumLines()
    local _, lines = self:GetText():gsub("\n", "")
    return lines + 1
end
function Widget:SetFocus() self.focused = true end
function Widget:ClearFocus() self.focused = false end
function Widget:HighlightText() self.highlighted = true end
function Widget:SetWidth(value) self.width = value end
function Widget:SetHeight(value) self.height = value end
function Widget:SetScrollChild(child) self.scrollChild = child end
function Widget:SetVerticalScroll(value) self.verticalScroll = value end
function Widget:GetFrameLevel() return self.frameLevel or 1 end
function Widget:GetCenter() return 1800, 980 end
function Widget:HookScript(name, fn)
    local previous = self.scripts[name]
    self.scripts[name] = function(...)
        if previous then previous(...) end
        fn(...)
    end
end
function Widget:SetFont(path, size) self.fontPath, self.fontSize = path, size end
function Widget:SetFontString(label) self.fontString = label end
function Widget:SetSize(width, height) self.width, self.height = width, height end
function Widget:SetScale(scale) self.scale = scale end
function Widget:GetScale() return self.scale or 1 end
function Widget:GetWidth() return self.width or 0 end
function Widget:GetHeight() return self.height or 0 end
function Widget:GetEffectiveScale() return self.scale or 1 end
function Widget:GetStringWidth() return #plain(self.text or "") * self.fontSize * 0.5 end
function Widget:CreateFontString() return widget() end
function Widget:CreateTexture() return widget() end
function Widget:CreateMaskTexture() return widget() end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:RegisterEvent(name) self[name] = true end
function Widget:UnregisterEvent(name) self[name] = nil end
function Widget:Show()
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide()
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:IsShown() return self.shown end
function Widget:SetShown(value) if value then self:Show() else self:Hide() end end
CreateFrame = function(_, name) return widget(name) end
GetMoney = function()
    assert(canReadWallet, "wallet must not be read while leaving or logging out")
    walletReads = walletReads + 1
    return money
end
strtrim = function(value) return value:match("^%s*(.-)%s*$") end
STANDARD_TEXT_FONT, CANCEL = "font.ttf", "Cancel"
StaticPopupDialogs, SlashCmdList, UIParent = {}, {}, widget()
UISpecialFrames = {}
Minimap = widget("Minimap")
Minimap:SetSize(140, 140)
local minimapShape, cursorX, cursorY = "ROUND", 1900, 980
GetMinimapShape = function() return minimapShape end
GetCursorPosition = function() return cursorX, cursorY end
UIParent:SetSize(1920, 1080)
UIParent:SetScale(1)
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) localMessages[#localMessages + 1] = message end }
StaticPopup_Show = function(key) popup = key end
local tooltipTitleColor, tooltipBodyColor, tooltipRows
GameTooltip = { SetOwner = function() end,
    SetText = function(_, title, r, g, b) tooltipTitleColor = { r, g, b }; tooltipRows = {} end,
    AddLine = function(_, line, r, g, b)
        tooltipBodyColor = { r, g, b }
        tooltipRows[#tooltipRows + 1] = { line }
    end,
    AddDoubleLine = function(_, left, right) tooltipRows[#tooltipRows + 1] = { left, right } end,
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
equal(ProfitAndLossDB.theme, "dark", "existing characters keep the dark theme by default")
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
equal(plain(ProfitAndLossWindow.net.text), "+30s 0c", "fresh login restores previous session")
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
-- Rebase across UI reload without counting an unobserved wallet difference.
fire(handler, "PLAYER_LOGOUT")
money = 39000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(ProfitAndLossDB.history["2026-12-27"].income, 0, "reload wallet change is not income")
fire(handler, "PLAYER_MONEY")
equal(ProfitAndLossDB.history["2026-12-27"].income, 0, "post-reload event does not invent earnings")
money = 40000
fire(handler, "PLAYER_MONEY")
equal(ProfitAndLossDB.history["2026-12-27"].income, 1000, "live earnings after reload count")
-- Hidden and idle: retention still expires, including across an offline gap.
SlashCmdList.PROFITANDLOSS("hide")
serverDate = { year = 2027, month = 1, monthDay = 10, hour = 12, minute = 0 }
tickers[#tickers]()
equal(count(ProfitAndLossDB.history), 7, "hidden window retains exactly seven dates")
equal(ProfitAndLossDB.history["2026-12-27"], nil, "hidden calendar check expires old data")
equal(H.Total(ProfitAndLossDB.history), 0, "expired totals are removed")

-- Regression: a +4g session must survive shutdown with a zero/unavailable
-- wallet, even if the shutdown sends extra PLAYER_MONEY events.
ProfitAndLossDB = {}
serverDate = { year = 2026, month = 12, monthDay = 26, hour = 12, minute = 0 }
money = 1680000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
money = 1720000
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 40000, "saved state is current before logout")
equal(ProfitAndLossDB.session.lastMoney, 1720000, "saved baseline is current")
local beforeLeavingReads = walletReads
fire(handler, "PLAYER_LEAVING_WORLD")
money, canReadWallet = 0, false
fire(handler, "PLAYER_MONEY")
fire(handler, "PLAYER_LOGOUT")
equal(walletReads, beforeLeavingReads, "no shutdown wallet sampling")
equal(L.Net(ProfitAndLossDB.session), 40000, "shutdown keeps +4g session")
equal(H.Total(ProfitAndLossDB.history), 40000, "shutdown does not spend entire wallet")
canReadWallet, money = true, 1720000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(plain(ProfitAndLossWindow.net.text), "+4g 0s 0c", "relogin restores reported +4g")
equal(H.Total(ProfitAndLossDB.history), 40000, "relogin history stays +4g with 172g in bags")
-- A disconnect can skip PLAYER_LOGOUT. Session is already in SavedVariables.
money = 1730000
fire(handler, "PLAYER_MONEY")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 50000, "restore latest state without logout event")
equal(H.Total(ProfitAndLossDB.history), 50000, "disconnect does not duplicate daily earnings")
-- PLAYER_LOGOUT may also arrive without PLAYER_LEAVING_WORLD.
beforeLeavingReads, canReadWallet = walletReads, false
fire(handler, "PLAYER_LOGOUT")
equal(walletReads, beforeLeavingReads, "direct logout does not read character data")
equal(L.Net(ProfitAndLossDB.session), 50000, "direct logout preserves totals")
canReadWallet = true
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
-- Zone loading zeroes are ignored, while actual zone travel costs are reconciled.
fire(handler, "PLAYER_LEAVING_WORLD")
money, canReadWallet = 0, false
fire(handler, "PLAYER_MONEY")
canReadWallet, money = true, 1729000
fire(handler, "PLAYER_ENTERING_WORLD", false, false)
equal(L.Net(ProfitAndLossDB.session), 49000, "zoning preserves session and counts real cost")
equal(H.Total(ProfitAndLossDB.history), 49000, "zoning does not invent wallet-sized spending")
money = nil
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 49000, "invalid live wallet is ignored")
money = 0
fire(handler, "PLAYER_MONEY")
equal(ProfitAndLossDB.session.lastMoney, 0, "a real zero wallet in the world is valid")
equal(ProfitAndLossDB.session.spent, 1730000, "real spending to zero is fully counted")

-- Manual controls cannot rewrite history, including the former repair command.
ProfitAndLossDB = {
    session = { income = 80000, spent = 1720000, lastMoney = 0 },
    history = {
        ["2026-12-26"] = { income = 80000, spent = 1720000 },
        ["2026-12-25"] = { income = 100000, spent = 0 },
    },
}
money = 1720000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), -1640000, "existing bad data is not silently guessed away")
local originalToday = ProfitAndLossDB.history["2026-12-26"]
popup = nil
SlashCmdList.PROFITANDLOSS("recover 4")
equal(popup, nil, "former repair command cannot open a history editor")
equal(StaticPopupDialogs.PROFITANDLOSS_RECOVER, nil, "history repair dialog removed")
equal(ProfitAndLossDB.history["2026-12-26"], originalToday, "former repair command cannot replace today's entry")
equal(L.Net(originalToday), -1640000, "manual commands do not adjust historic totals")

-- Existing corrections from 0.2.1 remain valid across upgrade and login.
ProfitAndLossDB = {
    session = { income = 0, spent = 0, lastMoney = 1720000, openingNet = 40000 },
    history = {
        ["2026-12-26"] = { income = 0, spent = 0, openingNet = 40000 },
        ["2026-12-25"] = { income = 100000, spent = 0 },
    },
}
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 40000, "upgrade retains an already corrected session")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 40000, "upgrade retains already corrected history")
SlashCmdList.PROFITANDLOSS("history")
equal(plain(ProfitAndLossWindow.historyTotal.text), "+14g 0s 0c", "footer includes restored net")
ProfitAndLossWindow.historyRows[1].scripts.OnEnter(ProfitAndLossWindow.historyRows[1])
money = 1725000
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 45000, "earnings continue from restored session")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 45000, "earnings continue from restored today")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 45000, "restored net persists across login")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 45000, "restored daily net persists across login")

-- Check every stored field, not just net, through reset and normal controls.
local historyBefore, totalBefore = {}, H.Total(ProfitAndLossDB.history)
for key, entry in pairs(ProfitAndLossDB.history) do
    historyBefore[key] = { income = entry.income, spent = entry.spent, openingNet = entry.openingNet }
end
local readsBeforeReset = walletReads
local resetButton
for i = #widgets, 1, -1 do
    if widgets[i].text == "Reset" and widgets[i].scripts.OnClick then resetButton = widgets[i]; break end
end
assert(resetButton, "session reset button exists")
resetButton.scripts.OnClick()
equal(popup, "PROFITANDLOSS_RESET", "reset button opens session-only confirmation")
equal(L.Net(ProfitAndLossDB.session), 45000, "reset button waits for acceptance")
StaticPopupDialogs[popup].OnAccept()
equal(L.Net(ProfitAndLossDB.session), 0, "reset clears the restored session net")
equal(ProfitAndLossDB.session.income, 0, "reset clears session income")
equal(ProfitAndLossDB.session.spent, 0, "reset clears session spending")
equal(ProfitAndLossDB.session.lastMoney, money, "reset keeps observed wallet baseline")
equal(walletReads, readsBeforeReset, "reset does not sample gold or record a history movement")
for _, command in ipairs({ "session", "history", "hide", "show", "lock", "unlock", "center", "scale 1.25", "scale 1", "recover 0", "clearhistory" }) do
    SlashCmdList.PROFITANDLOSS(command)
end
for key, before in pairs(historyBefore) do
    local after = ProfitAndLossDB.history[key]
    equal(after.income, before.income, key .. " income unchanged by controls")
    equal(after.spent, before.spent, key .. " spending unchanged by controls")
    equal(after.openingNet, before.openingNet, key .. " restored net unchanged by controls")
end
equal(H.Total(ProfitAndLossDB.history), totalBefore, "reset and controls preserve seven-day net")
-- Gold earned after reset contributes once to the new session and the same day.
money = 1735000
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 10000, "new session counts only post-reset earnings")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 55000, "today accumulates earnings across resets")
equal(H.Total(ProfitAndLossDB.history), totalBefore + 10000, "weekly total counts post-reset earnings once")
-- Reset also cannot consume an as-yet undelivered money notification.
money = 1740000
SlashCmdList.PROFITANDLOSS("reset")
StaticPopupDialogs[popup].OnAccept()
equal(H.Total(ProfitAndLossDB.history), totalBefore + 10000, "reset does not poll a pending gold change into history")
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 60000, "pending real money event remains accounted for")
equal(L.Net(ProfitAndLossDB.session), 5000, "pending event counts from last observed baseline")

-- Readability and viewport changes must not touch accounting or use tiny fonts.
local historyBeforeScale = H.Total(ProfitAndLossDB.history)
local sessionBeforeScale = L.Net(ProfitAndLossDB.session)
SlashCmdList.PROFITANDLOSS("scale 0.5")
equal(ProfitAndLossDB.scale, 0.5, "lower size preference is saved")
equal(ProfitAndLossWindow.scale, 0.5, "lower size preference affects the whole window")
SlashCmdList.PROFITANDLOSS("scale nan")
SlashCmdList.PROFITANDLOSS("scale -1")
equal(ProfitAndLossDB.scale, 0.5, "invalid scale cannot damage the layout")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(ProfitAndLossWindow.scale, 0.5, "lower size preference survives reload")
SlashCmdList.PROFITANDLOSS("scale 1")
UIParent:SetSize(3000, 1687.5)
UIParent:SetScale(0.64)
fire(handler, "UI_SCALE_CHANGED")
equal(math.floor(ProfitAndLossWindow.scale * 0.64 * 100 + 0.5), 100, "UI scale changes retain readable effective size")
equal(ProfitAndLossWindow.net.fontSize, 24, "net font never shrinks to fit")
equal(ProfitAndLossWindow.income.fontSize, 14, "income stays readable")
SlashCmdList.PROFITANDLOSS("history")
equal(ProfitAndLossWindow.historyRows[1].net.fontSize, 14, "daily totals stay readable")
equal(ProfitAndLossWindow.historyTotal.fontSize, 16, "weekly total stays readable")
UIParent:SetSize(320, 480)
UIParent:SetScale(1)
SlashCmdList.PROFITANDLOSS("scale 2")
fire(handler, "DISPLAY_SIZE_CHANGED")
equal(ProfitAndLossWindow.width * ProfitAndLossWindow.scale <= 304.001, true, "actual window stays within narrow viewport")
equal(ProfitAndLossWindow.height * ProfitAndLossWindow.scale <= 464.001, true, "actual window stays within short viewport")
equal(H.Total(ProfitAndLossDB.history), historyBeforeScale, "responsive changes preserve history")
equal(L.Net(ProfitAndLossDB.session), sessionBeforeScale, "responsive changes preserve session")
-- The actual amount label abbreviates only when necessary, without reducing
-- its font, and returns to full precision when more screen space is available.
money = 1000000000000000000
fire(handler, "PLAYER_MONEY")
SlashCmdList.PROFITANDLOSS("session")
equal(ProfitAndLossWindow.net.text:sub(1, 1), "~", "narrow viewport uses explicit approximate amount")
equal(ProfitAndLossWindow.net.fontSize, 24, "large narrow-screen totals do not become tiny")
UIParent:SetSize(1920, 1080)
SlashCmdList.PROFITANDLOSS("scale 1")
fire(handler, "DISPLAY_SIZE_CHANGED")
equal(ProfitAndLossWindow.width > 280, true, "actual panel widens for long totals")
equal(ProfitAndLossWindow.net.text:sub(1, 1) ~= "~", true, "full precision returns with available space")

-- Minimap/settings/export controls are independent of tracker size and history.
equal(ProfitAndLossMinimapButton:IsShown(), true, "minimap launcher is visible by default")
equal(ProfitAndLossMinimapButton.scripts.OnUpdate, nil, "no minimap per-frame work while idle")
ProfitAndLossMinimapButton.scripts.OnClick(ProfitAndLossMinimapButton)
equal(ProfitAndLossSettingsWindow:IsShown(), true, "minimap click opens settings")
equal(ProfitAndLossSettingsWindow.scaleField:GetText(), "1", "settings show the current scale")
equal(ProfitAndLossSettingsWindow:GetScale(), ProfitAndLossWindow:GetScale(), "settings use the tracker's chosen scale")
ProfitAndLossSettingsWindow.scaleField:SetText("0.5")
ProfitAndLossSettingsWindow.scaleField.scripts.OnEnterPressed()
equal(ProfitAndLossDB.scale, 0.5, "settings apply scale")
equal(ProfitAndLossSettingsWindow:GetScale(), 0.5, "settings resize immediately with the tracker")
ProfitAndLossSettingsWindow.scaleField:SetText("0")
ProfitAndLossSettingsWindow.scaleField.scripts.OnEnterPressed()
equal(ProfitAndLossDB.scale, 0.5, "settings reject invalid scale")
SlashCmdList.PROFITANDLOSS("scale 0.75")
equal(ProfitAndLossSettingsWindow.scaleField:GetText(), "0.75", "slash and settings values stay in sync")
local preservedHistory, preservedSession = H.Total(ProfitAndLossDB.history), L.Net(ProfitAndLossDB.session)
local settings = ProfitAndLossSettingsWindow
settings.toggles.visible.scripts.OnClick(settings.toggles.visible)
equal(ProfitAndLossWindow:IsShown(), false, "settings can hide the tracker")
settings.toggles.locked.scripts.OnClick(settings.toggles.locked)
equal(ProfitAndLossDB.locked, true, "settings persist tracker lock")
settings.toggles.minimapVisible.scripts.OnClick(settings.toggles.minimapVisible)
equal(ProfitAndLossMinimapButton:IsShown(), false, "settings can hide minimap launcher")
-- Settings may have been raised by interaction before Export is opened.
local strataOrder = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
    FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function isAbove(front, back)
    local frontStrata, backStrata = strataOrder[front:GetFrameStrata()], strataOrder[back:GetFrameStrata()]
    return frontStrata > backStrata or (frontStrata == backStrata and front:GetFrameLevel() > back:GetFrameLevel())
end
settings:SetFrameLevel(100)
settings.exportButton.scripts.OnClick()
equal(ProfitAndLossExportWindow:IsShown(), true, "export button opens CSV dialog")
equal(isAbove(ProfitAndLossExportWindow, settings), true, "export controls appear above raised settings")
equal(ProfitAndLossExportWindow.edit.focused, true, "CSV field receives keyboard focus")
equal(ProfitAndLossExportWindow:GetScale(), ProfitAndLossWindow:GetScale(), "export uses the same chosen scale")
equal(ProfitAndLossExportWindow.edit.highlighted, true, "CSV is selected for copying")
equal(ProfitAndLossExportWindow.csv:match("^date,income_gold,spent_gold,restored_net_gold,net_gold") ~= nil, true, "UI exports real CSV")
local actualCSV = ProfitAndLossExportWindow.csv
ProfitAndLossExportWindow.edit:SetText("changed")
ProfitAndLossExportWindow.edit.scripts.OnTextChanged(ProfitAndLossExportWindow.edit, true)
equal(ProfitAndLossExportWindow.edit:GetText(), actualCSV, "copy field cannot edit history data")
settings:SetFrameLevel(ProfitAndLossExportWindow:GetFrameLevel() + 100)
local exportLevel = ProfitAndLossExportWindow:GetFrameLevel()
ProfitAndLossExportWindow.edit:ClearFocus()
SlashCmdList.PROFITANDLOSS("export")
equal(isAbove(ProfitAndLossExportWindow, settings), true, "reopening export stays above settings after more interaction")
equal(ProfitAndLossExportWindow:GetFrameLevel() > exportLevel, true, "existing export is brought forward on every open")
equal(ProfitAndLossExportWindow.edit.focused, true, "reopening export restores copy focus")
ProfitAndLossExportWindow.edit.scripts.OnEscapePressed()
equal(ProfitAndLossExportWindow:IsShown(), false, "Escape closes the export window")
equal(ProfitAndLossExportWindow.edit.focused, false, "closing export releases keyboard focus")
equal(settings:IsShown(), true, "settings remain available after closing export")
SlashCmdList.PROFITANDLOSS("export")
equal(isAbove(ProfitAndLossExportWindow, settings), true, "closed export reopens above settings")
equal(H.Total(ProfitAndLossDB.history), preservedHistory, "settings and export preserve history")
equal(L.Net(ProfitAndLossDB.session), preservedSession, "settings and export preserve session")
-- Clicking and dragging must remain separate; the orbit is saved across reload.
settings.toggles.minimapVisible.scripts.OnClick(settings.toggles.minimapVisible)
ProfitAndLossSettingsWindow:Hide()
ProfitAndLossMinimapButton.scripts.OnMouseDown(ProfitAndLossMinimapButton)
ProfitAndLossMinimapButton.scripts.OnDragStart(ProfitAndLossMinimapButton)
ProfitAndLossMinimapButton.scripts.OnUpdate()
equal(ProfitAndLossDB.minimapAngle, 0, "minimap drag stores angle")
ProfitAndLossMinimapButton.scripts.OnDragStop(ProfitAndLossMinimapButton)
equal(ProfitAndLossMinimapButton.scripts.OnUpdate, nil, "minimap drag stops per-frame work")
ProfitAndLossMinimapButton.scripts.OnClick(ProfitAndLossMinimapButton)
equal(ProfitAndLossSettingsWindow:IsShown(), false, "drag release does not accidentally open settings")
minimapShape = "SQUARE"
Minimap.scripts.OnSizeChanged(Minimap)
equal(ProfitAndLossMinimapButton.point[4], 79, "square minimap position refreshes")
ns.Controls.SetMinimapVisible(false)
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(ProfitAndLossDB.minimapAngle, 0, "minimap position survives login")
equal(ProfitAndLossMinimapButton:IsShown(), false, "minimap visibility survives login")
equal(ProfitAndLossDB.scale, 0.75, "settings scale survives login")
equal(ProfitAndLossWindow:IsShown(), false, "settings tracker visibility survives login")
equal(ProfitAndLossDB.locked, true, "settings lock survives login")
SlashCmdList.PROFITANDLOSS("settings")
equal(ProfitAndLossSettingsWindow:IsShown(), true, "settings remain reachable with hidden launcher")
ns.Controls.SetMinimapVisible(true)
SlashCmdList.PROFITANDLOSS("export")
equal(ProfitAndLossExportWindow:IsShown(), true, "direct export command works")

-- Upgrade an undated session from yesterday, preserving every historical total.
ProfitAndLossDB = {
    session = { income = 40000, spent = 0, lastMoney = 1720000 },
    history = {
        ["2026-12-27"] = { income = 40000, spent = 0 },
        ["2026-12-26"] = { income = 50000, spent = 10000 },
    },
}
serverDate = { year = 2026, month = 12, monthDay = 28, hour = 12, minute = 0 }
money = 1720000
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
equal(ProfitAndLossDB.session.day, "2026-12-27", "legacy session dated before history rolls forward")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 0, "new-day login resets yesterday's session")
equal(ProfitAndLossDB.session.income, 0, "new day clears session income")
equal(ProfitAndLossDB.session.spent, 0, "new day clears session spending")
equal(ProfitAndLossDB.session.lastMoney, 1720000, "new day uses loaded wallet without a transaction")
equal(ProfitAndLossDB.session.day, "2026-12-28", "new session saves the realm date")
equal(L.Net(ProfitAndLossDB.history["2026-12-27"]), 40000, "yesterday's net survives automatic reset")
equal(L.Net(ProfitAndLossDB.history["2026-12-26"]), 40000, "older day's net survives automatic reset")
equal(L.Net(ProfitAndLossDB.history["2026-12-28"]), 0, "today's history starts at zero")
equal(H.Total(ProfitAndLossDB.history), 80000, "automatic reset preserves weekly net")
money = 1721000
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 1000, "new-day earnings start from zero")
equal(L.Net(ProfitAndLossDB.history["2026-12-28"]), 1000, "new-day earnings enter today's history once")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 1000, "same-day login preserves the session")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(L.Net(ProfitAndLossDB.session), 1000, "same-day reload preserves the session")

-- Staying online through midnight does not itself end a session. The next
-- login/reload starts fresh without clearing activity already recorded today.
serverDate = { year = 2026, month = 12, monthDay = 29, hour = 0, minute = 0 }
tickers[#tickers]()
equal(L.Net(ProfitAndLossDB.session), 1000, "midnight history rollover alone does not reset the active session")
money = 1722000
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), 2000, "online session continues until the next login")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(L.Net(ProfitAndLossDB.session), 0, "first reload on a new date starts fresh")
equal(L.Net(ProfitAndLossDB.history["2026-12-29"]), 1000, "already recorded current-day history is preserved")
equal(L.Net(ProfitAndLossDB.history["2026-12-28"]), 1000, "prior day is not rewritten on login")

-- Manual reset reads the current date even before the minute check fires.
serverDate = { year = 2026, month = 12, monthDay = 30, hour = 0, minute = 0 }
local totalBeforeDailyReset = H.Total(ProfitAndLossDB.history)
SlashCmdList.PROFITANDLOSS("reset")
StaticPopupDialogs[popup].OnAccept()
equal(ProfitAndLossDB.session.day, "2026-12-30", "manual reset stamps the current realm date")
equal(H.Total(ProfitAndLossDB.history), totalBeforeDailyReset, "manual daily reset preserves history")
money = 1722500
fire(handler, "PLAYER_MONEY")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 500, "manually reset session survives same-day login")

-- Zoning must not be mistaken for a login, but a real reconnect using the
-- existing Lua state still honors the new-day rule.
serverDate = { year = 2026, month = 12, monthDay = 31, hour = 1, minute = 0 }
fire(handler, "PLAYER_LEAVING_WORLD")
money = 1722400
fire(handler, "PLAYER_ENTERING_WORLD", false, false)
equal(L.Net(ProfitAndLossDB.session), 400, "new-date zoning keeps session and records actual spending")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 0, "reconnect in retained Lua state resets on the new date")
equal(ProfitAndLossDB.history["2026-12-31"].spent, 100, "reconnect leaves today's spending intact")
money = 1722600
fire(handler, "PLAYER_MONEY")
fire(handler, "PLAYER_LOGOUT")
serverDate = { year = 2027, month = 1, monthDay = 1, hour = 1, minute = 0 }
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(L.Net(ProfitAndLossDB.session), 0, "new-year login starts at zero")
equal(ProfitAndLossDB.session.day, "2027-01-01", "session date handles year boundaries")
equal(L.Net(ProfitAndLossDB.history["2026-12-31"]), 100, "new-year reset preserves the prior day's result")

-- Group visibility follows membership without changing the manual preference.
equal(handler.GROUP_ROSTER_UPDATE, true, "group changes use an event rather than a polling loop")
equal(ns.Controls.GetOptions().hideInParty, false, "party hiding is off for existing saves")
equal(ns.Controls.GetOptions().hideInRaid, false, "raid hiding is off for existing saves")
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "parties stay visible with defaults")
groupType = "raid"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "raids stay visible with defaults")
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")

SlashCmdList.PROFITANDLOSS("settings")
if not ProfitAndLossSettingsWindow:IsShown() then SlashCmdList.PROFITANDLOSS("settings") end
settings = ProfitAndLossSettingsWindow
settings.toggles.hideInParty.scripts.OnClick(settings.toggles.hideInParty)
equal(ProfitAndLossDB.hideInParty, true, "party setting is saved immediately")
equal(ProfitAndLossWindow:IsShown(), true, "party option does not hide while solo")
local groupHistory, groupSession = H.Total(ProfitAndLossDB.history), L.Net(ProfitAndLossDB.session)
local groupWalletReads = walletReads
local manualVisibility = ProfitAndLossDB.hidden
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "party join automatically hides the tracker")
equal(ProfitAndLossDB.hidden, manualVisibility, "automatic hiding preserves manual visibility")
equal(settings.toggles.visible.value, true, "show tracker keeps the user's preference while auto-hidden")
equal(settings:IsShown(), true, "settings remain usable when the tracker is auto-hidden")
equal(ProfitAndLossMinimapButton:IsShown(), true, "minimap stays available while grouped")
equal(walletReads, groupWalletReads, "roster changes do not sample the wallet")
equal(H.Total(ProfitAndLossDB.history), groupHistory, "joining a party does not change history")
equal(L.Net(ProfitAndLossDB.session), groupSession, "joining a party does not reset the session")
SlashCmdList.PROFITANDLOSS("show")
equal(ProfitAndLossWindow:IsShown(), false, "show command respects the party hiding rule")
SlashCmdList.PROFITANDLOSS("history")
equal(ProfitAndLossWindow:IsShown(), false, "history command respects the party hiding rule")
SlashCmdList.PROFITANDLOSS("center")
equal(ProfitAndLossWindow:IsShown(), false, "centering respects the party hiding rule")

money = money + 12345
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), groupSession + 12345, "income continues while auto-hidden")
equal(H.Total(ProfitAndLossDB.history), groupHistory + 12345, "hidden income enters daily history")
money = money - 2345
fire(handler, "PLAYER_MONEY")
equal(L.Net(ProfitAndLossDB.session), groupSession + 10000, "spending continues while auto-hidden")
equal(H.Total(ProfitAndLossDB.history), groupHistory + 10000, "hidden spending enters daily history")
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "leaving a party restores the tracker")
equal(ProfitAndLossWindow.activeTab, "history", "leaving a group preserves the selected tab")

groupType = "raid"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "party option does not hide a raid")
settings.toggles.hideInRaid.scripts.OnClick(settings.toggles.hideInRaid)
equal(ProfitAndLossDB.hideInRaid, true, "raid setting is saved immediately")
equal(ProfitAndLossWindow:IsShown(), false, "enabling raid hiding takes effect inside a raid")
settings.toggles.hideInRaid.scripts.OnClick(settings.toggles.hideInRaid)
equal(ProfitAndLossWindow:IsShown(), true, "disabling raid hiding restores the tracker immediately")
ns.Controls.SetHideInParty(false)
ns.Controls.SetHideInRaid(true)
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "raid option does not hide a party")
groupType = "raid"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "party to raid conversion applies the raid rule")
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "raid to party conversion applies the party rule")
ns.Controls.SetHideInParty(true)
equal(ProfitAndLossWindow:IsShown(), false, "enabling party hiding takes effect inside a party")
ns.Controls.SetHideInParty(false)
equal(ProfitAndLossWindow:IsShown(), true, "disabling party hiding restores the tracker immediately")
ns.Controls.SetHideInParty(true)
groupType = "raid"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "both options cover raids")
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "both options cover parties")

SlashCmdList.PROFITANDLOSS("hide")
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "leaving a group does not undo a manual hide")
SlashCmdList.PROFITANDLOSS("show")
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
SlashCmdList.PROFITANDLOSS("")
equal(ProfitAndLossDB.hidden, true, "toggle changes the manual preference while auto-hidden")
SlashCmdList.PROFITANDLOSS("")
equal(ProfitAndLossDB.hidden, false, "second toggle restores the manual preference while auto-hidden")
equal(ProfitAndLossWindow:IsShown(), false, "manual toggle does not bypass automatic hiding")
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), true, "tracker restores the toggled preference on leaving")

local beforeGroupReload = H.Total(ProfitAndLossDB.history)
local beforeGroupReloadSession = L.Net(ProfitAndLossDB.session)
for _, kind in ipairs({ "party", "raid" }) do
    groupType = kind
    fire(handler, "GROUP_ROSTER_UPDATE")
    fire(handler, "PLAYER_LOGOUT")
    handler = loadAddon()
    fire(handler, "GROUP_ROSTER_UPDATE") -- Can arrive before SavedVariables/UI initialization.
    fire(handler, "ADDON_LOADED", "ProfitAndLoss")
    fire(handler, "GROUP_ROSTER_UPDATE")
    fire(handler, "PLAYER_ENTERING_WORLD", kind == "party", kind == "raid")
    equal(ProfitAndLossWindow:IsShown(), false, kind .. " setting applies on login/reload")
    equal(ProfitAndLossDB.hidden, false, kind .. " auto-hidden logout does not persist a manual hide")
    equal(ns.Controls.GetOptions().hideInParty, true, "party option survives login/reload")
    equal(ns.Controls.GetOptions().hideInRaid, true, "raid option survives login/reload")
end
groupType = "solo"
fire(handler, "PLAYER_LEAVING_WORLD")
fire(handler, "PLAYER_ENTERING_WORLD", false, false)
equal(ProfitAndLossWindow:IsShown(), true, "entering the world rechecks membership even without a roster event")
equal(H.Total(ProfitAndLossDB.history), beforeGroupReload, "group settings and reloads preserve daily history")
equal(L.Net(ProfitAndLossDB.session), beforeGroupReloadSession, "group settings and reloads preserve the session")
equal(ProfitAndLossWindow.scripts.OnUpdate, nil, "tracker has no per-frame group polling")

-- Theme changes repaint existing windows and retain accounting and preferences.
local function sameColor(actual, expected, context)
    assert(actual, context .. ": color was never set")
    equal(actual[1] == expected[1] and actual[2] == expected[2] and actual[3] == expected[3],
        true, context)
end
local themeHistory = ns.Controls.ExportHistory()
local themeSession = L.Snapshot(ProfitAndLossDB.session)
local themeScale, themePosition = ProfitAndLossDB.scale, ProfitAndLossDB.position
local themeLocked, themeVisible = ProfitAndLossDB.locked, ProfitAndLossDB.hidden
local themeWidgets = #widgets
local T = ns.Theme
settings = ProfitAndLossSettingsWindow
settings.themeButtons.light.scripts.OnClick()
equal(ProfitAndLossDB.theme, "light", "light theme selection is saved immediately")
equal(settings.themeButtons.light.selected, true, "light choice is marked selected")
equal(settings.themeButtons.dark.selected, false, "theme choices are mutually exclusive")
equal(#widgets, themeWidgets, "switching themes does not rebuild the UI")
sameColor(ProfitAndLossWindow.backdropColor, T.background, "tracker uses the light background")
sameColor(settings.backdropColor, T.background, "existing settings window repaints immediately")
sameColor(ProfitAndLossExportWindow.backdropColor, T.background, "existing export window repaints immediately")
sameColor(settings.scaleField.textColor, T.text, "scale text follows the theme")
sameColor(settings.exportButton.label.textColor, T.muted, "button captions follow the theme")
sameColor(ProfitAndLossExportWindow.edit.textColor, T.text, "CSV text stays readable in light mode")
sameColor(ProfitAndLossWindow.net.textColor, T.gain, "positive session net uses light profit color")
sameColor(ProfitAndLossWindow.income.textColor, T.gain, "income uses light profit color")
sameColor(ProfitAndLossWindow.spent.textColor, T.loss, "spending uses light loss color")
equal(ProfitAndLossWindow.net:GetText():find(T.unitColor, 1, true) ~= nil, true,
    "money units reformat for the new palette")
settings.themeButtons.light.scripts.OnEnter(settings.themeButtons.light)
settings.themeButtons.light.scripts.OnLeave(settings.themeButtons.light)
sameColor(settings.themeButtons.light.backdropColor, T.selected, "selected theme survives hover and leave")
sameColor(settings.themeButtons.light.backdropBorderColor, T.accent, "selected theme keeps its accent border")
settings.exportButton.scripts.OnEnter(settings.exportButton)
settings.exportButton.scripts.OnLeave(settings.exportButton)
sameColor(settings.exportButton.backdropColor, T.button, "button leave uses the current palette")
SlashCmdList.PROFITANDLOSS("history")
sameColor(ProfitAndLossWindow.tabs.history.backdropColor, T.selected, "selected tab follows the theme")
sameColor(ProfitAndLossWindow.tabs.history.label.textColor, T.text, "selected tab caption follows the theme")
sameColor(ProfitAndLossWindow.historyRows[1].label.textColor, T.muted, "daily date labels follow the theme")
sameColor(ProfitAndLossWindow.historyRows[1].net.textColor, T.gain, "daily profit follows the theme")
ProfitAndLossWindow.historyRows[1].scripts.OnEnter(ProfitAndLossWindow.historyRows[1])
sameColor(tooltipBodyColor, T.tooltipText, "shared game tooltips retain readable text in light mode")
ProfitAndLossMinimapButton.scripts.OnEnter(ProfitAndLossMinimapButton)
sameColor(tooltipTitleColor, T.tooltipAccent, "minimap tooltip remains readable with the game tooltip skin")
ProfitAndLossMinimapButton.scripts.OnLeave(ProfitAndLossMinimapButton)

-- Both palettes keep normal-sized text legible on panel and inset backgrounds.
local function luminance(color)
    local function linear(value)
        return value <= 0.04045 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * linear(color[1]) + 0.7152 * linear(color[2]) + 0.0722 * linear(color[3])
end
for _, name in ipairs({ "dark", "light" }) do
    ns.Controls.SetTheme(name)
    for _, role in ipairs({ "text", "muted", "dim", "gain", "loss" }) do
        for _, backdrop in ipairs({ "background", "inset" }) do
            local textLight, backdropLight = luminance(T[role]), luminance(T[backdrop])
            local contrast = (math.max(textLight, backdropLight) + 0.05)
                / (math.min(textLight, backdropLight) + 0.05)
            equal(contrast >= 4.5, true, name .. " " .. role .. " text contrast on " .. backdrop)
        end
    end
end
equal(ns.Controls.ExportHistory(), themeHistory, "theme changes preserve every exported history field")
for key, value in pairs(themeSession) do
    equal(ProfitAndLossDB.session[key], value, "theme changes preserve session " .. key)
end
equal(ProfitAndLossDB.scale, themeScale, "theme changes preserve scale")
equal(ProfitAndLossDB.position, themePosition, "theme changes preserve position")
equal(ProfitAndLossDB.locked, themeLocked, "theme changes preserve lock preference")
equal(ProfitAndLossDB.hidden, themeVisible, "theme changes preserve visibility preference")
equal(ns.Controls.SetTheme("sepia"), false, "unknown theme is rejected")
equal(ProfitAndLossDB.theme, "light", "invalid selection does not change the saved theme")

groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
ns.Controls.SetTheme("dark")
equal(ProfitAndLossWindow:IsShown(), false, "theme selection respects group hiding")
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")
SlashCmdList.PROFITANDLOSS("hide")
ns.Controls.SetTheme("light")
equal(ProfitAndLossWindow:IsShown(), false, "theme selection respects manual hiding")
SlashCmdList.PROFITANDLOSS("show")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(ProfitAndLossDB.theme, "light", "theme choice survives login")
equal(T.name, "light", "saved theme is applied before tracker construction")
sameColor(ProfitAndLossWindow.backdropColor, T.background, "newly created tracker uses saved light theme")
settings.themeButtons.dark.scripts.OnClick()
equal(T.name, "dark", "dark selection restores the original palette")
sameColor(ProfitAndLossWindow.backdropColor, T.background, "tracker repaints when returning to dark")
sameColor(ProfitAndLossExportWindow.edit.textColor, T.text, "export text returns to dark mode colors")
sameColor(ProfitAndLossWindow.tabs.session.backdropColor, T.selected, "theme change preserves active tab styling")
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", false, true)
equal(ProfitAndLossDB.theme, "dark", "dark theme choice survives reload")
ProfitAndLossDB.theme = "invalid-old-value"
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(ProfitAndLossDB.theme, "dark", "invalid saved theme safely falls back to dark")

-- Compact presentation is a preference, never an accounting operation.
equal(ns.Controls.GetOptions().compact, false, "normal view remains the default")
equal(ProfitAndLossSettingsWindow.fontButtons, nil, "font selector is removed")
equal(ProfitAndLossSettingsWindow.fontSizeValue, nil, "text size selector is removed")
local presentationCSV = ns.Controls.ExportHistory()
local presentationSession = L.Snapshot(ProfitAndLossDB.session)
local presentationScale = ProfitAndLossDB.scale
local presentationWidgets = #widgets
settings = ProfitAndLossSettingsWindow
settings.toggles.compact.scripts.OnClick(settings.toggles.compact)
equal(ProfitAndLossDB.compact, true, "compact preference is saved immediately")
equal(ProfitAndLossWindow.compactView:IsShown(), true, "compact net is visible")
equal(ProfitAndLossWindow.sessionView:IsShown(), false, "compact mode hides session detail controls")
equal(ProfitAndLossWindow.header:IsShown(), false, "compact mode has no extra title bar")
equal(ProfitAndLossWindow.tabs.session:IsShown(), false, "compact mode has no tab bar")
equal(ProfitAndLossWindow:GetWidth() < ns.Theme.width, true, "compact view is narrower for an ordinary balance")
equal(ProfitAndLossWindow:GetHeight(), ns.Theme.compactHeight, "compact view uses one line of height")
equal(plain(ProfitAndLossWindow.compactNet:GetText()), plain(D.Money(L.Net(ProfitAndLossDB.session), true)),
    "compact view shows the actual session net")
ProfitAndLossWindow.compactView.scripts.OnEnter(ProfitAndLossWindow.compactView)
equal(tooltipRows[1][1]:match("^In: ") ~= nil, true, "compact hover exposes session income")
equal(tooltipRows[2][1]:match("^Out: ") ~= nil, true, "compact hover exposes session spending")
ProfitAndLossWindow.compactView.scripts.OnLeave(ProfitAndLossWindow.compactView)
ProfitAndLossWindow.compactView.scripts.OnClick(ProfitAndLossWindow.compactView, "LeftButton")
equal(ProfitAndLossWindow.activeTab, "history", "clicking compact view opens history")
equal(ProfitAndLossWindow.historyView:IsShown(), true, "history remains available at full size")
equal(ProfitAndLossWindow.compactView:IsShown(), false, "compact view does not obscure history")
equal(ProfitAndLossDB.compact, true, "opening history keeps the compact preference")
ProfitAndLossWindow.tabs.session.scripts.OnClick()
equal(ProfitAndLossWindow.compactView:IsShown(), true, "Session tab returns to compact mode")
settings:Hide()
ProfitAndLossWindow.compactView.scripts.OnClick(ProfitAndLossWindow.compactView, "RightButton")
equal(settings:IsShown(), true, "right-clicking compact view opens settings")
ns.Controls.SetLocked(false)
local compact = ProfitAndLossWindow.compactView
compact.scripts.OnMouseDown(compact)
compact.scripts.OnDragStart(compact)
equal(ProfitAndLossWindow.moving, true, "unlocked compact view can be dragged")
compact.scripts.OnDragStop(compact)
equal(ProfitAndLossWindow.moving, false, "compact drag stops cleanly")
compact.scripts.OnClick(compact, "LeftButton")
equal(ProfitAndLossWindow.activeTab, "session", "dragging compact view does not accidentally open history")
ns.Controls.SetLocked(true)
compact.scripts.OnMouseDown(compact)
compact.scripts.OnDragStart(compact)
equal(ProfitAndLossWindow.moving, false, "compact dragging respects the position lock")
compact.scripts.OnDragStop(compact)

ns.Controls.SetTheme("light")
sameColor(ProfitAndLossWindow.compactNet.textColor, ns.Theme.gain, "compact profit follows the selected theme")
settings.toggles.compact.scripts.OnClick(settings.toggles.compact)
equal(ProfitAndLossWindow.sessionView:IsShown(), true, "disabling compact mode restores session details")
equal(ProfitAndLossWindow.header:IsShown(), true, "disabling compact mode restores the header")
settings.toggles.compact.scripts.OnClick(settings.toggles.compact)
equal(#widgets, presentationWidgets, "presentation choices reuse existing widgets")
equal(ns.Controls.ExportHistory(), presentationCSV, "presentation choices preserve every history field")
for key, value in pairs(presentationSession) do
    equal(ProfitAndLossDB.session[key], value, "presentation choices preserve session " .. key)
end

-- The summary remains useful while the tracker is hidden, with no wallet polling.
local readsBeforeSummary = walletReads
local expectedSummary = ns.Controls.GetSummary()
ProfitAndLossMinimapButton.scripts.OnEnter(ProfitAndLossMinimapButton)
equal(walletReads, readsBeforeSummary, "hovering over the minimap never samples the wallet")
equal(#tooltipRows, 3, "minimap tooltip has three concise totals")
equal(tooltipRows[1][2]:find(ns.Theme.tooltipUnitColor, 1, true) ~= nil, true,
    "minimap currency units stay readable on the game's tooltip in light mode")
for i, row in ipairs({ { "Session", expectedSummary.session }, { "Today", expectedSummary.today },
                       { "7-day net", expectedSummary.week } }) do
    equal(tooltipRows[i][1], row[1], "minimap summary label " .. i)
    equal(plain(tooltipRows[i][2]), plain(D.Money(row[2], true)), "minimap summary value " .. i)
end
local sessionBeforeTooltipIncome = L.Net(ProfitAndLossDB.session)
money = money + 1000
fire(handler, "PLAYER_MONEY")
equal(plain(tooltipRows[1][2]), plain(D.Money(sessionBeforeTooltipIncome + 1000, true)),
    "minimap summary updates live while hovered")
groupType = "party"
fire(handler, "GROUP_ROSTER_UPDATE")
equal(ProfitAndLossWindow:IsShown(), false, "group rule also hides the compact tracker")
ProfitAndLossMinimapButton.scripts.OnEnter(ProfitAndLossMinimapButton)
equal(#tooltipRows, 3, "summary remains available while group hiding is active")
equal(ProfitAndLossWindow:IsShown(), false, "reading summary does not show the hidden tracker")
ProfitAndLossMinimapButton.scripts.OnLeave(ProfitAndLossMinimapButton)
groupType = "solo"
fire(handler, "GROUP_ROSTER_UPDATE")
ProfitAndLossMinimapButton.scripts.OnMouseDown(ProfitAndLossMinimapButton)
ProfitAndLossMinimapButton.scripts.OnClick(ProfitAndLossMinimapButton, "RightButton")
equal(ProfitAndLossWindow.activeTab, "history", "minimap right-click opens history")
SlashCmdList.PROFITANDLOSS("session")

-- Compact scaling still keeps all settings and export controls in the viewport.
UIParent:SetSize(320, 480)
ns.Controls.SetScale(2)
equal(ProfitAndLossWindow:GetWidth() * ProfitAndLossWindow:GetScale() <= 304.001, true,
    "compact layout fits a narrow viewport")
equal(settings:GetWidth() * settings:GetScale() <= 304.001, true, "settings controls fit the viewport width")
equal(settings:GetHeight() * settings:GetScale() <= 464.001, true, "settings controls fit the viewport height")
equal(settings:GetWidth() >= 340, true, "settings keep enough room for their controls")
equal(ProfitAndLossExportWindow:GetWidth() * ProfitAndLossExportWindow:GetScale() <= 304.001, true,
    "export still fits in the viewport")
equal(ProfitAndLossExportWindow.edit:GetHeight() >= ProfitAndLossExportWindow.edit:GetNumLines() * 13,
    true, "CSV scroll content accommodates all text")
UIParent:SetSize(1920, 1080)
ns.Controls.SetScale(presentationScale)
fire(handler, "PLAYER_LOGOUT")
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(ProfitAndLossDB.compact, true, "compact preference survives login")
equal(ProfitAndLossWindow.compactView:IsShown(), true, "saved compact view is applied on login")
equal(ProfitAndLossWindow.compactNet.fontPath, ns.Theme.font, "compact view uses the normal game font")
equal(ProfitAndLossWindow.compactNet.fontSize, 20, "compact view keeps its readable text size")
local midnightTotal = H.Total(ProfitAndLossDB.history)
local expiringNet = L.Net(ProfitAndLossDB.history[H.Key(C_DateAndTime.AdjustTimeByDays(serverDate, -6))])
serverDate = { year = 2027, month = 1, monthDay = 2, hour = 0, minute = 0 }
ProfitAndLossMinimapButton.scripts.OnEnter(ProfitAndLossMinimapButton)
equal(plain(tooltipRows[2][2]), "0c", "summary rolls today's total at midnight before the next ticker")
equal(H.Total(ProfitAndLossDB.history), midnightTotal - expiringNet, "summary rollover preserves retained daily totals")
equal(count(ProfitAndLossDB.history), 7, "summary rollover retains exactly seven days")
equal(L.Net(ProfitAndLossDB.session), sessionBeforeTooltipIncome + 1000,
    "summary rollover does not reset an active session")
ProfitAndLossMinimapButton.scripts.OnLeave(ProfitAndLossMinimapButton)
ProfitAndLossDB.font, ProfitAndLossDB.fontSize = "broken", 100
handler = loadAddon()
fire(handler, "ADDON_LOADED", "ProfitAndLoss")
fire(handler, "PLAYER_ENTERING_WORLD", true, false)
equal(ProfitAndLossDB.font, nil, "retired font setting is removed from saved data")
equal(ProfitAndLossDB.fontSize, nil, "retired text size setting is removed from saved data")

do
    local A = ns.Announce
    for _, example in ipairs({ { 0, "0" }, { 1, "0.0001" }, { 100, "0.01" }, { 10000, "1" },
                                { 12345, "1.2345" }, { 12340, "1.234" }, { -45000, "-4.5" } }) do
        equal(A.Gold(example[1]), example[2], "announcement gold formatting " .. example[1])
    end
    local defaults = A.Restore(nil)
    equal(A.Format(defaults, 40000), "I've earned 4 gold today.", "default announcement includes session net")
    equal(A.Format(defaults, -45000), "I've lost 4.5 gold today.", "default loss uses natural wording and an unsigned amount")
    equal(A.Format(defaults, 0), "I've broken even today.", "zero balance uses natural wording")
    equal(A.Format(defaults, -1), "I've lost 0.0001 gold today.", "small losses retain copper precision")
    equal(A.Format(defaults, 1), "I've earned 0.0001 gold today.", "small gains retain copper precision")
    equal(A.Format(A.Restore({ text = A.defaults.profit }), -10000), "I've lost 1 gold today.",
        "previously saved default automatically gets natural loss wording")
    equal(A.Format({ loss = "100% down: {gold}" }, -12500), "100% down: 1.25", "custom debt text uses an unsigned loss")
    equal(A.Format({ profit = "{gold} / {gold}" }, 12345), "1.2345 / 1.2345", "repeated balance tokens are expanded")
    equal(A.Format({ zero = "No change: {gold} gold." }, 0), "No change: 0 gold.", "break-even message optionally accepts the token")
    equal(A.Format({ profit = "Missing the token" }, 100), nil, "profit message must include the balance token")
    equal(A.Format({ loss = "Missing the token" }, -100), nil, "debt message must include the balance token")
    equal(A.Format({ profit = "bad\n{gold}" }, 100), nil, "multiline announcement is rejected")
    equal(A.Format({ profit = string.rep("x", 201) .. "{gold}" }, 100), nil, "oversized template is rejected")
    equal(A.Format({ profit = string.rep("{gold}", 25) }, 1000000000000000000), nil,
        "expanded messages exceeding the chat limit are rejected")
    equal(A.Format(defaults, 0/0), nil, "invalid balance cannot be announced")
    local restored = A.Restore({ text = "Net: {gold}", solo = false, raid = false, party = "broken" })
    equal(restored.profit, "Net: {gold}", "legacy custom text migrates to the profit message")
    equal(restored.loss, A.defaults.loss, "legacy settings get a separate default debt message")
    equal(restored.zero, A.defaults.zero, "legacy settings get a separate default break-even message")
    equal(restored.text, nil, "legacy shared message is retired")
    equal(restored.solo, false, "saved solo opt-out is retained")
    equal(restored.raid, false, "saved raid opt-out is retained")
    equal(restored.party, true, "invalid party preference restores the default")
    equal(A.Restore({ text = "invalid" }).profit, A.defaults.profit, "invalid saved message restores the default")
    restored = A.Restore({ profit = "Up {gold}", text = "Old {gold}", loss = "Down {gold}", zero = "Even." })
    equal(restored.profit, "Up {gold}", "separate profit text takes priority over legacy text")
    equal(restored.loss, "Down {gold}", "custom debt text restores independently")
    equal(restored.zero, "Even.", "custom break-even text needs no amount token")
    equal(A.Restore({ loss = "bad", zero = "" }).loss, A.defaults.loss, "invalid debt text restores its own default")
    equal(A.Restore({ loss = "bad", zero = "" }).zero, A.defaults.zero, "invalid break-even text restores its own default")
    local options = A.Restore(nil)
    equal(A.Channel(false, false, false, options), "SAY", "solo uses nearby Say chat")
    equal(A.Channel(false, true, false, options), "PARTY", "party uses party chat")
    equal(A.Channel(true, true, false, options), "RAID", "raid takes precedence over party membership")
    equal(A.Channel(false, true, true, options), "INSTANCE_CHAT", "matchmade party uses instance chat")
    equal(A.Channel(true, true, true, options), "INSTANCE_CHAT", "matchmade raid uses instance chat")
    options.raid = false
    equal(A.Channel(true, true, false, options), nil, "disabled raid does not fall back to party")
    equal(A.Channel(true, true, true, options), nil, "disabled raid also blocks matchmade raid announcements")
end

do
    -- Only the explicit buttons send chat; they use the current group at click time.
    equal(#sentMessages, 0, "no lifecycle event, setting, or money event announces automatically")
    settings = ProfitAndLossSettingsWindow
    equal(settings.announceField:GetText(), ns.Announce.defaults.profit, "settings show the default profit announcement")
    equal(settings.announceButton, nil, "settings have no duplicate announce button")
    equal(settings.toggles.announceSolo.value, true, "solo context is enabled by default")
    equal(settings.toggles.announceParty.value, true, "party context is enabled by default")
    equal(settings.toggles.announceRaid.value, true, "raid context is enabled by default")
    money = money + 50000
    fire(handler, "PLAYER_MONEY")
    SlashCmdList.PROFITANDLOSS("reset")
    StaticPopupDialogs[popup].OnAccept()
    money = money + 40000
    fire(handler, "PLAYER_MONEY")
    equal(L.Net(ProfitAndLossDB.session), 40000, "announcement fixture has a four-gold session")
    equal(ns.Controls.GetSummary().today, 90000, "daily profit differs from current session profit")
    local csvBefore = ns.Controls.ExportHistory()
    local sessionBefore = L.Snapshot(ProfitAndLossDB.session)
    local function press(control)
        local reads = walletReads
        control.scripts.OnClick()
        equal(walletReads, reads, "announcement uses recorded totals without sampling the wallet")
    end
    local function announce()
        press(ProfitAndLossDB.compact and ProfitAndLossWindow.compactAnnounce or ProfitAndLossWindow.announceButton)
    end
    groupType, instanceGroup = "solo", false
    fire(handler, "GROUP_ROSTER_UPDATE")
    ns.Controls.SetCompact(false)
    press(ProfitAndLossWindow.announceButton)
    equal(#sentMessages, 1, "session button sends exactly one announcement")
    equal(sentMessages[1].text, "I've earned 4 gold today.", "announces session net rather than daily net or bag balance")
    equal(sentMessages[1].channel, "SAY", "session button uses Say while solo")
    for _, context in ipairs({ { "party", "PARTY" }, { "raid", "RAID" } }) do
        groupType = context[1]
        fire(handler, "GROUP_ROSTER_UPDATE")
        local before = #sentMessages
        announce()
        equal(#sentMessages, before + 1, context[1] .. " button sends exactly once")
        equal(sentMessages[#sentMessages].channel, context[2], "channel follows current " .. context[1] .. " membership")
    end
    groupType = "solo"
    fire(handler, "GROUP_ROSTER_UPDATE")
    ns.Controls.SetCompact(true)
    local before = #sentMessages
    press(ProfitAndLossWindow.compactAnnounce)
    equal(#sentMessages, before + 1, "compact announce button sends once")
    equal(ProfitAndLossWindow.activeTab, "session", "compact announce does not switch to history")
    settings.announceField:SetText("Session result: {gold} gold (100%).")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    settings.toggles.announceRaid.scripts.OnClick(settings.toggles.announceRaid)
    equal(settings.announceField:GetText(), "Session result: {gold} gold (100%).",
        "changing a channel preference preserves an unfinished message edit")
    before = #sentMessages
    press(settings.announceApply)
    equal(#sentMessages, before, "applying a message never announces")
    announce()
    equal(sentMessages[#sentMessages].text, "Session result: 4 gold (100%).", "tracker announce uses the applied profit text")
    equal(ProfitAndLossDB.announce.profit, "Session result: {gold} gold (100%).", "custom profit template is saved per character")
    settings.announceField:SetText("Invalid message")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    before = #sentMessages
    press(settings.announceApply)
    equal(#sentMessages, before, "invalid draft never announces")
    equal(settings.announceField.focused, true, "invalid draft stays focused for correction")
    settings.announceField.scripts.OnEscapePressed(settings.announceField)
    equal(settings.announceField:GetText(), ProfitAndLossDB.announce.profit, "Escape restores the saved message")

    press(settings.messageButtons.loss)
    equal(settings.announceField:GetText(), ns.Announce.defaults.loss, "Debt tab exposes its own editable message")
    settings.announceField:SetText("I'm down {gold} gold today.")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    press(settings.messageButtons.zero)
    equal(settings.announceField:GetText(), ns.Announce.defaults.zero, "Break-even tab exposes its own editable message")
    settings.announceField:SetText("Nothing gained or lost today.")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    press(settings.messageButtons.loss)
    equal(settings.announceField:GetText(), "I'm down {gold} gold today.", "switching message tabs preserves unsaved debt text")
    press(settings.announceApply)
    equal(ProfitAndLossDB.announce.loss, "I'm down {gold} gold today.", "Apply saves the selected debt message")
    equal(ProfitAndLossDB.announce.zero, ns.Announce.defaults.zero, "Apply leaves another tab's draft unsaved")
    press(settings.messageButtons.zero)
    equal(settings.announceField:GetText(), "Nothing gained or lost today.", "applying debt preserves the break-even draft")
    settings.announceField.scripts.OnEnterPressed(settings.announceField)
    equal(ProfitAndLossDB.announce.zero, "Nothing gained or lost today.", "Enter saves break-even text without a token")
    press(settings.messageButtons.profit)
    equal(settings.announceField:GetText(), ProfitAndLossDB.announce.profit, "editing debt and break-even preserves profit text")
    equal(#sentMessages, before, "message tabs and edits never send chat")
    press(settings.messageButtons.loss)
    settings.announceField:SetText("Missing the amount")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    press(settings.announceApply)
    equal(ProfitAndLossDB.announce.loss, "I'm down {gold} gold today.", "invalid debt draft keeps the saved debt message")
    equal(settings.announceField.focused, true, "invalid debt draft stays focused for correction")
    settings.announceField.scripts.OnEscapePressed(settings.announceField)
    equal(settings.announceField:GetText(), ProfitAndLossDB.announce.loss, "Escape discards only the selected debt draft")
    settings.announceField:SetText("Unapplied debt: {gold}")
    settings.announceField.scripts.OnTextChanged(settings.announceField, true)
    ns.Controls.SetTheme("dark")
    equal(settings.announceField:GetText(), "Unapplied debt: {gold}", "theme refresh preserves a debt draft")
    settings:Hide()
    settings:Show()
    equal(settings.announceField:GetText(), ProfitAndLossDB.announce.loss, "closing settings discards unapplied debt edits")
    equal(#sentMessages, before, "invalid edits and closing settings never announce")

    for _, entry in ipairs({ { "solo", "announceSolo" }, { "party", "announceParty" }, { "raid", "announceRaid" } }) do
        groupType = entry[1]
        fire(handler, "GROUP_ROSTER_UPDATE")
        ns.Controls.SetAnnounceEnabled(entry[1], true)
        settings.toggles[entry[2]].scripts.OnClick(settings.toggles[entry[2]])
        before = #sentMessages
        announce()
        equal(#sentMessages, before, "disabled " .. entry[1] .. " context sends to no channel")
        equal(localMessages[#localMessages]:find("disabled", 1, true) ~= nil, true, "disabled context explains why nothing was sent")
        ns.Controls.SetAnnounceEnabled(entry[1], true)
    end
    for _, context in ipairs({ "party", "raid" }) do
        groupType, instanceGroup = context, true
        fire(handler, "GROUP_ROSTER_UPDATE")
        announce()
        equal(sentMessages[#sentMessages].channel, "INSTANCE_CHAT", context .. " finder uses the correct instance channel")
        ns.Controls.SetAnnounceEnabled(context, false)
        before = #sentMessages
        announce()
        equal(#sentMessages, before, "instance chat respects the " .. context .. " opt-out")
        ns.Controls.SetAnnounceEnabled(context, true)
    end
    groupType, instanceGroup, chatLocked = "solo", false, true
    before = #sentMessages
    announce()
    equal(#sentMessages, before, "chat lockdown blocks an announcement")
    chatLocked = false
    fire(handler, "GROUP_ROSTER_UPDATE")
    tickers[#tickers]()
    equal(#sentMessages, before, "blocked messages are not queued for later sending")
    chatFailure = true
    equal(ns.Controls.Announce(), false, "chat API errors are handled without breaking the addon")
    equal(#sentMessages, before, "failed sends are not retried")
    chatFailure = false
    equal(ns.Controls.SetAnnounceEnabled("guild", true), false, "unsupported channels cannot be configured")
    equal(ns.Controls.SetAnnounceText("unknown", "Text {gold}"), false, "unsupported message kinds cannot be configured")
    equal(ns.Controls.ExportHistory(), csvBefore, "announcements and channel preferences preserve every history field")
    for key, value in pairs(sessionBefore) do
        equal(ProfitAndLossDB.session[key], value, "announcements preserve session " .. key)
    end
    ns.Controls.SetAnnounceEnabled("raid", false)
    fire(handler, "PLAYER_LOGOUT")
    handler = loadAddon()
    fire(handler, "ADDON_LOADED", "ProfitAndLoss")
    fire(handler, "PLAYER_ENTERING_WORLD", true, false)
    equal(ns.Controls.GetOptions().announceProfit, "Session result: {gold} gold (100%).", "custom profit message survives login")
    equal(ns.Controls.GetOptions().announceLoss, "I'm down {gold} gold today.", "custom debt message survives login")
    equal(ns.Controls.GetOptions().announceZero, "Nothing gained or lost today.", "custom break-even message survives login")
    equal(ns.Controls.GetOptions().announceRaid, false, "raid opt-out survives login")
    equal(ns.Controls.GetOptions().announceParty, true, "party preference survives login")
    equal(ns.Controls.GetOptions().announceSolo, true, "solo preference survives login")
    equal(#sentMessages, before, "login never announces automatically")

    money = money - 85000
    fire(handler, "PLAYER_MONEY")
    equal(L.Net(ProfitAndLossDB.session), -45000, "loss fixture has a negative session balance")
    equal(ns.Controls.GetSummary().today, 5000, "loss fixture retains a positive daily balance")
    local lossHistory = ns.Controls.ExportHistory()
    press(ProfitAndLossWindow.announceButton)
    equal(#sentMessages, before + 1, "loss button sends exactly once")
    equal(sentMessages[#sentMessages].text, "I'm down 4.5 gold today.", "button selects the saved debt message for a session loss")
    equal(ns.Controls.ExportHistory(), lossHistory, "announcing a loss preserves history")
    equal(L.Net(ProfitAndLossDB.session), -45000, "announcing a loss preserves the session balance")
    SlashCmdList.PROFITANDLOSS("reset")
    StaticPopupDialogs[popup].OnAccept()
    press(ProfitAndLossWindow.compactAnnounce)
    equal(#sentMessages, before + 2, "break-even button sends exactly once")
    equal(sentMessages[#sentMessages].text, "Nothing gained or lost today.", "reset session selects the saved break-even message")
    equal(ns.Controls.ExportHistory(), lossHistory, "reset and break-even announcement preserve history")
    before = #sentMessages
    fire(handler, "PLAYER_LEAVING_WORLD")
    equal(ns.Controls.Announce(), false, "announcements stop while character data is unloading")
    equal(#sentMessages, before, "leaving the world never sends a message")
end
print(string.format("Passed %d checks (ledger, formatting, and addon lifecycle).", checks))
