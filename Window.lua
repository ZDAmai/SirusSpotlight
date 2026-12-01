local SP=SirusSpotlight
local WHITE="Interface\\Buttons\\WHITE8X8"
local C={bg={.045,.058,.077,.99},panel={.075,.096,.125,1},line={.19,.27,.34,1},
    accent={.38,.82,.92,1},text={.9,.94,.98,1},muted={.56,.65,.72,1},
    selected={.13,.30,.36,1},hover={.13,.18,.23,1},green={.40,.88,.55,1},warning={1,.75,.33,1}}
local function color(t,c) t:SetVertexColor(c[1],c[2],c[3],c[4] or 1) end
local function fill(parent,c,layer)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND"); t:SetTexture(WHITE); t:SetAllPoints(parent); color(t,c); return t
end
local function panel(p,w,h,c)
    local f=CreateFrame("Frame",nil,p); f:SetWidth(w);f:SetHeight(h);fill(f,c or C.panel);return f
end
local function txt(p,val,font,c)
    local t=p:CreateFontString(nil,"OVERLAY",font or "GameFontNormal"); t:SetText(val or "")
    c=c or C.text;t:SetTextColor(c[1],c[2],c[3],c[4] or 1);return t
end
local function tint(t,c) t:SetTextColor(c[1],c[2],c[3],c[4] or 1) end
local function btn(p,label,w,h,fn)
    local b=CreateFrame("Button",nil,p); b:SetWidth(w);b:SetHeight(h);b.bg=fill(b,C.panel)
    b.label=txt(b,label,"GameFontNormalSmall");b.label:SetPoint("CENTER")
    b:SetScript("OnEnter",function(self) color(self.bg,C.hover) end)
    b:SetScript("OnLeave",function(self) color(self.bg,self.active and C.selected or C.panel) end)
    if fn then b:SetScript("OnClick",fn) end; return b
end
local function active(b,v) b.active=not not v;color(b.bg,v and C.selected or C.panel) end
local function show(b,v) if v then b:Show() else b:Hide() end end
local function enable(b,v) if v then b:Enable() else b:Disable() end end
local nativeBtn,nativeActive
local function icon(id)
    if type(GetItemIcon)=="function" then
        local ok,t=pcall(GetItemIcon,id); if ok and t then return t end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function hoverItem(b,id)
    if not id then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    local ok=false
    if GameTooltip.SetHyperlink then ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..id..":0:0:0:0:0:0:0") end
    if not ok then GameTooltip:SetText(SP.itemsByID[id] and SP.itemsByID[id].name or ("ID "..id)) end
    GameTooltip:Show()
end
local function attachIcon(row,sz)
    local t=row:CreateTexture(nil,"ARTWORK");t:SetWidth(sz);t:SetHeight(sz);t:SetPoint("LEFT",5,0);row.icon=t
end
local function drag(frame,handle,dbkey)
    frame:SetMovable(true);frame:SetClampedToScreen(true);handle:EnableMouse(true);handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart",function() frame:StartMoving() end)
    handle:SetScript("OnDragStop",function() frame:StopMovingOrSizing();local p,_,rp,x,y=frame:GetPoint();SP.db[dbkey]={p,rp,x,y} end)
