local addonName, ns = ...
local Ledger, Display, History = ns.Ledger, ns.Display, ns.History
local Theme = ns.Theme
local db, session, window, historyDays, historyDay, dayTicker
local worldReady = false
local events = CreateFrame("Frame")
local green, red, neutral = Theme.gain, Theme.loss, Theme.text

local function say(message)
    DEFAULT_CHAT_FRAME:AddMessage(Theme.accentColor .. "Profit & Loss:|r " .. message)
end

local function colorFor(amount)
    return unpack(amount > 0 and green or (amount < 0 and red or neutral))
end

local function savePosition()
    local point, _, relativePoint, x, y = window:GetPoint()
    db.position = { point = point, relativePoint = relativePoint, x = x, y = y }
end

local function rollHistory()
    local today = C_DateAndTime.GetCurrentCalendarTime()
    local key = History.Key(today)
    if historyDay == key then return false end
    db.history, historyDays = History.Roll(db.history, today)
    historyDay = key
    return true
end

local function recordMoney()
    if not worldReady then return end
    local money = GetMoney()
    if not Ledger.ValidMoney(money) then return end
    rollHistory()
    local delta = Ledger.Record(session, money)
    History.Record(db.history, historyDay, delta)
    -- Keep SavedVariables current even if a disconnect skips PLAYER_LOGOUT.
    -- The game still controls when these variables are written to disk.
    db.session = Ledger.Snapshot(session)
end

local function fitMoney(label, amount, size, width, signed)
    label:SetText(Display.Money(amount, signed))
    label:SetFont(Theme.font, size, Theme.fontFlags)
    local measured = label:GetStringWidth()
    if measured > width then label:SetFont(Theme.font, math.max(8, size * width / measured), Theme.fontFlags) end
end

local function update()
    if not session or not window then return end
    rollHistory()
    local net = Ledger.Net(session)
    fitMoney(window.net, net, 20, 204, true)
    window.net:SetTextColor(colorFor(net))
    window.income:SetText(Display.Money(session.income))
    window.spent:SetText(Display.Money(session.spent))
    if window.activeTab == "history" then
        for i, day in ipairs(historyDays) do
            local row, entry = window.historyRows[i], db.history[day.key]
            local dayNet = Ledger.Net(entry)
            row.day = day
            row.label:SetText(day.label)
            fitMoney(row.net, dayNet, 11, 140, true)
            row.net:SetTextColor(colorFor(dayNet))
        end
        local total = History.Total(db.history)
        fitMoney(window.historyTotal, total, 12, 138, true)
        window.historyTotal:SetTextColor(colorFor(total))
    end
end

local function reset()
    if not worldReady then return end
    -- Reset only the session, using the last observed balance. History is
    -- updated exclusively by observed money changes, never by this button.
    session = Ledger.New(session.lastMoney)
    db.session = Ledger.Snapshot(session)
    update()
end

local function selectTab(tab)
    window.activeTab = tab
    window.sessionView:SetShown(tab == "session")
    window.historyView:SetShown(tab == "history")
    window:SetSize(236, tab == "history" and 252 or 176)
    for name, button in pairs(window.tabs) do
        button.label:SetTextColor(unpack(name == tab and Theme.text or Theme.muted))
        button:SetBackdropColor(unpack(name == tab and Theme.selected or Theme.inset))
        button.underline:SetShown(name == tab)
    end
    update()
end

local function tooltip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, unpack(Theme.accent))
    for _, line in ipairs(lines) do GameTooltip:AddLine(line, Theme.text[1], Theme.text[2], Theme.text[3], true) end
    GameTooltip:Show()
end

local function text(parent, size, r, g, b)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(Theme.font, size, Theme.fontFlags)
    label:SetTextColor(r, g, b)
    return label
end

local function panel(frame, background)
    frame:SetBackdrop(Theme.backdrop)
    frame:SetBackdropColor(unpack(background))
    frame:SetBackdropBorderColor(unpack(Theme.border))
