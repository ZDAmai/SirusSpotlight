-- Mock interface API and exercise runtime behavior with fixture inventory.
local frames,methods={},{}
local blank=function()end
local MT={__index=function(t,k)
    if methods[k] then return methods[k] end
    -- UI API no-ops are limited to explicitly enumerated names.
    if k:match("^Set") or k:match("^Register") or k:match("^Unregister") or k=="ClearAllPoints" or k=="ClearFocus" or k=="EnableMouse" or k=="EnableMouseWheel" or k=="UpdateScrollChildRect" or k=="StartMoving" or k=="StopMovingOrSizing" or k=="AddMessage" or k=="AddLine" then return blank end
end}
local function make()
 local t=setmetatable({scripts={},shown=true,width=140,height=140,value="",enabled=true},MT)
 frames[#frames+1]=t;return t
end
function CreateFrame(_,name,parent,template)local f=make();f.template=template;f.parent=parent;if name then _G[name]=f end;return f end
function methods:CreateTexture()return make()end
function methods:CreateFontString()return make()end
function methods:SetScript(k,v)self.scripts[k]=v end
function methods:GetScript(k)return self.scripts[k]end
function methods:SetWidth(w)self.width=w end
function methods:SetHeight(h)self.height=h end
function methods:GetWidth()return self.width end
function methods:GetHeight()return self.height end
function methods:GetCenter()return 100,100 end
function methods:GetEffectiveScale()return 1 end
function methods:GetFrameLevel()return 1 end
function methods:SetText(v)self.value=v end
function methods:SetTexture(v)self.texturePath=v end
function methods:SetVertexColor(...)self.color={...}end
function methods:SetRotation(a)self.rotation=a end
function methods:SetAlpha(a)self.alpha=a end
function methods:SetTexCoord(...)self.uv={...}end
function methods:GetText()return self.value end
function methods:GetStringHeight()return 20 end
function methods:SetPoint(...)self.point={...}end
function methods:SetUnit(unit)self.previewUnit=unit end
function methods:Undress()self.undressed=true end
function methods:TryOn(link)self.triedLink=link end
function methods:SetFacing(angle)self.facing=angle end
function methods:ClearModel()self.triedLink=nil;self.creature=nil end
function methods:SetCreature(id)self.creature=id end
local pendingItem=nil
function GetItemInfo(id)
    if pendingItem==id then return nil end
    local item=SirusSpotlight and SirusSpotlight.itemsByID[id]
    if not item then return nil end
    return item.name,"item:"..id,item.quality,item.ilvl,item.level,"","",1,item.category=="weapons" and "INVTYPE_2HWEAPON" or item.category=="armor" and "INVTYPE_CHEST" or ""
end
function IsDressableItem(link)
    local id=tonumber(link:match("item:(%d+)"))
    local item=SirusSpotlight.itemsByID[id]
    return item and (item.category=="weapons" or item.category=="armor")
end
local nativeDressed
function DressUpItemLink(link)nativeDressed=link end
function methods:GetPoint()return "CENTER",nil,"CENTER",0,0 end
function methods:Show()self.shown=true;if self.scripts.OnShow then self.scripts.OnShow(self)end end
function methods:Hide()self.shown=false;if self.scripts.OnHide then self.scripts.OnHide(self)end end
function methods:IsShown()return self.shown end
function methods:Enable()self.enabled=true end
function methods:Disable()self.enabled=false end
function GetCursorPosition()return 200,100 end
function UnitName()return "Тест"end
function GetRealmName()return "Neverest x3"end
function UnitLevel()return 27 end
local inventory={}
function GetItemCount(id)return inventory[id] or 0 end
local companionSpells={}
function GetNumCompanions(kind)return kind=="MOUNT" and #companionSpells or 0 end
function GetCompanionInfo(kind,i)return 1,"mount",companionSpells[i] end
UIParent=make();UIParent.width=1920;UIParent.height=1080
Minimap=make();GameTooltip=make();DEFAULT_CHAT_FRAME=make();UISpecialFrames={};SlashCmdList={};tinsert=table.insert
WorldMapFrame=make();WorldMapButton=make();WorldMapFrame:Hide();WorldMapButton.width=1000;WorldMapButton.height=668
local mapC,mapZ,mapFloor=1,1,0
local mapZones={{"Степи","Когтистые горы","Предгорья Хилсбрада"},{"Болотина","Дун Морог","Красногорье","Серебряный бор"},{"Зангартопь","Лес Тероккар"},{"Низина Шалозар","Призрачные земли"}}
function GetMapContinents()return "Калимдор","Восточные королевства","Запределье","Нордскол"end
function GetMapZones(c)return unpack(mapZones[c])end
function GetCurrentMapContinent()return mapC end
function GetCurrentMapZone()return mapZ end
function GetCurrentMapDungeonLevel()return mapFloor end
local zoomCalls=0
function SetMapZoom(c,z)zoomCalls=zoomCalls+1;mapC,mapZ,mapFloor=c,z,0 end
local realZone,playerX,playerY,facing,rotating,inInstance="Зангартопь",.5,.5,0,false,false
function GetRealZoneText()return realZone end
function GetPlayerMapPosition(unit)assert(unit=="player");return playerX,playerY end
function GetPlayerFacing()return facing end
function GetCVar(key)return key=="rotateMinimap" and (rotating and "1" or "0") or "0"end
function IsInInstance()return inInstance end
function ShowUIPanel(f)f:Show();mapC,mapZ=1,1 end
function HideUIPanel(f)f:Hide()end
SirusSpotlightDB={trackedID=155917}
local event
local prefix = ""
local probe = io.open("Core.lua", "r")
if probe then probe:close() else prefix = "SirusSpotlight/" end
for _,path in ipairs({"Core","Goals","Catalog_x3","Map","Farm","Arrow","Window","Minimap"})do
 assert(loadfile(prefix..path..".lua"))()
 if path=="Core"then event=frames[#frames]end
end
event.scripts.OnEvent(event,"ADDON_LOADED","SirusSpotlight")
local SP=SirusSpotlight
local n=0
local function check(v,name)assert(v,name);n=n+1;print("PASS "..name)end
check(SP.window and SP.minimapButton and SP.hud,"initialization")
check(not SP.window:IsShown(),"hidden on startup")
check(SP.window.width==316 and SP.window.height==448 and #SP.window.rows==8,"compact backpack-sized layout")
check(SP.window.hudButton.template=="UIPanelButtonTemplate" and SP.hud.width==248,"native controls and quest-style tracker")
local function routeText()
    local lines={}
    for _,row in ipairs(SP.window.routeRows) do
        if row:IsShown() then lines[#lines+1]=row.heading.value..": "..row.value.value end
    end
    return table.concat(lines,"\n")
end
local function routeValue(title)
    for _,row in ipairs(SP.window.routeRows)do
        if row:IsShown() and row.heading.value==title then return row.value.value end
    end
end
check(SP.window.clearSearch.label.value=="Сброс","search reset is not a second close cross")

if arg and arg[1]=="pilot" then
    check(SP.version:find("-pilot",1,true)~=nil,"test version label")
    check(#SP.items==863 and SP.knownCount==127,"pilot catalog counts")
    local ore=SP.itemsByID[2770]
    check(ore and #ore.sources==38,"ore has 38 mapped sources")
    local vein
    for _,src in ipairs(ore.sources) do
        if src.objectID==103713 then vein=src;break end
    end
    check(vein and vein.chance==100 and #vein.zones[1].points==3,"verified ore pin coordinates")
    local bar=SP.itemsByID[2840]
    local recipe
    for _,src in ipairs(bar.sources) do if src.kind=="craft" then recipe=src;break end end
    check(recipe and recipe.recipeID==2657 and SP:CanPlanRecipe(recipe),"copper recipe")
    check(recipe.reagents[1].id==2770 and recipe.reagents[1].count==1 and recipe.yield==1,"confirmed reagent quantity and yield")
    SP:NavigateTo(13505)
    local sword,boss=SP:GetSelectedSource()
    check(sword and sword.id==13505 and boss.npcID==10440 and boss.chance==1,"sword source selection")
    check(boss.interior.floor==2 and SP:FormatDetails(sword,boss):find("этаж 2",1,true),"instance floor detail")
    check(boss.zones[1].instance and not boss.zones[1].points,"no fake outdoor boss coordinate")
    SP:NavigateTo(155919)
    local mount,school=SP:GetSelectedSource()
    check(mount and mount.spellID==307396 and school.chance==.2 and school.kind=="fishing","fishing mount")
    check(#school.zones[1].points>0,"curated fishing points preserved")
    local horse=SP.itemsByID[13335]
    check(horse and horse.sources[1].npcID==10440 and horse.sources[1].chance==1,"deathcharger loot data")
    local gem=SP.itemsByID[774]
    check(gem and #gem.sources==2,"gem prospecting and mining")
    local pet=SP.itemsByID[157648]
    check(pet and pet.category=="pets" and #pet.sources==0,"indexed pet with no invented sources")
    local hinted=SP.itemsByID[155522]
    check(hinted and SP:FormatDetails(hinted,nil):find("не подтверждает",1,true),"unconfirmed listing hint")
    check(not SP.itemsByID[1895],"technical item withheld from browse")
    SP:NavigateTo(3191)
    check(SP.window.detailPane:IsShown() and not SP.window.listPane:IsShown(),"pilot opens separate compact card")
    SP.window.previewOpen.scripts.OnClick();check(nativeDressed=="item:3191","pilot native dressing room")
    check(SP.window.sourceChance.value=="Шанс: 50%" and routeValue("Кого победить")=="Командир Спрингвейл","pilot separated chance and boss")
    check(routeValue("Где искать")=="Крепость Темного Клыка","pilot dungeon in separate location field")
    SP:NavigateTo(155917)
    check(SP.window.sourceMethod.value=="Рыбалка" and SP.window.sourceChance.value=="Шанс: 0.2%","pilot fishing method and chance")
    check(routeValue("Что ловить")=="Косяк огнеперого луциана" and routeValue("Где искать")=="Болотина\nПредгорья Хилсбрада\nКогтистые горы","pilot fishing locations on separate lines")
    SP:OpenSourcePicker()
    check(not SP.picker.template and SP.picker.close.label.value=="Назад","picker has no inherited extra close button");SP.picker:Hide()
    SP:NavigateTo(3191)
    SP.window.track.scripts.OnClick();check(SP.db.hudVisible and SP.hud:IsShown(),"tracking automatically shows quest panel")
    SP:NavigateTo(13505);SP.window.track.scripts.OnClick()
    check(SP.hud.rows[1]:IsShown() and SP.hud.rows[2]:IsShown(),"pilot multiple quest-style tasks")
    SP.window.catalogBack.scripts.OnClick();check(SP.window.listPane:IsShown() and not SP.window.detailPane:IsShown(),"return to list")
    print("PILOT: "..n.." runtime checks passed")
    return
end
check(#SP.items==152 and SP.knownCount==91,"verified seed counts")
local weaponGroups=SP:GetBrowseChildren("weapons",nil)
local hasOne,hasTwo=false,false
for _,v in ipairs(weaponGroups)do if v.label=="Одноручное"then hasOne=true elseif v.label=="Двуручное"then hasTwo=true end end
check(hasOne and hasTwo,"auction-style weapon hand groups")
local twoHandLeaves=SP:GetBrowseChildren("weapons","weapons|двуручное")
local hasAxe=false
for _,v in ipairs(twoHandLeaves)do if SP:Normalize(v.label)=="топор"then hasAxe=true end end
check(hasAxe,"two-handed weapon subtype list")
check((SP.categoryCounts.jewelry or 0)>0,"jewelry separated from armor by slot")
check((SP.categoryCounts.recipes or 0)==3,"recipe browse includes craftable items")
check(SP:GetGoal(155917) and not SP.db.trackedID,"legacy goal migration")
SP.minimapButton.scripts.OnClick(SP.minimapButton);check(SP.window:IsShown(),"minimap opens")
SlashCmdList.SIRUSSPOTLIGHT("");check(not SP.window:IsShown(),"slash toggles")
SlashCmdList.SIRUSSPOTLIGHT("");check(SP.window:IsShown(),"slash opens")
check(SP.state.view=="list" and SP.window.listPane:IsShown() and not SP.window.navPane:IsShown() and SP.window.rows[1]:IsShown(),"catalog opens compact list; categories on demand")
local function node(label,depth)
    for _,row in ipairs(SP.window.navRows)do
        if row.entry and SP:Normalize(row.entry.label)==SP:Normalize(label) and row.entry.depth==depth then return row end
    end
end
SP.window.categoryButton.scripts.OnClick();check(SP.window.navPane:IsShown() and not SP.window.listPane:IsShown(),"category picker replaces list")
local root=SP.window.homeButtons.weapons;root.scripts.OnClick(root)
check(SP.state.category=="all" and SP.window.navPane:IsShown() and not SP.window.listPane:IsShown(),"weapon root expands without changing results")
check(node("Все предметы раздела",1)~=nil,"explicit option to browse entire category")
local twoHandRow=node("Двуручное",1)
check(twoHandRow~=nil,"two-handed group visible")
twoHandRow.scripts.OnClick(twoHandRow)
check(SP.state.subcategory==nil and SP.window.navPane:IsShown(),"two-handed expands without closing category menu")
local axeRow=node("топор",2)
check(axeRow~=nil,"axe subtype visible")
check(node("Все предметы подраздела",2)~=nil,"explicit option to browse entire subcategory")
twoHandRow.scripts.OnClick(twoHandRow)
check(node("топор",2)==nil and SP.window.navPane:IsShown(),"branch collapses without filtering")
twoHandRow=node("Двуручное",1);twoHandRow.scripts.OnClick(twoHandRow)
axeRow=node("топор",2)
axeRow.scripts.OnClick(axeRow)
check(SP.state.leaf=="weapons|двуручное|топор" and #SP:FilteredItems()==1 and SP.window.listPane:IsShown(),"axe subtype filters matching items")
SP.window.rows[1].scripts.OnClick(SP.window.rows[1])
check(SP.window.detailPane:IsShown() and not SP.window.listPane:IsShown() and not SP.window.navPane:IsShown(),"selection opens compact item card")
SP.window.catalogBack.scripts.OnClick()
local function openRoot(id)
    SP:OpenBrowse()
    SP.state.navOffset=0;SP:RefreshTree()
    local row=SP.window.homeButtons[id]
    while not row and SP.window.navNext.enabled do SP.window.navNext.scripts.OnClick();row=SP.window.homeButtons[id] end
    assert(row,"visible category "..id)
    row.scripts.OnClick(row)
end
openRoot("mounts")
check(SP.window.navPane:IsShown() and SP.state.category=="weapons","mount folder expands without applying filter")
local mounts=node("Все маунты",1);mounts.scripts.OnClick(mounts)
check(#SP:FilteredItems()==52 and SP.state.category=="mounts" and SP.state.selected==nil and SP.window.listPane:IsShown(),"mount branch keeps list")
openRoot("materials")
local allMaterials=node("Все предметы раздела",1);assert(allMaterials);allMaterials.scripts.OnClick(allMaterials)
check(SP.state.category=="materials" and #SP:FilteredItems()==13,"all section row applies materials filter")
SP.window.search:SetText("155917");SP.window.search.scripts.OnTextChanged(SP.window.search)
check(#SP:FilteredItems()==0,"search within current category")
openRoot("all")
SP.window.search:SetText("155917");SP.window.search.scripts.OnTextChanged(SP.window.search)
check(#SP:FilteredItems()==1 and SP:FilteredItems()[1].id==155917,"exact ID search in all items")
SP.window.rows[1].scripts.OnClick(SP.window.rows[1]);check(SP.state.selected==155917,"row click")
check(SP:FormatDetails(SP:GetSelectedSource()):find("0.2%%")~=nil,"source percent")
SP:NavigateTo(6220)
local bossDetails=SP:FormatDetails(SP:GetSelectedSource())
check(bossDetails:find("Верховный маг Аругал",1,true) and bossDetails:find("NPC ID: 4275",1,true)
    and bossDetails:find("Крепость Темного Клыка",1,true),"boss name, NPC ID and dungeon shown")
SP:NavigateTo(7955)
local craftDetails=SP:FormatDetails(SP:GetSelectedSource())
check(craftDetails:find("Рецепт: Медный клеймор",1,true) and craftDetails:find("ID рецепта: не указан",1,true)
    and craftDetails:find("Кузнечное дело",1,true),"craft recipe and missing recipe ID handled honestly")
SP:NavigateTo(155917)
local oldsrc=SP:GetGoalSource(155917)
SP.window.attemptPlus.scripts.OnClick()
check(SP:Attempts(155917,oldsrc)==1,"attempt increment")
SP:CycleSource(1);local newsrc=SP:GetGoalSource(155917)
check(SP:Attempts(155917,newsrc)==0 and SP:SourceKey(oldsrc)~=SP:SourceKey(newsrc),"source-specific attempts")
SP.window.attemptMinus.scripts.OnClick();check(SP:Attempts(155917,newsrc)==0,"attempt clamp")
check(math.abs(SP:ChanceAfter(.2,500)-63.249)<.1,"chance model")
SP:SelectItem(155917);check(SP.state.sourceIndex==2,"restore selected source")
SP:NavigateTo(7955,true);check(SP.state.selected==7955 and #SP.itemsByID[7955].sources[1].reagents==4,"craft item")
check(not SP.window.detailScroll:IsShown() and SP.window.reagents[1]:IsShown(),"craft materials immediately visible")
SP.window.materialToggle.scripts.OnClick();check(SP.window.reagents[1]:IsShown() and not SP.window.detailScroll:IsShown(),"materials submenu expands")
SP.window.detailsToggle.scripts.OnClick();check(SP.window.detailScroll:IsShown() and not SP.window.reagents[1]:IsShown(),"details and materials are mutually exclusive")
SP.window.materialToggle.scripts.OnClick();check(not SP.window.detailScroll:IsShown() and SP.window.reagents[1]:IsShown(),"switch back to materials")
SP:SetGoal(7955,2)
inventory[2840]=3;inventory[2770]=2;inventory[2880]=1
local plan=SP:BuildCraftPlan(7955,2,SP.itemsByID[7955].sources[1]);local by={}
for _,r in ipairs(plan)do by[r.id]=r.count end
check(by[2770]==15 and by[2880]==3 and by[3470]==2 and by[2318]==2,"recursive craft plan and shared stock")
SP:Refresh();check(SP.window.reagents[1].number.value=="3 / 20","inventory count in ingredient row")
SP.window.reagents[1].scripts.OnClick(SP.window.reagents[1]);check(SP.state.selected==2840,"open reagent card")
SP.window.backButton.scripts.OnClick();check(SP.state.selected==7955,"back navigation")
SP.window.plus.scripts.OnClick();check(SP:GetGoal(7955).quantity==3,"quantity plus")
SP.window.minus.scripts.OnClick();check(SP:GetGoal(7955).quantity==2,"quantity minus")
SP.window.done.scripts.OnClick();local _,_,done=SP:GoalProgress(7955);check(done,"manual completion")
SP.window.done.scripts.OnClick();_,_,done=SP:GoalProgress(7955);check(not done,"manual completion reversible")
inventory[7955]=2;event.scripts.OnEvent(event,"BAG_UPDATE")
local have,want,done=SP:GoalProgress(7955);check(have==2 and want==2 and done,"bag completion")
companionSpells={307390};SP:UpdateOwned();local have,_,done,learned=SP:GoalProgress(155917)
check(have==1 and done and learned,"learned mount detection")
SlashCmdList.SIRUSSPOTLIGHT("goals");check(#SP:FilteredItems()==2,"multiple goals view")
SP:ToggleHUD();check(SP.hud:IsShown() and SP.db.hudVisible and SP.hud.height==50,"quest HUD toggle")
check(SP.hud.activeID==nil and SP.hud.empty.value=="Все цели выполнены","completed goals hidden by default")
SP.hud.expand.scripts.OnClick();check(SP.hud.height==24 and not SP.hud.empty:IsShown(),"quest tracker collapses")
SP.hud.expand.scripts.OnClick();check(SP.hud.height==50 and SP.hud.empty:IsShown(),"quest tracker expands")
companionSpells={};inventory[7955]=0;SP:UpdateOwned()
SP:NavigateTo(155917);SP:Refresh();check(SP.hud.activeID==155917,"active incomplete goal selected")
local current=SP:GetGoalSource(155917);local before=SP:Attempts(155917,current);local goalRow;for _,r in ipairs(SP.hud.rows)do if r.goalID==155917 then goalRow=r end end;check(goalRow and SP.hud.rows[2]:IsShown(),"multiple goals visible together");goalRow.attempt.scripts.OnClick()
check(SP:Attempts(155917,current)==before+1,"HUD attempt counter")
SP:SelectBrowseNode({root="all"});SP.state.sourceKind="craft";SP:Refresh();check(#SP:FilteredItems()==3,"craft filter")
SP.state.sourceKind="known";SP:Refresh();check(#SP:FilteredItems()==91,"known sources filter")
SP.state.sourceKind="all";SP.state.usable=true;SP:Refresh();for _,it in ipairs(SP:FilteredItems())do assert(it.level and it.level<=27)end
check(#SP:FilteredItems()>0,"level filter")
SP.state.usable=false;SP.state.query="155917";SP:Refresh();check(#SP:FilteredItems()==1,"exact numeric ID search")
SP.state.query="";SP.state.quality=3;SP:Refresh();for _,it in ipairs(SP:FilteredItems())do assert(it.quality==3)end
check(#SP:FilteredItems()>0,"rarity filter")
SP.state.quality=nil;SP.state.sort="level";SP:Refresh();local list=SP:FilteredItems();for i=2,#list do assert((list[i-1].level or 999)<=(list[i].level or 999))end
check(true,"level sort")
SP.minimapButton.scripts.OnDragStart(SP.minimapButton);SP.minimapButton.scripts.OnUpdate();SP.minimapButton.scripts.OnDragStop(SP.minimapButton)
check(SP.db.minimapAngle==0,"drag minimap")
SlashCmdList.SIRUSSPOTLIGHT("reset");check(SP.db.minimapAngle==215,"reset position")
SP:RemoveGoal(7955);check(not SP:GetGoal(7955),"remove goal")
local saved=SP.db;SP:InitDB();check(SP.db==saved and SP:GetGoal(155917),"saved goal survives initialization")
SP.window:Show(); SP:SelectBrowseNode({root="all"})
SP.window.quality.scripts.OnClick();check(SP.menu:IsShown(),"rarity dropdown")
SP.menu.rows[5].scripts.OnClick();check(SP.state.quality==3 and not SP.menu:IsShown(),"rarity option applies")
SP.window.quality.scripts.OnClick();SP.menu.rows[1].scripts.OnClick();check(SP.state.quality==nil,"all qualities menu")
SP.window.sourceFilter.scripts.OnClick();SP.menu.rows[6].scripts.OnClick()
check(SP.state.sourceKind=="craft" and #SP:FilteredItems()==3,"source dropdown craft")
SP.window.sort.scripts.OnClick();SP.menu.rows[2].scripts.OnClick();check(SP.state.sort=="level","sorting menu")
-- Map: official point data, navigation UI, localized indices, map-state isolation.
SP:NavigateTo(31249);check(SP.window.mapButton.enabled,"map button available for mapped source")
local it,src=SP:GetSelectedSource()
check(#SP:GetSourceZones(src)==1 and #src.zones[1].points==3,"verified NPC map points")
SP.window.mapButton.scripts.OnClick()
check(WorldMapFrame:IsShown() and not SP.window:IsShown() and mapC==3 and mapZ==1,"map opened then zoomed to native zone")
check(SP.mapOverlay:IsShown() and #SP.mapOverlay.pins==3 and SP.mapOverlay.pins[1]:IsShown(),"three points displayed")
local pos=SP.mapOverlay.pins[1].point
check(math.abs(pos[4]-603)<.001 and math.abs(pos[5]+490.98)<.001,"pin uses normalized percent geometry")
mapC,mapZ=1,2;SP:RefreshMapOverlay()
check(not SP.mapOverlay:IsShown() and not SP.mapOverlay.pins[1]:IsShown(),"no pins on unrelated map")
mapC,mapZ=3,1;SP:RefreshMapOverlay()
check(SP.mapOverlay.pins[3]:IsShown(),"pins restored on target map")
mapFloor=1;SP:RefreshMapOverlay();check(not SP.mapOverlay:IsShown(),"no pins on dungeon floor")
mapFloor=0;SP:RefreshMapOverlay()
WorldMapButton.width=800;WorldMapButton.height=500;SP:RefreshMapOverlay()
check(math.abs(SP.mapOverlay.pins[1].point[4]-482.4)<.001,"marker position adapts to map resize")
SP.mapOverlay.back.scripts.OnClick()
check(not WorldMapFrame:IsShown() and SP.window:IsShown() and SP.mapTarget,"return to catalog preserves target")
SP:NavigateTo(155917);SP.state.sourceIndex=1;SP:Refresh()
check(SP.window.mapButton.label.value=="Карта (3)","multi-zone label")
SP.window.mapButton.scripts.OnClick()
check(SP.menu:IsShown() and SP.menu.rows[1].label.value=="Болотина | 24 точ.","zone selection menu")
SP.menu.rows[2].scripts.OnClick()
check(mapC==1 and mapZ==3 and #SP.mapTarget.points==24 and SP.mapOverlay:IsShown(),"24 confirmed fishing locations")
check(SP.mapOverlay.pins[24]:IsShown(),"all 24 fishing pins displayed")
SP:ReturnFromMap()
SP:NavigateTo(2770);SP.state.sourceIndex=1;SP:Refresh();SP.window.mapButton.scripts.OnClick();SP.menu.rows[1].scripts.OnClick()
check(mapC==2 and mapZ==3 and #SP.mapTarget.points==0 and SP.mapOverlay:IsShown(),"zone-only navigation without invented pins")
check(not SP.mapOverlay.pins[1]:IsShown(),"old pins cleared")
SP:ReturnFromMap()
SP:NavigateTo(155919);SP.window.mapButton.scripts.OnClick();SP.menu.rows[1].scripts.OnClick()
check(mapC==4 and mapZ==1,"localized zone alias")
SP:ReturnFromMap()
SP:NavigateTo(2770);SP.state.sourceIndex=5;SP:Refresh();SP.window.mapButton.scripts.OnClick()
check(#SP.mapTarget.points==6,"six verified ore nodes")
SP:ReturnFromMap()
SP:NavigateTo(7955);check(not SP.window.mapButton.enabled,"map disabled for locationless craft")
check(not SP:OpenSourceMap(it,src,{name="Fake zone"}),"unavailable map handled safely")
check(SP.window:IsShown() and not WorldMapFrame:IsShown(),"map failure keeps catalog")
function InCombatLockdown()return true end
check(not SP:OpenSourceMap(it,src,src.zones[1]),"combat guard")
InCombatLockdown=nil
function GetRealmName()return "Sirus x5"end
check(SP:OpenSourceMap(it,src,src.zones[1]) and #SP.mapTarget.points==0,"x3 exact points suppressed on other realm")
SP:ReturnFromMap();function GetRealmName()return "Neverest x3"end
SP:NavigateTo(31249);SlashCmdList.SIRUSSPOTLIGHT("map")
check(SP.mapTarget and SP.mapOverlay:IsShown(),"map slash command")
SlashCmdList.SIRUSSPOTLIGHT("mapclear")
check(not SP.mapTarget and not SP.mapOverlay:IsShown(),"clear map slash command")
-- Minimal, editable minimap-only arrow.
check(SP.miniArrow and SP.arrowDriver and not SP.miniArrow:IsShown(),"arrow initialized hidden")
SP:NavigateTo(31249);SP.window.mapButton.scripts.OnClick()
check(SP.miniArrow:IsShown() and SP.arrowDriver:IsShown(),"arrow activates for known player zone")
local t=SP.mapTarget
check(t.currentIndex==1,"nearest spawn selected")
local northX,northY,northAngle=SP:ArrowVector(0,1,false)
check(northX==0 and northY==1 and northAngle==0,"north vector")
local eastX,eastY,eastAngle=SP:ArrowVector(1,0,false)
check(eastX==1 and eastY==0 and math.abs(eastAngle+math.pi/2)<.00001,"east vector and arrow rotation")
local westX,westY,westAngle=SP:ArrowVector(-1,0,true,math.pi/2)
check(math.abs(westX)<.00001 and math.abs(westY-1)<.00001 and math.abs(westAngle)<.00001,"rotating minimap west heading turns up")
local rotatedX,rotatedY=SP:ArrowVector(0,1,true,math.pi/2)
check(math.abs(rotatedX-1)<.00001 and math.abs(rotatedY)<.00001,"rotating map north turns right")
SP.mapOverlay.pins[3].scripts.OnClick(SP.mapOverlay.pins[3],"LeftButton")
check(t.lockedIndex==3 and t.currentIndex==3 and SP.mapOverlay.pins[3].width==34,"lock exact spawn")
SP:ReturnFromMap()
check(SP.mapTarget==t and SP.miniArrow:IsShown(),"arrow persists after return")
SP.miniArrow.scripts.OnClick(SP.miniArrow,"LeftButton")
check(SP.mapTarget.lockedIndex==3 and WorldMapFrame:IsShown(),"arrow reopens map preserving point")
SP.mapOverlay.pins[3].scripts.OnClick(SP.mapOverlay.pins[3],"RightButton")
check(not SP.mapTarget.lockedIndex and SP.mapTarget.currentIndex==1,"right click restores nearest")
SP:ReturnFromMap()
local prev=zoomCalls;SP.arrowDriver.scripts.OnUpdate(SP.arrowDriver,.13)
check(zoomCalls==prev,"no shared map changes on periodic update")
realZone="Калимдор";SP:UpdateMiniArrow();check(not SP.miniArrow:IsShown(),"hide in unrelated zone")
realZone="Зангартопь";mapC,mapZ=1,1;SP:UpdateMiniArrow();check(not SP.miniArrow:IsShown(),"hide when map context is different")
mapC,mapZ=3,1;inInstance=true;SP:UpdateMiniArrow();check(not SP.miniArrow:IsShown(),"hide inside instance")
inInstance=false;playerX,playerY=0,0;SP:UpdateMiniArrow();check(not SP.miniArrow:IsShown(),"hide if player coordinate unavailable")
playerX,playerY=.603,.735;SP:UpdateMiniArrow();check(SP.miniArrow.near and SP.miniArrow.texture.texturePath:find("ArrowNear",1,true),"near marker instead of false heading")
playerX,playerY=.5,.5;SP:UpdateMiniArrow()
SP.miniArrow.scripts.OnClick(SP.miniArrow,"RightButton")
check(SP.arrowSettings:IsShown(),"arrow settings from right click")
local f=SP.arrowSettings
f.styles.chevron.scripts.OnClick()
check(SP.db.arrow.style=="chevron" and SP.miniArrow.texture.texturePath:find("ArrowChevron",1,true),"style applied live")
f.colors[2].scripts.OnClick()
check(SP:ArrowHex()=="FF78B7" and SP.miniArrow.texture.color[1]==1,"preset color applied live")
f.hex:SetText("#12AB34");f.hex.scripts.OnEnterPressed()
check(SP:ArrowHex()=="12AB34" and f.previewArrow.color[2]==171/255,"custom hex applied preview and persisted")
f.hex:SetText("xyz");f.hex.scripts.OnEnterPressed()
check(SP:ArrowHex()=="12AB34" and f.feedback.value~="","invalid color rejected")
local oldSize=SP.db.arrow.size;f.sizePlus.scripts.OnClick()
check(SP.miniArrow.width==oldSize+2 and f.previewArrow.width==oldSize+2,"size updates")
local oldInset=SP.db.arrow.inset;f.insetPlus.scripts.OnClick()
check(SP.db.arrow.inset==oldInset+2,"inset updates")
f.opacityMinus.scripts.OnClick();check(math.abs(SP.miniArrow.texture.color[4]-.9)<.001,"opacity updates")
f.toggle.scripts.OnClick();check(not SP.miniArrow:IsShown() and not SP.arrowDriver:IsShown(),"disabled arrow stops ticker")
f.toggle.scripts.OnClick();check(SP.miniArrow:IsShown() and SP.arrowDriver:IsShown(),"reenable arrow")
SP:InitDB();check(SP:ArrowHex()=="12AB34" and SP.db.arrow.style=="chevron","appearance saved across initialization")
SP:ResetArrowSettings();check(SP:ArrowHex()=="63D1EB" and SP.db.arrow.size==34 and SP.db.arrow.style=="spear","reset appearance defaults")
SP:ClearMapTarget();check(not SP.miniArrow:IsShown() and not SP.arrowDriver:IsShown(),"clear navigation hides arrow and stops timer")
SP:NavigateTo(2770);SP.state.sourceIndex=1;SP:Refresh();SP.window.mapButton.scripts.OnClick();SP.menu.rows[1].scripts.OnClick()
check(SP.mapTarget and #SP.mapTarget.points==0 and not SP.miniArrow:IsShown(),"no invented arrow for location-only source")
SP:ClearMapTarget()
-- 0.5: all locations, combined points, exact mode selection and instance safety.
SP:ReturnFromMap()
SP:NavigateTo(155918);SP.state.sourceIndex=1;SP:Refresh()
local green=SP.itemsByID[155918]
local groups=SP:BuildFarmLocations(green)
check(#groups==3 and SP:CountFarmZones(green)==3,"all three distinct green frog zones")
local g=groups[1]
check(g.zone.name=="Зангартопь" and g.isHere and #g.routes==3 and #g.zone.points==69,"current region first and merged fishing positions")
local triple=0
for _,p in ipairs(g.zone.points)do if #p.sources==3 then triple=triple+1 end end
check(triple==8,"eight positions reference all three independent fish schools")
check(g.zone.points[1].sources[1].chance==.2 and not g.source.chance,"no misleading combined chance")
check(SP.window.farmButton.label.value=="Места (3)","all locations button")
SP.window.farmButton.scripts.OnClick()
check(SP.picker:IsShown() and SP.picker.kind=="zones" and #SP.picker.entries==3,"locations picker open")
check(SP.picker.rows[1].label.value:find("Здесь",1,true),"current zone labeled")
SP.picker.rows[1].scripts.OnClick(SP.picker.rows[1])
check(not SP.picker:IsShown() and #SP.mapTarget.points==69 and SP.mapOverlay.pins[69]:IsShown(),"combined map opens all unique pins")
check(SP.mapOverlay.pins[1].width==15 and SP.miniArrow:IsShown(),"dense map uses smaller pins and arrow still works")
check(SP.mapTarget.points[1].sources[1]==green.sources[1],"combined point retains real source reference")
SP:SetMapPoint(9);SP:ReturnFromMap()
SP.miniArrow.scripts.OnClick(SP.miniArrow,"LeftButton")
check(SP.mapTarget.lockedIndex==9 and SP.mapTarget.points[9].sources,"combined pin selection survives map reopen")
SP:ReturnFromMap();SP:ClearMapTarget()
SP:NavigateTo(19233);local card=SP.itemsByID[19233]
check(#card.sources==2 and card.sources[1].difficulty=="Героический" and card.sources[2].difficulty=="Обычный","distinct dungeon difficulties")
SP:SetGoal(19233,1);SP:ChangeAttempts(19233,card.sources[1],2)
SP.window.srcPicker.scripts.OnClick()
check(SP.picker:IsShown() and SP.picker.kind=="sources" and #SP.picker.entries==2,"source picker")
SP.picker.rows[2].scripts.OnClick(SP.picker.rows[2])
check(not SP.picker:IsShown() and SP.state.sourceIndex==2 and SP:GetGoalSource(19233)==card.sources[2],"select mode directly and preserve chosen goal source")
check(SP:Attempts(19233,card.sources[1])==2 and SP:Attempts(19233,card.sources[2])==0,"mode attempts independent")
check(SP:SourceKey(SP.itemsByID[27767].sources[1])=="drop|20183||","old heroic attempt key preserved")
SP:NavigateTo(3191);local axe,axeSrc=SP:GetSelectedSource()
check(axe.quality==3 and axe.level==20 and axeSrc.chance==50 and axeSrc.npcID==4278,"verified rare level 20 axe")
check(axeSrc.interior.floor==1 and SP:FormatDetails(axe,axeSrc):find("этаж 1",1,true),"floor details shown as reference")
SP.window.mapButton.scripts.OnClick()
check(mapC==2 and mapZ==4 and SP.mapTarget.zone.instance and SP.mapTarget.mapZone.name=="Серебряный бор","dungeon opens exterior zone")
check(#SP.mapTarget.points==0 and not SP.miniArrow:IsShown() and SP.mapOverlay.status.value:find("Область входа",1,true),"no invented entrance or floor pin")
SP:ReturnFromMap();SP:ClearMapTarget()
SP:NavigateTo(155918);SP:OpenFarmPicker();SP:SelectItem(3191)
check(not SP.picker:IsShown(),"changing item closes stale picker")
SP:OpenSourcePicker()
local f=SP.picker
f.entries={};for i=1,16 do f.entries[i]={index=i,src=axeSrc}end
SP:RefreshPicker()
check(f.rows[5]:IsShown() and f.next.enabled and not f.prev.enabled,"picker first page")
f.next.scripts.OnClick();f.next.scripts.OnClick();f.next.scripts.OnClick()
check(f.offset==15 and f.rows[1]:IsShown() and not f.rows[2]:IsShown() and not f.next.enabled,"picker last partial page")
f.prev.scripts.OnClick();check(f.offset==10 and f.prev.enabled and f.next.enabled,"picker previous page")
f:Hide()
-- 0.9: preview, lower-panel methods, category-scoped search and proper fallbacks.
SP:NavigateTo(3191)
check(SP.window.previewState=="wearable" and SP.window.previewModel.triedLink=="item:3191" and SP.window.previewModel.previewUnit=="player","native item preview tries selected item on player")
check(not SP.window.srcPicker:IsShown() and SP.window.sourceMethod.value=="Подземелье","single source is shown directly")
check(SP.window.sourceChance.value=="Шанс: 50%" and routeValue("Где искать")=="Крепость Темного Клыка","direct source in lower panel")
SP.window.previewRight.scripts.OnClick();check(SP.window.previewModel.facing>0,"rotate preview")
SP.window.previewOpen.scripts.OnClick();check(nativeDressed=="item:3191","native dressing room primary")
SP:NavigateTo(7955)
check(SP.window.reagents[1]:IsShown() and not SP.window.srcPicker:IsShown(),"craft-only item shows materials inline")
SP:NavigateTo(2840)
check(not SP.window.previewModel:IsShown() and SP.window.previewIcon:IsShown() and SP.window.previewModel.triedLink==nil,"non-equipment clears previous model")
pendingItem=3191;SP:NavigateTo(3191)
check(SP.window.previewState=="pending" and SP.window.previewIcon:IsShown() and not SP.window.previewModel:IsShown(),"uncached item graceful fallback")
pendingItem=nil;event.scripts.OnEvent(event,"GET_ITEM_INFO_RECEIVED",3191)
check(SP.window.previewState=="wearable" and SP.window.previewModel.triedLink=="item:3191","item info event refreshes preview")
SP:NavigateTo(155917);check(SP.window.previewState~="wearable" and SP.window.previewIcon:IsShown(),"unlearned mount without known model displays icon")
companionSpells={307390};SP:RefreshPreview(true)
check(SP.window.previewState=="companion" and SP.window.companionModel.creature==1,"learned mount preview uses actual companion creature ID")
companionSpells={};SP:RefreshPreview(true)
local unknown
for _,item in ipairs(SP.items)do if #item.sources==0 then unknown=item;break end end
SP:NavigateTo(unknown.id)
check(SP.window.acquireEmpty:IsShown() and not SP.window.srcPicker:IsShown() and not SP.window.mapButton:IsShown(),"unknown item never gets fabricated acquisition button")
local synthetic={id=999999,name="Test dual path",category="weapons",slot="Двуручное",sources={{kind="craft",name="Test recipe",reagents={{id=2770,name="Медная руда",count=2}}},{kind="dungeon",name="Test boss",chance=12,location="Test dungeon"},{kind="vendor",name="Test vendor",cost=42}}}
SP:RegisterItems({synthetic})
SP:NavigateTo(synthetic.id)
SP.window.srcPicker.scripts.OnClick();check(#SP.picker.entries==3 and SP.picker.rows[3]:IsShown(),"mixed source picker offers all actual paths");SP.picker:Hide()
SP:PickAcquisition(2)
check(SP.state.sourceIndex==2 and select(2,SP:GetSelectedSource()).kind=="dungeon" and not SP.window.reagents[1]:IsShown(),"mixed item switches to loot details")
SP:PickAcquisition(3)
check(SP.state.sourceIndex==3 and select(2,SP:GetSelectedSource()).kind=="vendor","other sources distinct")
SP:PickAcquisition(1)
check(SP.state.sourceIndex==1 and SP.window.reagents[1]:IsShown(),"craft tab switches back to materials")
SP:NavigateTo(3191)
SP:SortLedger("ilvl")
local a=SP:FilteredItems()
local last=-1
for _,i in ipairs(a)do if i.ilvl then assert(i.ilvl>=last);last=i.ilvl end end
check(SP.state.sort=="ilvl" and SP.state.descending==false,"item level column ascending")
SP:SortLedger("ilvl")
a=SP:FilteredItems();last=math.huge
for _,i in ipairs(a)do if i.ilvl then assert(i.ilvl<=last);last=i.ilvl end end
check(SP.state.descending==true,"item level column descending")
-- 0.9.1: live-site observations, scoped chances and partial recipe safety.
local sar=SP.itemsByID[49908]
check(sar and #sar.sources==30 and sar.observedAt=="2026-12-01","saronite contains 25 NPCs, 4 vendors and one chest")
SP:NavigateTo(49908)
local methods=SP:AcquisitionGroups(sar)
check(#methods.loot==26 and #methods.other==4 and #methods.craft==0,"all observed saronite sources grouped")
check(SP.window.sourceMethod.value:find("[?]",1,true) and routeValue("Доступность")=="Доступность не проверена","unknown availability visible immediately")
SP.window.srcPicker.scripts.OnClick();SP.picker.next.scripts.OnClick();check(SP.picker.offset==5 and SP.picker.rows[1].entry.index==6,"source picker pages through large loot table");SP.picker:Hide()
for i,src in ipairs(sar.sources)do if src.npcID==31579 then SP:PickAcquisition(i);break end end
local _,vendor=SP:GetSelectedSource()
check(vendor.npcID==31579 and vendor.cost==2000 and vendor.currencyID==160000,"vendor source price preserved")
check(SP.window.sourceMethod.value:find("[Анонс]",1,true) and routeValue("Доступность"):find("Анонс",1,true),"announced purchase shown with warning")
local details=SP:FormatDetails(sar,vendor)
check(details:find("10.12.2026",1,true) and details:find("2000",1,true) and details:find("Очки доблести",1,true),"announced unlock condition in details")
check(#SP:GetSourceZones(vendor)==2 and #(vendor.zones[1].points or {})==0 and #(vendor.zones[2].points or {})==0,"vendor zone references without invented coordinates")
SP:OpenSourcePicker()
check(#SP.picker.entries==30 and SP.picker.next.enabled,"all 30 saronite sources available in picker")
SP.picker:Hide()
SP:NavigateTo(50818)
local mount,chest=SP:GetSelectedSource()
check(mount.spellID==72286 and chest.objectID==400003 and chest.chance==100 and chest.chanceScope=="container","mount links to confirmed chest table not boss")
check(SP.window.sourceChance.value:find("100% в сундуке",1,true) and not SP.window.mapButton.enabled,"container chance scoped and no false navigation")
check(SP:FormatDetails(mount,chest):find("Не вероятность за убийство босса",1,true),"container percent explanation")
SP:SetGoal(50818,1);SP:Refresh()
check(SP.window.attemptPlus.label.value=="+ сундук" and SP.window.progress.value:find("Открытий:",1,true),"container tracking counts openings")
SP.window.attemptPlus.scripts.OnClick()
check(SP:Attempts(50818,chest)==1,"container opening counter increments")
SP:RemoveGoal(50818)
SP:NavigateTo(37663)
local titanium,recipe=SP:GetSelectedSource()
check(recipe.recipeID==55208 and recipe.recipeIncomplete and #recipe.reagents==4 and recipe.reagents[1].count==3 and recipe.reagents[2].count==nil,"partial recipe captures real reagents with unknown counts")
check(SP.window.reagents[4]:IsShown() and not SP:CanPlanRecipe(recipe),"partial craft available, unsafe plan blocked")
check(SP.window.reagents[1].number.value:find("3 / крафт",1,true) and SP.window.reagents[2].number.value:find("? / крафт",1,true),"known and unknown reagent quantity rendering")
local plan=SP:BuildCraftPlan(titanium.id,5,recipe)
check(#plan==1 and plan[1].id==titanium.id and plan[1].reason=="Рецепт неполный","partial recipe never produces false shopping list")
SP.window.detailsToggle.scripts.OnClick()
check(routeText():find("расчёт общего количества материалов отключён",1,true),"partial calculation warning in details")
SP.window.materialToggle.scripts.OnClick()
SP.window.reagents[2].scripts.OnClick(SP.window.reagents[2])
check(SP.state.selected==36860 and SP.window.acquireEmpty:IsShown() and SP.window.acquireEmpty.value:find("Собственная карточка источников ещё не проверена",1,true),"navigate unknown reagent with honest status")
SP.window.backButton.scripts.OnClick()
check(SP.state.selected==37663,"back from a new reagent")
local chestWeapon=SP.itemsByID[50730]
check(chestWeapon.ilvl==284 and chestWeapon.sources[1].chance==11.111 and chestWeapon.sources[1].objectID==400003,"chest equipment with exact displayed percentage")
check(SP.itemsByID[52025].sources[1].chance==33.333 and SP.itemsByID[50274].sources[1].chance==75,"chest tokens and shard data")
check(SP.itemsByID[170617].sources[1].npcID==20183,"existing justice currency sources preserved")
check(SP.itemsByID[160000]~=nil and SP.itemsByID[41163]~=nil,"currency and reagent catalog entries")
print("TOTAL "..n)
