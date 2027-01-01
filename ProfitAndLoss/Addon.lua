local addonName, ns = ...
local Ledger, Display, History = ns.Ledger, ns.Display, ns.History
local Theme = ns.Theme
local Announce = ns.Announce
local db, session, window, historyDays, historyDay, dayTicker
local worldReady = false
local events = CreateFrame("Frame")

local function refreshSettings()
    ns.Settings.Refresh()
end

local function updateVisibility()
    if not db or not window then return end
    local inRaid = IsInRaid()
    local autoHidden = (inRaid and db.hideInRaid)
        or (not inRaid and IsInGroup() and db.hideInParty)
    local visible = not db.hidden and not autoHidden
    if window:IsShown() ~= visible then window:SetShown(visible) end
end

local function say(message)
    DEFAULT_CHAT_FRAME:AddMessage(Theme.accentColor .. "Profit & Loss:|r " .. message)
end

local function colorFor(amount)
    return unpack(amount > 0 and Theme.gain or (amount < 0 and Theme.loss or Theme.text))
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

local function setMoney(label, amount, size, signed)
    label:SetText(Display.Money(amount, signed))
    label:SetFont(Theme.font, size, Theme.fontFlags)
end

local function summary()
    return { session = Ledger.Net(session), today = Ledger.Net(db.history[historyDay]),
        week = History.Total(db.history) }
end

local function constrainMoney(label, amount, width, signed)
    if label:GetStringWidth() > width then label:SetText(Display.CompactMoney(amount, signed)) end
end

local function update()
    if not session or not window then return end
    rollHistory()
    local net = Ledger.Net(session)
    setMoney(window.net, net, 24, true)
    window.net:SetTextColor(colorFor(net))
    setMoney(window.income, session.income, 14)
    setMoney(window.spent, session.spent, 14)
    local isHistory = window.activeTab == "history"
    local isCompact = db.compact and not isHistory
    window.header:SetShown(not isCompact)
    window.titleBar:SetShown(not isCompact)
    window.closeButton:SetShown(not isCompact)
    window.sessionView:SetShown(not isHistory and not isCompact)
    window.historyView:SetShown(isHistory)
    window.compactView:SetShown(isCompact)
    for _, button in pairs(window.tabs) do button:SetShown(not isCompact) end
    local required = math.max(window.net:GetStringWidth() + 32,
        window.income:GetStringWidth() + 60, window.spent:GetStringWidth() + 60)
    if isCompact then
        setMoney(window.compactNet, net, 20, true)
        window.compactNet:SetTextColor(colorFor(net))
        required = window.compactNet:GetStringWidth() + 56
    elseif isHistory then
        required = Theme.width
        for i, day in ipairs(historyDays) do
            local row, entry = window.historyRows[i], db.history[day.key]
            local dayNet = Ledger.Net(entry)
            row.day = day
            row.label:SetText(day.label)
            setMoney(row.net, dayNet, 14, true)
            row.net:SetTextColor(colorFor(dayNet))
            required = math.max(required, row.label:GetStringWidth() + row.net:GetStringWidth() + 44)
        end
        local total = History.Total(db.history)
        setMoney(window.historyTotal, total, 16, true)
        window.historyTotal:SetTextColor(colorFor(total))
        required = math.max(required, window.historyTotalHeading:GetStringWidth()
            + window.historyTotal:GetStringWidth() + 44)
    end
    local width, height, scale = Display.Layout(isHistory, required,
        UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale(), db.scale, isCompact)
    window:SetScale(scale)
    window:SetSize(width, height)
    if isCompact then
        constrainMoney(window.compactNet, net, width - 56, true)
    elseif isHistory then
        for i, day in ipairs(historyDays) do
            local row = window.historyRows[i]
            constrainMoney(row.net, Ledger.Net(db.history[day.key]), width - row.label:GetStringWidth() - 44, true)
        end
        constrainMoney(window.historyTotal, History.Total(db.history),
            width - window.historyTotalHeading:GetStringWidth() - 44, true)
    else
        constrainMoney(window.net, net, width - 32, true)
        constrainMoney(window.income, session.income, width - 60)
        constrainMoney(window.spent, session.spent, width - 60)
    end
    if window.compactView.hovered then window.compactView:RefreshTooltip() end
    ns.MinimapButton.RefreshTooltip(summary())
