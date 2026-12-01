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
        SP.state.view="list";SP.window.previewOpenState=false;SP.state.selected=nil;SP.state.sourceIndex=1;SP.state.reagentPage=1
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
        menu:SetClampedToScreen(true);menu:SetFrameStrata("DIALOG");menu:SetFrameLevel(self.window:GetFrameLevel()+30);menu:EnableMouse(true)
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
    st.view="list";st.history={};st.sourceIndex=1;self.window.navOpen=false;self.window.previewOpenState=false
    self.updatingSearch=true;self.window.search:SetText("");self.updatingSearch=false
    self:HideMenu();if self.picker then self.picker:Hide()end
    self:Refresh()
end
-- Browsing a folder must not change the active search until a leaf or
-- the explicit "all items in this section" row is selected.
function SP:OpenBrowse()
    local w,st=self.window,self.state
    w.navRoot=st.category;w.navBranch=st.subcategory;w.navOpen=true
    st.navOffset=0;w.navReveal={root=st.category,branch=st.subcategory}
    w.search:ClearFocus();self:HideMenu();self:Refresh()
end
function SP:ClickBrowseNode(e)
    local w=self.window
    if not e.hasChildren or e.allInNode then self:SelectBrowseNode(e);return end
    if e.branch then
        if e.expanded then w.navBranch=nil else w.navBranch=e.branch end
    else
        if e.expanded then w.navRoot=nil else w.navRoot=e.root end
        w.navBranch=nil
    end
    w.navReveal={root=e.root,branch=e.branch}
    self:RefreshTree()
