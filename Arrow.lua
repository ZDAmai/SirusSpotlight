-- Original minimap-only direction indicator. Never changes the shared world-map state.
local SP=SirusSpotlight
local MEDIA="Interface\\AddOns\\SirusSpotlight\\Media\\"
SP.arrowStyles={{id="spear",name="Клин",texture="ArrowSpear"},{id="chevron",name="Шеврон",texture="ArrowChevron"},{id="kite",name="Ромб",texture="ArrowKite"}}
SP.arrowColors={{name="Бирюзовый",hex="63D1EB"},{name="Розовый",hex="FF78B7"},{name="Жёлтый",hex="FFD452"},{name="Зелёный",hex="92F66B"},{name="Фиолетовый",hex="B491FF"},{name="Белый",hex="FFFFFF"}}
local defaults={enabled=true,style="spear",size=34,inset=3,opacity=1,r=99/255,g=209/255,b=235/255}
local function clamp(n,lo,hi,otherwise)
    if type(n)~="number" or n~=n then n=otherwise end
    return math.max(lo,math.min(hi,n))
end
local function style(id)
    for _,s in ipairs(SP.arrowStyles)do if s.id==id then return s end end
    return SP.arrowStyles[1]
end
function SP:InitArrowSettings()
    local a=self.db.arrow
    if type(a)~="table" then a={};self.db.arrow=a end
    if type(a.enabled)~="boolean" then a.enabled=defaults.enabled end
    a.style=style(a.style).id
    a.size=math.floor(clamp(a.size,20,54,defaults.size)+.5)
    a.inset=math.floor(clamp(a.inset,0,24,defaults.inset)+.5)
    a.opacity=clamp(a.opacity,.25,1,defaults.opacity)
    for _,k in ipairs({"r","g","b"})do a[k]=clamp(a[k],0,1,defaults[k])end
    return a
end
function SP:ResetArrowSettings()
    self.db.arrow={}
    self:InitArrowSettings();self:RefreshArrowSettings()
end
function SP:ArrowHex()
    local a=self.db.arrow
    return string.format("%02X%02X%02X",math.floor(a.r*255+.5),math.floor(a.g*255+.5),math.floor(a.b*255+.5))
end
function SP:SetArrowColorHex(value)
    local hex=tostring(value or ""):gsub("^#","")
    if not hex:match("^%x%x%x%x%x%x$") then return false end
    local a=self.db.arrow
    a.r=tonumber(hex:sub(1,2),16)/255;a.g=tonumber(hex:sub(3,4),16)/255;a.b=tonumber(hex:sub(5,6),16)/255
    self:RefreshArrowSettings()
    return true
end
local function atan2(y,x)
    if math.atan2 then return math.atan2(y,x)end
    if x>0 then return math.atan(y/x)end
    if x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi)end
    if y>0 then return math.pi/2 elseif y<0 then return -math.pi/2 end
    return 0
end
-- Native SetRotation rotates counter-clockwise. Fallback uses inverse UV rotation.
function SP:RotateArrowTexture(texture,angle)
    if texture.SetRotation then texture:SetRotation(angle)
    else
        local c,s=math.cos(angle),math.sin(angle)
        texture:SetTexCoord(.5-.5*c+.5*s,.5-.5*s-.5*c,
            .5-.5*c-.5*s,.5-.5*s+.5*c,
            .5+.5*c+.5*s,.5+.5*s-.5*c,
            .5+.5*c-.5*s,.5+.5*s+.5*c)
    end
end
function SP:PaintArrow(texture,near,angle)
    local a=self.db.arrow
    local path=MEDIA..(near and "ArrowNear" or style(a.style).texture)
    if texture.spPath~=path then texture:SetTexture(path);texture.spPath=path;texture.spAngle=nil end
    if texture.spR~=a.r or texture.spG~=a.g or texture.spB~=a.b or texture.spOpacity~=a.opacity then
        texture:SetVertexColor(a.r,a.g,a.b,a.opacity)
        texture.spR,texture.spG,texture.spB,texture.spOpacity=a.r,a.g,a.b,a.opacity
    end
    angle=angle or 0
    if texture.spAngle~=angle then self:RotateArrowTexture(texture,angle);texture.spAngle=angle end
end
function SP:PlayerPositionForTarget(target)
    if not target or type(GetPlayerMapPosition)~="function" or type(GetCurrentMapContinent)~="function"
        or type(GetCurrentMapZone)~="function" then return end
    if self:GetPlayerRealm()~=self.dataRealm then return end
    if IsInInstance and IsInInstance() then return end
    local realZone=GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText())
    if not realZone or not self:MapZoneMatches(target.zone,realZone) then return end
    -- Coordinates in the legacy API depend on the active map. Do not call
    -- SetMapToCurrentZone / SetMapZoom on a timer: those affect other addons.
    if GetCurrentMapContinent()~=target.continent or GetCurrentMapZone()~=target.zoneIndex then return end
    if GetCurrentMapDungeonLevel and (GetCurrentMapDungeonLevel() or 0)>0 then return end
    local ok,x,y=pcall(GetPlayerMapPosition,"player")
    if not ok or type(x)~="number" or type(y)~="number" or x~=x or y~=y
        or x<0 or x>1 or y<0 or y>1 or (x==0 and y==0) then return end
    return x*100,y*100