end

local function reset()
    if not worldReady then return end
    -- Reset only the session, using the last observed balance. History is
    -- updated exclusively by observed money changes, never by this button.
    session = Ledger.New(session.lastMoney, History.Key(C_DateAndTime.GetCurrentCalendarTime()))
    db.session = Ledger.Snapshot(session)
    update()
end

local function selectTab(tab)
    window.activeTab = tab
    window.sessionView:SetShown(tab == "session")
    window.historyView:SetShown(tab == "history")
    for name, button in pairs(window.tabs) do
        button.label:SetTextColor(unpack(name == tab and Theme.text or Theme.muted))
        button:SetBackdropColor(unpack(name == tab and Theme.selected or Theme.inset))
        button.underline:SetShown(name == tab)
    end
    update()
    ns.Settings.Layout()
end

local function tooltip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, unpack(Theme.tooltipAccent))
    for _, line in ipairs(lines) do
        GameTooltip:AddLine(line, Theme.tooltipText[1], Theme.tooltipText[2], Theme.tooltipText[3], true)
    end
    GameTooltip:Show()
end

local function text(parent, size, role)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(Theme.font, size, Theme.fontFlags)
    Theme.Bind(label, "SetTextColor", role)
    return label
end

local panel = Theme.Panel

local function buttonText(button, caption, size)
    local label = text(button, size, "muted")
    label:SetPoint("CENTER")
    button:SetFontString(label)
    button:SetText(caption)
    return label
end

local function announceButton(parent, caption, width)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, 26)
    panel(control, "button")
    local label = buttonText(control, caption, 14)
    control:SetScript("OnClick", function() ns.Controls.Announce() end)
    control:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.hover))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        label:SetTextColor(unpack(Theme.text))
        if caption == ">" then tooltip(self, "Announce session balance", {}) end
    end)
    control:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.button))
        self:SetBackdropBorderColor(unpack(Theme.border))
        label:SetTextColor(unpack(Theme.muted))
        GameTooltip:Hide()
    end)
    return control
end

