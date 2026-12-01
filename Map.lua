-- Sirus Spotlight | native Wrath world map integration.
-- Area IDs are reference metadata, NOT client map indices.
local SP=SirusSpotlight
local function normalized(s)
    return SP:Normalize(s):gsub("’","'"):gsub("‘","'"):gsub("%s+"," "):gsub("^ ",""):gsub(" $","")
end
local function matches(zone,name)
    if not name then return false end
    local n=normalized(name)
    if n==normalized(zone.name) then return true end
    for _,alias in ipairs(zone.aliases or {}) do if n==normalized(alias) then return true end end
    return false
end
function SP:MapZoneMatches(zone,name) return matches(zone,name) end
local function callList(fn,...)
    if type(fn)~="function" then return {} end
    local results={pcall(fn,...)}
    if not results[1] then return {} end
    table.remove(results,1);return results
end
function SP:GetSourceZones(src)
    return src and type(src.zones)=="table" and src.zones or {}
end
function SP:MapZoneIndex(zone)
    if type(zone)~="table" or type(zone.name)~="string" then return nil end
    for c in ipairs(callList(GetMapContinents)) do
        for z,name in ipairs(callList(GetMapZones,c)) do
            if matches(zone,name) then return c,z end
        end
    end
end
local function exactPoints(zone)
    local points={}
    -- Data from x3 only: do not display exact spawns as fact on another realm.
    if SP:GetPlayerRealm()~=SP.dataRealm or zone.instance then return points end
    for _,p in ipairs(zone.points or {})do
        if type(p.x)=="number" and type(p.y)=="number" and p.x>=0 and p.x<=100 and p.y>=0 and p.y<=100 then
            points[#points+1]=p
        end
    end
    return points
end
local function text(parent,value,font)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormalSmall")
    t:SetText(value);return t
end
local function button(parent,label,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetWidth(86);b:SetHeight(22);b:SetText(label);b:SetScript("OnClick",fn);return b
end
local function closeMap()
    if not WorldMapFrame then return end
    if type(HideUIPanel)=="function" then pcall(HideUIPanel,WorldMapFrame) end
    if WorldMapFrame:IsShown() then WorldMapFrame:Hide() end
end
function SP:ReturnFromMap()
    closeMap();self:HideMapOverlay()
    if self.RefreshMiniArrow then self:RefreshMiniArrow()end
    if self.window then self.window:Show();self:Refresh() end
end
function SP:CreateMapOverlay()
    if not WorldMapFrame or not WorldMapButton then return nil end
    if self.mapOverlay and self.mapOverlay.canvas==WorldMapButton then return self.mapOverlay end
    local canvas=WorldMapButton
    local f=CreateFrame("Frame",nil,canvas)
    f.canvas=canvas; f:SetFrameLevel(canvas:GetFrameLevel()+30)
    f:SetWidth(330);f:SetHeight(70);f:SetPoint("BOTTOMLEFT",canvas,"BOTTOMLEFT",8,8);f:EnableMouse(true)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetTexture("Interface\\Buttons\\WHITE8X8");bg:SetVertexColor(.035,.065,.085,.93);bg:SetAllPoints(f)
    f.title=text(f,"SPOTLIGHT / ЦЕЛЬ", "GameFontNormal");f.title:SetTextColor(.38,.82,.92)
    f.title:SetPoint("TOPLEFT",9,-5);f.title:SetWidth(312);f.title:SetHeight(15);f.title:SetJustifyH("LEFT")
    f.status=text(f,"");f.status:SetPoint("TOPLEFT",9,-23);f.status:SetWidth(312);f.status:SetHeight(15);f.status:SetJustifyH("LEFT")
    f.back=button(f,"Каталог",function()SP:ReturnFromMap()end);f.back:SetPoint("BOTTOMLEFT",6,4)
    f.clear=button(f,"Снять",function()SP:ClearMapTarget()end);f.clear:SetPoint("BOTTOMRIGHT",-6,4)
    f.pins={};f:Hide();self.mapOverlay=f
    -- These hooks only refresh our own controls; never change native map selection.
    if WorldMapFrame.HookScript then
        WorldMapFrame:HookScript("OnHide",function()SP:HideMapOverlay()end)
        WorldMapFrame:HookScript("OnShow",function()SP:RefreshMapOverlay()end)
    end
    if canvas.HookScript then canvas:HookScript("OnSizeChanged",function()SP:RefreshMapOverlay()end) end
    return f
end
local function makePin(canvas)
    local pin=CreateFrame("Button",nil,canvas)
    pin:SetWidth(24);pin:SetHeight(24);pin:SetFrameLevel(canvas:GetFrameLevel()+20)
    pin:EnableMouse(true);pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
    pin:SetScript("OnClick",function(self,mouse)
        local t=SP.mapTarget;if not t then return end
        if mouse=="RightButton" then SP:SetMapPoint(nil)else SP:SetMapPoint(self.mapIndex)end
    end)
    pin:SetNormalTexture("Interface\\AddOns\\SirusSpotlight\\Media\\SpotlightIcon")
    pin:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
    pin:SetScript("OnEnter",function(self)
        local t,p=SP.mapTarget,self.mapPoint
        if not t or not p or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(p.sources and t.item.name or t.source.name)
        if p.sources and SP.AddPointSourcesToTooltip then SP:AddPointSourcesToTooltip(p)end
        GameTooltip:AddLine(t.zone.name,1,1,1)
        GameTooltip:AddLine(string.format("Координаты: %.1f, %.1f",p.x,p.y),.38,.82,.92)
        GameTooltip:AddLine("ЛКМ — выбрать точку | ПКМ — ближайшая",.7,.75,.8)
        GameTooltip:AddLine("Метка из базы Sirus "..(SP.dataRealm or "?"),.7,.75,.8)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
    pin:Hide()
    return pin
end
function SP:HideMapOverlay()
    local f=self.mapOverlay;if not f then return end
    f:Hide()
    for _,pin in ipairs(f.pins)do
        if pin:IsShown() and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(pin) then GameTooltip:Hide() end
        pin:Hide()
    end
end
function SP:ClearMapTarget()
    self.mapTarget=nil;self:HideMapOverlay();if self.RefreshMiniArrow then self:RefreshMiniArrow()end
end
function SP:SetMapPoint(index)
    local t=self.mapTarget
    if not t or (index~=nil and not t.points[index]) then return false end
    t.lockedIndex=index;t.currentIndex=nil
    self:RefreshMapOverlay();if self.RefreshMiniArrow then self:RefreshMiniArrow()end
    self:Print(index and ("Выбрана точка: "..string.format("%.1f, %.1f",t.points[index].x,t.points[index].y)) or "Навигация: ближайшая точка.")
    return true
end
function SP:RefreshMapOverlay()
    local t=self.mapTarget
    if not t or not WorldMapFrame or not WorldMapFrame:IsShown() or not WorldMapButton
        or type(GetCurrentMapContinent)~="function" or type(GetCurrentMapZone)~="function"
        or GetCurrentMapContinent()~=t.continent or GetCurrentMapZone()~=t.zoneIndex then
        self:HideMapOverlay();return
    end
    -- A map floor may have different bounds; avoid showing overworld pins on a dungeon floor.
    if type(GetCurrentMapDungeonLevel)=="function" and (GetCurrentMapDungeonLevel() or 0)>0 then
        self:HideMapOverlay();return
    end
    local f=self:CreateMapOverlay();if not f then return end
    local width,height=WorldMapButton:GetWidth(),WorldMapButton:GetHeight()
    if not width or not height or width<=0 or height<=0 then self:HideMapOverlay();return end
    f.title:SetText(self:SourceStatusPrefix(t.source)..t.item.name.." — "..t.zone.name)
    local suffix=self:GetPlayerRealm()~=self.dataRealm and " | данные "..(self.dataRealm or "?") or ""
    f.status:SetText((t.mapZone and t.mapZone~=t.zone and ("Область входа: "..t.mapZone.name.." | без точки") or t.lockedIndex and ("Цель: "..string.format("%.1f, %.1f",t.points[t.lockedIndex].x,t.points[t.lockedIndex].y)) or #t.points>0 and ("Точек: "..#t.points.." | ближайшая автоматически") or "Точные координаты не подтверждены")..suffix)
    for i,p in ipairs(t.points)do
        local pin=f.pins[i]
        if not pin then pin=makePin(WorldMapButton);f.pins[i]=pin end
        pin.mapPoint=p;pin.mapIndex=i;local size=t.lockedIndex==i and 34 or (#t.points>=50 and 15 or #t.points>=20 and 19 or 24);pin:SetWidth(size);pin:SetHeight(size);pin:ClearAllPoints()
        pin:SetPoint("CENTER",WorldMapButton,"TOPLEFT",p.x/100*width,-p.y/100*height);pin:Show()
    end
    for i=#t.points+1,#f.pins do f.pins[i]:Hide() end
    f:Show()
end
function SP:OpenSourceMap(item,src,zone)
    if not item or not src or not zone then self:Print("Локация для этого источника не подтверждена.");return false end
    if not WorldMapFrame or not WorldMapButton or type(SetMapZoom)~="function" then
        self:Print("Карта мира недоступна в этом клиенте.");return false
    end
    if InCombatLockdown and InCombatLockdown() then self:Print("Открой карту после боя.");return false end
    local displayZone=zone.instance and zone.outside or zone
    local c,z=self:MapZoneIndex(displayZone)
    if not c then
        self:Print("Карта зоны «"..zone.name.."» не найдена. Название места: "..zone.name..". Возможно, это подземелье или особая зона Sirus.")
        return false
    end
    local old=self.mapTarget
    local wasShown=WorldMapFrame:IsShown()
    local target={item=item,source=src,zone=zone,mapZone=displayZone,continent=c,zoneIndex=z,points=exactPoints(zone)}
    if old and old.item==item and old.source==src and old.zone==zone and #target.points>0 then
        target.lockedIndex=old.lockedIndex and target.points[old.lockedIndex] and old.lockedIndex or nil
        target.currentIndex=old.currentIndex
    end
    self.mapTarget=target
    -- OnShow of Wrath's WorldMapFrame selects current player zone. Zoom AFTER Show.
    local ok=pcall(function()
        if not WorldMapFrame:IsShown() then
            if type(ShowUIPanel)=="function" then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show()end
        end
        if not WorldMapFrame:IsShown() then error("map not shown") end
        SetMapZoom(c,z)
        if type(GetCurrentMapContinent)=="function" and type(GetCurrentMapZone)=="function"
            and (GetCurrentMapContinent()~=c or GetCurrentMapZone()~=z) then error("zone not selected") end
    end)
    if not ok then
        self.mapTarget=old;if not wasShown then closeMap() end;self:RefreshMapOverlay();self:Print("Не удалось открыть нужную зону карты.");return false
    end
    if self.picker then self.picker:Hide() end
    if self.window then self.window:Hide() end
    self:RefreshMapOverlay();if self.RefreshMiniArrow then self:RefreshMiniArrow()end
    self:Print(zone.name..(displayZone~=zone and (" — показана внешняя зона: "..displayZone.name..". Координаты входа не подтверждены.") or #target.points>0 and (" — отмечено точек: "..#target.points) or " — показана зона, точных координат нет."))
    return true
end
function SP:ShowMapMenu(owner)
    local it,src=self:GetSelectedSource()
    local zones=self:GetSourceZones(src)
    if #zones==0 then self:Print("Для этого источника нет подтверждённой локации.");return end
    if #zones==1 then self:OpenSourceMap(it,src,zones[1]);return end
    local options={}
    for i,z in ipairs(zones)do
        local n=#(z.points or {})
        options[i]={id=i,label=z.name..(n>0 and (" | "..n.." точ.") or "")}
    end
    self:OpenMenu(owner,options,nil,function(i)SP:OpenSourceMap(it,src,zones[i])end,260,true)
end
local e=CreateFrame("Frame")
e:RegisterEvent("WORLD_MAP_UPDATE")
e:SetScript("OnEvent",function()if SP.mapTarget then SP:RefreshMapOverlay()end end)