end
function SP:BrowseTree()
    local w=self.window;local nodes={}
    for _,root in ipairs(self.categories)do
        local count=root.id=="goals" and self:GoalCount() or (self.categoryCounts[root.id] or 0)
        local entry={root=root.id,label=root.label,depth=0,count=count}
        nodes[#nodes+1]=entry
        if root.id~="all" and root.id~="goals" and count>0 then
            entry.hasChildren=true -- every nonempty browse root has a branch in BrowsePath
            entry.expanded=w.navRoot==root.id
            if entry.expanded then
                local branches=self:GetBrowseChildren(root.id,nil)
                nodes[#nodes+1]={root=root.id,label="Все предметы раздела",depth=1,count=count,allInNode=true}
                for _,branch in ipairs(branches)do
                    local leaves=self:GetBrowseChildren(root.id,branch.id)
                    local b={root=root.id,branch=branch.id,label=branch.label,depth=1,count=branch.count,hasChildren=#leaves>0}
                    b.expanded=b.hasChildren and w.navBranch==branch.id
                    nodes[#nodes+1]=b
                    if b.expanded then
                        nodes[#nodes+1]={root=root.id,branch=branch.id,label="Все предметы подраздела",depth=2,count=branch.count,allInNode=true}
                        for _,leaf in ipairs(leaves)do nodes[#nodes+1]={root=root.id,branch=branch.id,leaf=leaf.id,label=leaf.label,depth=2,count=leaf.count}end
                    end
                end
            end
        end
    end
    return nodes
end
function SP:RefreshTree()
    local w,st=self.window,self.state
    local tree=self:BrowseTree();local count=#tree;local size=#w.navRows
    local offset=math.max(0,math.min(st.navOffset or 0,math.max(0,count-size)))
    if w.navReveal then
        for i,e in ipairs(tree)do
            if not e.allInNode and e.root==w.navReveal.root and e.branch==w.navReveal.branch and not e.leaf then
                local last=math.min(count,i+(e.expanded and 4 or 0))
                if i<=offset then offset=i-1 elseif last>offset+size then offset=math.min(i-1,last-size) end
                break
            end
        end
        w.navReveal=nil
    end
    offset=math.max(0,math.min(offset,math.max(0,count-size)));st.navOffset=offset
    w.homeButtons={}
    for i,b in ipairs(w.navRows)do
        local e=tree[offset+i];b.entry=e
        if e then
            local activeNode=e.root==st.category and e.branch==st.subcategory and e.leaf==st.leaf and (not e.hasChildren or e.allInNode)
            local prefix=e.hasChildren and (e.expanded and "− " or "+ ") or ""
            b.label:ClearAllPoints();b.label:SetPoint("LEFT",8+e.depth*12,0);b.label:SetWidth(238-e.depth*12)
            b.label:SetText(prefix..e.label);tint(b.label,activeNode and LED.gold or e.hasChildren and LED.gold or C.text)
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
        if good and not allowed and not visibleEquip[loc] then return nil,"notwearable" end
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
            m:Show();m:SetUnit("player")
            if m.SetCamera then pcall(m.SetCamera,m,0)end
            if m.Undress then m:Undress()end
            m:TryOn(link)
            if m.SetFacing then m:SetFacing(0)end
        end)
        if ok then
            m:Show();w.previewState="wearable";show(w.previewIcon,false)
            w.previewText:SetText("Встроенная примерка. Если модель не меняется, открой штатную примерочную.")
            enable(w.previewLeft,type(m.SetFacing)=="function");enable(w.previewRight,type(m.SetFacing)=="function")
            return
        end
        m:Hide()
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
function SP:OpenItemPreview(embedded)
    local w=self.window
    local it=self:GetSelectedSource()
    if not it then return end
    local link=self:GetPreviewLink(it)
    if not embedded and link and type(DressUpItemLink)=="function" then
        local ok=pcall(DressUpItemLink,link)
        if ok then return end
    end
    w.previewOpenState=true;self:Refresh();self:RefreshPreview(true)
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
    local W,H=316,448
    local w=CreateFrame("Frame","SirusSpotlightWindow",UIParent);self.window=w
    w:SetWidth(W);w:SetHeight(H);w:SetFrameStrata("DIALOG");w:SetClampedToScreen(true);w:EnableMouse(true)
    w:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=14,insets={left=4,right=4,top=4,bottom=4}})
    w:SetBackdropColor(.045,.037,.028,.97);w:SetBackdropBorderColor(unpack(LED.border))
    local function fit()w:SetScale(math.min(1,math.max(.1,(UIParent:GetWidth()-24)/W),math.max(.1,(UIParent:GetHeight()-24)/H)))end
    fit()
    local header=panel(w,W-12,28,LED.row);header:SetPoint("TOPLEFT",6,-6);drag(w,header,"windowPoint")
    label(header,"Sirus Spotlight",8,-7,155,20,"GameFontNormal",LED.gold)
    w.hudButton=nativeBtn(header,"Цели",51,22,function()SP:ToggleHUD()end);w.hudButton:SetPoint("RIGHT",-74,0)
    w.arrowButton=nativeBtn(header,"Стрелка",51,22,function()SP:ToggleArrowSettings()end);w.arrowButton:SetPoint("RIGHT",-23,0)
    nativeBtn(header,"X",22,22,function()w:Hide()end):SetPoint("RIGHT",-1,0)
    w.worldLabel=label(w,"",10,-430,140,12,"GameFontNormalSmall",C.muted)
    w.footer=txt(w,"","GameFontNormalSmall",C.muted);w.footer:SetPoint("BOTTOMRIGHT",-10,7)
    local list=inset(w,304,390,6,-36);w.listPane=list
    local nav=inset(w,304,390,6,-36);w.navPane=nav
    local acquire=inset(w,304,390,6,-36);w.acquire=acquire;w.detailPane=acquire
    -- List page: search, category picker and compact filters.
    local search=CreateFrame("EditBox","SirusSpotlightSearch",list,"InputBoxTemplate");w.search=search
    search:SetWidth(218);search:SetHeight(25);search:SetPoint("TOPLEFT",11,-7);search:SetAutoFocus(false);search:SetMaxLetters(80)
    w.hint=txt(list,"Поиск предметов, ID, места","GameFontDisableSmall",C.muted);w.hint:SetPoint("LEFT",search,"LEFT",5,0)
    search:SetScript("OnEditFocusGained",function()w.hint:Hide()end)
    search:SetScript("OnEditFocusLost",function(self)show(w.hint,self:GetText()=="")end)
    search:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    search:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    search:SetScript("OnTextChanged",function(self)
        if SP.updatingSearch then return end
        SP.state.query=self:GetText() or "";SP.state.history={};SP.state.view="list";changed(true)
    end)
    w.clearSearch=nativeBtn(list,"Сброс",60,23,function()
        local st=SP.state;st.query="";st.quality=nil;st.sourceKind="all";st.usable=false;st.view="list"
        SP.updatingSearch=true;search:SetText("");SP.updatingSearch=false;changed(true)
    end);w.clearSearch:SetPoint("TOPRIGHT",-8,-8)
    w.categoryButton=nativeBtn(list,"Категории",208,23,function()SP:OpenBrowse()end);w.categoryButton:SetPoint("TOPLEFT",7,-36)
    w.goalsButton=nativeBtn(list,"Мои цели",80,23,function()SP:SelectBrowseNode({root="goals"})end);w.goalsButton:SetPoint("TOPRIGHT",-7,-36)
    w.categoryTitle=label(list,"",0,0,1,1);w.categoryTitle:Hide()
    w.quality=nativeBtn(list,"Качество",73,21,function()
        local options={{id="all",label="Все качества"}}
        for q=0,7 do options[#options+1]={id=q,label=SP.quality[q][4],color=SP.quality[q]}end
        SP:OpenMenu(w.quality,options,SP.state.quality==nil and "all" or SP.state.quality,function(v)SP.state.quality=v~="all" and v or nil;changed(true)end,150)
    end);w.quality:SetPoint("TOPLEFT",7,-62)
    w.sourceFilter=nativeBtn(list,"Источник",73,21,function()
        SP:OpenMenu(w.sourceFilter,SP.sourceKinds,SP.state.sourceKind or "all",function(v)SP.state.sourceKind=v;changed(true)end,175)
    end);w.sourceFilter:SetPoint("LEFT",w.quality,"RIGHT",0,0)
    w.sort=nativeBtn(list,"Сортировка",73,21,function()
        SP:OpenMenu(w.sort,{{id="name",label="По имени"},{id="level",label="По уровню"},{id="quality",label="По редкости"},{id="ilvl",label="По iLvl"}},SP.state.sort,function(v)SP.state.sort=v;SP.state.descending=nil;SP.state.offset=0;SP:Refresh()end,140,true)
    end);w.sort:SetPoint("LEFT",w.sourceFilter,"RIGHT",0,0)
    w.usable=nativeBtn(list,"Мой ур.",73,21,function()SP.state.usable=not SP.state.usable;changed(true)end);w.usable:SetPoint("LEFT",w.sort,"RIGHT",0,0)
    w.resultLabel=txt(list,"","GameFontNormalSmall",C.muted);w.resultLabel:SetPoint("TOPLEFT",10,-88)
    w.columns={}
    w.rows={}
    for i=1,8 do
        local b=quietRow(list,290,31,function(self)
            if not self.item then return end
            if type(IsShiftKeyDown)=="function" and IsShiftKeyDown() and type(ChatEdit_InsertLink)=="function" and type(GetItemInfo)=="function" then
                local _,link=GetItemInfo(self.item.id);if link then ChatEdit_InsertLink(link);return end
            end
            SP:HideMenu();SP:SelectItem(self.item.id,true)
            if type(IsControlKeyDown)=="function" and IsControlKeyDown() then SP:OpenItemPreview()end
        end)
        b:SetPoint("TOPLEFT",7,-104-(i-1)*31);attachIcon(b,24)
        b.label:ClearAllPoints();b.label:SetPoint("TOPLEFT",34,-3);b.label:SetWidth(220);b.label:SetHeight(15)
        b.level=label(b,"",254,-3,31,15);b.level:SetJustifyH("RIGHT")
        b.ilvl=label(b,"",0,0,1,1);b.ilvl:Hide()
        b.meta=label(b,"",34,-17,246,13,nil,C.muted)
        b:SetScript("OnEnter",function(self)color(self.bg,LED.hover);if self.item then hoverItem(self,self.item.id)end end)
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d)SP.state.offset=SP.state.offset-d;SP:Refresh()end)
        w.rows[i]=b
    end
    w.empty=label(list,"Ничего не найдено.",12,-125,280,50,"GameFontNormal",C.muted)
    w.prev=nativeBtn(list,"<",38,22,function()SP.state.offset=SP.state.offset-#w.rows;SP:Refresh()end);w.prev:SetPoint("BOTTOMLEFT",7,7)
    w.nextb=nativeBtn(list,">",38,22,function()SP.state.offset=SP.state.offset+#w.rows;SP:Refresh()end);w.nextb:SetPoint("BOTTOMRIGHT",-7,7)
    w.page=txt(list,"","GameFontNormalSmall",C.muted);w.page:SetPoint("BOTTOM",0,12)

    -- Category tree is only displayed on demand; no permanent third pane.
    label(nav,"Категории",12,-8,190,20,"GameFontNormal",LED.gold)
    nativeBtn(nav,"Назад",70,22,function()w.navOpen=false;SP:Refresh()end):SetPoint("TOPRIGHT",-7,-5)
    w.navRows={}
    for i=1,14 do
        local b=quietRow(nav,290,23,function(self)if self.entry then SP:ClickBrowseNode(self.entry)end end)
        b:SetPoint("TOPLEFT",7,-33-(i-1)*23)
        b.meta=txt(b,"","GameFontNormalSmall",C.muted);b.meta:SetPoint("RIGHT",-6,0);b.meta:SetWidth(40);b.meta:SetJustifyH("RIGHT")
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d)SP.state.navOffset=(SP.state.navOffset or 0)-d;SP:RefreshTree()end)
        w.navRows[i]=b
    end
    w.navPrev=nativeBtn(nav,"<",35,22,function()SP.state.navOffset=(SP.state.navOffset or 0)-#w.navRows;SP:RefreshTree()end);w.navPrev:SetPoint("BOTTOMLEFT",7,7)
    w.navNext=nativeBtn(nav,">",35,22,function()SP.state.navOffset=(SP.state.navOffset or 0)+#w.navRows;SP:RefreshTree()end);w.navNext:SetPoint("BOTTOMRIGHT",-7,7)
    w.navPage=txt(nav,"","GameFontNormalSmall",C.muted);w.navPage:SetPoint("BOTTOM",0,12)
    -- Item card: primary route and essential actions.
    w.backButton=nativeBtn(acquire,"< Назад",92,22,function()
        local id=table.remove(SP.state.history)
        if id and SP.itemsByID[id] then SP:NavigateTo(id,false)
        else SP.state.view="list";SP:Refresh()end
    end);w.backButton:SetPoint("TOPLEFT",7,-6)
    w.catalogBack=nativeBtn(acquire,"Каталог",75,22,function()SP.state.view="list";SP:Refresh()end);w.catalogBack:SetPoint("LEFT",w.backButton,"RIGHT",4,0)
    w.previewOpen=nativeBtn(acquire,"Внешний вид",112,22,function(_,button)SP:OpenItemPreview(button=="RightButton")end);w.previewOpen:RegisterForClicks("LeftButtonUp","RightButtonUp");w.previewOpen:SetPoint("TOPRIGHT",-7,-6)
    w.itemIcon=acquire:CreateTexture(nil,"ARTWORK");w.itemIcon:SetWidth(36);w.itemIcon:SetHeight(36);w.itemIcon:SetPoint("TOPLEFT",10,-35)
    w.itemName=label(acquire,"",51,-35,243,29,"GameFontNormal")
    w.itemMeta=label(acquire,"",10,-76,285,26,nil,C.muted)
    label(acquire,"Получение",10,-107,115,18,"GameFontNormal",LED.gold)
    w.srcPicker=nativeBtn(acquire,"Источники",110,22,function()SP:OpenSourcePicker()end);w.srcPicker:SetPoint("TOPRIGHT",-7,-103)
    w.srcPrev=nativeBtn(acquire,"<",25,21,function()SP:CycleSource(-1)end);w.srcPrev:SetPoint("TOPLEFT",125,-103)
    w.srcNext=nativeBtn(acquire,">",25,21,function()SP:CycleSource(1)end);w.srcNext:SetPoint("LEFT",w.srcPrev,"RIGHT",2,0)
    
    w.acquireEmpty=label(acquire,"",10,-133,282,150,"GameFontNormal",C.muted)
    local routeHeader=inset(acquire,288,29,8,-130);w.routeHeader=routeHeader
    w.sourceMethod=label(routeHeader,"",6,-4,150,22,"GameFontNormal",LED.gold)
    w.sourceChance=label(routeHeader,"",152,-4,130,22,"GameFontNormalSmall",C.green);w.sourceChance:SetJustifyH("RIGHT")
    
    local scroll=CreateFrame("ScrollFrame","SirusSpotlightDetailsScroll",acquire,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",10,-164);scroll:SetWidth(265);scroll:SetHeight(128)
    local child=CreateFrame("Frame",nil,scroll);child:SetWidth(265);child:SetHeight(128);scroll:SetScrollChild(child)
    w.detailChild=child;w.detailScroll=scroll;w.routeRows={}
    scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",function(self,d)
        if self.GetVerticalScroll then self:SetVerticalScroll(math.max(0,math.min(child:GetHeight()-128,self:GetVerticalScroll()-d*28))) end
    end)
    w.detailsToggle=nativeBtn(acquire,"Подробнее",90,21,function()SP.state.detailsExpanded=not SP.state.detailsExpanded;SP.state.materialsExpanded=false;SP:Refresh()end)
    w.materialToggle=nativeBtn(acquire,"Материалы",90,21,function()SP.state.materialsExpanded=true;SP.state.detailsExpanded=false;SP:Refresh()end)
    w.mapButton=nativeBtn(acquire,"Карта",81,21,function()SP:ShowMapMenu(w.mapButton)end)
    w.farmButton=nativeBtn(acquire,"Все места",112,21,function()SP:OpenFarmPicker()end)
    w.reagentPage=nativeBtn(acquire,">",60,21,function()SP.state.reagentPage=(SP.state.reagentPage or 1)+1;SP:Refresh()end);w.reagentPage:SetPoint("TOPRIGHT",-7,-164)
    w.recipeHeading=label(acquire,"",10,-165,215,26,"GameFontNormalSmall",C.text)
    w.reagents={}
    for i=1,4 do
        local b=quietRow(acquire,288,23,function(self)if self.reagent then SP:NavigateTo(self.reagent.id,true)end end)
        b:SetPoint("TOPLEFT",8,-190-(i-1)*24);attachIcon(b,18)
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",28,0);b.label:SetWidth(172);b.label:SetHeight(20)
        b.number=txt(b,"","GameFontNormalSmall",C.muted);b.number:SetPoint("RIGHT",-5,0)
        b:SetScript("OnEnter",function(self)color(self.bg,LED.hover);if self.reagent then hoverItem(self,self.reagent.id)end end)
        w.reagents[i]=b
    end
    w.progress=label(acquire,"",10,-321,285,24,nil,C.muted)
    w.track=nativeBtn(acquire,"Отслеживать",145,24,function()
        local id=SP.state.selected;if not id then return end
        if SP:GetGoal(id)then SP:RemoveGoal(id)else SP:SetGoal(id,1);local _,src=SP:GetSelectedSource();SP:ChooseGoalSource(id,src);SP.db.hudVisible=true end;SP:Refresh()
    end);w.track:SetPoint("TOPLEFT",7,-346)
    w.minus=nativeBtn(acquire,"-",25,24,function()local id=SP.state.selected;local g=SP:GetGoal(id);if g then SP:SetGoal(id,g.quantity-1);SP:Refresh()end end);w.minus:SetPoint("LEFT",w.track,"RIGHT",2,0)
    w.plus=nativeBtn(acquire,"+",25,24,function()local id=SP.state.selected;local g=SP:GetGoal(id);if g then SP:SetGoal(id,g.quantity+1);SP:Refresh()end end);w.plus:SetPoint("LEFT",w.minus,"RIGHT",1,0)
    w.done=nativeBtn(acquire,"Готово",88,24,function()SP:MarkDone(SP.state.selected);SP:Refresh()end);w.done:SetPoint("TOPRIGHT",-7,-346)
    w.attemptMinus=nativeBtn(acquire,"- попытка",95,18,function()local it,src=SP:GetSelectedSource();if it then SP:ChangeAttempts(it.id,src,-1);SP:Refresh()end end);w.attemptMinus:SetPoint("BOTTOMRIGHT",-107,2)
    w.attemptPlus=nativeBtn(acquire,"+ попытка",95,18,function()local it,src=SP:GetSelectedSource();if it then SP:ChangeAttempts(it.id,src,1);SP:Refresh()end end);w.attemptPlus:SetPoint("BOTTOMRIGHT",-7,2)
    -- Optional model panel instead of dedicating half the catalogue to a model.
    local preview=inset(w,304,390,6,-36);w.previewPane=preview
    label(preview,"ВНЕШНИЙ ВИД",12,-10,180,18,"GameFontNormal",LED.gold)
    nativeBtn(preview,"Назад",75,23,function()w.previewOpenState=false;SP:Refresh()end):SetPoint("TOPRIGHT",-7,-5)
    local stage=inset(preview,282,278,11,-36)
    w.previewIcon=stage:CreateTexture(nil,"ARTWORK");w.previewIcon:SetWidth(64);w.previewIcon:SetHeight(64);w.previewIcon:SetPoint("CENTER")
    local function makeModel(kind)
        local ok,m=pcall(CreateFrame,kind,nil,stage)
        if not ok or not m then return nil end
        m:SetPoint("TOPLEFT",4,-4);m:SetPoint("BOTTOMRIGHT",-4,4);m:Hide();return m
    end
    w.previewModel=makeModel("DressUpModel");w.companionModel=makeModel("PlayerModel")
    w.previewText=label(preview,"",10,-319,282,35,nil,C.muted)
    w.previewLeft=nativeBtn(preview,"<",28,22,function()SP:RotatePreview(-math.pi/6)end);w.previewLeft:SetPoint("BOTTOMLEFT",7,7)
    w.previewRight=nativeBtn(preview,">",28,22,function()SP:RotatePreview(math.pi/6)end);w.previewRight:SetPoint("LEFT",w.previewLeft,"RIGHT",2,0)
    w.previewReload=nativeBtn(preview,"Обновить",80,22,function()SP:RefreshPreview(true)end);w.previewReload:SetPoint("LEFT",w.previewRight,"RIGHT",4,0)
    w.previewNative=nativeBtn(preview,"Примерочная",116,22,function()if w.previewLink and type(DressUpItemLink)=="function" then pcall(DressUpItemLink,w.previewLink)end end);w.previewNative:SetPoint("BOTTOMRIGHT",-7,7)
    self.state.view="list"
    place(w,self.db.windowPoint,"RIGHT",-40,0)
    tinsert(UISpecialFrames,"SirusSpotlightWindow")
    w:SetScript("OnShow",function()fit();SP:RefreshPreview(true)end)
    w:SetScript("OnHide",function()search:ClearFocus();GameTooltip:Hide();SP:HideMenu();if SP.picker then SP.picker:Hide()end;w.navOpen=false;w.previewOpenState=false end)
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

local routeTarget={drop="Кого победить",dungeon="Кого победить",raid="Кого победить",
    fishing="Что ловить",gather="Что собрать",container="Что открыть",chest="Что открыть",
    craft="Что изготовить",vendor="У кого купить",quest="Какое задание",event="Какое событие",
    achievement="Какое достижение",reputation="Репутация"}
function SP:SourceFields(it,src,expanded)
    local fields={}
    if not src then return fields end
    local function add(title,value,warning)
        if value~=nil and tostring(value)~="" then fields[#fields+1]={title=title,value=tostring(value),warning=warning} end
    end
    local availability=self:SourceAvailability(src)
    if availability and src.availability~="confirmed" then add("Доступность",availability,true) end
    add(routeTarget[src.kind] or "Источник",src.recipeName or src.name or "Не указано")
    local zones=self:GetSourceZones(src)
    if src.kind=="craft" then
        add("Профессия",src.profession or "Не указана")
    else
        local names={}
        for _,zone in ipairs(zones)do names[#names+1]=zone.name end
        local where=src.location
        if #names>1 then where=table.concat(names,"\n")
        elseif not where and #names==1 then where=names[1] end
        add("Где искать",where or "Место не подтверждено")
        for _,zone in ipairs(zones)do
            if zone.outside and zone.outside.name then add("Вход в подземелье",zone.outside.name);break end
        end
    end
    add("Режим",src.difficulty)
    if src.cost then add("Цена",tostring(src.cost)..(src.currency and " "..src.currency or ""))end
    add("Требуемый навык",src.skill)
    add("Где взять рецепт",src.recipeSource)
    add("Цепочка заданий",src.questChain)
    add("Штук за изготовление",src.yield)
    add("Условие",src.requirement)
    if src.recipeIncomplete then add("Важно","Рецепт неполный: расчёт общего количества материалов отключён.",true)end
    if src.chanceScope=="container" then add("Шанс в сундуке","Не вероятность за убийство босса.",true)end
    if expanded then
        if src.vendorID then add("ID торговца",src.vendorID) end
        if src.npcID then add("ID существа",src.npcID) end
        if src.displayID or src.modelID then add("ID модели",src.displayID or src.modelID) end
        if src.objectID then add("ID объекта",src.objectID) end
        if src.recipeID then add("ID рецепта",src.recipeID) end
        if src.questID then add("ID задания",src.questID) end
        if src.interior then add("Положение внутри",string.format("Этаж %d | %.1f, %.1f",src.interior.floor,src.interior.x,src.interior.y)) end
        local points=0
        for _,zone in ipairs(zones)do points=points+#(zone.points or {}) end
        if #zones>0 then add("Точки на карте",points>0 and tostring(points) or "Точных координат нет") end
        add("Примечание",src.notes)
        if it then
            add("Данные",it.status=="partial" and "Запись частичная; часть сведений может отсутствовать." or nil,true)
            add("Примечание к предмету",it.notes)
            add("Дата проверки",src.observedAt or it.observedAt)
            if src.provenance or it.provenance then add("Источник данных","База Sirus x3") end
            add("ID предмета",it.id)
        end
    end
    return fields
end
function SP:RenderSourceFields(fields)
    local w=self.window
    local signature={}
    for _,field in ipairs(fields)do signature[#signature+1]=field.title..": "..field.value end
    local body=table.concat(signature,"\n")
    if w.lastDetails==body then return end
    -- Text in separate, individually sized blocks, not one long FontString.
    local y=0
    for i,field in ipairs(fields)do
        local row=w.routeRows[i]
        if not row then
            row=panel(w.detailChild,265,30,i%2==0 and LED.alt or LED.row)
            row.heading=label(row,"",5,-3,255,nil,"GameFontNormalSmall",LED.gold)
            row.value=label(row,"",5,-16,255,nil,"GameFontNormalSmall",C.text)
            w.routeRows[i]=row
        end
        row.heading:SetText(field.title);row.value:SetText(field.value)
        tint(row.heading,field.warning and C.warning or LED.gold)
        tint(row.value,field.warning and C.warning or C.text)
        local h=math.max(12,(row.value:GetStringHeight() or 12))+20
        row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-y);row:SetHeight(h);row:Show();y=y+h+3
    end
    for i=#fields+1,#w.routeRows do w.routeRows[i]:Hide() end
    w.detailChild:SetHeight(math.max(128,y));w.lastDetails=body
    if w.detailScroll.UpdateScrollChildRect then w.detailScroll:UpdateScrollChildRect()end
    w.detailScroll:SetVerticalScroll(0)
    local scrollbar=_G["SirusSpotlightDetailsScrollScrollBar"]
    if scrollbar then show(scrollbar,y>128) end
end

function SP:RefreshSources()
    local w,st=self.window,self.state
    local it,src=self:GetSelectedSource()
    local total=it and #it.sources or 0
    show(w.srcPicker,total>1);w.srcPicker.label:SetText("Источники "..(st.sourceIndex or 1).."/"..total);enable(w.srcPicker,total>1)
    show(w.srcPrev,total>1);show(w.srcNext,total>1)
    enable(w.srcPrev,total>1);enable(w.srcNext,total>1)
    local count=self:CountFarmZones(it)
    w.farmButton.label:SetText("Места ("..count..")")
    local zones=self:GetSourceZones(src)
    enable(w.mapButton,#zones>0)
    w.mapButton.label:SetText(#zones>1 and ("Карта ("..#zones..")") or "Карта")
    show(w.acquireEmpty,not src)
    local emptyText=it and "Способ получения пока неизвестен.\n\nМы не добавляем неподтверждённые места и шансы." or "Выбери предмет."
    if it and it.indexHint then emptyText=emptyText.."\n"..it.indexHint end
    if it and it.notes then emptyText=emptyText.."\n"..it.notes end
    w.acquireEmpty:SetText(emptyText)
    show(w.routeHeader,src~=nil)
    local regs=src and src.reagents or {}
    local hasRegs=#regs>0
    local materials=hasRegs and (st.materialsExpanded or not st.detailsExpanded)
    nativeActive(w.materialToggle,materials);nativeActive(w.detailsToggle,src~=nil and not materials and st.detailsExpanded)
    w.detailsToggle.label:SetText(st.detailsExpanded and not materials and "Кратко" or "Подробнее")
    show(w.detailScroll,src~=nil and not materials)
    show(w.recipeHeading,materials)
    local buttons={}
    local function action(button,visible)
        show(button,visible);if visible then buttons[#buttons+1]=button end
    end
    action(w.detailsToggle,src~=nil);action(w.materialToggle,hasRegs)
    action(w.farmButton,count>1);action(w.mapButton,#zones>0)
    local buttonWidth=math.floor((290-(#buttons-1)*3)/math.max(1,#buttons))
    for i,button in ipairs(buttons)do
        button:ClearAllPoints();button:SetWidth(buttonWidth);button:SetPoint("TOPLEFT",7+(i-1)*(buttonWidth+3),-296)
    end
    if src then
        w.sourceMethod:SetText(self:SourceStatusPrefix(src)..(self.sourceName[src.kind] or "Другой способ"))
        tint(w.sourceMethod,self:SourceStatusPrefix(src)~="" and C.warning or LED.gold)
        w.sourceChance:SetText(src.chance~=nil and ("Шанс: "..self:ChanceText(src)) or lootKinds[src.kind] and "Шанс: нет данных" or "")
        w.recipeHeading:SetText((src.profession or "Профессия не указана").."\n"..(src.recipeName or src.name or ""))
        self:RenderSourceFields(self:SourceFields(it,src,st.detailsExpanded))
    end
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
            progress="Цель: "..have.." / "..want..(learned and " | Изучено" or done and " | Готово" or "")
            if src and src.chance~=nil then progress=progress..(src.chanceScope=="container" and " | Открытий: " or " | Попыток: ")..self:Attempts(it.id,src) end
        else progress=owned>0 and ("Уже есть: "..owned) or "Добавить в список задач" end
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
    w.categoryTitle:SetText(title);w.categoryButton.label:SetText(title.."  >")
    nativeActive(w.goalsButton,st.category=="goals")
    local items=self:FilteredItems();local n=#items;local size=#w.rows
    if st.selected then
        local found=false;for _,it in ipairs(items)do if it.id==st.selected then found=true;break end end
        if not found then st.selected=nil;st.sourceIndex=1;st.sourceOffset=nil end
    end
    st.offset=math.max(0,math.min(st.offset or 0,math.max(0,n-size)))
    w.resultLabel:SetText("Найдено: "..n)
    w.quality.label:SetText(st.quality==nil and "Качество" or qualLabels[st.quality]);tint(w.quality.label,self.quality[st.quality] or C.text)
    w.sourceFilter.label:SetText((not st.sourceKind or st.sourceKind=="all") and "Источник" or self.sourceName[st.sourceKind] or "Источник")
    w.sort.label:SetText(sortLabels[st.sort] or "По имени")
    for field,b in pairs(w.columns)do
        local desc=st.descending==true or (st.descending==nil and field=="quality")
        b.label:SetText(b.baseTitle..(st.sort==field and (desc and " v" or " ^") or ""))
        rowActive(b,st.sort==field,false)
    end
    w.usable.label:SetText(st.usable and "Мой ур. +" or "Мой ур.");nativeActive(w.usable,st.usable)
    local focused=w.search.HasFocus and w.search:HasFocus()
    show(w.hint,w.search:GetText()=="" and not focused)
    for i,row in ipairs(w.rows)do
        local it=items[st.offset+i];row.item=it
        if it then
            row.label:SetText(it.name);tint(row.label,self.quality[it.quality] or C.text);row.icon:SetTexture(icon(it.id))
            row.level:SetText(it.level and ("Ур."..it.level) or "—");row.ilvl:SetText(it.ilvl and tostring(it.ilvl) or "—")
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
    enable(w.prev,st.offset>0);enable(w.nextb,st.offset+size<n);enable(w.backButton,true)
    local it=self:GetSelectedSource()
    if it then
        w.itemName:SetText(it.name);tint(w.itemName,self.quality[it.quality] or C.text);w.itemIcon:SetTexture(icon(it.id))
        w.itemMeta:SetText((it.level and "Ур. "..it.level.."   " or "")..(it.ilvl and "iLvl "..it.ilvl.."   " or "").."ID "..it.id.."\n"..(it.subtype or self:BrowseRootLabel(self:BrowseCategory(it)))..(it.slot and " / "..it.slot or ""))
    else
        w.itemName:SetText("Выбери предмет");tint(w.itemName,C.text);w.itemMeta:SetText("Внешний вид и способы получения появятся здесь.")
        w.itemIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    local itemView=it~=nil and st.view=="item" and not w.navOpen
    show(w.navPane,w.navOpen);show(w.listPane,not w.navOpen and not itemView)
    show(w.detailPane,itemView and not w.previewOpenState);show(w.previewPane,itemView and w.previewOpenState)
    if not itemView then w.previewOpenState=false end
    self:RefreshPreview(false);self:RefreshSources()
    enable(w.previewOpen,it~=nil and (it.category=="armor" or it.category=="weapons" or it.category=="mounts" or it.category=="pets"))
    local actual=self:GetPlayerRealm()
    w.worldLabel:SetText("База "..(self.dataRealm or "?")..(actual==self.dataRealm and "" or " | другой сервер"))
    tint(w.worldLabel,actual==self.dataRealm and C.muted or C.warning)
    w.footer:SetText("v"..self.version.." | "..#self.items)
    self:RefreshHUD()
end

function SP:ToggleWindow()
    if self.window:IsShown() then self.window:Hide() else self.window:Show();self:Refresh() end
end

function SP:PositionHUD()
    if not self.hud then return end
    local h=self.hud
    if self.db.hudPoint then place(h,self.db.hudPoint,"TOPRIGHT",-32,-225);return end
    local anchor=_G.WatchFrame or _G.QuestWatchFrame
    if anchor and type(anchor.IsShown)=="function" and anchor:IsShown() then
        h:ClearAllPoints();h:SetPoint("TOPRIGHT",anchor,"BOTTOMRIGHT",0,-9)
    else place(h,nil,"TOPRIGHT",-32,-225)end
end

function SP:CreateHUD()
    if self.hud then return end
    local h=CreateFrame("Frame","SirusSpotlightTracker",UIParent);self.hud=h
    h:SetWidth(248);h:SetHeight(26);h:SetFrameStrata("MEDIUM");h:EnableMouse(true);h:SetClampedToScreen(true)
    local header=panel(h,248,23,{.09,.075,.05,.55});header:SetPoint("TOPLEFT");drag(h,header,"hudPoint");h.header=header
    h.title=label(header,"Цели Spotlight",6,-4,190,17,"GameFontNormal",LED.gold)
    h.expand=nativeBtn(header,"-",20,19,function()SP.db.hudExpanded=not (SP.db.hudExpanded~=false);SP:RefreshHUD()end);h.expand:SetPoint("RIGHT",-22,0)
    h.close=nativeBtn(header,"X",20,19,function()SP.db.hudVisible=false;SP:RefreshHUD()end);h.close:SetPoint("RIGHT",0,0)
    h.rows={}
    for i=1,5 do
        local row=CreateFrame("Button",nil,h);row:SetWidth(248);row:SetHeight(42);row:SetPoint("TOPLEFT",0,-25-(i-1)*43)
        row.bg=fill(row,{.035,.035,.035,.38})
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetWidth(20);row.icon:SetHeight(20);row.icon:SetPoint("TOPLEFT",4,-3)
        row.name=label(row,"",29,-3,179,15,"GameFontNormalSmall",LED.gold)
        row.detail=label(row,"",29,-19,185,21,"GameFontNormalSmall",C.text)
        row:SetScript("OnClick",function(self)
            if not self.goalID then return end
            SP.window:Show();SP:NavigateTo(self.goalID,true)
        end)
        row:SetScript("OnEnter",function(self)if self.goalID then hoverItem(self,self.goalID)end end)
        row:SetScript("OnLeave",function()GameTooltip:Hide()end)
        row.map=nativeBtn(row,"M",19,18,function()
            local id=row.goalID;if not id then return end
            local it=SP.itemsByID[id];local src=SP:GetGoalSource(id);local zones=SP:GetSourceZones(src)
            if #zones==1 then SP:OpenSourceMap(it,src,zones[1])
            elseif #zones>1 then SP.window:Show();SP:NavigateTo(id,true);SP:ShowMapMenu(SP.window.mapButton) end
        end);row.map:SetPoint("TOPRIGHT",-2,-2)
        row.attempt=nativeBtn(row,"+",19,18,function()
            local id=row.goalID;if not id then return end
            SP:ChangeAttempts(id,SP:GetGoalSource(id),1)
            if SP.window:IsShown()then SP:Refresh()else SP:RefreshHUD()end
        end);row.attempt:SetPoint("BOTTOMRIGHT",-2,2)
        row:Hide();h.rows[i]=row
    end
    h.page=nativeBtn(h,"Ещё цели >",248,20,function()h.offset=(h.offset or 0)+5;SP:RefreshHUD()end)
    h.page:SetPoint("TOPLEFT",0,-242);h.page:Hide()
    h.empty=label(h,"Нет активных целей",8,-29,235,18,"GameFontNormalSmall",C.muted)
    self:PositionHUD();h:Hide()
end

function SP:RefreshHUD()
    local h=self.hud;if not h then return end
    if not self.db.hudVisible then h:Hide();return end
    local ids={}
    for id in pairs(self.goals or {})do
        if self.itemsByID[id] then
            local _,_,done=self:GoalProgress(id)
            if not done or self.db.hudHideCompleted==false then ids[#ids+1]=id end
        end
    end
    table.sort(ids,function(a,b)return tonumber(a)<tonumber(b)end)
    local activeID=self:ActiveGoalID();local found=false
    for _,id in ipairs(ids)do if id==activeID then found=true;break end end
    if not found then activeID=ids[1];self:SetActiveGoal(activeID) end
    h.activeID=activeID
    local expanded=self.db.hudExpanded~=false
    local offset=h.offset or 0;if offset>=#ids then offset=0 end;h.offset=offset
    h.title:SetText("Цели Spotlight ("..#ids..")");h.expand.label:SetText(expanded and "-" or "+")
    for i,row in ipairs(h.rows)do
        local id=expanded and ids[offset+i] or nil;row.goalID=id
        if id then
            local it=self.itemsByID[id];local have,want,done,learned=self:GoalProgress(id);local src=self:GetGoalSource(id)
            row.icon:SetTexture(icon(id));row.name:SetText(it.name);tint(row.name,LED.gold)
            local target=src and (src.location or src.name or "Источник не указан") or "Источник неизвестен"
            row.detail:SetText((done and "Готово: " or "")..have.."/"..want.."  "..target)
            tint(row.detail,done and C.green or C.text)
            show(row.map,#self:GetSourceZones(src)>0);show(row.attempt,src and src.chance~=nil)
            row:Show()
        else row:Hide()end
    end
    show(h.empty,expanded and #ids==0);show(h.page,expanded and #ids>5)
    if #ids>5 then h.page.label:SetText((offset+1).."–"..math.min(offset+5,#ids).." / "..#ids.."  >") end
    h:SetHeight(not expanded and 24 or #ids==0 and 50 or (25+math.min(5,#ids-offset)*43+(#ids>5 and 22 or 0)))
    if expanded and #ids==0 then h.empty:SetText(self:GoalCount()>0 and "Все цели выполнены" or "Нет активных целей") end
    if not self.db.hudPoint then self:PositionHUD()end
    h:Show()
end

function SP:ToggleHUD()
    self.db.hudVisible=not self.db.hudVisible
    if self.db.hudVisible then self.db.hudExpanded=true end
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
    -- UIPanelDialogTemplate creates its own close button on 3.3.5.
    -- Use a plain frame so the picker owns exactly one close control.
    local f=CreateFrame("Frame","SirusSpotlightFarmPicker",self.window);self.picker=f
    f:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=14,insets={left=4,right=4,top=4,bottom=4}})
    f:SetBackdropColor(.045,.037,.028,1);f:SetBackdropBorderColor(unpack(LED.border))
    f:SetWidth(304);f:SetHeight(300);f:SetFrameStrata("DIALOG");f:SetFrameLevel(self.window:GetFrameLevel()+50)
    f:SetPoint("CENTER",self.window,"CENTER",0,0);f:EnableMouse(true)
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",8,-2);header:SetWidth(260);header:SetHeight(26)
    f.title=txt(header,"","GameFontNormal",C.text);f.title:SetPoint("LEFT",6,0);f.title:SetWidth(205);f.title:SetJustifyH("LEFT")
    f.close=nativeBtn(f,"Назад",58,22,function()f:Hide()end);f.close:SetPoint("TOPRIGHT",-10,-5)
    f.subtitle=txt(f,"","GameFontNormalSmall",C.muted);f.subtitle:SetPoint("TOPLEFT",14,-35);f.subtitle:SetWidth(276);f.subtitle:SetJustifyH("LEFT")
    f.rows={}
    for i=1,5 do
        local row=nativeBtn(f,"",276,35,function(b)
            local e=b.entry;if not e then return end
            if f.kind=="zones" then
                SP:OpenFarmLocation(f.item,e)
            else
                if SP.state.selected~=f.item.id then f:Hide();return end
                f:Hide();SP:PickAcquisition(e.index)
            end
        end)
        row:SetPoint("TOPLEFT",14,-67-(i-1)*37)
        row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",8,-3);row.label:SetWidth(260);row.label:SetHeight(15);row.label:SetJustifyH("LEFT")
        row.meta=txt(row,"","GameFontNormalSmall",C.muted);row.meta:SetPoint("BOTTOMLEFT",8,3);row.meta:SetWidth(260);row.meta:SetHeight(13);row.meta:SetJustifyH("LEFT")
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
    f.title:SetText(f.kind=="zones" and "Все места" or "Источники")
    f.subtitle:SetText(f.item.name.."\n"..(f.kind=="zones" and ("Зон: "..n.." | совпадающие точки объединены") or ("Способов: "..n.." • выбери источник")))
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