local function buildWindow()
    local frame = CreateFrame("Frame", "ProfitAndLossWindow", UIParent, "BackdropTemplate")
    window = frame
    frame:SetSize(Theme.width, Theme.sessionHeight)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    panel(frame, "background")
    local titleBar = frame:CreateTexture(nil, "BACKGROUND")
    Theme.Bind(titleBar, "SetColorTexture", "header")
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(29)
    frame.titleBar = titleBar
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
    frame.header = header
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -32, -1)
    header:SetHeight(32)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() if not db.locked then frame:StartMoving() end end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); savePosition() end)
    local title = text(header, 14, "text")
    title:SetPoint("LEFT", 9, 1)
    title:SetText("Profit & Loss")

    local close = CreateFrame("Button", nil, frame, "BackdropTemplate")
    frame.closeButton = close
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -2, -2)
    panel(close, "header")
    local closeLabel = buttonText(close, "x", 14)
    close:SetScript("OnClick", function() ns.Controls.SetVisible(false) end)
    close:SetScript("OnEnter", function(self)
        closeLabel:SetTextColor(unpack(Theme.text))
        self:SetBackdropBorderColor(unpack(Theme.accent))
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
        button:SetHeight(26)
        if i == 1 then
            button:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -36)
            button:SetPoint("TOPRIGHT", frame, "TOP", -2, -36)
        else
            button:SetPoint("TOPLEFT", frame, "TOP", 2, -36)
            button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -36)
        end
        panel(button, "inset")
        button.label = text(button, 14, "muted")
        button.label:SetPoint("CENTER")
        button.label:SetText(name == "session" and "Session" or "History")
        button.underline = button:CreateTexture(nil, "ARTWORK")
        Theme.Bind(button.underline, "SetColorTexture", "accent")
        button.underline:SetHeight(1)
        button.underline:SetPoint("BOTTOMLEFT", 1, 1)
        button.underline:SetPoint("BOTTOMRIGHT", -1, 1)
        button:SetScript("OnClick", function() selectTab(tabName) end)
        button:SetScript("OnEnter", function(self)
            self:SetBackdropColor(unpack(Theme.hover))
            self.label:SetTextColor(unpack(Theme.text))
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
    sessionView:SetPoint("TOPLEFT", 0, -70)
    sessionView:SetPoint("BOTTOMRIGHT")
    frame.sessionView = sessionView
    local netPanel = CreateFrame("Frame", nil, sessionView, "BackdropTemplate")
    netPanel:SetHeight(48)
    netPanel:SetPoint("TOPLEFT", 8, -4)
    netPanel:SetPoint("TOPRIGHT", -8, -4)
    panel(netPanel, "inset")
    frame.net = text(netPanel, 24, "text")
    frame.net:SetPoint("TOPLEFT", 8, -11)
    netPanel:EnableMouse(true)
    netPanel:SetScript("OnEnter", function(self)
        local net = Display.Money(Ledger.Net(session), true)
        if frame.net:GetText() == net and frame.income:GetText() == Display.Money(session.income)
            and frame.spent:GetText() == Display.Money(session.spent) then return end
        local lines = {}
        if session.openingNet == nil then
            lines = { "In: " .. Display.Money(session.income), "Out: " .. Display.Money(session.spent) }
        end
        tooltip(self, net, lines)
    end)
    netPanel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local function row(label, y, role)
        local name = text(sessionView, 14, "muted")
        name:SetPoint("TOPLEFT", 14, y)
        name:SetText(label)
        local value = text(sessionView, 14, role)
        value:SetPoint("TOPRIGHT", -14, y)
        return value
    end
    frame.income = row("In", -60, "gain")
    frame.spent = row("Out", -84, "loss")
    local resetButton = CreateFrame("Button", nil, sessionView, "BackdropTemplate")
    resetButton:SetSize(90, 26)
    resetButton:SetPoint("BOTTOM", -49, 7)
    frame.announceButton = announceButton(sessionView, "Announce", 90)
    frame.announceButton:SetPoint("BOTTOM", 49, 7)
    panel(resetButton, "button")
    local resetLabel = buttonText(resetButton, "Reset", 14)
    resetButton:SetScript("OnClick", function() StaticPopup_Show("PROFITANDLOSS_RESET") end)
    resetButton:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.hover))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        resetLabel:SetTextColor(unpack(Theme.text))
    end)
    resetButton:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.button))
        self:SetBackdropBorderColor(unpack(Theme.border))
        resetLabel:SetTextColor(unpack(Theme.muted))
        GameTooltip:Hide()
    end)

    local historyView = CreateFrame("Frame", nil, frame)
    historyView:SetPoint("TOPLEFT", 0, -70)
    historyView:SetPoint("BOTTOMRIGHT")
    frame.historyView, frame.historyRows = historyView, {}
    for i = 1, 7 do
        local dayRow = CreateFrame("Frame", nil, historyView)
        dayRow:SetHeight(26)
        dayRow:SetPoint("TOPLEFT", 14, -6 - (i - 1) * 26)
        dayRow:SetPoint("TOPRIGHT", -14, -6 - (i - 1) * 26)
        dayRow:EnableMouse(true)
        local highlight = dayRow:CreateTexture(nil, "BACKGROUND")
        Theme.Bind(highlight, "SetColorTexture", "hover")
        highlight:SetPoint("TOPLEFT", -5, 0)
        highlight:SetPoint("BOTTOMRIGHT", 5, 0)
        highlight:Hide()
        dayRow.label = text(dayRow, 14, "muted")
        dayRow.label:SetPoint("LEFT")
        dayRow.net = text(dayRow, 14, "text")
        dayRow.net:SetPoint("RIGHT")
        dayRow:SetScript("OnEnter", function(self)
            if not self.day then return end
            local entry = db.history[self.day.key]
            if not entry then return end
            highlight:Show()
            local exactNet = Display.Money(Ledger.Net(entry), true)
            -- A legacy correction only has a verified net. Keep its internal
            -- offset in the totals without exposing repair notes or inventing
            -- an income/spending breakdown that was never recorded.
            if entry.openingNet ~= nil then
                if self.net:GetText() ~= exactNet then tooltip(self, self.day.key, { exactNet }) end
                return
            end
            local lines = { "In: " .. Display.Money(entry.income), "Out: " .. Display.Money(entry.spent) }
            if self.net:GetText() ~= exactNet then lines[#lines + 1] = "Net: " .. exactNet end
            tooltip(self, self.day.key, lines)
        end)
        dayRow:SetScript("OnLeave", function() highlight:Hide(); GameTooltip:Hide() end)
        frame.historyRows[i] = dayRow
    end
    local historyDivider = historyView:CreateTexture(nil, "ARTWORK")
    Theme.Bind(historyDivider, "SetColorTexture", "separator")
    historyDivider:SetHeight(1)
    historyDivider:SetPoint("TOPLEFT", 14, -196)
    historyDivider:SetPoint("TOPRIGHT", -14, -196)
    local summary = CreateFrame("Frame", nil, historyView)
    summary:SetPoint("TOPLEFT", 14, -206)
    summary:SetPoint("TOPRIGHT", -14, -206)
    summary:SetHeight(28)
    summary:EnableMouse(true)
    summary:SetScript("OnEnter", function(self)
        local exact = Display.Money(History.Total(db.history), true)
        if frame.historyTotal:GetText() ~= exact then tooltip(self, exact, {}) end
    end)
    summary:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local totalHeading = text(summary, 14, "text")
    totalHeading:SetPoint("LEFT")
    totalHeading:SetText("7-day net")
    frame.historyTotalHeading = totalHeading
    frame.historyTotal = text(summary, 16, "text")
    frame.historyTotal:SetPoint("RIGHT")

    local compact = CreateFrame("Button", nil, frame)
    compact:SetAllPoints(frame)
    compact:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    compact:RegisterForDrag("LeftButton")
    compact:SetScript("OnMouseDown", function(self) self.suppressClick = false end)
    compact:SetScript("OnDragStart", function(self)
        self.suppressClick = true
        self.hovered = false
        GameTooltip:Hide()
        if not db.locked then frame:StartMoving() end
    end)
    compact:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); savePosition() end)
    compact:SetScript("OnClick", function(self, mouseButton)
        if self.suppressClick then return end
        if mouseButton == "RightButton" then ns.Settings.Toggle() else ns.Controls.ShowHistory() end
    end)
    compact.RefreshTooltip = function(self)
        local lines = {}
        if session.openingNet == nil then
            lines = { "In: " .. Display.Money(session.income, false, Theme.tooltipUnitColor),
                "Out: " .. Display.Money(session.spent, false, Theme.tooltipUnitColor) }
        end
        tooltip(self, Display.Money(Ledger.Net(session), true, Theme.tooltipUnitColor), lines)
    end
    compact:SetScript("OnEnter", function(self) self.hovered = true; self:RefreshTooltip() end)
    compact:SetScript("OnLeave", function(self) self.hovered = false; GameTooltip:Hide() end)
    compact:SetScript("OnHide", function(self)
        if self.hovered then self.hovered = false; GameTooltip:Hide() end
    end)
    frame.compactView = compact
    frame.compactNet = text(compact, 20, "text")
    frame.compactNet:SetPoint("LEFT", 12, 0)
    frame.compactAnnounce = announceButton(compact, ">", 24)
    frame.compactAnnounce:SetPoint("RIGHT", -6, 0)

    selectTab("session")
    frame:SetScript("OnShow", update)
    updateVisibility()
