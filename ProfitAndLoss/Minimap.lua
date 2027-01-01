local _, ns = ...
local Theme, Display = ns.Theme, ns.Display
local MinimapButton = {}
ns.MinimapButton = MinimapButton
local api, button

function MinimapButton.Offset(angle, width, height, square)
    local radians = math.rad(angle)
    local x, y = math.cos(radians), math.sin(radians)
    local factor = square and math.max(math.abs(x), math.abs(y)) or 1
    return x / factor * (width / 2 + 9), y / factor * (height / 2 + 9)
end

function MinimapButton.RefreshTooltip(summary)
    if not button or not button.hovered then return end
    summary = summary or api.GetSummary()
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Profit & Loss", unpack(Theme.tooltipAccent))
    for _, row in ipairs({ { "Session", summary.session }, { "Today", summary.today }, { "7-day net", summary.week } }) do
        GameTooltip:AddDoubleLine(row[1], Display.Money(row[2], true, Theme.tooltipUnitColor),
            Theme.tooltipText[1], Theme.tooltipText[2], Theme.tooltipText[3],
            Theme.tooltipText[1], Theme.tooltipText[2], Theme.tooltipText[3])
    end
    GameTooltip:Show()
end

function MinimapButton.Refresh()
    if not button then return end
    local options = api.GetOptions()
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local x, y = MinimapButton.Offset(options.minimapAngle, Minimap:GetWidth(), Minimap:GetHeight(), shape == "SQUARE")
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
    button:SetShown(options.minimapVisible)
end

function MinimapButton.Initialize(controls)
    api = controls
    if button then MinimapButton.Refresh(); return end
    button = CreateFrame("Button", "ProfitAndLossMinimapButton", Minimap)
    -- Match the usual addon launcher footprint with a smaller, round icon.
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture("Interface\\AddOns\\ProfitAndLoss\\Media\\Icon.tga")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetDesaturated(true)
    Theme.Bind(border, "SetVertexColor", "muted")
    button:SetScript("OnMouseDown", function(self) self.suppressClick = false end)
    button:SetScript("OnClick", function(self, mouseButton)
        if self.suppressClick then return end
        if mouseButton == "RightButton" then api.ShowHistory() else ns.Settings.Toggle() end
    end)
    button:SetScript("OnEnter", function(self)
        border:SetVertexColor(unpack(Theme.accent))
        self.hovered = true
        MinimapButton.RefreshTooltip()
    end)
    button:SetScript("OnLeave", function(self)
        border:SetVertexColor(unpack(Theme.muted))
        self.hovered = false
        GameTooltip:Hide()
    end)
    button:SetScript("OnDragStart", function(self)
        self.suppressClick = true
        self.hovered = false
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local centerX, centerY = Minimap:GetCenter()
            if not centerX then return end
            local cursorX, cursorY = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
            api.SetMinimapAngle(angle)
            MinimapButton.Refresh()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    Minimap:HookScript("OnSizeChanged", MinimapButton.Refresh)
    MinimapButton.Refresh()
end
