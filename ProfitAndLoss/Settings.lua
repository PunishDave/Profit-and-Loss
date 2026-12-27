local _, ns = ...
local Theme = ns.Theme
local Settings = {}
ns.Settings = Settings
local api, window, exportWindow

local function panel(frame, background)
    frame:SetBackdrop(Theme.backdrop)
    frame:SetBackdropColor(unpack(background))
    frame:SetBackdropBorderColor(unpack(Theme.border))
end

local function label(parent, caption, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(Theme.font, size or 14, Theme.fontFlags)
    text:SetTextColor(unpack(color or Theme.text))
    text:SetText(caption)
    return text
end

local function button(parent, caption, width, onClick, background)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, 26)
    background = background or Theme.button
    panel(control, background)
    local text = label(control, caption, 14, Theme.muted)
    text:SetPoint("CENTER")
    control:SetFontString(text)
    control:SetText(caption)
    control:SetScript("OnClick", onClick)
    control:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(background == Theme.header and background or Theme.hover))
        self:SetBackdropBorderColor(unpack(Theme.accent))
        text:SetTextColor(unpack(Theme.text))
    end)
    control:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(background))
        self:SetBackdropBorderColor(unpack(Theme.border))
        text:SetTextColor(unpack(Theme.muted))
    end)
    return control
end

local function layout(frame)
    local scale = api.GetWindowScale()
    scale = math.min(scale, math.max(32, UIParent:GetHeight() - 16) / frame.baseHeight)
    frame:SetScale(scale)
    frame:SetSize(math.min(frame.baseWidth, math.max(32, (UIParent:GetWidth() - 16) / scale)), frame.baseHeight)
    if frame.edit then frame.edit:SetWidth(math.max(160, frame:GetWidth() - 68)) end
end

local function dialog(name, title, width, height)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:Hide()
    frame.baseWidth, frame.baseHeight = width, height
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    panel(frame, Theme.background)
    local titleBar = frame:CreateTexture(nil, "BACKGROUND")
    titleBar:SetColorTexture(unpack(Theme.header))
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(29)
    local heading = label(frame, title, 14)
    heading:SetPoint("TOPLEFT", 10, -8)
    local close = button(frame, "x", 26, function() frame:Hide() end, Theme.header)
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
    panel(box, Theme.inset)
    control.mark = box:CreateTexture(nil, "ARTWORK")
    control.mark:SetColorTexture(Theme.accent[1], Theme.accent[2], Theme.accent[3], 1)
    control.mark:SetSize(10, 10)
    control.mark:SetPoint("CENTER")
    local text = label(control, caption, 14, Theme.muted)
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
    window.scaleField:SetText(tostring(options.scale))
    window.scaleField:SetBackdropBorderColor(unpack(Theme.border))
    for key, control in pairs(window.toggles) do
        control.value = options[key]
        control.mark:SetShown(control.value)
    end
end

local function buildExport()
    local frame = dialog("ProfitAndLossExportWindow", "Export", 600, 348)
    local help = label(frame, "Copy and save as .csv.", 13, Theme.muted)
    help:SetPoint("TOPLEFT", 14, -46)
    help:SetPoint("TOPRIGHT", -14, -46)
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)
    help:SetHeight(24)
    frame.filename = label(frame, "", 12, Theme.dim)
    frame.filename:SetPoint("TOPLEFT", 14, -76)
    frame.filename:SetPoint("TOPRIGHT", -14, -76)
    frame.filename:SetJustifyH("LEFT")
    frame.filename:SetWordWrap(true)
    frame.filename:SetHeight(24)
    local background = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    background:SetPoint("TOPLEFT", 14, -110)
    background:SetPoint("BOTTOMRIGHT", -14, 54)
    panel(background, Theme.inset)
    local scroll = CreateFrame("ScrollFrame", nil, background, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(Theme.font, 13, Theme.fontFlags)
    edit:SetTextColor(unpack(Theme.text))
    edit:SetMaxLetters(0)
    edit:SetWidth(532)
    edit:SetHeight(150)
    edit:SetScript("OnEscapePressed", function() frame:Hide() end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then self:SetText(frame.csv); self:HighlightText() end
    end)
    scroll:SetScrollChild(edit)
    scroll:SetScript("OnSizeChanged", function(_, width) edit:SetWidth(math.max(120, width)) end)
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
    exportWindow.scroll:SetVerticalScroll(0)
    exportWindow:Show()
    exportWindow.edit:SetCursorPosition(0)
    exportWindow.edit:SetFocus()
    exportWindow.edit:HighlightText()
end

local function buildSettings()
    local frame = dialog("ProfitAndLossSettingsWindow", "Settings", 340, 240)
    local scaleLabel = label(frame, "Scale", 14, Theme.muted)
    scaleLabel:SetPoint("TOPLEFT", 14, -60)
    local field = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
    field:SetSize(70, 26)
    field:SetPoint("TOPRIGHT", -100, -53)
    panel(field, Theme.inset)
    field:SetAutoFocus(false)
    field:SetMaxLetters(8)
    field:SetFont(Theme.font, 14, Theme.fontFlags)
    field:SetTextColor(unpack(Theme.text))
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
    applyButton:SetPoint("TOPRIGHT", -14, -53)
    field:SetScript("OnEnterPressed", apply)
    field:SetScript("OnEscapePressed", function(self) self:ClearFocus(); Settings.Refresh() end)
    frame.scaleField = field
    frame.toggles = {
        visible = toggleRow(frame, "Show tracker", -90, function(value) api.SetVisible(value) end),
        locked = toggleRow(frame, "Lock tracker position", -124, function(value) api.SetLocked(value) end),
        minimapVisible = toggleRow(frame, "Show minimap button", -158, function(value) api.SetMinimapVisible(value) end),
    }
    frame.exportButton = button(frame, "Export history...", 180, Settings.Export)
    frame.exportButton:SetPoint("BOTTOM", 0, 14)
    frame:SetScript("OnShow", function() layout(frame); Settings.Refresh() end)
    frame:SetScript("OnHide", function() field:ClearFocus() end)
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
