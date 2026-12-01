local SP=SirusSpotlight
local rad=math.pi/180
local function atan2(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x>0 then return math.atan(y/x) end
    if x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi) end
    return y>=0 and math.pi/2 or -math.pi/2
end
function SP:PositionMinimapButton()
    local b=self.minimapButton; if not b then return end
    local angle=self.db.minimapAngle*rad
    local rx=(Minimap:GetWidth() or 140)/2+6
    local ry=(Minimap:GetHeight() or 140)/2+6
    b:ClearAllPoints()
    b:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*rx,math.sin(angle)*ry)
end
function SP:CreateMinimapButton()
    if self.minimapButton or not Minimap then return end
    local b=CreateFrame("Button","SirusSpotlightMinimapButton",Minimap)
    self.minimapButton=b; b.dragging=false
    b:SetWidth(33); b:SetHeight(33); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(Minimap:GetFrameLevel()+8)
    b:SetNormalTexture("Interface\\AddOns\\SirusSpotlight\\Media\\SpotlightIcon")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
    b:RegisterForClicks("LeftButtonUp"); b:RegisterForDrag("RightButton")
    b:SetScript("OnClick",function() if not b.dragging then SP:ToggleWindow() end end)
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT"); GameTooltip:SetText("Sirus Spotlight")
        GameTooltip:AddLine("ЛКМ — открыть каталог.",1,1,1)
        GameTooltip:AddLine("Зажми ПКМ для перемещения кнопки.",0.7,0.75,0.8)
        GameTooltip:AddLine("Настройки стрелки: /spotlight arrow",0.7,0.75,0.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart",function(self)
        self.dragging=true; GameTooltip:Hide()
        self:SetScript("OnUpdate",function()
            local mx,my=Minimap:GetCenter(); if not mx then return end
            local scale=Minimap:GetEffectiveScale()
            local x,y=GetCursorPosition()
            SP.db.minimapAngle=(atan2(y/scale-my,x/scale-mx)/rad)%360
            SP:PositionMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop",function(self)
        self:SetScript("OnUpdate",nil); self.dragging=false
    end)
    self:PositionMinimapButton()
end
