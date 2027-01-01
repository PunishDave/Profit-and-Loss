local _, ns = ...
local Theme = ns.Theme
local Settings = {}
ns.Settings = Settings
local api, window, exportWindow
local messageKeys = { profit = "announceProfit", loss = "announceLoss", zero = "announceZero" }

local panel = Theme.Panel

local function label(parent, caption, size, role)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(Theme.font, size or 14, Theme.fontFlags)
    Theme.Bind(text, "SetTextColor", role or "text")
    text:SetText(caption)
    return text
end

local function button(parent, caption, width, onClick, background)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, 26)
    background = background or "button"
    panel(control, background)
    local text = label(control, caption, 14, "muted")
    text:SetPoint("CENTER")
    control:SetFontString(text)
    control:SetText(caption)
    control.label = text
    control:SetScript("OnClick", onClick)
    control:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(background == "header" and Theme.header or Theme.hover))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        text:SetTextColor(unpack(Theme.text))
    end)
    control:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(self.selected and Theme.selected or Theme[background]))
        self:SetBackdropBorderColor(unpack(self.selected and Theme.accent or Theme.border))
        text:SetTextColor(unpack(self.selected and Theme.text or Theme.muted))
    end)
    return control
end

local function sizeExportText(edit, width)
    edit:SetWidth(math.max(120, width))
    edit:SetHeight(math.max(150, edit:GetNumLines() * 15 + 16))
end

local function layout(frame)
    local scale = api.GetWindowScale()
    scale = math.min(scale, math.max(32, UIParent:GetHeight() - 16) / frame.baseHeight)
    scale = math.min(scale, math.max(32, UIParent:GetWidth() - 16) / math.min(frame.baseWidth, 340))
    frame:SetScale(scale)
    frame:SetSize(math.min(frame.baseWidth, math.max(32, (UIParent:GetWidth() - 16) / scale)), frame.baseHeight)
    if frame.edit then sizeExportText(frame.edit, math.max(160, frame:GetWidth() - 68)) end
    if frame.filename then frame.filename:SetHeight(24) end
end

