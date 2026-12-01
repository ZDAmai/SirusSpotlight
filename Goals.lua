local SP=SirusSpotlight
function SP:InitGoals()
    self.characterKey=(UnitName and UnitName("player") or "Player").."@"..(GetRealmName and GetRealmName() or "Realm")
    if type(self.db.goals[self.characterKey])~="table" then self.db.goals[self.characterKey]={} end
    self.goals=self.db.goals[self.characterKey]; self.goalRevision=0
    if type(self.db.trackedID)=="number" then
        self.goals[self.db.trackedID]=self.goals[self.db.trackedID] or {quantity=1,attempts={},manualDone=false}
        self.db.trackedID=nil
    end
    if type(self.db.activeGoals)~="table" then self.db.activeGoals={} end
    if self.db.activeGoal and not self.db.activeGoals[self.characterKey] and self.goals[self.db.activeGoal] then
        self.db.activeGoals[self.characterKey]=self.db.activeGoal
    end
    self.db.activeGoal=nil
    self.ownedSpells={}
end
function SP:SetActiveGoal(id)
    self.db.activeGoals[self.characterKey]=id
end
function SP:ActiveGoalID()
    return self.db.activeGoals[self.characterKey]
end
function SP:GetGoal(id)
    return self.goals and self.goals[id] or nil
end
function SP:GoalCount()
    local n=0; for _,v in pairs(self.goals or {}) do if type(v)=="table" then n=n+1 end end
    return n
end
function SP:UpdateOwned()
    self.ownedSpells={}
    if type(GetNumCompanions)=="function" and type(GetCompanionInfo)=="function" then
        for _,kind in ipairs({"MOUNT","CRITTER"}) do
            local ok,n=pcall(GetNumCompanions,kind)
            if ok and type(n)=="number" then
                for i=1,n do
                    local valid,_,_,spell=pcall(GetCompanionInfo,kind,i)
                    if valid and type(spell)=="number" then self.ownedSpells[spell]=true end
                end
            end
        end
    end
end
function SP:Owned(id)
    local n=0
    if type(GetItemCount)=="function" then
        local ok,v=pcall(GetItemCount,id,false); if ok and type(v)=="number" then n=math.max(0,v) end
    end
    local item=self.itemsByID[id]
    if item and item.spellID and self.ownedSpells and self.ownedSpells[item.spellID] then return math.max(1,n),true end
    return n,false
end
function SP:SetGoal(id,quantity)
    if not self.itemsByID[id] or not self.goals then return end
    local g=self.goals[id]
    if type(g)~="table" then g={quantity=1,attempts={},manualDone=false}; self.goals[id]=g end
    g.quantity=math.max(1,math.min(10000,math.floor(tonumber(quantity) or g.quantity or 1)))
    self:SetActiveGoal(id)
    self.goalRevision=self.goalRevision+1
end
function SP:RemoveGoal(id)
    if self.goals then self.goals[id]=nil; self.goalRevision=self.goalRevision+1 end
    if self:ActiveGoalID()==id then self:SetActiveGoal(nil) end
end
function SP:SourceKey(src)
    if not src then return "unspecified" end
    if type(src.key)=="string" and src.key~="" then return src.key end
    return table.concat({src.kind or "",src.npcID or src.objectID or src.recipeID or src.name or "",src.difficulty or "",src.location or ""},"|")
end
function SP:Attempts(id,src)
    local g=self:GetGoal(id)
    return g and g.attempts and tonumber(g.attempts[self:SourceKey(src)]) or 0
end
function SP:ChangeAttempts(id,src,delta)
    if not src or type(src.chance)~="number" then return end
    if not self:GetGoal(id) then self:SetGoal(id,1) end
    local g=self:GetGoal(id); g.attempts=g.attempts or {}
    local key=self:SourceKey(src); g.attempts[key]=math.max(0,math.min(1000000,self:Attempts(id,src)+delta))
    self:SetActiveGoal(id); g.sourceKey=key
end
function SP:ChooseGoalSource(id,src)
    local g=self:GetGoal(id); if g then g.sourceKey=self:SourceKey(src) end
end
function SP:GetGoalSource(id)
    local item=self.itemsByID[id]; local g=self:GetGoal(id)
    if not item then return nil end
    if g and g.sourceKey then
        for _,s in ipairs(item.sources) do if self:SourceKey(s)==g.sourceKey then return s end end
    end
    return item.sources[1]
end
function SP:GoalProgress(id)
    local g=self:GetGoal(id); local owned,learned=self:Owned(id)
    local qty=g and tonumber(g.quantity) or 1
    qty=math.max(1,qty or 1)
    return owned,qty,(g and g.manualDone) or owned>=qty,learned
end
function SP:MarkDone(id)
    local g=self:GetGoal(id); if g then g.manualDone=not g.manualDone end
end
function SP:ChanceAfter(chance,n)
    if type(chance)~="number" or chance<0 or chance>100 or n<0 then return nil end
    return (1-(1-chance/100)^n)*100
end
-- Expand a single selected craft route into missing leaf materials, subtracting
-- bags only once across shared components. Cycle guard; no assumptions for unknown yields.
function SP:BuildCraftPlan(id,qty,chosen)
    local stock,needed,path={}, {}, {}
    local function add(itemID,name,n,reason)
        local e=needed[itemID]; if not e then e={id=itemID,name=name,count=0,reason=reason}; needed[itemID]=e end
        e.count=e.count+n
    end
    local function consume(itemID,n)
        if stock[itemID]==nil then stock[itemID]=self:Owned(itemID) end
        local take=math.min(stock[itemID],n); stock[itemID]=stock[itemID]-take; return n-take
    end
    local function walk(itemID,name,n,source,depth)
        n=consume(itemID,n); if n<=0 then return end
        local item=self.itemsByID[itemID]
        if path[itemID] or depth>12 then add(itemID,name,n,"Цикл / предел глубины"); return end
        if not source and item then
            local partial
            for _,s in ipairs(item.sources) do
                if self:CanPlanRecipe(s) then source=s; break end
                if s.kind=="craft" and s.recipeIncomplete then partial=partial or s end
            end
            source=source or partial
        end
        if not self:CanPlanRecipe(source) then
            add(itemID,name,n,source and source.recipeIncomplete and "Рецепт неполный" or "Добыть или купить"); return
        end
        path[itemID]=true
        local yield=math.max(1,tonumber(source.yield) or 1); local crafts=math.ceil(n/yield)
        -- retain surplus produced by this recipe for another branch
        stock[itemID]=stock[itemID]+crafts*yield-n
        for _,r in ipairs(source.reagents) do walk(r.id,r.name,r.count*crafts,nil,depth+1) end
        path[itemID]=nil
    end
    local item=self.itemsByID[id]
    if item then walk(id,item.name,qty or 1,chosen,0) end
    local out={}; for _,v in pairs(needed) do out[#out+1]=v end
    table.sort(out,function(a,b)return a.id<b.id end); return out
end
