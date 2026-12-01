-- Sirus Spotlight | catalog model, character state and filtering
local SP = {}
SirusSpotlight = SP
SP.version = "0.9.2"
SP.state = { category="all",subcategory=nil,leaf=nil,query="",offset=0,selected=nil,sourceIndex=1,sort="name",history={} }
-- Auction-house-like browse roots. Subcategories are derived from item metadata,
-- never from guessed item properties.
SP.categories = {
    {id="all",label="Все предметы"},
    {id="weapons",label="Оружие"},
    {id="armor",label="Броня"},
    {id="jewelry",label="Украшения"},
    {id="mounts",label="Маунты"},
    {id="pets",label="Питомцы"},
    {id="materials",label="Ресурсы"},
    {id="recipes",label="Профессии и рецепты"},
    {id="consumables",label="Расходники"},
    {id="gems",label="Самоцветы"},
    {id="other",label="Прочее"},
    {id="goals",label="Мои цели"},
}
SP.categoriesByID={}
for _,category in ipairs(SP.categories) do SP.categoriesByID[category.id]=category.label end
SP.quality={
    [0]={.62,.62,.62,"Серое"},[1]={1,1,1,"Обычное"},[2]={.12,1,0,"Необычное"},
    [3]={0,.44,.87,"Редкое"},[4]={.64,.21,.93,"Эпическое"},
    [5]={1,.5,0,"Легендарное"},[6]={.9,.8,.5,"Артефакт"},[7]={.9,.8,.5,"Наследуемое"},
}
SP.sourceKinds={{id="all",label="Любой источник"},{id="known",label="Есть сведения"},{id="drop",label="Добыча"},
{id="dungeon",label="Подземелье"},{id="raid",label="Рейд"},{id="craft",label="Крафт"},
{id="vendor",label="Торговец"},{id="quest",label="Задание"},{id="fishing",label="Рыбалка"},
{id="gather",label="Сбор"},{id="container",label="Контейнер"},{id="chest",label="Сундук"},{id="achievement",label="Достижение"},
{id="reputation",label="Репутация"},{id="event",label="Событие"},{id="currency",label="Валюта"},{id="other",label="Другое"}}
SP.sourceName={}
for _,v in ipairs(SP.sourceKinds) do SP.sourceName[v.id]=v.label end
SP.items={}; SP.itemsByID={}; SP.catalogRevision=0
local u,l={},{}
for c in string.gmatch("А Б В Г Д Е Ё Ж З И Й К Л М Н О П Р С Т У Ф Х Ц Ч Ш Щ Ъ Ы Ь Э Ю Я","%S+") do u[#u+1]=c end
for c in string.gmatch("а б в г д е ё ж з и й к л м н о п р с т у ф х ц ч ш щ ъ ы ь э ю я","%S+") do l[#l+1]=c end
function SP:Normalize(s)
    s=string.lower(tostring(s or ""))
    for i=1,#u do s=string.gsub(s,u[i],l[i]) end
    return string.gsub(s,"ё","е")
end
function SP:Print(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff63d1eb[Sirus Spotlight]|r "..msg) end
end
function SP:InitDB()
    if type(SirusSpotlightDB)~="table" then SirusSpotlightDB={} end
    self.db=SirusSpotlightDB
    if type(self.db.minimapAngle)~="number" then self.db.minimapAngle=215 end
    self.db.minimapAngle=self.db.minimapAngle%360
    if type(self.db.windowPoint)~="table" then self.db.windowPoint=nil end
    if type(self.db.goals)~="table" then self.db.goals={} end
    if type(self.db.hudPoint)~="table" then self.db.hudPoint=nil end
    if self.db.hudVisible==nil then self.db.hudVisible=false end
    if type(self.db.navExpanded)~="table" then self.db.navExpanded={equipment=true} end
    if type(self.db.hudLayoutVersion)~="number" or self.db.hudLayoutVersion<4 then
        self.db.hudPoint=nil
        self.db.hudExpanded=true
        self.db.hudLayoutVersion=4
    end
    if self.db.hudHideCompleted==nil then self.db.hudHideCompleted=true end
    self:InitGoals(); self:InitArrowSettings()
end
local function cleanLabel(value,fallback)
    if type(value)~="string" or value=="" then return fallback end
    return value
end
local function slotGroup(slot)
    local n=SP:Normalize(slot or "")
    if n=="одноручное" or n=="правая рука" then return "Одноручное" end
    if n=="двуручное" then return "Двуручное" end
    if n=="дальнобойное" or n=="дальний бой" then return "Дальнобойное" end
    if n=="левая рука" then return "Левая рука" end
    return "Тип не указан"
end
local jewelrySlots={
    ["палец"]="Кольца",["шея"]="Ожерелья",["аксессуар"]="Аксессуары",
    ["кольцо"]="Кольца",["ожерелье"]="Ожерелья",["тринкет"]="Аксессуары"
}
function SP:BrowseCategory(item)
    if not item then return "other" end
    if item.category=="armor" then
        local slot=self:Normalize(item.slot or "")
        if jewelrySlots[slot] then return "jewelry" end
    end
    return item.category or "other"
end
function SP:BrowsePath(item,overrideRoot)
    local root=overrideRoot or self:BrowseCategory(item)
    local branch,leaf
    if root=="weapons" then
        branch=slotGroup(item.slot)
        leaf=cleanLabel(item.subtype,"Другой тип")
    elseif root=="armor" then
        branch=cleanLabel(item.subtype,"Тип брони не указан")
        leaf=cleanLabel(item.slot,"Слот не указан")
    elseif root=="jewelry" then
        branch=jewelrySlots[self:Normalize(item.slot or "")] or "Другие украшения"
    elseif root=="recipes" then
        branch="Другие рецепты"
        for _,src in ipairs(item.sources or {}) do
            if src.kind=="craft" then branch=cleanLabel(src.profession,branch);break end
        end
    elseif root=="materials" then
        branch=cleanLabel(item.subtype,"Прочие ресурсы")
    elseif root=="consumables" then
        branch=cleanLabel(item.subtype,"Прочие расходники")
    elseif root=="gems" then
        branch=cleanLabel(item.subtype,"Все самоцветы")
    elseif root=="other" then
        branch=cleanLabel(item.subtype,"Прочее")
    elseif root=="mounts" then
        branch="Все маунты"
    elseif root=="pets" then
        branch="Все питомцы"
    end
    local branchID=branch and (root.."|"..self:Normalize(branch)) or nil
    local leafID=leaf and branchID and (branchID.."|"..self:Normalize(leaf)) or nil
    return root,branchID,leafID,branch,leaf
end
function SP:HasBrowseCategory(item,root)
    if root=="recipes" then
        for _,src in ipairs(item.sources or {}) do if src.kind=="craft" then return true end end
        return false
    end
    return self:BrowseCategory(item)==root
end
function SP:GetBrowseChildren(root,parentID)
    local found={}
    for _,item in ipairs(self.items) do
        if self:HasBrowseCategory(item,root) then
            local itemRoot,branchID,leafID,branchLabel,leafLabel=self:BrowsePath(item,root)
            if itemRoot==root then
                local id,label
                if parentID then
                    if branchID==parentID and leafID then id,label=leafID,leafLabel end
                else
                    if branchID then id,label=branchID,branchLabel end
                end
                if id then
                    if not found[id] then found[id]={id=id,label=label,count=0} end
                    found[id].count=found[id].count+1
                end
            end
        end
    end
    local out={}
    for _,entry in pairs(found) do out[#out+1]=entry end
    table.sort(out,function(a,b)
        local an,bn=self:Normalize(a.label),self:Normalize(b.label)
        if an==bn then return a.id<b.id end
        return an<bn
    end)
    return out
end
function SP:BrowseRootLabel(root)
    return self.categoriesByID[root] or "Каталог"
end
function SP:BrowseNodeLabel(nodeID)
    if not nodeID then return nil end
    local label=nodeID:match("([^|]+)$")
    if not label then return nil end
    -- Prefer the exact display label from the current metadata.
    for _,root in ipairs(self.categories) do
        for _,branch in ipairs(self:GetBrowseChildren(root.id,nil)) do
            if branch.id==nodeID then return branch.label end
            for _,leaf in ipairs(self:GetBrowseChildren(root.id,branch.id)) do
                if leaf.id==nodeID then return leaf.label end
            end
        end
    end
    return label
end
function SP:RegisterItems(items,defer)
    for _,item in ipairs(items or {}) do
        if type(item.id)=="number" and item.id>0 and type(item.name)=="string" and not self.itemsByID[item.id] then
            item.searchName=self:Normalize(item.name)
            local searchParts={item.name,item.subtype or "",item.slot or "",item.category or ""}
            for _,src in ipairs(item.sources or {}) do
                searchParts[#searchParts+1]=src.name or ""
                searchParts[#searchParts+1]=src.location or ""
                searchParts[#searchParts+1]=src.profession or ""
            end
            item.searchText=self:Normalize(table.concat(searchParts," "))
            item.sources=item.sources or {}
            self.items[#self.items+1]=item; self.itemsByID[item.id]=item
        end
    end
    if not defer then self:FinalizeCatalog() end
end
function SP:FinalizeCatalog()
    table.sort(self.items,function(a,b) if a.searchName==b.searchName then return a.id<b.id end return a.searchName<b.searchName end)
    self.catalogRevision=self.catalogRevision+1; self.filterCache=nil
    self.categoryCounts={all=#self.items}; self.knownCount=0
    for _,item in ipairs(self.items) do
        local root=self:BrowseCategory(item)
        self.categoryCounts[root]=(self.categoryCounts[root] or 0)+1
        if self:HasBrowseCategory(item,"recipes") then
            self.categoryCounts.recipes=(self.categoryCounts.recipes or 0)+1
        end
        if #item.sources>0 then self.knownCount=self.knownCount+1 end
    end
    self.categoryCounts.goals=self:GoalCount()
    if self.window then self:Refresh() end
end
-- Site observations are not proof that a source is live on a progression realm.
function SP:SourceAvailability(src)
    if not src then return nil end
    if src.availability=="announced-not-confirmed-live" then return "Анонс: доступность не подтверждена" end
    if src.availability=="unknown" then return "Доступность не проверена" end
    if src.availability=="unavailable" then return "Недоступно" end
    if src.availability=="confirmed" then return "Доступно" end
    return nil -- older records keep their prior presentation
end
function SP:SourceStatusPrefix(src)
    if not src then return "" end
    if src.availability=="announced-not-confirmed-live" then return "[Анонс] " end
    if src.availability=="unknown" then return "[?] " end
    if src.availability=="unavailable" then return "[Закрыто] " end
    return ""
end
function SP:ChanceText(src)
    if not src or src.chance==nil then return nil end
    return tostring(src.chance).."%"..(src.chanceScope=="container" and " в сундуке" or "")
end
function SP:CanPlanRecipe(src)
    if not src or src.kind~="craft" or src.recipeIncomplete or #(src.reagents or {})==0 then return false end
    for _,r in ipairs(src.reagents)do
        if type(r.count)~="number" or r.count<=0 then return false end
    end
    return true
end
function SP:MatchSource(item,kind)
    if not kind or kind=="all" then return true end
    if kind=="known" then return #item.sources>0 end
    for _,src in ipairs(item.sources) do if src.kind==kind then return true end end
    return false
end
function SP:FilteredItems()
    local st=self.state
    local level=UnitLevel and UnitLevel("player") or 0
    local key=table.concat({self.catalogRevision,self.goalRevision or 0,st.category,st.subcategory or "",st.leaf or "",self:Normalize(st.query),tostring(st.quality),st.sourceKind or "all",tostring(st.usable),st.sort,tostring(st.descending),level},"|")
    if self.filterCache and self.filterCache.key==key then return self.filterCache.data end
    local out={}
    local q=self:Normalize(st.query)
    local byId=q:match("^%d+$")
    for _,it in ipairs(self.items) do
        local category=st.category=="all" or (st.category=="goals" and self:GetGoal(it.id)) or self:HasBrowseCategory(it,st.category)
        local itemRoot,branchID,leafID=self:BrowsePath(it,st.category)
        if st.subcategory and branchID~=st.subcategory then category=false end
        if st.leaf and leafID~=st.leaf then category=false end
        if category and (st.quality==nil or st.quality==it.quality)
            and (not st.usable or (it.level and it.level<=level))
            and self:MatchSource(it,st.sourceKind)
            and (q=="" or (byId and tostring(it.id)==q) or (not byId and string.find(it.searchText,q,1,true))) then
            out[#out+1]=it
        end
    end
    if st.sort=="quality" or st.sort=="level" or st.sort=="ilvl" or st.descending then
        local field=st.sort
        table.sort(out,function(a,b)
            local x,y=field=="name" and a.searchName or a[field],field=="name" and b.searchName or b[field]
            if x==nil and y~=nil then return false end
            if y==nil and x~=nil then return true end
            if x==y then if a.searchName==b.searchName then return a.id<b.id end return a.searchName<b.searchName end
            local desc=st.descending==true or (st.descending==nil and field=="quality")
            if desc then return x>y else return x<y end
        end)
    end
    self.filterCache={key=key,data=out}; return out
end
function SP:SelectItem(id,remember)
    if self.picker then self.picker:Hide()end
    if not self.itemsByID[id] then return false end
    if remember and self.state.selected and self.state.selected~=id then
        local h=self.state.history; h[#h+1]=self.state.selected; if #h>50 then table.remove(h,1) end
    end
    if self.state.selected~=id then
        if self.window then self.window.previewOpenState=false;self.window.navOpen=false end
        self.state.detailsExpanded=false
        self.state.materialsExpanded=false
        self.state.sourceOffset=nil
    end
    self.state.selected=id; self.state.view="item"; self.state.sourceIndex=1; self.state.reagentPage=1
    local g=self:GetGoal(id)
    if g then
        self:SetActiveGoal(id)
        if g.sourceKey then
            for i,src in ipairs(self.itemsByID[id].sources) do
                if self:SourceKey(src)==g.sourceKey then self.state.sourceIndex=i; break end
            end
        end
    end
    local kind=self.state.sourceKind
    if kind and kind~="all" and kind~="known" then
        local sources=self.itemsByID[id].sources
        if not sources[self.state.sourceIndex] or sources[self.state.sourceIndex].kind~=kind then
            for i,src in ipairs(sources)do if src.kind==kind then self.state.sourceIndex=i;break end end
        end
    end
    if self.Refresh then self:Refresh() end
    return true
end
function SP:NavigateTo(id,remember)
    if not self.itemsByID[id] then self:Print("Для этого предмета пока нет карточки."); return end
    local st=self.state
    st.category="all"; st.subcategory=nil; st.leaf=nil; st.query=""; st.quality=nil; st.sourceKind="all"; st.usable=false; st.offset=0; st.view="item"
    if self.window and self.window.search then self.updatingSearch=true; self.window.search:SetText(""); self.updatingSearch=false end
    local list=self:FilteredItems()
    for i,v in ipairs(list) do if v.id==id then st.offset=math.max(0,i-1); break end end
    self:SelectItem(id,remember)
end
function SP:GetSelectedSource()
    local it=self.itemsByID[self.state.selected or 0]
    return it,it and it.sources[self.state.sourceIndex or 1] or nil
end
function SP:GetPlayerRealm()
    local name=GetRealmName and GetRealmName() or ""
    local n=self:Normalize(name)
    if n:find("x3",1,true) or n:find("neverest",1,true) or n:find("х3",1,true) then return "x3" end
    if n:find("x1",1,true) or n:find("soulseeker",1,true) or n:find("х1",1,true) then return "x1" end
    if n:find("x5",1,true) or n:find("х5",1,true) then return "x5" end
    return nil
end
local ev=CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent",function(self,event,addon)
    if event=="ADDON_LOADED" and addon=="SirusSpotlight" then
        SP:InitDB(); SP:CreateWindow(); SP:CreateHUD(); SP:CreateMinimapButton(); SP:CreateMiniArrow()
        SP:UpdateOwned(); SP:Refresh(); self:UnregisterEvent("ADDON_LOADED")
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE","COMPANION_UPDATE","PLAYER_LEVEL_UP"}) do self:RegisterEvent(e) end
        pcall(self.RegisterEvent,self,"GET_ITEM_INFO_RECEIVED")
    elseif event~="ADDON_LOADED" and SP.db then
        if event=="GET_ITEM_INFO_RECEIVED" then
            if SP.window and SP.window:IsShown() and SP.window.previewState=="pending" and tonumber(addon)==SP.state.selected then SP:RefreshPreview(true)end
            return
        end
        if event=="PLAYER_ENTERING_WORLD" or event=="COMPANION_UPDATE" then SP:UpdateOwned();if SP.window and SP.window:IsShown() then SP:RefreshPreview(true)end end
        if SP.window and SP.window:IsShown() then SP:Refresh() elseif SP.RefreshHUD then SP:RefreshHUD() end
    end
end)
SLASH_SIRUSSPOTLIGHT1="/spotlight"; SLASH_SIRUSSPOTLIGHT2="/sspot"
SlashCmdList.SIRUSSPOTLIGHT=function(msg)
    if not SP.window then return end
    local c=SP:Normalize(msg)
    if c=="reset" then
        SP.db.minimapAngle=215; SP.db.windowPoint=nil; SP.db.hudPoint=nil
        SP:PositionMinimapButton(); SP.window:ClearAllPoints(); SP.window:SetPoint("RIGHT",UIParent,"RIGHT",-40,0)
        SP:PositionHUD(); SP:Print("Положение сброшено.")
    elseif c=="hud" then SP:ToggleHUD()
    elseif c=="map" then
        SP.window:Show(); SP:Refresh(); SP:ShowMapMenu(SP.window.mapButton)
    elseif c=="places" then
        SP.window:Show(); SP:Refresh(); SP:OpenFarmPicker()
    elseif c=="arrow" then SP:ToggleArrowSettings()
    elseif c=="mapclear" then SP:ClearMapTarget()
    elseif c=="source" then
        local item,src=SP:GetSelectedSource()
        if item then
            SP:Print(item.name.." | ID "..item.id)
            if src then
                SP:Print(SP:SourceSummary(src)..(src.location and (" — "..src.location) or ""))
                local a=SP:SourceAvailability(src);if a then SP:Print(a) end
                if src.notes then SP:Print(src.notes)end
                if src.availabilityProvenance then SP:Print(src.availabilityProvenance)end
            end
            if src and src.provenance then SP:Print(src.provenance) elseif item.provenance then SP:Print(item.provenance) end
        else SP:Print("Сначала выбери предмет.") end
    elseif c=="goals" then
        SP.state.category="goals"; SP.state.subcategory=nil; SP.state.leaf=nil; SP.state.query=""; SP.state.offset=0; SP.state.quality=nil; SP.state.sourceKind="all"; SP.state.usable=false; SP.state.view="list";SP.state.selected=nil;SP.state.history={}
        SP.updatingSearch=true; SP.window.search:SetText(""); SP.updatingSearch=false
        SP.window:Show(); SP:Refresh()
    else SP:ToggleWindow() end
end