end
-- Zone maps use a 3:2 aspect ratio. Distance is a relative map measure,
-- not metres or a shortest-path estimate.
function SP:ChooseArrowPoint(target,x,y)
    if not target or #target.points==0 then return end
    local best,bestDist
    local function dist(p)
        local dx,dy=(p.x-x)*1.5,y-p.y
        return dx*dx+dy*dy,dx,dy
    end
    local fixed=target.lockedIndex and target.points[target.lockedIndex]
    if fixed then local d,dx,dy=dist(fixed);return target.lockedIndex,dx,dy,d end
    for i,p in ipairs(target.points)do
        local d=dist(p)
        if not bestDist or d<bestDist then best,bestDist=i,d end
    end
    -- Small hysteresis keeps the arrow from flickering between nearby spawn points.
    local previous=target.currentIndex and target.points[target.currentIndex]
    if previous then
        local d=dist(previous)
        if d<=bestDist*1.10 then best=target.currentIndex end
    end
    local d,dx,dy=dist(target.points[best]);return best,dx,dy,d
end
function SP:ArrowVector(dx,dy,rotate,facing)
    if rotate then
        if type(facing)~="number" or facing~=facing then return end
        local c,s=math.cos(facing),math.sin(facing)
        dx,dy=dx*c+dy*s,-dx*s+dy*c
    end
    local len=math.sqrt(dx*dx+dy*dy)
    if len==0 then return 0,1,0 end
    return dx/len,dy/len,atan2(-dx,dy)
end
function SP:CreateMiniArrow()
    if self.miniArrow or not Minimap then return end
    local b=CreateFrame("Button","SirusSpotlightMiniArrow",Minimap);self.miniArrow=b
    b:SetFrameLevel(Minimap:GetFrameLevel()+12)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp");b:EnableMouse(true)
    b.texture=b:CreateTexture(nil,"OVERLAY");b.texture:SetAllPoints(b)
    b:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then SP:ToggleArrowSettings();return end
        local t=SP.mapTarget;if t then SP:OpenSourceMap(t.item,t.source,t.zone)end
    end)
    b:SetScript("OnEnter",function()
        local t=SP.mapTarget;if not t or not GameTooltip then return end
        local p=t.currentIndex and t.points[t.currentIndex];if not p then return end
        GameTooltip:SetOwner(b,"ANCHOR_LEFT");GameTooltip:SetText("SPOTLIGHT / "..t.item.name)
        if p.sources and SP.AddPointSourcesToTooltip then SP:AddPointSourcesToTooltip(p)else GameTooltip:AddLine(t.source.name,1,1,1)end
        GameTooltip:AddLine(string.format("%s | %.1f, %.1f",t.zone.name,p.x,p.y),.38,.82,.92)
        GameTooltip:AddLine(b.near and "Рядом с возможным местом появления" or (t.lockedIndex and "Выбранная точка" or "Ближайшая точка"),1,1,1)
        GameTooltip:AddLine("ЛКМ — карта | ПКМ — настройки",.7,.75,.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
    b:Hide()
    local driver=CreateFrame("Frame",nil,UIParent);self.arrowDriver=driver;driver.elapsed=0
    driver:SetScript("OnUpdate",function(f,elapsed)
        f.elapsed=f.elapsed+elapsed
        if f.elapsed>=.12 then f.elapsed=0;SP:UpdateMiniArrow()end
    end);driver:Hide()
end
function SP:HideMiniArrow()
    local b=self.miniArrow
    if b and b:IsShown() and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(b)then GameTooltip:Hide()end
    if b then b:Hide()end
end
function SP:UpdateMiniArrow()
    local b,a,t=self.miniArrow,self.db and self.db.arrow,self.mapTarget
    if not b or not a or not a.enabled or not t or #t.points==0 then self:HideMiniArrow();return end
    local x,y=self:PlayerPositionForTarget(t)
    if not x then self:HideMiniArrow();return end
    local index,dx,dy,d=self:ChooseArrowPoint(t,x,y)
    if not index then self:HideMiniArrow();return end
    local rotating=GetCVar and GetCVar("rotateMinimap")=="1"
    local facing=rotating and GetPlayerFacing and GetPlayerFacing()
    local ux,uy,angle=self:ArrowVector(dx,dy,rotating,facing)
    if not ux then self:HideMiniArrow();return end
    t.currentIndex=index
    local near=d<=.12*.12
    if near then ux,uy,angle=0,1,0 end
    local size=a.size
    local rx=math.max(1,Minimap:GetWidth()/2-size/2-a.inset)
    local ry=math.max(1,Minimap:GetHeight()/2-size/2-a.inset)
    -- Use an inward ellipse, even for custom square minimaps, to avoid external buttons.
    local px,py=ux*rx,uy*ry
    if b.spSize~=size then b:SetWidth(size);b:SetHeight(size);b.spSize=size end
    if b.spX~=px or b.spY~=py then
        b:ClearAllPoints();b:SetPoint("CENTER",Minimap,"CENTER",px,py);b.spX,b.spY=px,py
    end
    self:PaintArrow(b.texture,near,angle);b.near=near
    if not b:IsShown()then b:Show()end
end
function SP:RefreshMiniArrow()
    if not self.miniArrow then return end
    local a,t=self.db and self.db.arrow,self.mapTarget
    if a and a.enabled and t and #t.points>0 then self.arrowDriver:Show();self:UpdateMiniArrow()
    else self.arrowDriver:Hide();self:HideMiniArrow()end
end