local function dialog(name, title, width, height, strata)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:Hide()
    frame.baseWidth, frame.baseHeight = width, height
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata(strata or "DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    panel(frame, "background")
    local titleBar = frame:CreateTexture(nil, "BACKGROUND")
    Theme.Bind(titleBar, "SetColorTexture", "header")
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(29)
    local heading = label(frame, title, 14)
    heading:SetPoint("TOPLEFT", 10, -8)
    local close = button(frame, "x", 26, function() frame:Hide() end, "header")
    close:SetPoint("TOPRIGHT", -2, -2)
    table.insert(UISpecialFrames, name)
    layout(frame)
    return frame
end

local function toggleRow(parent, caption, y, onClick)
    local control = CreateFrame("Button", nil, parent)
    control:SetPoint("TOPLEFT", 14, y)
    control:SetPoint("TOPRIGHT", -14, y)
    control:SetHeight(26)
    local box = CreateFrame("Frame", nil, control, "BackdropTemplate")
    box:SetSize(18, 18)
    box:SetPoint("LEFT")
    panel(box, "inset")
    control.mark = box:CreateTexture(nil, "ARTWORK")
    Theme.Bind(control.mark, "SetColorTexture", "accent")
    control.mark:SetSize(10, 10)
    control.mark:SetPoint("CENTER")
    local text = label(control, caption, 14, "muted")
    text:SetPoint("LEFT", 28, 0)
    control:SetScript("OnClick", function(self) onClick(not self.value) end)
    return control
end

function Settings.Layout()
    if window then layout(window) end
    if exportWindow then layout(exportWindow) end
end

function Settings.Refresh()
    Settings.Layout()
    if not window then return end
    local options = api.GetOptions()
    for name, control in pairs(window.themeButtons) do
        control.selected = name == options.theme
        control:SetBackdropColor(unpack(control.selected and Theme.selected or Theme.button))
        control:SetBackdropBorderColor(unpack(control.selected and Theme.accent or Theme.border))
        control.label:SetTextColor(unpack(control.selected and Theme.text or Theme.muted))
    end
    for kind, control in pairs(window.messageButtons) do
        control.selected = kind == window.announcementKind
        control:SetBackdropColor(unpack(control.selected and Theme.selected or Theme.button))
        control:SetBackdropBorderColor(unpack(control.selected and Theme.accent or Theme.border))
        control.label:SetTextColor(unpack(control.selected and Theme.text or Theme.muted))
    end
    window.announceField:SetText(window.announcementDrafts[window.announcementKind]
        or options[messageKeys[window.announcementKind]])
    window.announceField:SetBackdropBorderColor(unpack(Theme.border))
    window.scaleField:SetText(tostring(options.scale))
    window.scaleField:SetBackdropBorderColor(unpack(Theme.border))
    for key, control in pairs(window.toggles) do
        control.value = options[key]
        control.mark:SetShown(control.value)
    end
end

local function buildExport()
    local frame = dialog("ProfitAndLossExportWindow", "Export", 600, 348, "FULLSCREEN_DIALOG")
    local help = label(frame, "Copy and save as .csv.", 13, "muted")
    help:SetPoint("TOPLEFT", 14, -46)
    help:SetPoint("TOPRIGHT", -14, -46)
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)
    help:SetHeight(24)
    frame.filename = label(frame, "", 12, "dim")
    frame.filename:SetPoint("TOPLEFT", 14, -76)
    frame.filename:SetPoint("TOPRIGHT", -14, -76)
    frame.filename:SetJustifyH("LEFT")
    frame.filename:SetWordWrap(true)
    frame.filename:SetHeight(24)
    local background = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    background:SetPoint("TOPLEFT", 14, -110)
    background:SetPoint("BOTTOMRIGHT", -14, 54)
    panel(background, "inset")
    local scroll = CreateFrame("ScrollFrame", nil, background, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(Theme.font, 13, Theme.fontFlags)
    Theme.Bind(edit, "SetTextColor", "text")
    edit:SetMaxLetters(0)
    edit:SetWidth(532)
    edit:SetHeight(150)
    edit:SetScript("OnEscapePressed", function() frame:Hide() end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then self:SetText(frame.csv); self:HighlightText() end
    end)
    scroll:SetScrollChild(edit)
    scroll:SetScript("OnSizeChanged", function(_, width) sizeExportText(edit, width) end)
    frame.edit, frame.scroll = edit, scroll
    local select = button(frame, "Select all", 110, function() edit:SetFocus(); edit:HighlightText() end)
    select:SetPoint("BOTTOM", 0, 14)
    frame:SetScript("OnHide", function() edit:ClearFocus() end)
    frame:SetScript("OnShow", function() layout(frame) end)
    return frame
end

function Settings.Export()
    if not api then return end
    if not exportWindow then exportWindow = buildExport() end
    exportWindow.csv, exportWindow.filenameValue = api.ExportHistory()
    exportWindow.filename:SetText(exportWindow.filenameValue)
    exportWindow.edit:SetText(exportWindow.csv)
    layout(exportWindow)
    exportWindow.scroll:SetVerticalScroll(0)
    exportWindow:Show()
    exportWindow:Raise()
    exportWindow.edit:SetCursorPosition(0)
    exportWindow.edit:SetFocus()
    exportWindow.edit:HighlightText()
end

local function buildSettings()
    local frame = dialog("ProfitAndLossSettingsWindow", "Settings", 340, 520)
    frame.themeButtons = {
        dark = button(frame, "Dark", 154, function() api.SetTheme("dark") end),
        light = button(frame, "Light", 154, function() api.SetTheme("light") end),
    }
    frame.themeButtons.dark:SetPoint("TOPLEFT", 14, -40)
    frame.themeButtons.dark:SetPoint("TOPRIGHT", frame, "TOP", -2, -40)
    frame.themeButtons.light:SetPoint("TOPLEFT", frame, "TOP", 2, -40)
    frame.themeButtons.light:SetPoint("TOPRIGHT", -14, -40)
    local scaleLabel = label(frame, "Scale", 14, "muted")
    scaleLabel:SetPoint("TOPLEFT", 14, -94)
    local field = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
    field:SetSize(70, 26)
    field:SetPoint("TOPRIGHT", -100, -87)
    panel(field, "inset")
    field:SetAutoFocus(false)
    field:SetMaxLetters(8)
    field:SetFont(Theme.font, 14, Theme.fontFlags)
    Theme.Bind(field, "SetTextColor", "text")
    field:SetJustifyH("CENTER")
    local function apply()
        local value = tonumber(field:GetText())
        if api.SetScale(value) then
            field:ClearFocus()
        else
            field:SetBackdropBorderColor(unpack(Theme.loss))
            field:SetFocus()
        end
    end
    local applyButton = button(frame, "Apply", 76, apply)
    applyButton:SetPoint("TOPRIGHT", -14, -87)
    field:SetScript("OnEnterPressed", apply)
    field:SetScript("OnEscapePressed", function(self) self:ClearFocus(); Settings.Refresh() end)
    frame.scaleField = field
    frame.toggles = {
        visible = toggleRow(frame, "Show tracker", -124, function(value) api.SetVisible(value) end),
        locked = toggleRow(frame, "Lock tracker position", -158, function(value) api.SetLocked(value) end),
        minimapVisible = toggleRow(frame, "Show minimap button", -192, function(value) api.SetMinimapVisible(value) end),
        hideInParty = toggleRow(frame, "Hide when in party", -226, function(value) api.SetHideInParty(value) end),
        hideInRaid = toggleRow(frame, "Hide when in raid", -260, function(value) api.SetHideInRaid(value) end),
        compact = toggleRow(frame, "Compact mode", -294, function(value) api.SetCompact(value) end),
    }
    frame.announcementKind, frame.announcementDrafts = "profit", {}
    frame.messageButtons = {}
    for i, entry in ipairs({ { "profit", "Profit" }, { "loss", "Debt" }, { "zero", "Break-even" } }) do
        local kind = entry[1]
        local control = button(frame, entry[2], 100, function()
            frame.announcementKind = kind
            frame.announceField:ClearFocus()
            Settings.Refresh()
        end)
        control:SetPoint("TOPLEFT", 14 + (i - 1) * 106, -338)
        frame.messageButtons[kind] = control
    end
    local announceField = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
    announceField:SetPoint("TOPLEFT", 14, -374)
    announceField:SetPoint("TOPRIGHT", -100, -374)
    announceField:SetHeight(26)
    panel(announceField, "inset")
    announceField:SetAutoFocus(false)
    announceField:SetMaxLetters(200)
    announceField:SetFont(Theme.font, 14, Theme.fontFlags)
    Theme.Bind(announceField, "SetTextColor", "text")
    announceField:SetScript("OnTextChanged", function(self, userInput)
        if userInput then frame.announcementDrafts[frame.announcementKind] = self:GetText() end
    end)
    local function applyAnnouncement()
        if api.SetAnnounceText(frame.announcementKind, announceField:GetText()) then
            frame.announcementDrafts[frame.announcementKind] = nil
            announceField:SetBackdropBorderColor(unpack(Theme.border))
            announceField:ClearFocus()
            return true
        end
        announceField:SetBackdropBorderColor(unpack(Theme.loss))
        announceField:SetFocus()
        return false
    end
    announceField:SetScript("OnEnterPressed", applyAnnouncement)
    announceField:SetScript("OnEscapePressed", function(self)
        frame.announcementDrafts[frame.announcementKind] = nil
        self:ClearFocus()
        Settings.Refresh()
    end)
    frame.announceField = announceField
    frame.announceApply = button(frame, "Apply", 76, applyAnnouncement)
    frame.announceApply:SetPoint("TOPRIGHT", -14, -374)
    local messageLabel = label(frame, "{gold} = amount in gold", 13, "muted")
    messageLabel:SetPoint("TOPLEFT", 14, -408)
    for i, entry in ipairs({ { "solo", "Solo (Say)", "announceSolo" },
                            { "party", "Party", "announceParty" }, { "raid", "Raid", "announceRaid" } }) do
        local context = entry[1]
        local control = toggleRow(frame, entry[2], -438, function(value) api.SetAnnounceEnabled(context, value) end)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 14 + (i - 1) * 104, -438)
        control:SetSize(96, 26)
        frame.toggles[entry[3]] = control
    end
    frame.exportButton = button(frame, "Export history...", 148, Settings.Export)
    frame.exportButton:SetPoint("BOTTOM", 0, 14)
    frame:SetScript("OnShow", function() layout(frame); Settings.Refresh() end)
    frame:SetScript("OnHide", function()
        field:ClearFocus()
        announceField:ClearFocus()
        frame.announcementDrafts = {}
    end)
    return frame
end

function Settings.Initialize(controls)
    api = controls
    Settings.Refresh()
end

function Settings.Toggle()
    if not api then return end
    if not window then window = buildSettings() end
    window:SetShown(not window:IsShown())
end
