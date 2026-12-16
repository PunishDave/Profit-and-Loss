local addonName, ns = ...
local Ledger, Display = ns.Ledger, ns.Display
local db, session, window
local events = CreateFrame("Frame")
local green, red, neutral = { 0.48, 0.85, 0.66 }, { 0.96, 0.49, 0.46 }, { 0.89, 0.88, 0.84 }

local function say(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe0bd70Profit & Loss:|r " .. message)
end

local function colorFor(amount)
    return unpack(amount > 0 and green or (amount < 0 and red or neutral))
end

local function savePosition()
    local point, _, relativePoint, x, y = window:GetPoint()
    db.position = { point = point, relativePoint = relativePoint, x = x, y = y }
end

local function update()
    if not session or not window then return end
    local now, net = GetTime(), Ledger.Net(session)
    window.net:SetText(Display.Money(net, true))
    window.net:SetTextColor(colorFor(net))
    window.net:SetFont(STANDARD_TEXT_FONT, 22, "")
    local width = window.net:GetStringWidth()
    if width > 208 then window.net:SetFont(STANDARD_TEXT_FONT, math.max(12, 22 * 208 / width), "") end
    window.income:SetText(Display.Money(session.income))
    window.spent:SetText(Display.Money(session.spent))
    window.rate:SetText(Display.Money(Ledger.Rate(session, now), true) .. " |cff858b98/ hr|r")
    window.time:SetText(Display.Duration(Ledger.Elapsed(session, now)))
end

local function reset()
    session = Ledger.New(GetMoney(), GetTime())
    db.session = Ledger.Snapshot(session, GetTime())
    update()
end

local function tooltip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, 0.88, 0.74, 0.44)
    for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.76, 0.78, 0.82, true) end
    GameTooltip:Show()
end

local function text(parent, size, r, g, b)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, size, "")
    label:SetTextColor(r, g, b)
    return label
end

local function buildWindow()
    local frame = CreateFrame("Frame", "ProfitAndLossWindow", UIParent, "BackdropTemplate")
    window = frame
    frame:SetSize(236, 174)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.055, 0.063, 0.078, 0.94)
    frame:SetBackdropBorderColor(0.23, 0.24, 0.27, 0.85)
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
        tooltip(self, "Session gold", {
            "Tracks changes to your carried gold, including trades, mail and bank transfers.",
            "Unsold items are not valued. Changes combined by the client count as one net movement.",
            "A new login starts fresh. /reload keeps this session.",
            db.locked and "Position locked. /pnl unlock to move." or "Drag this header to move. /pnl lock to lock.",
        })
    end)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local title = text(header, 10, 0.88, 0.74, 0.44)
    title:SetPoint("LEFT", 13, 0)
    title:SetText("PROFIT & LOSS")

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(26, 28)
    close:SetPoint("TOPRIGHT", -1, -1)
    close:SetNormalFontObject("GameFontDisableSmall")
    close:SetHighlightFontObject("GameFontHighlightSmall")
    close:SetText("x")
    close:SetScript("OnClick", function() db.hidden = true; frame:Hide() end)
    close:SetScript("OnEnter", function(self) tooltip(self, "Hide window", { "Tracking continues. Type /pnl to show again." }) end)
    close:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local caption = text(frame, 9, 0.52, 0.55, 0.60)
    caption:SetPoint("TOPLEFT", 14, -36)
    caption:SetText("SESSION NET")
    frame.net = text(frame, 22, 0.89, 0.88, 0.84)
    frame.net:SetPoint("TOPLEFT", 14, -50)

    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.08)
    divider:SetPoint("TOPLEFT", 14, -82)
    divider:SetSize(208, 1)
    local function row(label, y, tint)
        local name = text(frame, 11, 0.60, 0.63, 0.68)
        name:SetPoint("TOPLEFT", 14, y)
        name:SetText(label)
        local value = text(frame, 11, unpack(tint))
        value:SetPoint("TOPRIGHT", -14, y)
        return value
    end
    frame.income = row("In", -93, green)
    frame.spent = row("Out", -112, red)
    frame.rate = text(frame, 10, 0.70, 0.73, 0.78)
    frame.rate:SetPoint("TOPLEFT", 14, -135)
    frame.rate:SetWidth(144)
    frame.rate:SetJustifyH("LEFT")
    frame.rate:SetWordWrap(false)
    frame.time = text(frame, 10, 0.52, 0.55, 0.60)
    frame.time:SetPoint("TOPRIGHT", -14, -135)
    local resetButton = CreateFrame("Button", nil, frame)
    resetButton:SetSize(42, 18)
    resetButton:SetPoint("BOTTOMRIGHT", -9, -1)
    resetButton:SetNormalFontObject("GameFontDisableSmall")
    resetButton:SetHighlightFontObject("GameFontHighlightSmall")
    resetButton:SetText("Reset")
    resetButton:SetScript("OnClick", function() StaticPopup_Show("PROFITANDLOSS_RESET") end)
    resetButton:SetScript("OnEnter", function(self) tooltip(self, "New session", { "Clear these totals and restart the timer." }) end)
    resetButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local accumulated = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        accumulated = accumulated + elapsed
        if accumulated >= 1 then accumulated = 0; update() end
    end)
    frame:SetScript("OnShow", update)
    frame:SetShown(not db.hidden)
end

StaticPopupDialogs["PROFITANDLOSS_RESET"] = {
    text = "Start a new Profit & Loss session? Current totals will be cleared.",
    button1 = "Reset", button2 = CANCEL,
    OnAccept = function() if session then reset() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

SLASH_PROFITANDLOSS1 = "/pnl"
SLASH_PROFITANDLOSS2 = "/profitandloss"
SlashCmdList.PROFITANDLOSS = function(message)
    if not session then return end
    local command = strtrim(message):lower()
    if command == "reset" then
        StaticPopup_Show("PROFITANDLOSS_RESET")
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
        say("/pnl [show | hide | reset | lock | unlock | center]")
    end
end

events:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        if type(ProfitAndLossDB) ~= "table" then ProfitAndLossDB = {} end
        db = ProfitAndLossDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        if session or not db then return end
        local _, isReloadingUI = ...
        if isReloadingUI then
            session = Ledger.Restore(db.session, GetMoney(), GetTime())
        else
            session = Ledger.New(GetMoney(), GetTime())
        end
        buildWindow()
        update()
    elseif event == "PLAYER_MONEY" and session then
        Ledger.Record(session, GetMoney())
        update()
    elseif event == "PLAYER_LOGOUT" and session then
        Ledger.Record(session, GetMoney())
        db.session = Ledger.Snapshot(session, GetTime())
        savePosition()
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("PLAYER_LOGOUT")
