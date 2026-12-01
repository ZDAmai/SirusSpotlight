-- Combined farm locations; keep source chances independent, deduplicate only map geometry.
local SP=SirusSpotlight
local function zoneKey(z)
    return z.areaID and ("area:"..z.areaID) or ("name:"..SP:Normalize(z.name))
end
function SP:SourceSummary(src)
    local chance=self:ChanceText(src)
    return self:SourceStatusPrefix(src)..(src.name or "?")..(src.difficulty and (" ["..src.difficulty.."]") or "")..(chance and (" | "..chance) or "")
end
function SP:CountFarmZones(item)
    local seen,n={},0
    if item then for _,src in ipairs(item.sources or {})do
        for _,z in ipairs(self:GetSourceZones(src))do
            local k=zoneKey(z);if not seen[k]then seen[k]=true;n=n+1 end
        end
    end end
    return n
end
function SP:BuildFarmLocations(item)
    local groups,by={},{}
    if not item then return groups end
    for _,src in ipairs(item.sources or {})do
        for _,z in ipairs(self:GetSourceZones(src))do
            local key=zoneKey(z)
            local g=by[key]
            if not g then
                local merged={}
                for k,v in pairs(z)do if k~="points" and k~="pointProvenance" and k~="pointDate" then merged[k]=v end end
                merged.points={}
                g={zone=merged,routes={},byPoint={},source={kind="other",name="Все источники"},isHere=false}
                by[key]=g;groups[#groups+1]=g
            end
            g.routes[#g.routes+1]=src
            -- Do not promote instance-floor positions to world map pins.
            if not z.instance then for _,p in ipairs(z.points or {})do
                if type(p.x)=="number" and type(p.y)=="number" and p.x>=0 and p.x<=100 and p.y>=0 and p.y<=100 then
                    local k=string.format("%.6f:%.6f",p.x,p.y)
                    local m=g.byPoint[k]
                    if not m then
                        m={x=p.x,y=p.y,sources={},seen={}}
                        g.byPoint[k]=m;g.zone.points[#g.zone.points+1]=m
                    end
                    if not m.seen[src] then m.seen[src]=true;m.sources[#m.sources+1]=src end
                end
            end end
        end
    end
    local real=GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText())
    for _,g in ipairs(groups)do
        for _,p in ipairs(g.zone.points)do p.seen=nil end
        g.byPoint=nil
        g.source.name=#g.routes==1 and g.routes[1].name or ("Все источники ("..#g.routes..")")
        g.isHere=real and self:MapZoneMatches(g.zone,real) or false
    end
    table.sort(groups,function(a,b)
        if a.isHere~=b.isHere then return a.isHere end
        if (#a.zone.points>0)~=(#b.zone.points>0)then return #a.zone.points>0 end
        return SP:Normalize(a.zone.name)<SP:Normalize(b.zone.name)
    end)
    return groups
end
function SP:OpenFarmLocation(item,group)
    if not group then return false end
    return self:OpenSourceMap(item,group.source,group.zone)
end
function SP:AddPointSourcesToTooltip(p)
    if not p or not p.sources or not GameTooltip then return end
    for i=1,math.min(#p.sources,8)do GameTooltip:AddLine(self:SourceSummary(p.sources[i]),1,1,1,true)end
    if #p.sources>8 then GameTooltip:AddLine("Ещё "..(#p.sources-8).." источников",.7,.75,.8)end
end