end

local function buttonText(button, caption, size)
    local label = text(button, size, unpack(Theme.muted))
    label:SetPoint("CENTER")
    button:SetFontString(label)
    button:SetText(caption)
    return label
end

local function buildWindow()
    local frame = CreateFrame("Frame", "ProfitAndLossWindow", UIParent, "BackdropTemplate")
    window = frame
    frame:SetSize(236, 176)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    panel(frame, Theme.background)
    local titleBar = frame:CreateTexture(nil, "BACKGROUND")
    titleBar:SetColorTexture(unpack(Theme.header))
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(25)
    local p = db.position
    local anchors = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
        RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
    if type(p) == "table" and anchors[p.point] and anchors[p.relativePoint]
        and type(p.x) == "number" and type(p.y) == "number" then
        frame:SetPoint(p.point, UIParent, p.relativePoint, p.x, p.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 280, -100)
    end

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -28, -1)
    header:SetHeight(30)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() if not db.locked then frame:StartMoving() end end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); savePosition() end)
    header:SetScript("OnEnter", function(self)
        tooltip(self, "Gold tracking", {
            "Tracks changes to your carried gold, including trades, mail and bank transfers.",
            "Unsold items are not valued. Changes combined by the client count as one net movement.",
            "Login and /reload keep this session. Reset starts a new one.",
            session.openingNet ~= nil and ("Restored net: " .. Display.Money(session.openingNet, true)
                .. ". In / Out show changes since recovery.") or "In / Out show the session's recorded gold changes.",
            db.locked and "Position locked. /pnl unlock to move." or "Drag this header to move. /pnl lock to lock.",
        })
    end)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local title = text(header, 11, unpack(Theme.text))
    title:SetPoint("LEFT", 9, 2)
    title:SetText("Profit & Loss")

    local close = CreateFrame("Button", nil, frame, "BackdropTemplate")
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -2, -2)
    panel(close, Theme.header)
    local closeLabel = buttonText(close, "x", 11)
    close:SetScript("OnClick", function() db.hidden = true; frame:Hide() end)
    close:SetScript("OnEnter", function(self)
        closeLabel:SetTextColor(unpack(Theme.text))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        tooltip(self, "Hide window", { "Tracking continues. Type /pnl to show again." })
    end)
    close:SetScript("OnLeave", function(self)
        closeLabel:SetTextColor(unpack(Theme.muted))
        self:SetBackdropBorderColor(unpack(Theme.border))
        GameTooltip:Hide()
    end)

    frame.tabs = {}
    for i, name in ipairs({ "session", "history" }) do
        local tabName = name
        local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
        button:SetSize(108, 20)
        button:SetPoint("TOPLEFT", 8 + (i - 1) * 112, -32)
        panel(button, Theme.inset)
        button.label = text(button, 11, unpack(Theme.muted))
        button.label:SetPoint("CENTER")
        button.label:SetText(name == "session" and "Session" or "History")
        button.underline = button:CreateTexture(nil, "ARTWORK")
        button.underline:SetColorTexture(Theme.accent[1], Theme.accent[2], Theme.accent[3], 1)
        button.underline:SetSize(106, 1)
        button.underline:SetPoint("BOTTOM", 0, 1)
        button:SetScript("OnClick", function() selectTab(tabName) end)
        button:SetScript("OnEnter", function(self)
            self:SetBackdropColor(unpack(Theme.hover))
            self.label:SetTextColor(unpack(Theme.text))
            if tabName == "history" then
                tooltip(self, "Last 7 days", {
                    "Today and the previous six calendar days, using realm time.",
                    "Hover a day for income and spending. Session resets keep history.",
                    "History starts when this version is installed; earlier days show 0c.",
                })
            end
        end)
        button:SetScript("OnLeave", function(self)
            local selected = frame.activeTab == tabName
            self:SetBackdropColor(unpack(selected and Theme.selected or Theme.inset))
            self.label:SetTextColor(unpack(selected and Theme.text or Theme.muted))
            GameTooltip:Hide()
        end)
        frame.tabs[name] = button
    end

    local sessionView = CreateFrame("Frame", nil, frame)
    sessionView:SetPoint("TOPLEFT", 0, -54)
    sessionView:SetPoint("BOTTOMRIGHT")
    frame.sessionView = sessionView
    local netPanel = CreateFrame("Frame", nil, sessionView, "BackdropTemplate")
    netPanel:SetSize(220, 50)
    netPanel:SetPoint("TOPLEFT", 8, -4)
    panel(netPanel, Theme.inset)
    local caption = text(netPanel, 10, unpack(Theme.dim))
    caption:SetPoint("TOPLEFT", 8, -6)
    caption:SetText("SESSION NET")
    frame.net = text(netPanel, 20, unpack(neutral))
    frame.net:SetPoint("TOPLEFT", 8, -21)
    local function row(label, y, tint)
        local name = text(sessionView, 11, unpack(Theme.muted))
        name:SetPoint("TOPLEFT", 14, y)
        name:SetText(label)
        local value = text(sessionView, 11, unpack(tint))
        value:SetPoint("TOPRIGHT", -14, y)
        return value
    end
    frame.income = row("In", -63, green)
    frame.spent = row("Out", -82, red)
    local resetButton = CreateFrame("Button", nil, sessionView, "BackdropTemplate")
    resetButton:SetSize(76, 20)
    resetButton:SetPoint("BOTTOM", 0, 5)
    panel(resetButton, Theme.button)
    local resetLabel = buttonText(resetButton, "Reset", 11)
    resetButton:SetScript("OnClick", function() StaticPopup_Show("PROFITANDLOSS_RESET") end)
    resetButton:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.hover))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        resetLabel:SetTextColor(unpack(Theme.text))
        tooltip(self, "New session", { "Clear session totals. Your daily history is kept." })
    end)
    resetButton:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.button))
        self:SetBackdropBorderColor(unpack(Theme.border))
        resetLabel:SetTextColor(unpack(Theme.muted))
        GameTooltip:Hide()
    end)

    local historyView = CreateFrame("Frame", nil, frame)
    historyView:SetPoint("TOPLEFT", 0, -54)
    historyView:SetPoint("BOTTOMRIGHT")
    frame.historyView, frame.historyRows = historyView, {}
    local dayHeading = text(historyView, 10, unpack(Theme.dim))
    dayHeading:SetPoint("TOPLEFT", 14, -6)
    dayHeading:SetText("DAY")
    local netHeading = text(historyView, 10, unpack(Theme.dim))
    netHeading:SetPoint("TOPRIGHT", -14, -6)
    netHeading:SetText("NET")
    for i = 1, 7 do
        local dayRow = CreateFrame("Frame", nil, historyView)
        dayRow:SetSize(208, 20)
        dayRow:SetPoint("TOPLEFT", 14, -20 - (i - 1) * 20)
        dayRow:EnableMouse(true)
        local highlight = dayRow:CreateTexture(nil, "BACKGROUND")
        highlight:SetColorTexture(unpack(Theme.hover))
        highlight:SetPoint("TOPLEFT", -5, 0)
        highlight:SetPoint("BOTTOMRIGHT", 5, 0)
        highlight:Hide()
        dayRow.label = text(dayRow, 11, unpack(Theme.muted))
        dayRow.label:SetPoint("LEFT")
        dayRow.net = text(dayRow, 11, unpack(neutral))
        dayRow.net:SetPoint("RIGHT")
        dayRow:SetScript("OnEnter", function(self)
            if not self.day then return end
            local entry = db.history[self.day.key]
            if not entry then return end
            highlight:Show()
            local lines = {
                (entry.openingNet ~= nil and "In since recovery: " or "In: ") .. Display.Money(entry.income),
                (entry.openingNet ~= nil and "Out since recovery: " or "Out: ") .. Display.Money(entry.spent),
                "Net: " .. Display.Money(Ledger.Net(entry), true),
            }
            if entry.openingNet ~= nil then
                lines[#lines + 1] = "Restored net: " .. Display.Money(entry.openingNet, true)
                lines[#lines + 1] = "Earlier income/spending is unavailable."
            end
            tooltip(self, self.day.key .. " (realm time)", lines)
        end)
        dayRow:SetScript("OnLeave", function() highlight:Hide(); GameTooltip:Hide() end)
        frame.historyRows[i] = dayRow
    end
    local historyDivider = historyView:CreateTexture(nil, "ARTWORK")
    historyDivider:SetColorTexture(unpack(Theme.separator))
    historyDivider:SetSize(208, 1)
    historyDivider:SetPoint("TOPLEFT", 14, -167)
    local totalHeading = text(historyView, 11, unpack(Theme.text))
    totalHeading:SetPoint("TOPLEFT", 14, -179)
    totalHeading:SetText("7-day net")
    frame.historyTotal = text(historyView, 12, unpack(neutral))
    frame.historyTotal:SetPoint("TOPRIGHT", -14, -178)

    selectTab("session")
    frame:SetScript("OnShow", update)
    frame:SetShown(not db.hidden)
end

StaticPopupDialogs["PROFITANDLOSS_RESET"] = {
    text = "Start a new Profit & Loss session? Session totals will be cleared. Daily history is kept.",
    button1 = "Reset", button2 = CANCEL,
    OnAccept = function() if session then reset() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

SLASH_PROFITANDLOSS1 = "/pnl"
SLASH_PROFITANDLOSS2 = "/profitandloss"
SlashCmdList.PROFITANDLOSS = function(message)
    if not session or not worldReady then return end
    local command = strtrim(message):lower()
    if command == "reset" then
        StaticPopup_Show("PROFITANDLOSS_RESET")
    elseif command == "history" or command == "session" then
        selectTab(command)
        db.hidden = false
        window:Show()
    elseif command == "lock" or command == "unlock" then
        db.locked = command == "lock"
        say(db.locked and "Position locked." or "Drag the header to move.")
    elseif command == "center" then
        window:ClearAllPoints()
        window:SetPoint("CENTER")
        savePosition()
        db.hidden = false
        window:Show()
    elseif command == "" or command == "show" or command == "hide" then
        db.hidden = command == "hide" or (command == "" and window:IsShown())
        window:SetShown(not db.hidden)
    else
        say("/pnl [show | hide | session | history | reset | lock | unlock | center]")
    end
end

events:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        if type(ProfitAndLossDB) ~= "table" then ProfitAndLossDB = {} end
        db = ProfitAndLossDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not db then return end
        worldReady = true
        if session then
            recordMoney()
            update()
            return
        end
        rollHistory()
        local money = GetMoney()
        if not Ledger.ValidMoney(money) then worldReady = false; return end
        session = Ledger.Restore(db.session, money)
        db.session = Ledger.Snapshot(session)
        buildWindow()
        update()
        -- One small check per minute also expires dates while idle or hidden.
        dayTicker = C_Timer.NewTicker(60, function() if rollHistory() then update() end end)
    elseif event == "PLAYER_MONEY" and session and worldReady then
        recordMoney()
        update()
    elseif event == "PLAYER_LEAVING_WORLD" and session then
        -- Character data can be cleared after this event. Save the last known
        -- state, never query the wallet again while leaving or at logout.
        worldReady = false
        db.session = Ledger.Snapshot(session)
    elseif event == "PLAYER_LOGOUT" and session then
        worldReady = false
        if dayTicker then dayTicker:Cancel() end
        db.session = Ledger.Snapshot(session)
        savePosition()
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("PLAYER_LOGOUT")