end
local validPoint={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
local function place(f,point,defaultPoint,x,y)
    f:ClearAllPoints()
    if type(point)=="table" and validPoint[point[1]] and validPoint[point[2]] and type(point[3])=="number" and type(point[4])=="number" then
        f:SetPoint(point[1],UIParent,point[2],point[3],point[4])
    else f:SetPoint(defaultPoint or "CENTER",UIParent,defaultPoint or "CENTER",x or 0,y or 0) end
end
local function changed(resetSelection)
    SP:HideMenu();if SP.picker then SP.picker:Hide()end;SP.state.offset=0
    if resetSelection then
        SP.state.selected=nil;SP.state.sourceIndex=1;SP.state.reagentPage=1
        SP.state.detailsExpanded=false;SP.state.materialsExpanded=false
    end
    SP:Refresh()
end
local qualLabels={[0]="Серое",[1]="Белое",[2]="Зелёное",[3]="Синее",[4]="Эпик",[5]="Легенд.",[6]="Арт.",[7]="Наслед."}
local sortLabels={name="По имени",level="По уровню",quality="По редкости",ilvl="По iLvl"}
function SP:HideMenu()
    if self.menu then self.menu:Hide(); self.menu.owner=nil end
end
function SP:OpenMenu(owner,options,selected,onPick,width,alignRight)
    if self.menu and self.menu:IsShown() and self.menu.owner==owner then self:HideMenu();return end
    local menu=self.menu
    if not menu then
        menu=CreateFrame("Frame",nil,self.window);self.menu=menu
        menu:SetFrameStrata("DIALOG");menu:SetFrameLevel(self.window:GetFrameLevel()+30);menu:EnableMouse(true)
        menu:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
        menu:SetBackdropColor(.02,.02,.02,.96);menu:SetBackdropBorderColor(.45,.45,.45,.9);menu.rows={}
    end
    menu.owner=owner;menu:ClearAllPoints()
    local upward=owner==self.window.mapButton
    if upward then menu:SetPoint("BOTTOMRIGHT",owner,"TOPRIGHT",0,3)
    else menu:SetPoint(alignRight and "TOPRIGHT" or "TOPLEFT",owner,alignRight and "BOTTOMRIGHT" or "BOTTOMLEFT",0,-3)end
    menu:SetWidth(width);menu:SetHeight(#options*24+8)
    for i,opt in ipairs(options)do
        local row=menu.rows[i]
        if not row then
            row=nativeBtn(menu,"",width-8,23);menu.rows[i]=row
            row.label:ClearAllPoints();row.label:SetPoint("LEFT",6,0)
            row:SetPoint("TOPLEFT",4,-4-(i-1)*24)
        end
        row:SetWidth(width-8);row.label:SetText(opt.label);tint(row.label,opt.color or C.text)
        nativeActive(row,opt.id==selected)
        local value=opt.id
        row:SetScript("OnClick",function()SP:HideMenu();onPick(value)end)
        row:Show()
    end
    for i=#options+1,#menu.rows do menu.rows[i]:Hide()end
    menu:Show()
end
-- Compact, native-looking WoW 3.3.5 interface helpers.
nativeBtn=function(p,label,w,h,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    b:SetWidth(w);b:SetHeight(h)
    b.label=txt(b,label or "","GameFontNormalSmall")
    b.label:SetPoint("CENTER")
    b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",function(self) if self.label then tint(self.label,{1,.82,.35,1}) end end)
    b:SetScript("OnLeave",function(self) if self.label then tint(self.label,self.active and C.accent or C.text) end end)
    return b
end
nativeActive=function(b,v)
    b.active=not not v
    if b.label then tint(b.label,v and C.accent or C.text) end
end

-- Ledger: original multi-pane layout, using the client's standard controls.
local LED={background={.09,.075,.05,1},inset={.05,.045,.038,1},border={.49,.37,.20,1},
    gold={1,.80,.36,1},row={.11,.095,.073,1},alt={.075,.067,.053,1},selected={.27,.20,.09,1},hover={.19,.15,.09,1}}
local function inset(p,w,h,x,y)
    local f=panel(p,w,h,LED.inset)
    f:SetPoint("TOPLEFT",x,y)
    f:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
    f:SetBackdropBorderColor(unpack(LED.border))
    return f
end
local function label(p,s,x,y,width,h,font,c)
    local f=txt(p,s,font or "GameFontNormalSmall",c or C.text)
    f:SetPoint("TOPLEFT",x,y);if width then f:SetWidth(width)end
    if h then f:SetHeight(h)end;f:SetJustifyH("LEFT");f:SetJustifyV("TOP")
    return f
end
local function quietRow(p,w,h,fn)
    local b=CreateFrame("Button",nil,p);b:SetWidth(w);b:SetHeight(h)
    b.bg=fill(b,LED.row)
    b.label=label(b,"",8,-5,w-16,h-8,"GameFontNormalSmall")
    b.base=LED.row
    b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",function(self)color(self.bg,LED.hover)end)
    b:SetScript("OnLeave",function(self)color(self.bg,self.active and LED.selected or self.base);GameTooltip:Hide()end)
    return b
end
local function rowActive(b,v,alternate)
    b.active=not not v;b.base=alternate and LED.alt or LED.row
    color(b.bg,b.active and LED.selected or b.base)
end
local lootKinds={drop=true,dungeon=true,raid=true,fishing=true,gather=true,container=true,chest=true}
function SP:AcquisitionGroup(src)
    if not src then return nil end
    return src.kind=="craft" and "craft" or lootKinds[src.kind] and "loot" or "other"
end
function SP:AcquisitionGroups(it)
    local groups={craft={},loot={},other={}}
    for i,src in ipairs(it and it.sources or {})do
        local group=groups[self:AcquisitionGroup(src)]
        group[#group+1]={index=i,src=src}
    end
    return groups
end
function SP:PickAcquisition(index)
    local it=self:GetSelectedSource()
    if not it or not it.sources[index] then return end
    self:HideMenu();self.state.sourceIndex=index;self.state.reagentPage=1;self.state.sourceOffset=nil
    self.state.detailsExpanded=false;self.state.materialsExpanded=false
    self:ChooseGoalSource(it.id,it.sources[index]);self:Refresh()
end
function SP:SelectBrowseNode(e)
    local st=self.state
    st.category=e.root;st.subcategory=e.branch;st.leaf=e.leaf
    st.query="";st.quality=nil;st.sourceKind="all";st.usable=false;st.offset=0;st.selected=nil
    st.view="list";st.history={};st.sourceIndex=1
    self.updatingSearch=true;self.window.search:SetText("");self.updatingSearch=false
    self:HideMenu();if self.picker then self.picker:Hide()end
    self:Refresh()
end
function SP:BrowseTree()
    local st=self.state;local nodes={}
    for _,root in ipairs(self.categories)do
        local entry={root=root.id,label=root.label,depth=0,count=root.id=="goals" and self:GoalCount() or (self.categoryCounts[root.id] or 0)}
        nodes[#nodes+1]=entry
        if st.category==root.id and root.id~="all" and root.id~="goals" then
            local branches=self:GetBrowseChildren(root.id,nil);entry.expanded=#branches>0
            for _,branch in ipairs(branches)do
                local b={root=root.id,branch=branch.id,label=branch.label,depth=1,count=branch.count}
                nodes[#nodes+1]=b
                if st.subcategory==branch.id then
                    local leaves=self:GetBrowseChildren(root.id,branch.id);b.expanded=#leaves>0
                    for _,leaf in ipairs(leaves)do nodes[#nodes+1]={root=root.id,branch=branch.id,leaf=leaf.id,label=leaf.label,depth=2,count=leaf.count}end
                end
            end
        end
    end
    return nodes
end
function SP:RefreshTree()
    local w,st=self.window,self.state
    local tree=self:BrowseTree();local count=#tree;local size=#w.navRows
    local key=st.category..(st.subcategory or "")..(st.leaf or "")
    local selectedIndex=1
    for i,e in ipairs(tree)do if e.root==st.category and e.branch==st.subcategory and e.leaf==st.leaf then selectedIndex=i end end
    local offset=math.max(0,math.min(st.navOffset or 0,math.max(0,count-size)))
    if w.treeKey~=key then
        if selectedIndex<=offset then offset=selectedIndex-1 elseif selectedIndex>offset+size then offset=selectedIndex-size end
        w.treeKey=key
    end
    st.navOffset=offset
    w.homeButtons={}
    for i,b in ipairs(w.navRows)do
        local e=tree[offset+i];b.entry=e
        if e then
            local activeNode=e.root==st.category and e.branch==st.subcategory and e.leaf==st.leaf
            local prefix=e.depth==0 and (e.expanded and "- " or e.count>0 and "+ " or "  ") or e.depth==1 and (e.expanded and "- " or "  ") or "  "
            if e.root=="all" or e.root=="goals" then prefix="" end
            b.label:ClearAllPoints();b.label:SetPoint("LEFT",8+e.depth*12,0);b.label:SetWidth(142-e.depth*12)
            b.label:SetText(prefix..e.label);tint(b.label,activeNode and LED.gold or C.text)
            b.meta:SetText(tostring(e.count));rowActive(b,activeNode,i%2==0);b:Show()
            if e.depth==0 then w.homeButtons[e.root]=b end
        else b:Hide()end
    end
    w.navPage:SetText(string.format("%d–%d / %d",offset+1,math.min(count,offset+size),count))
    enable(w.navPrev,offset>0);enable(w.navNext,offset+size<count)
end
local visibleEquip={INVTYPE_HEAD=true,INVTYPE_SHOULDER=true,INVTYPE_BODY=true,INVTYPE_CHEST=true,INVTYPE_ROBE=true,
    INVTYPE_WAIST=true,INVTYPE_LEGS=true,INVTYPE_FEET=true,INVTYPE_WRIST=true,INVTYPE_HAND=true,INVTYPE_CLOAK=true,
    INVTYPE_TABARD=true,INVTYPE_WEAPON=true,INVTYPE_2HWEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true,
    INVTYPE_SHIELD=true,INVTYPE_HOLDABLE=true,INVTYPE_RANGED=true,INVTYPE_RANGEDRIGHT=true,INVTYPE_THROWN=true}
function SP:GetPreviewLink(it)
    if not it or (it.category~="armor" and it.category~="weapons") then return nil,"notwearable" end
    if self:BrowseCategory(it)=="jewelry" then return nil,"notwearable" end
    if type(GetItemInfo)~="function" then return nil,"unavailable" end
    local ok,name,link,_,_,_,_,_,_,loc=pcall(GetItemInfo,it.id)
    if not ok or not name or type(link)~="string" then return nil,"pending" end
    if type(IsDressableItem)=="function" then
        local good,allowed=pcall(IsDressableItem,link)
        if good and not allowed then return nil,"notwearable" end
        if good and allowed then return link end
    end
    if visibleEquip[loc] then return link end
    return nil,"notwearable"
end
function SP:RefreshPreview(force)
    local w=self.window; if not w then return end
    local it=self:GetSelectedSource();local id=it and it.id
    if not force and w.previewID==id and w.previewState~=nil then return end
    w.previewID=id;w.previewLink=nil;w.previewAngle=0;w.previewState="none"
    local m=w.previewModel
    if m then m:Hide();if m.ClearModel then pcall(m.ClearModel,m)end end
    if w.companionModel then w.companionModel:Hide();if w.companionModel.ClearModel then pcall(w.companionModel.ClearModel,w.companionModel)end end
    w.previewIcon:SetTexture(id and icon(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    show(w.previewIcon,true);enable(w.previewNative,false);enable(w.previewLeft,false);enable(w.previewRight,false)
    if not it then w.previewText:SetText("Выбери предмет в списке.");return end
    local link,reason=self:GetPreviewLink(it)
    w.previewLink=link;enable(w.previewNative,link~=nil and type(DressUpItemLink)=="function")
    if link and m and type(m.SetUnit)=="function" and type(m.TryOn)=="function" then
        local ok=pcall(function()
            m:SetUnit("player")
            if m.SetCamera then pcall(m.SetCamera,m,0)end
            if m.Undress then m:Undress()end
            m:TryOn(link)
            if m.SetFacing then m:SetFacing(0)end
        end)
        if ok then
            m:Show();w.previewState="wearable";show(w.previewIcon,false)
            w.previewText:SetText("Примерка на персонаже")
            enable(w.previewLeft,type(m.SetFacing)=="function");enable(w.previewRight,type(m.SetFacing)=="function")
            return
        end
    end
    if (it.category=="mounts" or it.category=="pets") and w.companionModel then
        local cm=w.companionModel
        -- Only use explicit model metadata or the client's own known companion ID.
        local creature=it.creatureID
        if not creature and it.spellID and type(GetNumCompanions)=="function" and type(GetCompanionInfo)=="function" then
            local kind=it.category=="mounts" and "MOUNT" or "CRITTER"
            local ok,n=pcall(GetNumCompanions,kind)
            if ok and type(n)=="number" then for i=1,n do
                local good,cid,_,spell=pcall(GetCompanionInfo,kind,i)
                if good and spell==it.spellID and type(cid)=="number" and cid>0 then creature=cid;break end
            end end
        end
        local ok=false
        if it.displayID and type(cm.SetDisplayInfo)=="function" then ok=pcall(cm.SetDisplayInfo,cm,it.displayID)
        elseif creature and type(cm.SetCreature)=="function" then ok=pcall(cm.SetCreature,cm,creature)end
        if ok then
            cm:Show();w.previewState="companion";show(w.previewIcon,false)
            w.previewText:SetText("Модель спутника (если доступна)")
            enable(w.previewLeft,type(cm.SetFacing)=="function");enable(w.previewRight,type(cm.SetFacing)=="function")
            return
        end
    end
    w.previewState=reason or "unavailable"
    w.previewText:SetText(reason=="pending" and "Данные модели ещё не загружены. Нажми «Обновить»." or
        link and "Встроенная модель недоступна. Попробуй примерочную." or
        "Внешний вид недоступен. Показана иконка предмета.")
end
function SP:RotatePreview(delta)
    local w=self.window
    local m=w.previewState=="wearable" and w.previewModel or w.previewState=="companion" and w.companionModel
    if m and m.SetFacing then w.previewAngle=(w.previewAngle+delta)%(2*math.pi);pcall(m.SetFacing,m,w.previewAngle)end
end

function SP:SortLedger(field)
    local st=self.state
    if st.sort==field then
        local current=st.descending==true or (st.descending==nil and field=="quality")
        st.descending=not current
    else st.sort=field;st.descending=field=="quality"end
    st.offset=0;self:Refresh()
end
function SP:CreateWindow()
    if self.window then return end
    local W,H=1160,740
    local w=CreateFrame("Frame","SirusSpotlightWindow",UIParent);self.window=w
    w:SetWidth(W);w:SetHeight(H);w:SetFrameStrata("DIALOG");w:SetClampedToScreen(true);w:EnableMouse(true)
    w:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=18,insets={left=5,right=5,top=5,bottom=5}})
    w:SetBackdropColor(unpack(LED.background));w:SetBackdropBorderColor(unpack(LED.border))
    local function fit()w:SetScale(math.min(1,math.max(.1,(UIParent:GetWidth()-24)/W),math.max(.1,(UIParent:GetHeight()-24)/H)))end
    fit()
    local header=panel(w,W-22,34,LED.row);header:SetPoint("TOPLEFT",11,-10);drag(w,header,"windowPoint")
    label(header,"Sirus Spotlight  |  Каталог добычи",12,-8,520,22,"GameFontNormalLarge",LED.gold)
    nativeBtn(header,"Закрыть",88,24,function()w:Hide()end):SetPoint("RIGHT",-6,0)
    w.hudButton=nativeBtn(header,"Трекер",88,24,function()SP:ToggleHUD()end);w.hudButton:SetPoint("RIGHT",-190,0)
    w.arrowButton=nativeBtn(header,"Стрелка",88,24,function()SP:ToggleArrowSettings()end);w.arrowButton:SetPoint("RIGHT",-98,0)
    w.worldLabel=label(w,"",18,-713,560,16,"GameFontNormalSmall",C.muted)
    w.footer=txt(w,"","GameFontNormalSmall",C.muted);w.footer:SetPoint("BOTTOMRIGHT",-18,12)

    -- Persistent navigation tree: one click filters the list; branches expand in place.
    local nav=inset(w,206,651,18,-51)
    label(nav,"КАТЕГОРИИ",10,-9,180,18,"GameFontNormal",LED.gold)
    w.navRows={}
    for i=1,20 do
        local b=quietRow(nav,194,29,function(self)if self.entry then SP:SelectBrowseNode(self.entry)end end)
        b:SetPoint("TOPLEFT",6,-34-(i-1)*29)
        b.meta=txt(b,"","GameFontNormalSmall",C.muted);b.meta:SetPoint("RIGHT",-6,0);b.meta:SetWidth(31);b.meta:SetJustifyH("RIGHT")
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d)SP.state.navOffset=(SP.state.navOffset or 0)-d;SP:RefreshTree()end)
        w.navRows[i]=b
    end
    w.navPrev=nativeBtn(nav,"<",35,22,function()SP.state.navOffset=(SP.state.navOffset or 0)-#w.navRows;SP:RefreshTree()end);w.navPrev:SetPoint("BOTTOMLEFT",7,7)
    w.navNext=nativeBtn(nav,">",35,22,function()SP.state.navOffset=(SP.state.navOffset or 0)+#w.navRows;SP:RefreshTree()end);w.navNext:SetPoint("BOTTOMRIGHT",-7,7)
    w.navPage=txt(nav,"","GameFontNormalSmall",C.muted);w.navPage:SetPoint("BOTTOM",0,12)

    -- Search, filters and auction-like table.
    local search=CreateFrame("EditBox","SirusSpotlightSearch",w,"InputBoxTemplate");w.search=search
    search:SetWidth(300);search:SetHeight(26);search:SetPoint("TOPLEFT",239,-56);search:SetAutoFocus(false);search:SetMaxLetters(80)
    w.hint=txt(w,"Название, ID, босс, локация","GameFontDisableSmall",C.muted);w.hint:SetPoint("LEFT",search,"LEFT",5,0)
    search:SetScript("OnEditFocusGained",function()w.hint:Hide()end)
    search:SetScript("OnEditFocusLost",function(self)show(w.hint,self:GetText()=="")end)
    search:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    search:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    search:SetScript("OnTextChanged",function(self)
        if SP.updatingSearch then return end
        SP.state.query=self:GetText() or "";SP.state.history={};changed(true)
        if SP.state.query~="" then w.hint:Hide()end
    end)
    w.clearSearch=nativeBtn(w,"Сброс",65,25,function()
        local st=SP.state;st.query="";st.quality=nil;st.sourceKind="all";st.usable=false
        SP.updatingSearch=true;search:SetText("");SP.updatingSearch=false;changed(true)
    end);w.clearSearch:SetPoint("TOPLEFT",548,-56)
    w.quality=nativeBtn(w,"Редкость",124,25,function()
        local options={{id="all",label="Все качества"}}
        for q=0,7 do options[#options+1]={id=q,label=SP.quality[q][4],color=SP.quality[q]}end
        SP:OpenMenu(w.quality,options,SP.state.quality==nil and "all" or SP.state.quality,function(v)SP.state.quality=v~="all" and v or nil;changed(true)end,150)
    end);w.quality:SetPoint("TOPLEFT",619,-56)
    w.sourceFilter=nativeBtn(w,"Источник",145,25,function()
        SP:OpenMenu(w.sourceFilter,SP.sourceKinds,SP.state.sourceKind or "all",function(v)SP.state.sourceKind=v;changed(true)end,178,true)
    end);w.sourceFilter:SetPoint("TOPLEFT",749,-56)
    w.sort=nativeBtn(w,"Имя",112,25,function()
        SP:OpenMenu(w.sort,{{id="name",label="По имени"},{id="level",label="По уровню"},{id="quality",label="По редкости"},{id="ilvl",label="По iLvl"}},SP.state.sort,function(v)SP.state.sort=v;SP.state.descending=nil;SP.state.offset=0;SP:Refresh()end,140,true)
    end);w.sort:SetPoint("TOPLEFT",900,-56)
    w.usable=nativeBtn(w,"Мой уровень",126,25,function()SP.state.usable=not SP.state.usable;changed(true)end);w.usable:SetPoint("TOPLEFT",1018,-56)
    local list=inset(w,584,353,234,-87)
    w.categoryTitle=label(list,"Все предметы",10,-8,400,19,"GameFontNormal",LED.gold)
    w.resultLabel=txt(list,"","GameFontNormalSmall",C.muted);w.resultLabel:SetPoint("TOPRIGHT",-9,-10)
    local heading=panel(list,568,22,LED.row);heading:SetPoint("TOPLEFT",8,-29)
    w.columns={}
    for _,def in ipairs({{"name","Предмет",3,326},{"level","Ур.",330,49},{"ilvl","iLvl",379,50}})do
        local key,title=def[1],def[2]
        local b=quietRow(heading,def[4],21,function()SP:SortLedger(key)end);b:SetPoint("TOPLEFT",def[3],0)
        b.label:SetText(title);b.baseTitle=title;w.columns[key]=b
        tint(b.label,LED.gold)
    end
    label(heading,"Получение",433,-4,126,17,nil,LED.gold)
    w.rows={}
    for i=1,9 do
        local b=quietRow(list,568,28,function(self)
            if not self.item then return end
            if type(IsShiftKeyDown)=="function" and IsShiftKeyDown() and type(ChatEdit_InsertLink)=="function" and type(GetItemInfo)=="function" then
                local _,link=GetItemInfo(self.item.id);if link then ChatEdit_InsertLink(link);return end
            end
            SP:HideMenu();SP:SelectItem(self.item.id,true)
            if type(IsControlKeyDown)=="function" and IsControlKeyDown() and SP.window.previewLink and type(DressUpItemLink)=="function" then pcall(DressUpItemLink,SP.window.previewLink)end
        end)
        b:SetPoint("TOPLEFT",8,-53-(i-1)*29);attachIcon(b,24)
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",35,0);b.label:SetWidth(294);b.label:SetHeight(24);b.label:SetJustifyV("MIDDLE")
        b.level=label(b,"",335,-7,44,18);b.ilvl=label(b,"",383,-7,44,18)
        b.meta=label(b,"",433,-7,128,18);b.meta:SetJustifyH("LEFT")
        b:SetScript("OnEnter",function(self)color(self.bg,LED.hover);if self.item then hoverItem(self,self.item.id)end end)
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d)SP.state.offset=SP.state.offset-d;SP:Refresh()end)
        w.rows[i]=b
    end
    w.empty=label(list,"Ничего не найдено.",18,-90,548,50,"GameFontNormal",C.muted)
    w.prev=nativeBtn(list,"<",38,22,function()SP.state.offset=SP.state.offset-#w.rows;SP:Refresh()end);w.prev:SetPoint("BOTTOMLEFT",8,8)
    w.nextb=nativeBtn(list,">",38,22,function()SP.state.offset=SP.state.offset+#w.rows;SP:Refresh()end);w.nextb:SetPoint("BOTTOMRIGHT",-8,8)
    w.page=txt(list,"","GameFontNormalSmall",C.muted);w.page:SetPoint("BOTTOM",0,13)
    w.backButton=nativeBtn(list,"Назад к предмету",134,22,function()
        local id=table.remove(SP.state.history)
        if id and SP.itemsByID[id] then SP:NavigateTo(id,false)end
    end);w.backButton:SetPoint("BOTTOMLEFT",50,8)

    -- Dedicated preview; never fake a creature appearance from an item/spell ID.
    local preview=inset(w,316,353,828,-87)
    label(preview,"ПРЕДПРОСМОТР",10,-8,290,18,"GameFontNormal",LED.gold)
    w.itemIcon=preview:CreateTexture(nil,"ARTWORK");w.itemIcon:SetWidth(36);w.itemIcon:SetHeight(36);w.itemIcon:SetPoint("TOPLEFT",10,-33)
    w.itemName=label(preview,"Выбери предмет",54,-33,250,34,"GameFontNormal")
    w.itemMeta=label(preview,"",10,-75,296,30,nil,C.muted)
    local stage=inset(preview,294,181,11,-108)
    w.previewIcon=stage:CreateTexture(nil,"ARTWORK");w.previewIcon:SetWidth(78);w.previewIcon:SetHeight(78);w.previewIcon:SetPoint("CENTER")
    local function makeModel(kind)
        local ok,m=pcall(CreateFrame,kind,nil,stage)
        if not ok or not m then return nil end
        m:SetPoint("TOPLEFT",4,-4);m:SetPoint("BOTTOMRIGHT",-4,4);m:Hide();return m
    end
    w.previewModel=makeModel("DressUpModel");w.companionModel=makeModel("PlayerModel")
    w.previewText=label(preview,"",11,-292,295,31,nil,C.muted)
    w.previewLeft=nativeBtn(preview,"<",30,22,function()SP:RotatePreview(-math.pi/6)end);w.previewLeft:SetPoint("BOTTOMLEFT",10,8)
    w.previewRight=nativeBtn(preview,">",30,22,function()SP:RotatePreview(math.pi/6)end);w.previewRight:SetPoint("LEFT",w.previewLeft,"RIGHT",3,0)
    w.previewReload=nativeBtn(preview,"Обновить",80,22,function()SP:RefreshPreview(true)end);w.previewReload:SetPoint("LEFT",w.previewRight,"RIGHT",5,0)
    w.previewNative=nativeBtn(preview,"Примерочная",118,22,function()if w.previewLink and type(DressUpItemLink)=="function" then pcall(DressUpItemLink,w.previewLink)end end);w.previewNative:SetPoint("LEFT",w.previewReload,"RIGHT",5,0)

    -- All actual acquisition paths visible in a single lower pane.
    local acquire=inset(w,910,252,234,-450);w.acquire=acquire
    label(acquire,"КАК ПОЛУЧИТЬ",10,-9,200,20,"GameFontNormal",LED.gold)
    w.acquireEmpty=label(acquire,"Выбери предмет, чтобы увидеть его источники.",10,-42,885,75,"GameFontNormal",C.muted)
    w.groupButtons={}
    for i,def in ipairs({{"craft","Скрафтить"},{"loot","Добыть / выбить"},{"other","Другие способы"}})do
        local key,title=def[1],def[2]
        local b=nativeBtn(acquire,title,142,24,function()
            local it=SP:GetSelectedSource();local a=SP:AcquisitionGroups(it)[key]
            if #a>0 then SP:PickAcquisition(a[1].index)end
        end)
        b:SetPoint("TOPLEFT",10+(i-1)*147,-31);b.baseTitle=title;w.groupButtons[key]=b
    end
    w.srcPicker=nativeBtn(acquire,"Все источники",127,24,function()SP:OpenSourcePicker()end);w.srcPicker:SetPoint("TOPLEFT",453,-31)
    w.farmButton=nativeBtn(acquire,"Все места",112,24,function()SP:OpenFarmPicker()end);w.farmButton:SetPoint("TOPRIGHT",-10,-31)
    w.mapButton=nativeBtn(acquire,"Карта",93,24,function()SP:ShowMapMenu(w.mapButton)end);w.mapButton:SetPoint("RIGHT",w.farmButton,"LEFT",-5,0)
    w.sourceRows={}
    for i=1,4 do
        local b=quietRow(acquire,360,29,function(self)if self.entry then SP:PickAcquisition(self.entry.index)end end)
        b:SetPoint("TOPLEFT",10,-62-(i-1)*30);b.label:SetWidth(343);b.label:SetHeight(15)
        b.sub=label(b,"",8,-17,343,15,nil,C.muted)
        b:SetScript("OnEnter",function(self)
            color(self.bg,LED.hover)
            if self.entry then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(SP:SourceSummary(self.entry.src));GameTooltip:AddLine(self.entry.src.location or self.entry.src.profession or "",1,1,1,true);GameTooltip:Show()end
        end)
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d)SP.state.sourceOffset=(SP.state.sourceOffset or 0)-d;SP:RefreshSources(true)end)
        w.sourceRows[i]=b
    end
    w.srcPrev=nativeBtn(acquire,"<",35,20,function()SP.state.sourceOffset=(SP.state.sourceOffset or 0)-4;SP:RefreshSources(true)end);w.srcPrev:SetPoint("TOPLEFT",10,-184)
    w.srcNext=nativeBtn(acquire,">",35,20,function()SP.state.sourceOffset=(SP.state.sourceOffset or 0)+4;SP:RefreshSources(true)end);w.srcNext:SetPoint("TOPLEFT",335,-184)
    w.sourceLabel=txt(acquire,"","GameFontNormalSmall",C.muted);w.sourceLabel:SetPoint("TOPLEFT",52,-188)
    w.sourceSummary=label(acquire,"",380,-62,506,30,"GameFontNormal",LED.gold)
    w.detailsToggle=nativeBtn(acquire,"Сведения",91,21,function()SP.state.detailsExpanded=true;SP.state.materialsExpanded=false;SP:Refresh()end);w.detailsToggle:SetPoint("TOPLEFT",380,-95)
    w.materialToggle=nativeBtn(acquire,"Материалы",120,21,function()SP.state.materialsExpanded=true;SP.state.detailsExpanded=false;SP:Refresh()end);w.materialToggle:SetPoint("LEFT",w.detailsToggle,"RIGHT",5,0)
    local scroll=CreateFrame("ScrollFrame","SirusSpotlightDetailsScroll",acquire,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",380,-121);scroll:SetWidth(501);scroll:SetHeight(83)
    local child=CreateFrame("Frame",nil,scroll);child:SetWidth(482);child:SetHeight(83);scroll:SetScrollChild(child)
    w.detailBody=label(child,"",0,0,478,nil,"GameFontNormalSmall",C.text)
    local ok,boss=pcall(CreateFrame,"PlayerModel",nil,child)
    if ok and boss then w.bossModel=boss;boss:SetWidth(80);boss:SetHeight(80);boss:SetPoint("TOPRIGHT");boss:Hide()end
    w.detailChild=child;w.detailScroll=scroll
    w.reagents={}
    for i=1,4 do
        local b=quietRow(acquire,495,20,function(self)if self.reagent then SP:NavigateTo(self.reagent.id,true)end end)
        b:SetPoint("TOPLEFT",380,-120-(i-1)*21);attachIcon(b,17)
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",28,0);b.label:SetWidth(305);b.label:SetHeight(18)
        b.number=txt(b,"","GameFontNormalSmall",C.muted);b.number:SetPoint("RIGHT",-8,0)
        b:SetScript("OnEnter",function(self)color(self.bg,LED.hover);if self.reagent then hoverItem(self,self.reagent.id)end end)
        w.reagents[i]=b
    end
    w.reagentPage=nativeBtn(acquire,">",45,21,function()SP.state.reagentPage=(SP.state.reagentPage or 1)+1;SP:Refresh()end);w.reagentPage:SetPoint("TOPRIGHT",-10,-95)
    w.progress=label(acquire,"",10,-218,442,22,nil,C.muted)
    w.track=nativeBtn(acquire,"Отслеживать",108,25,function()
        local id=SP.state.selected;if not id then return end
        if SP:GetGoal(id)then SP:RemoveGoal(id)else SP:SetGoal(id,1);local _,src=SP:GetSelectedSource();SP:ChooseGoalSource(id,src)end;SP:Refresh()
    end);w.track:SetPoint("BOTTOMLEFT",452,7)
    w.minus=nativeBtn(acquire,"-",25,25,function()local id=SP.state.selected;local g=SP:GetGoal(id);if g then SP:SetGoal(id,g.quantity-1);SP:Refresh()end end);w.minus:SetPoint("LEFT",w.track,"RIGHT",4,0)
    w.plus=nativeBtn(acquire,"+",25,25,function()local id=SP.state.selected;local g=SP:GetGoal(id);if g then SP:SetGoal(id,g.quantity+1);SP:Refresh()end end);w.plus:SetPoint("LEFT",w.minus,"RIGHT",2,0)
    w.attemptMinus=nativeBtn(acquire,"- попытка",83,25,function()local it,src=SP:GetSelectedSource();if it then SP:ChangeAttempts(it.id,src,-1);SP:Refresh()end end);w.attemptMinus:SetPoint("LEFT",w.plus,"RIGHT",4,0)
    w.attemptPlus=nativeBtn(acquire,"+ попытка",83,25,function()local it,src=SP:GetSelectedSource();if it then SP:ChangeAttempts(it.id,src,1);SP:Refresh()end end);w.attemptPlus:SetPoint("LEFT",w.attemptMinus,"RIGHT",3,0)
    w.done=nativeBtn(acquire,"Готово",76,25,function()SP:MarkDone(SP.state.selected);SP:Refresh()end);w.done:SetPoint("LEFT",w.attemptPlus,"RIGHT",3,0)
    self.state.view="list"
    place(w,self.db.windowPoint,"CENTER")
    tinsert(UISpecialFrames,"SirusSpotlightWindow")
    w:SetScript("OnShow",function()fit();SP:RefreshPreview(true)end)
    w:SetScript("OnHide",function()search:ClearFocus();GameTooltip:Hide();SP:HideMenu();if SP.picker then SP.picker:Hide()end end)
    w:Hide()
end

function SP:CycleSource(delta)
    self:HideMenu();if self.picker then self.picker:Hide()end
    local it,src=self:GetSelectedSource();if not it or #it.sources==0 then return end
    self.state.sourceIndex=((self.state.sourceIndex or 1)-1+delta)%#it.sources+1;self.state.reagentPage=1;self.state.sourceOffset=nil;self.state.detailsExpanded=false;self.state.materialsExpanded=false
    self:ChooseGoalSource(it.id,it.sources[self.state.sourceIndex]);self:Refresh()
end

function SP:FormatDetails(it,src)
    if not it then return "Выбери предмет, чтобы увидеть его способы получения." end
    local lines={}
    if not src then
        lines[#lines+1]="Способ получения пока не подтверждён."
        if it.indexHint then lines[#lines+1]=it.indexHint;lines[#lines+1]="Связь не подтверждает способ получения." end
    else
        local kind=src.kind
        local isDrop=kind=="drop" or kind=="dungeon" or kind=="raid"
        local isCraft=kind=="craft"
        local isVendor=kind=="vendor"
        local isQuest=kind=="quest"
        local isEvent=kind=="event"
        local isChest=kind=="container" or kind=="chest"
        local availability=self:SourceAvailability(src)
        if availability then lines[#lines+1]=availability end
        if isDrop then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: ДОБЫЧА"
            lines[#lines+1]="Босс / существо: "..(src.name or "Не указано")
            lines[#lines+1]="Подземелье / рейд: "..(src.location or "Не указано в базе")
            if src.npcID then lines[#lines+1]="NPC ID: "..src.npcID else lines[#lines+1]="NPC ID: не указан в базе" end
            if src.difficulty then lines[#lines+1]="Режим: "..src.difficulty end
            if src.interior then
                lines[#lines+1]=string.format("Положение босса: этаж %d | %.1f, %.1f",src.interior.floor,src.interior.x,src.interior.y)
            else
                lines[#lines+1]="Точная позиция босса внутри подземелья не указана."
            end
            if src.displayID then lines[#lines+1]="DisplayID модели: "..src.displayID
            elseif src.modelID then lines[#lines+1]="ID модели: "..src.modelID
            elseif src.npcID then lines[#lines+1]="Модель: предпросмотр загружается по NPC ID."
            else lines[#lines+1]="Модель босса в базе пока отсутствует." end
        elseif isCraft then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: ИЗГОТОВЛЕНИЕ"
            lines[#lines+1]="Рецепт: "..(src.recipeName or src.name or "Название не указано")
            if src.recipeID then lines[#lines+1]="ID рецепта: "..src.recipeID else lines[#lines+1]="ID рецепта: не указан в базе" end
            lines[#lines+1]="Профессия: "..(src.profession or "Не указана")
            if src.skill then lines[#lines+1]="Требуемый навык: "..src.skill end
            if src.yield then lines[#lines+1]="Выход за изготовление: "..src.yield end
            if src.recipeSource then lines[#lines+1]="Где взять рецепт: "..src.recipeSource end
            if #(src.reagents or {})==0 then lines[#lines+1]="Состав рецепта пока не добавлен в базу." end
            if src.recipeIncomplete then
                lines[#lines+1]="Рецепт неполный: расчёт общего количества материалов отключён."
                for _,r in ipairs(src.reagents or {})do
                    lines[#lines+1]=r.name.." x"..(r.count and tostring(r.count) or "?").." за изготовление"
                end
            end
        elseif isVendor then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: ПОКУПКА У ТОРГОВЦА"
            lines[#lines+1]="Торговец: "..(src.name or "Не указан")
            if src.vendorID then lines[#lines+1]="Vendor ID: "..src.vendorID elseif src.npcID then lines[#lines+1]="NPC ID: "..src.npcID end
            lines[#lines+1]="Местонахождение: "..(src.location or "Не указано в базе")
            lines[#lines+1]="Стоимость: "..(src.cost and tostring(src.cost) or "Не указана в базе")
            if src.currency then lines[#lines+1]="Валюта: "..src.currency end
        elseif isQuest then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: ЗАДАНИЕ"
            lines[#lines+1]="Задание: "..(src.name or "Не указано")
            if src.questID then lines[#lines+1]="Quest ID: "..src.questID else lines[#lines+1]="Quest ID: не указан в базе" end
            lines[#lines+1]="Зона: "..(src.location or "Не указана в базе")
            if src.questChain then lines[#lines+1]="Цепочка: "..src.questChain end
        elseif isEvent then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: СОБЫТИЕ"
            lines[#lines+1]="Событие: "..(src.name or "Не указано")
            lines[#lines+1]="Местонахождение: "..(src.location or "Не указано в базе")
            if src.requirement then lines[#lines+1]="Условие: "..src.requirement end
        elseif isChest then
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: КОНТЕЙНЕР / СУНДУК"
            lines[#lines+1]="Контейнер: "..(src.name or "Не указан")
            if src.objectID then lines[#lines+1]="Object ID: "..src.objectID end
            lines[#lines+1]="Местонахождение: "..(src.location or "Не указано в базе")
        else
            lines[#lines+1]="СПОСОБ ПОЛУЧЕНИЯ: "..(self.sourceName[kind] or "ДРУГОЕ")
            lines[#lines+1]=src.name or "Источник не указан"
            if src.location then lines[#lines+1]="Место: "..src.location end
        end

        local zones=self:GetSourceZones(src)
        if #zones>0 then
            local points=0
            for _,z in ipairs(zones) do points=points+#(z.points or {}) end
            lines[#lines+1]=points>0 and ("Карта: "..#zones.." зон(ы), "..points.." точек") or ("Зоны: "..#zones.." | точных координат нет")
        end
        if src.chance~=nil then lines[#lines+1]="Шанс по базе: "..self:ChanceText(src)
            if src.chanceScope=="container" then lines[#lines+1]="Не вероятность за убийство босса. Условия получения контейнера отдельно." end
        elseif isDrop or kind=="fishing" or kind=="gather" or isChest then lines[#lines+1]="Шанс не указан в базе." end
        if src.cost and not isVendor then lines[#lines+1]="Цена: "..tostring(src.cost) end
        if src.notes then lines[#lines+1]="Примечание: "..src.notes end

        if isCraft and self:CanPlanRecipe(src) then
            local g=self:GetGoal(it.id);local plan=self:BuildCraftPlan(it.id,g and g.quantity or 1,src)
            if #plan==0 then lines[#lines+1]="Материалы уже есть в сумках." else
                lines[#lines+1]="Необходимые материалы:"
                for _,r in ipairs(plan) do lines[#lines+1]=r.name.." x"..r.count..(r.reason=="Рецепт неполный" and " (рецепт неполный)" or "") end
            end
        end
        if src.provenance then lines[#lines+1]="Источник данных: запись Sirus"
        elseif it.provenance then lines[#lines+1]="Источник данных: карточка предмета Sirus" end
        if src.availabilityProvenance then lines[#lines+1]="Есть анонс на официальном форуме (/spotlight source)." end
    end
    if it.status=="partial" then lines[#lines+1]="ВНИМАНИЕ: запись частичная, часть сведений может отсутствовать." end
    if it.notes then lines[#lines+1]=it.notes end
    if (src and src.observedAt) or it.observedAt then lines[#lines+1]="Дата проверки сайта: "..((src and src.observedAt) or it.observedAt) end
    lines[#lines+1]="ID предмета: "..it.id.." | База "..(self.dataRealm or "?")
    return table.concat(lines,"\n")
end

function SP:RefreshSources(keepOffset)
    local w,st=self.window,self.state
    local it,src=self:GetSelectedSource()
    local groups=self:AcquisitionGroups(it)
    local selectedGroup=self:AcquisitionGroup(src)
    local entries=groups[selectedGroup] or {}
    local x=10
    for _,key in ipairs({"craft","loot","other"})do
        local b=w.groupButtons[key];local n=#groups[key]
        if n>0 then
            b:ClearAllPoints();b:SetPoint("TOPLEFT",x,-31);x=x+147
            b.label:SetText(b.baseTitle.." ("..n..")");nativeActive(b,key==selectedGroup);b:Show()
        else b:Hide()end
    end
    show(w.srcPicker,src~=nil);enable(w.srcPicker,src~=nil)
    local count=self:CountFarmZones(it)
    show(w.farmButton,count>0);w.farmButton.label:SetText("Все места ("..count..")")
    local zones=self:GetSourceZones(src);show(w.mapButton,src~=nil);enable(w.mapButton,#zones>0)
    w.mapButton.label:SetText(#zones>1 and ("Карта "..#zones) or "Карта")
    show(w.acquireEmpty,not src)
    local emptyText=it and "Способы получения пока не подтверждены. Это не означает, что предмет нельзя получить." or "Выбери предмет, чтобы увидеть его источники."
    if it and it.notes then emptyText=emptyText.."\n"..it.notes end
    if it and it.observedAt then emptyText=emptyText.."\nДата проверки сайта: "..it.observedAt end
    w.acquireEmpty:SetText(emptyText)
    local maxOffset=math.max(0,#entries-#w.sourceRows)
    local offset=math.max(0,math.min(st.sourceOffset or 0,maxOffset))
    if not keepOffset then
        for i,e in ipairs(entries)do if e.index==st.sourceIndex then
            if i<=offset or i>offset+#w.sourceRows then offset=math.min(maxOffset,i-1)end
        end end
    end
    st.sourceOffset=offset
    for i,b in ipairs(w.sourceRows)do
        local e=entries[offset+i];b.entry=e
        if e then
            b.label:SetText(self:SourceSummary(e.src))
            local availability=self:SourceAvailability(e.src)
            b.sub:SetText(availability or e.src.location or e.src.profession or self.sourceName[e.src.kind] or "")
            tint(b.sub,availability and e.src.availability~="confirmed" and C.warning or C.muted)
            rowActive(b,e.index==st.sourceIndex,i%2==0);b:Show()
        else b:Hide()end
    end
    show(w.srcPrev,#entries>4);show(w.srcNext,#entries>4);show(w.sourceLabel,#entries>0)
    enable(w.srcPrev,offset>0);enable(w.srcNext,offset+4<#entries)
    w.sourceLabel:SetText(#entries>0 and (offset+1).."–"..math.min(offset+4,#entries).." / "..#entries or "")
    show(w.sourceSummary,src~=nil);show(w.detailsToggle,src~=nil)
    local regs=src and src.reagents or {}
    local hasRegs=#regs>0
    show(w.materialToggle,hasRegs)
    -- Materials are presented immediately for an actual craft route, without another navigation step.
    local materials=hasRegs and (st.materialsExpanded or not st.detailsExpanded)
    nativeActive(w.materialToggle,materials);nativeActive(w.detailsToggle,src~=nil and not materials)
    show(w.detailScroll,src~=nil and not materials)
    if src then
        local summary=self:SourceSummary(src)
        if src.recipeIncomplete then summary=summary.." | рецепт неполный" end
        w.sourceSummary:SetText(summary)
        tint(w.sourceSummary,self:SourceStatusPrefix(src)~="" and C.warning or LED.gold)
        local body=self:FormatDetails(it,src)
        local modelID=src.displayID or src.npcID
        local boss=w.bossModel
        local modelShown=false
        if boss then
            if not materials and modelID then
                if w.lastBossSource~=src then
                    boss:Hide();if boss.ClearModel then pcall(boss.ClearModel,boss)end
                    local ok=false
                    if src.displayID and type(boss.SetDisplayInfo)=="function" then ok=pcall(boss.SetDisplayInfo,boss,src.displayID)
                    elseif src.npcID and type(boss.SetCreature)=="function" then ok=pcall(boss.SetCreature,boss,src.npcID)end
                    w.lastBossSource=src;w.bossOK=ok
                end
                modelShown=w.bossOK
            end
            show(boss,modelShown)
        end
        w.detailBody:SetWidth(modelShown and 389 or 478)
        if w.lastDetails~=body or w.lastModelShown~=modelShown then
            w.detailBody:SetText(body);w.detailChild:SetHeight(math.max(83,w.detailBody:GetStringHeight()+4))
            if w.detailScroll.UpdateScrollChildRect then w.detailScroll:UpdateScrollChildRect()end
            w.detailScroll:SetVerticalScroll(0);w.lastDetails=body;w.lastModelShown=modelShown
        end
    elseif w.bossModel then w.bossModel:Hide()end
    local g=it and self:GetGoal(it.id)
    local qty=g and g.quantity or 1;local owned=it and self:Owned(it.id) or 0
    local planKnown=self:CanPlanRecipe(src)
    local crafts=planKnown and math.ceil(math.max(0,qty-owned)/math.max(1,src and src.yield or 1)) or nil
    local pages=math.max(1,math.ceil(#regs/4));st.reagentPage=((st.reagentPage or 1)-1)%pages+1
    show(w.reagentPage,materials and pages>1)
    w.reagentPage.label:SetText(st.reagentPage.."/"..pages.." >")
    for i,b in ipairs(w.reagents)do
        local r=regs[(st.reagentPage-1)*4+i];b.reagent=r
        show(b,materials and r~=nil)
        if r then
            local have=self:Owned(r.id)
            b.label:SetText(r.name);b.icon:SetTexture(icon(r.id))
            if crafts and r.count then
                local need=r.count*crafts
                b.number:SetText(have.." / "..need);tint(b.number,have>=need and C.green or C.warning)
            else
                b.number:SetText(have.." | "..(r.count or "?").." / крафт");tint(b.number,C.warning)
            end
            rowActive(b,false,i%2==0)
        end
    end
    local progress=""
    if it then
        if g then
            local have,want,done,learned=self:GoalProgress(it.id)
            progress="В сумках / коллекции: "..have.." / "..want..(learned and " | Изучено" or done and " | Готово" or "")
            if src and src.chance~=nil then progress=progress..(src.chanceScope=="container" and " | Открытий: " or " | Попыток: ")..self:Attempts(it.id,src) end
        else progress=owned>0 and ("Уже есть: "..owned) or "Отслеживай предмет, чтобы вести прогресс." end
    end
    w.progress:SetText(progress)
    show(w.track,it~=nil);w.track.label:SetText(g and "Убрать цель" or "Отслеживать");nativeActive(w.track,g~=nil)
    show(w.minus,g~=nil);show(w.plus,g~=nil)
    show(w.attemptMinus,g~=nil and src and src.chance~=nil);show(w.attemptPlus,g~=nil and src and src.chance~=nil)
    w.attemptMinus.label:SetText(src and src.chanceScope=="container" and "- сундук" or "- попытка")
    w.attemptPlus.label:SetText(src and src.chanceScope=="container" and "+ сундук" or "+ попытка")
    show(w.done,g~=nil);w.done.label:SetText(g and g.manualDone and "Не готово" or "Готово")
end

function SP:Refresh()
    local w=self.window;if not w then return end
    local st=self.state
    self:RefreshTree()
    local title=self:BrowseRootLabel(st.category)
    if st.subcategory then title=title.." / "..(self:BrowseNodeLabel(st.subcategory) or "")end
    if st.leaf then title=title.." / "..(self:BrowseNodeLabel(st.leaf) or "")end
    w.categoryTitle:SetText(title)
    local items=self:FilteredItems();local n=#items;local size=#w.rows
    if st.selected then
        local found=false;for _,it in ipairs(items)do if it.id==st.selected then found=true;break end end
        if not found then st.selected=nil;st.sourceIndex=1;st.sourceOffset=nil end
    end
    st.offset=math.max(0,math.min(st.offset or 0,math.max(0,n-size)))
    w.resultLabel:SetText("Найдено: "..n)
    w.quality.label:SetText(st.quality==nil and "Все качества" or qualLabels[st.quality]);tint(w.quality.label,self.quality[st.quality] or C.text)
    w.sourceFilter.label:SetText((not st.sourceKind or st.sourceKind=="all") and "Все источники" or self.sourceName[st.sourceKind] or "Все источники")
    w.sort.label:SetText(sortLabels[st.sort] or "По имени")
    for field,b in pairs(w.columns)do
        local desc=st.descending==true or (st.descending==nil and field=="quality")
        b.label:SetText(b.baseTitle..(st.sort==field and (desc and " v" or " ^") or ""))
        rowActive(b,st.sort==field,false)
    end
    w.usable.label:SetText(st.usable and "Мой уровень +" or "Мой уровень");nativeActive(w.usable,st.usable)
    local focused=w.search.HasFocus and w.search:HasFocus()
    show(w.hint,w.search:GetText()=="" and not focused)
    for i,row in ipairs(w.rows)do
        local it=items[st.offset+i];row.item=it
        if it then
            row.label:SetText(it.name);tint(row.label,self.quality[it.quality] or C.text);row.icon:SetTexture(icon(it.id))
            row.level:SetText(it.level and tostring(it.level) or "—");row.ilvl:SetText(it.ilvl and tostring(it.ilvl) or "—")
            local groups=self:AcquisitionGroups(it)
            local methods={}
            if #groups.craft>0 then methods[#methods+1]="Крафт" end
            if #groups.loot>0 then methods[#methods+1]="Добыча" end
            if #groups.other>0 then methods[#methods+1]="Другое" end
            local uncertain=#it.sources>0
            for _,s in ipairs(it.sources)do if self:SourceStatusPrefix(s)=="" then uncertain=false;break end end
            row.meta:SetText(#methods>0 and ((uncertain and "? " or "")..table.concat(methods," + ")) or "Нет сведений")
            tint(row.meta,uncertain and C.warning or #methods>0 and C.text or C.muted)
            rowActive(row,it.id==st.selected,i%2==0);row:Show()
        else row:Hide()end
    end
    show(w.empty,n==0);w.page:SetText(n>0 and (st.offset+1).."–"..math.min(st.offset+size,n).." / "..n or "0 / 0")
    enable(w.prev,st.offset>0);enable(w.nextb,st.offset+size<n);enable(w.backButton,#st.history>0)
    local it=self:GetSelectedSource()
    if it then
        w.itemName:SetText(it.name);tint(w.itemName,self.quality[it.quality] or C.text);w.itemIcon:SetTexture(icon(it.id))
        w.itemMeta:SetText((it.level and "Ур. "..it.level.."   " or "")..(it.ilvl and "iLvl "..it.ilvl.."   " or "").."ID "..it.id.."\n"..(it.subtype or self:BrowseRootLabel(self:BrowseCategory(it)))..(it.slot and " / "..it.slot or ""))
    else
        w.itemName:SetText("Выбери предмет");tint(w.itemName,C.text);w.itemMeta:SetText("Внешний вид и способы получения появятся здесь.")
        w.itemIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    self:RefreshPreview(false);self:RefreshSources(false)
    local actual=self:GetPlayerRealm()
    w.worldLabel:SetText("База "..(self.dataRealm or "?").." | "..(self.dataVersion or "?")..(actual==self.dataRealm and "" or " | Только данные x3"))
    tint(w.worldLabel,actual==self.dataRealm and C.muted or C.warning)
    w.footer:SetText("v"..self.version.." | "..#self.items.." предметов")
    self:RefreshHUD()
end

function SP:ToggleWindow()
    if self.window:IsShown() then self.window:Hide() else self.window:Show();self:Refresh() end
end

function SP:PositionHUD()
    if self.hud then place(self.hud,self.db.hudPoint,"TOPLEFT",18,-180) end
end

function SP:CreateHUD()
    if self.hud then return end
    local h=CreateFrame("Frame","SirusSpotlightTracker",UIParent);self.hud=h
    h:SetWidth(232);h:SetHeight(30);h:SetFrameStrata("MEDIUM");h:EnableMouse(true);h:SetClampedToScreen(true)
    h:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    h:SetBackdropColor(.02,.02,.02,.88);h:SetBackdropBorderColor(.45,.45,.45,.9)
    local header=CreateFrame("Frame",nil,h);header:SetPoint("TOPLEFT",4,-3);header:SetWidth(224);header:SetHeight(24);drag(h,header,"hudPoint");h.header=header
    h.itemIcon=header:CreateTexture(nil,"ARTWORK");h.itemIcon:SetWidth(20);h.itemIcon:SetHeight(20);h.itemIcon:SetPoint("LEFT",1,0)
    h.name=txt(header,"Нет цели","GameFontNormalSmall",C.text);h.name:SetPoint("LEFT",26,0);h.name:SetWidth(78);h.name:SetJustifyH("LEFT")
    h.count=txt(header,"","GameFontNormalSmall",C.muted);h.count:SetPoint("LEFT",105,0);h.count:SetWidth(30);h.count:SetJustifyH("CENTER")
    h.open=CreateFrame("Button",nil,header);h.open:SetWidth(80);h.open:SetHeight(22);h.open:SetPoint("LEFT",25,0)
    h.open:SetScript("OnClick",function()
        local id=h.activeID
        if id then SP.window:Show();SP:NavigateTo(id,true) else SP.state.view="home";SP.window:Show();SP:Refresh() end
    end)
    h.map=nativeBtn(header,"M",21,21,function()
        local id=h.activeID;if not id then return end
        local it=SP.itemsByID[id];local src=SP:GetGoalSource(id);local zones=SP:GetSourceZones(src)
        if #zones==1 then SP:OpenSourceMap(it,src,zones[1]) elseif #zones>1 then SP.window:Show();SP:NavigateTo(id,true);SP:ShowMapMenu(SP.window.mapButton) end
    end);h.map:SetPoint("RIGHT",-67,0)
    h.attempt=nativeBtn(header,"+",21,21,function()
        local id=h.activeID;if not id then return end;local src=SP:GetGoalSource(id);SP:ChangeAttempts(id,src,1)
        if SP.window:IsShown()then SP:Refresh()else SP:RefreshHUD()end
    end);h.attempt:SetPoint("RIGHT",-44,0)
    h.expand=nativeBtn(header,"v",20,21,function()SP.db.hudExpanded=not SP.db.hudExpanded;SP:RefreshHUD()end);h.expand:SetPoint("RIGHT",-22,0)
    h.close=nativeBtn(header,"X",20,21,function()SP.db.hudVisible=false;SP:RefreshHUD()end);h.close:SetPoint("RIGHT",0,0)
    h.detail=txt(h,"","GameFontNormalSmall",C.muted);h.detail:SetPoint("TOPLEFT",8,-34);h.detail:SetWidth(216);h.detail:SetJustifyH("LEFT")
    h.detail:Hide();self:PositionHUD();h:Hide()
end

function SP:RefreshHUD()
    local h=self.hud;if not h then return end
    if not self.db.hudVisible then h:Hide();return end
    local id=self:ActiveGoalID()
    local function isDone(goalID)
        if not goalID or not self:GetGoal(goalID) or not self.itemsByID[goalID] then return true end
        local _,_,done=self:GoalProgress(goalID);return done
    end
    if isDone(id) and self.db.hudHideCompleted~=false then id=nil end
    if not id then
        local ids={};for k in pairs(self.goals or {})do if self.itemsByID[k] then ids[#ids+1]=k end end
        table.sort(ids,function(a,b)return tonumber(a)<tonumber(b)end)
        for _,candidate in ipairs(ids)do if not isDone(candidate) or self.db.hudHideCompleted==false then id=candidate;break end end
        if id then self:SetActiveGoal(id) end
    end
    h.activeID=id
    local expanded=not not self.db.hudExpanded;h:SetHeight(expanded and 52 or 30)
    if id then
        local it=self.itemsByID[id];local have,want,done,learned=self:GoalProgress(id);local src=self:GetGoalSource(id)
        h.itemIcon:SetTexture(icon(id));h.name:SetText(it.name);tint(h.name,self.quality[it.quality] or C.text)
        h.count:SetText(have.."/"..want);tint(h.count,done and C.green or C.text)
        local detail=src and (src.location or src.name or "Источник не указан") or "Источник не подтверждён"
        if src then detail=self:SourceStatusPrefix(src)..detail end
        if src and src.chance~=nil then detail=detail.." | "..self:ChanceText(src)..(src.chanceScope=="container" and " | Открытий: " or " | Попыток: ")..self:Attempts(id,src)end
        h.detail:SetText(detail);show(h.map,#self:GetSourceZones(src)>0);show(h.attempt,src and src.chance~=nil)
        enable(h.map,#self:GetSourceZones(src)>0);enable(h.attempt,src and src.chance~=nil)
    else
        h.itemIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        h.name:SetText(self:GoalCount()>0 and "Все цели готовы" or "Нет активных целей");tint(h.name,C.muted)
        h.count:SetText("");h.detail:SetText("Добавь предмет в цели из каталога.");show(h.map,false);show(h.attempt,false)
    end
    show(h.detail,expanded);h.expand.label:SetText(expanded and "^" or "v");h:Show()
end

function SP:ToggleHUD()
    self.db.hudVisible=not self.db.hudVisible
    if self.db.hudVisible and self.db.hudExpanded==nil then self.db.hudExpanded=false end
    if self.window and self.window:IsShown()then self:Refresh()else self:RefreshHUD()end
end

-- Mini-map arrow appearance editor; all choices apply immediately and survive reload.
function SP:RefreshArrowSettings()
    local a=self:InitArrowSettings()
    local f=self.arrowSettings
    if f then
        f.toggle.label:SetText(a.enabled and "Стрелка: вкл." or "Стрелка: выкл.")
        active(f.toggle,a.enabled)
        for id,b in pairs(f.styles)do active(b,a.style==id)end
        for _,b in ipairs(f.colors)do active(b,self:ArrowHex()==b.hex)end
        f.hex:SetText("#"..self:ArrowHex())
        f.sizeValue:SetText(tostring(a.size))
        f.insetValue:SetText(tostring(a.inset))
        f.opacityValue:SetText(string.format("%d%%",math.floor(a.opacity*100+.5)))
        f.previewArrow:SetWidth(a.size);f.previewArrow:SetHeight(a.size)
        self:PaintArrow(f.previewArrow,false,-math.pi/4)
        f.previewArrow:SetAlpha(a.enabled and 1 or .3)
        f.feedback:SetText("")
    end
    self:RefreshMiniArrow()
end
function SP:CreateArrowSettings()
    if self.arrowSettings then return end
    local f=CreateFrame("Frame","SirusSpotlightArrowSettings",UIParent);self.arrowSettings=f
    f:SetWidth(376);f:SetHeight(410);f:SetFrameStrata("DIALOG");f:SetFrameLevel((self.window and self.window:GetFrameLevel() or 1)+40);f:EnableMouse(true)
    fill(f,C.bg);f:SetPoint("CENTER",UIParent,"CENTER",0,0);f:SetClampedToScreen(true)
    local scale=math.min(1,(UIParent:GetWidth()-24)/376,(UIParent:GetHeight()-24)/410);f:SetScale(math.max(.45,scale))
    f:SetMovable(true);local header=panel(f,376,38,C.panel);header:SetPoint("TOPLEFT");header:EnableMouse(true);header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function()f:StartMoving()end);header:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
    local title=txt(header,"SPOTLIGHT / МИНИКАРТА","GameFontNormal",C.accent);title:SetPoint("LEFT",12,0)
    local close=btn(header,"X",28,28,function()f:Hide()end);close:SetPoint("RIGHT",-5,0)
    f.toggle=btn(f,"",174,28,function()SP.db.arrow.enabled=not SP.db.arrow.enabled;SP:RefreshArrowSettings()end);f.toggle:SetPoint("TOPLEFT",12,-46)
    local preview=panel(f,82,82,C.panel);preview:SetPoint("TOPRIGHT",-12,-46)
    local circle=preview:CreateTexture(nil,"ARTWORK");circle:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");circle:SetVertexColor(.30,.39,.45,.7);circle:SetAllPoints(preview)
    f.previewArrow=preview:CreateTexture(nil,"OVERLAY");f.previewArrow:SetPoint("TOPRIGHT",-5,-5)
    local previewLabel=txt(f,"Предпросмотр","GameFontNormalSmall",C.muted);previewLabel:SetPoint("TOPRIGHT",-12,-132)
    local label=txt(f,"ФОРМА","GameFontNormalSmall",C.muted);label:SetPoint("TOPLEFT",12,-83)
    f.styles={}
    for i,st in ipairs(self.arrowStyles)do
        local id=st.id
        local b=btn(f,st.name,83,28,function()SP.db.arrow.style=id;SP:RefreshArrowSettings()end)
        b:SetPoint("TOPLEFT",12+(i-1)*89,-101);f.styles[id]=b
    end
    local colorsTitle=txt(f,"ЦВЕТ","GameFontNormalSmall",C.muted);colorsTitle:SetPoint("TOPLEFT",12,-151)
    f.colors={}
    for i,c in ipairs(self.arrowColors)do
        local hex=c.hex
        local b=btn(f,"",49,26,function()SP:SetArrowColorHex(hex)end)
        b:SetPoint("TOPLEFT",12+(i-1)*58,-169);b.hex=hex
        local swatch=b:CreateTexture(nil,"ARTWORK");swatch:SetTexture(WHITE);swatch:SetWidth(33);swatch:SetHeight(12);swatch:SetPoint("CENTER")
        swatch:SetVertexColor(tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,1)
        b:SetScript("OnEnter",function(self)GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(c.name.." #"..hex);GameTooltip:Show()end)
        b:SetScript("OnLeave",function(self)GameTooltip:Hide()end)
        f.colors[i]=b
    end
    local custom=txt(f,"Свой цвет:","GameFontNormalSmall",C.muted);custom:SetPoint("TOPLEFT",12,-210)
    f.hex=CreateFrame("EditBox","SirusSpotlightArrowHex",f,"InputBoxTemplate");f.hex:SetWidth(105);f.hex:SetHeight(25);f.hex:SetPoint("TOPLEFT",98,-203);f.hex:SetAutoFocus(false);f.hex:SetMaxLetters(7)
    local function applyColor()
        if not SP:SetArrowColorHex(f.hex:GetText())then f.feedback:SetText("Введите HEX: например #FF78B7")
        else f.hex:ClearFocus()end
    end
    f.hex:SetScript("OnEnterPressed",applyColor);f.hex:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    local apply=btn(f,"Применить",92,25,applyColor);apply:SetPoint("TOPLEFT",210,-203)
    f.feedback=txt(f,"","GameFontNormalSmall",C.warning);f.feedback:SetPoint("TOPLEFT",12,-232)
    local function setting(y,name,key,step,min,max)
        local caption=txt(f,name,"GameFontNormal",C.text);caption:SetPoint("TOPLEFT",12,y-5)
        local minus=btn(f,"-",32,26,function()SP.db.arrow[key]=math.max(min,SP.db.arrow[key]-step);SP:RefreshArrowSettings()end);minus:SetPoint("TOPLEFT",190,y)
        local value=txt(f,"","GameFontNormal",C.accent);value:SetPoint("LEFT",minus,"RIGHT",6,0);value:SetWidth(68);value:SetJustifyH("CENTER")
        local plus=btn(f,"+",32,26,function()SP.db.arrow[key]=math.min(max,SP.db.arrow[key]+step);SP:RefreshArrowSettings()end);plus:SetPoint("LEFT",value,"RIGHT",6,0)
        return value,minus,plus
    end
    f.sizeValue,f.sizeMinus,f.sizePlus=setting(-256,"Размер","size",2,20,54)
    f.insetValue,f.insetMinus,f.insetPlus=setting(-287,"Отступ от края","inset",2,0,24)
    f.opacityValue,f.opacityMinus,f.opacityPlus=setting(-318,"Непрозрачность","opacity",.1,.25,1)
    local reset=btn(f,"По умолчанию",158,26,function()SP:ResetArrowSettings()end);reset:SetPoint("BOTTOMLEFT",12,11)
    local done=btn(f,"Готово",158,26,function()f:Hide()end);done:SetPoint("BOTTOMRIGHT",-12,11)
    tinsert(UISpecialFrames,"SirusSpotlightArrowSettings")
    f:SetScript("OnHide",function()f.hex:ClearFocus();GameTooltip:Hide()end)
    f:Hide()
end
function SP:ToggleArrowSettings()
    self:CreateArrowSettings()
    local f=self.arrowSettings
    if f:IsShown()then f:Hide()else self:RefreshArrowSettings();f:Show()end
end

-- One paginated picker for all sources or all distinct locations of one item.
function SP:CreatePicker()
    if self.picker then return end
    local f=CreateFrame("Frame",nil,self.window,"UIPanelDialogTemplate");self.picker=f
    f:SetWidth(390);f:SetHeight(300);f:SetFrameStrata("DIALOG");f:SetFrameLevel(self.window:GetFrameLevel()+50)
    f:SetPoint("CENTER",self.window,"CENTER",0,0);f:EnableMouse(true)
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",8,-2);header:SetWidth(340);header:SetHeight(26)
    f.title=txt(header,"","GameFontNormal",C.text);f.title:SetPoint("LEFT",6,0);f.title:SetWidth(300);f.title:SetJustifyH("LEFT")
    local close=nativeBtn(f,"X",24,22,function()f:Hide()end);close:SetPoint("TOPRIGHT",-10,-5)
    f.subtitle=txt(f,"","GameFontNormalSmall",C.muted);f.subtitle:SetPoint("TOPLEFT",14,-40);f.subtitle:SetWidth(360);f.subtitle:SetJustifyH("LEFT")
    f.rows={}
    for i=1,5 do
        local row=nativeBtn(f,"",360,35,function(b)
            local e=b.entry;if not e then return end
            if f.kind=="zones" then
                SP:OpenFarmLocation(f.item,e)
            else
                if SP.state.selected~=f.item.id then f:Hide();return end
                f:Hide();SP:PickAcquisition(e.index)
            end
        end)
        row:SetPoint("TOPLEFT",14,-67-(i-1)*37)
        row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",8,-3);row.label:SetWidth(340);row.label:SetHeight(15);row.label:SetJustifyH("LEFT")
        row.meta=txt(row,"","GameFontNormalSmall",C.muted);row.meta:SetPoint("BOTTOMLEFT",8,3);row.meta:SetWidth(340);row.meta:SetHeight(13);row.meta:SetJustifyH("LEFT")
        row:SetScript("OnEnter",function(b)
            local e=b.entry;if not e then return end
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
            if f.kind=="zones" then
                GameTooltip:SetText(e.zone.name)
                for j=1,math.min(#e.routes,12)do GameTooltip:AddLine(SP:SourceSummary(e.routes[j]),1,1,1,true)end
                if #e.routes>12 then GameTooltip:AddLine("Ещё "..(#e.routes-12).." источников",.7,.75,.8)end
            else
                GameTooltip:SetText(SP:SourceSummary(e.src));if e.src.location then GameTooltip:AddLine(e.src.location,1,1,1,true)end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function()GameTooltip:Hide()end)
        f.rows[i]=row
    end
    f.prev=nativeBtn(f,"<",42,22,function()f.offset=f.offset-5;SP:RefreshPicker()end);f.prev:SetPoint("BOTTOMLEFT",14,8)
    f.next=nativeBtn(f,">",42,22,function()f.offset=f.offset+5;SP:RefreshPicker()end);f.next:SetPoint("BOTTOMRIGHT",-14,8)
    f.page=txt(f,"","GameFontNormalSmall",C.muted);f.page:SetPoint("BOTTOM",0,13)
    tinsert(UISpecialFrames,"SirusSpotlightFarmPicker")
    f:SetScript("OnHide",function()GameTooltip:Hide()end);f:Hide()
end
function SP:RefreshPicker()
    local f=self.picker;if not f then return end
    local n=#f.entries;local pageSize=5;f.offset=math.max(0,math.min(f.offset or 0,math.max(0,math.floor((n-1)/pageSize)*pageSize)))
    f.title:SetText((f.kind=="zones" and "Все места | " or "Источники | ")..f.item.name)
    f.subtitle:SetText(f.kind=="zones" and ("Зон: "..n.." | совпадающие точки объединены | данные "..(self.dataRealm or "?")) or ("Способов получения: "..n.." | выбери один способ"))
    for i,b in ipairs(f.rows)do
        local e=f.entries[f.offset+i];b.entry=e
        if e then
            if f.kind=="zones" then
                b.label:SetText((e.isHere and "[Здесь]   " or "")..e.zone.name)
                tint(b.label,e.isHere and C.green or C.text)
                b.meta:SetText(#e.routes.." ист. | "..(#e.zone.points>0 and (#e.zone.points.." уник. точ.") or e.zone.outside and ("область входа: "..e.zone.outside.name) or "точных координат нет"))
                nativeActive(b,e.isHere)
            else
                local src=e.src;b.label:SetText(self:SourceSummary(src));tint(b.label,C.text)
                b.meta:SetText(self:SourceAvailability(src) or ((self.sourceName[src.kind] or "Источник").." | "..(src.location or src.profession or "место не подтверждено")))
                tint(b.meta,self:SourceStatusPrefix(src)~="" and C.warning or C.muted)
                nativeActive(b,e.index==self.state.sourceIndex)
            end
            b:Show()
        else b:Hide()end
    end
    enable(f.prev,f.offset>0);enable(f.next,f.offset+5<n)
    f.page:SetText(n>0 and (f.offset+1).."–"..math.min(f.offset+5,n).." / "..n or "Нет данных")
end
function SP:OpenFarmPicker()
    local item=self:GetSelectedSource()
    if not item then self:Print("Сначала выбери предмет.");return end
    local entries=self:BuildFarmLocations(item)
    if #entries==0 then self:Print("Нет подтверждённых мест для этого предмета.");return end
    self:HideMenu();self:CreatePicker();local f=self.picker
    f.item=item;f.entries=entries;f.kind="zones";f.offset=0;self:RefreshPicker();f:Show()
end
function SP:OpenSourcePicker()
    local item=self:GetSelectedSource()
    if not item or #item.sources==0 then return end
    self:HideMenu();self:CreatePicker();local f=self.picker
    f.item=item;f.entries={};f.kind="sources";f.offset=0
    for i,src in ipairs(item.sources)do f.entries[#f.entries+1]={index=i,src=src}end
    self:RefreshPicker();f:Show()
end