end

StaticPopupDialogs["PROFITANDLOSS_RESET"] = {
    text = "Reset this session?",
    button1 = "Reset", button2 = CANCEL,
    OnAccept = function() if session then reset() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- A small UI-only interface: settings and export never receive mutable history.
ns.Controls = {
    GetWindowScale = function() return window:GetScale() end,
    GetOptions = function()
        return { scale = db.scale, visible = not db.hidden, locked = not not db.locked,
            minimapVisible = not db.minimapHidden, minimapAngle = db.minimapAngle,
            hideInParty = not not db.hideInParty, hideInRaid = not not db.hideInRaid,
            theme = db.theme, compact = not not db.compact,
            announceProfit = db.announce.profit, announceLoss = db.announce.loss, announceZero = db.announce.zero,
            announceSolo = db.announce.solo, announceParty = db.announce.party, announceRaid = db.announce.raid }
    end,
    SetCompact = function(compact)
        db.compact = not not compact
        update()
        refreshSettings()
    end,
    SetAnnounceText = function(kind, text)
        local valid, message = Announce.ValidateText(text, kind)
        if not valid then say(message); return false end
        db.announce[kind] = valid
        refreshSettings()
        return true
    end,
    SetAnnounceEnabled = function(context, enabled)
        if not Announce.ValidContext(context) then return false end
        db.announce[context] = not not enabled
        refreshSettings()
        return true
    end,
    Announce = function()
        if not session or not worldReady then return false end
        local inInstanceGroup = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        local channel, context = Announce.Channel(IsInRaid(), IsInGroup(), inInstanceGroup, db.announce)
        if not channel then say("Announcements are disabled for " .. context .. "."); return false end
        local message, reason = Announce.Format(db.announce, Ledger.Net(session))
        if not message then say(reason); return false end
        if C_ChatInfo.InChatMessagingLockdown() then
            say("Chat announcements are currently unavailable.")
            return false
        end
        -- Called directly from a button click so Say retains its hardware event.
        -- Never queue or retry a message after the player's group changes.
        local sent = pcall(C_ChatInfo.SendChatMessage, message, channel)
        if not sent then say("The announcement could not be sent.") end
        return sent
    end,
    GetSummary = function()
        if rollHistory() then update() end
        return summary()
    end,
    ShowHistory = function()
        selectTab("history")
        ns.Controls.SetVisible(true)
    end,
    SetTheme = function(name)
        if not Theme.Set(name) then return false end
        db.theme = name
        selectTab(window.activeTab)
        refreshSettings()
        return true
    end,
    SetScale = function(value)
        if type(value) ~= "number" or not (value >= Theme.minScale and value <= Theme.maxScale) then
            say("/pnl scale 0.5 for 50%, /pnl scale 0.75 for default. Range: " .. Theme.minScale .. " to " .. Theme.maxScale .. ".")
            return false
        end
        db.scale = value
        update()
        refreshSettings()
        return true
    end,
    SetVisible = function(visible)
        db.hidden = not visible
        updateVisibility()
        refreshSettings()
    end,
    SetHideInParty = function(hidden)
        db.hideInParty = not not hidden
        updateVisibility()
        refreshSettings()
    end,
    SetHideInRaid = function(hidden)
        db.hideInRaid = not not hidden
        updateVisibility()
        refreshSettings()
    end,
    SetLocked = function(locked)
        db.locked = not not locked
        refreshSettings()
    end,
    SetMinimapVisible = function(visible)
        db.minimapHidden = not visible
        ns.MinimapButton.Refresh()
        refreshSettings()
    end,
    SetMinimapAngle = function(angle) db.minimapAngle = angle end,
    ExportHistory = function()
        if rollHistory() then update() end
        return History.Export(db.history, historyDays)
    end,
}

SLASH_PROFITANDLOSS1 = "/pnl"
SLASH_PROFITANDLOSS2 = "/profitandloss"
SlashCmdList.PROFITANDLOSS = function(message)
    if not session or not worldReady then return end
    local command = strtrim(message):lower()
    if command == "reset" then
        StaticPopup_Show("PROFITANDLOSS_RESET")
    elseif command == "settings" or command == "options" then
        ns.Settings.Toggle()
    elseif command == "export" then
        ns.Settings.Export()
    elseif command == "scale" or command:match("^scale%s") then
        local value = tonumber(command:match("^scale%s+(.+)$"))
        ns.Controls.SetScale(value)
    elseif command == "history" or command == "session" then
        selectTab(command)
        ns.Controls.SetVisible(true)
    elseif command == "lock" or command == "unlock" then
        ns.Controls.SetLocked(command == "lock")
        say(db.locked and "Position locked." or "Drag the header to move.")
    elseif command == "center" then
        window:ClearAllPoints()
        window:SetPoint("CENTER")
        savePosition()
        ns.Controls.SetVisible(true)
    elseif command == "" or command == "show" or command == "hide" then
        ns.Controls.SetVisible(not (command == "hide" or (command == "" and not db.hidden)))
    else
        say("/pnl [settings | export | show | hide | session | history | reset | lock | unlock | center | scale <size>]")
    end
end

events:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        if type(ProfitAndLossDB) ~= "table" then ProfitAndLossDB = {} end
        db = ProfitAndLossDB
        if not Theme.Set(db.theme) then db.theme = "dark"; Theme.Set(db.theme) end
        db.font, db.fontSize = nil, nil
        db.announce = Announce.Restore(db.announce)
        -- Older saves did not date sessions. Infer their last realm day before
        -- the history window is advanced for this login; do not edit history.
        if type(db.session) == "table" and db.session.day == nil and type(db.history) == "table" then
            local latest
            for day in pairs(db.history) do
                if type(day) == "string" and day:match("^%d%d%d%d%-%d%d%-%d%d$")
                    and (not latest or day > latest) then latest = day end
            end
            db.session.day = latest
        end
        if type(db.scale) ~= "number" or not (db.scale >= Theme.minScale and db.scale <= Theme.maxScale) then db.scale = Theme.defaultScale end
        if type(db.minimapAngle) ~= "number" or not (math.abs(db.minimapAngle) < math.huge) then db.minimapAngle = 225 end
        db.minimapAngle = db.minimapAngle % 360
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not db then return end
        worldReady = true
        if session then
            local isInitialLogin, isReloadingUI = ...
            if isInitialLogin or isReloadingUI then
                rollHistory()
                local money = GetMoney()
                if not Ledger.ValidMoney(money) then worldReady = false; return end
                session = Ledger.Restore(session, money, historyDay)
                db.session = Ledger.Snapshot(session)
            else
                recordMoney()
            end
            update()
            updateVisibility()
            return
        end
        rollHistory()
        local money = GetMoney()
        if not Ledger.ValidMoney(money) then worldReady = false; return end
        session = Ledger.Restore(db.session, money, historyDay)
        db.session = Ledger.Snapshot(session)
        buildWindow()
        update()
        ns.Settings.Initialize(ns.Controls)
        ns.MinimapButton.Initialize(ns.Controls)
        -- One small check per minute also expires dates while idle or hidden.
        dayTicker = C_Timer.NewTicker(60, function() if rollHistory() then update() end end)
    elseif event == "GROUP_ROSTER_UPDATE" then
        updateVisibility()
    elseif (event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED") and window then
        update()
        ns.Settings.Layout()
        ns.MinimapButton.Refresh()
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
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
