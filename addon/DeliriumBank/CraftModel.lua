local _, ns = ...
ns = ns or DeliriumBankAPI
local LIMIT=100000
ns.CraftBatchLimit=LIMIT
local function integer(n)return type(n)=="number" and n==math.floor(n) and n>0 and n<=1000000000 end
local function clone(t)local out={};for k,v in pairs(t or {})do out[k]=v end;return out end

-- Pure planner: each source is consumed once, including shared intermediates.
-- Root quantities are recipe executions (lots), not individual output items.
function ns.PlanCraft(recipe, batches, recipes, sources, recursive)
  if not recipe or not integer(batches) or batches>LIMIT then return nil,"Choisis entre 1 et 100 000 lots." end
  local plan={recipe=recipe,batches=batches,steps={},withdrawals={},missing={},issues={},used={},output=batches*(recipe.outputMin or 1)}
  local stock,producers,active={}, {},{}
  for index,source in ipairs(sources or {})do
    stock[index]=clone(source.items)
    plan.withdrawals[index]={label=source.label,kind=source.kind,actor=source.actor,observedAt=source.observedAt,items={}}
  end
  local sorted={};for key,r in pairs(recipes or {})do sorted[#sorted+1]={key=key,recipe=r}end
  table.sort(sorted,function(a,b)return tostring(a.key)<tostring(b.key)end)
  for _,entry in ipairs(sorted)do
    local r=entry.recipe
    if r.itemID and not r.unsupported and integer(r.outputMin or 1) and #(r.reagents or {})>0 then
      producers[r.itemID]=producers[r.itemID] or {};table.insert(producers[r.itemID],r)
    end
  end
  local operations=0
  local function shortage(id,count,why)
    plan.missing[id]=(plan.missing[id] or 0)+count
    if why then plan.issues[why]=true end
  end
  local make,need
  need=function(id,count,depth)
    for index,source in ipairs(stock)do
      local take=math.min(source[id] or 0,count)
      if take>0 then
        source[id]=(source[id] or 0)-take;count=count-take
        local used=plan.withdrawals[index].items;used[id]=(used[id] or 0)+take
        plan.used[id]=(plan.used[id] or 0)+take
      end
      if count==0 then return end
    end
    if plan.surplus and (plan.surplus[id] or 0)>0 then
      local take=math.min(plan.surplus[id],count);plan.surplus[id]=plan.surplus[id]-take;count=count-take
      if count==0 then return end
    end
    local producer
    if recursive then for _,r in ipairs(producers[id] or {})do if not active[r.key] then producer=r;break end end end
    if not producer then shortage(id,count);return end
    if depth>40 then shortage(id,count,"Chaîne trop profonde ou cyclique : vérifier les composants.");return end
    local yield=producer.outputMin or 1
    local lots=math.ceil(count/yield)
    make(producer,lots,depth+1)
    plan.surplus=plan.surplus or {};plan.surplus[id]=(plan.surplus[id] or 0)+lots*yield-count
  end
  make=function(r,lots,depth)
    operations=operations+1
    if operations>2000 then plan.issues["Plan trop complexe : réduis la quantité."]=true;return end
    if r.unsupported or #(r.reagents or {})==0 then plan.issues[r.unsupported or "Composants non relevés."]=true;return end
    active[r.key]=true
    for _,mat in ipairs(r.reagents)do
      if not integer(mat.id) or not integer(mat.count) then plan.issues["Composant invalide ou non chargé."]=true
      else need(mat.id,mat.count*lots,depth)end
    end
    active[r.key]=nil
    plan.steps[#plan.steps+1]={recipe=r,batches=lots,output=lots*(r.outputMin or 1),root=r.key==recipe.key}
  end
  if recipe.selections then
    plan.selections={}
    for _,selection in ipairs(recipe.selections)do
      local r=recipes[selection.key]
      if not r or not integer(selection.batches) or selection.batches>LIMIT then return nil,"Sélection invalide." end
      plan.selections[#plan.selections+1]={recipe=r,batches=selection.batches,output=selection.batches*(r.outputMin or 1)}
      local start=#plan.steps
      make(r,selection.batches,0)
      if #plan.steps>start then plan.steps[#plan.steps].root=true end
    end
  else make(recipe,batches,0)end
  plan.feasible=next(plan.missing)==nil and next(plan.issues)==nil
  return plan
end

function ns.PlanCraftSelection(selections,recipes,sources,recursive)
  -- Prefer a complete local chain over ready-made intermediates in a bank.
  -- Keep source indices stable for the withdrawal UI.
  if recursive then
    local localSources,hasRemote={},false
    for i,source in ipairs(sources or {})do
      local copy=clone(source)
      if source.kind~="bags" then
        if next(source.items or {})then hasRemote=true end
        copy.items={}
      end
      localSources[i]=copy
    end
    if hasRemote then
      local localPlan=ns.PlanCraft({key="selection",name="Sélection",selections=selections},1,recipes,localSources,true)
      if localPlan and localPlan.feasible then return localPlan end
    end
  end
  return ns.PlanCraft({key="selection",name="Sélection",selections=selections},1,recipes,sources,recursive)
end

function ns.CraftUnreservedSources(selections,exclude,recipes,sources,recursive)
  local others={};for _,s in ipairs(selections)do if s.key~=exclude then others[#others+1]=s end end
  local plan=ns.PlanCraftSelection(others,recipes,sources,recursive)
  local out={}
  for i,s in ipairs(sources)do
    local copy={kind=s.kind,label=s.label,items=clone(s.items)}
    if plan then for id,n in pairs(plan.withdrawals[i].items)do copy.items[id]=math.max(0,(copy.items[id] or 0)-n)end end
    out[#out+1]=copy
  end
  if plan and plan.surplus then out[#out+1]={kind="surplus",items=clone(plan.surplus)}end
  return out
end

function ns.CraftCapacity(recipe,recipes,sources,recursive)
  if recipe.unsupported or #(recipe.reagents or {})==0 then return nil end
  -- Exponential bound avoids solving for 100,000 lots on every empty stock.
  local low,high=0,1
  while high<LIMIT do
    local p=ns.PlanCraft(recipe,high,recipes,sources,recursive)
    if not p or not p.feasible then break end
    low=high;high=math.min(LIMIT,high*2)
  end
  if high==LIMIT then local p=ns.PlanCraft(recipe,high,recipes,sources,recursive);if p and p.feasible then return LIMIT end end
  while low+1<high do
    local mid=math.floor((low+high)/2);local p=ns.PlanCraft(recipe,mid,recipes,sources,recursive)
    if p and p.feasible then low=mid else high=mid end
  end
  return low
end

local function canonical(name)return tostring(name or ""):lower()end
function ns.CraftSources(scope)
  scope=tonumber(scope) or 3
  local p=ns.Private();local character=p.characters[ns.PlayerKey] or {}
  local sources={};local names={};local missing={}
  local function add(label,kind,section,actor)
    if not section then missing[#missing+1]=label;return end
    local source={label=label,kind=kind,actor=actor,observedAt=section.observedAt,items={}}
    for _,item in ipairs(section.items or {})do
      if integer(item.id) and integer(item.count) then
        source.items[item.id]=(source.items[item.id] or 0)+item.count
        if item.name and item.name~="" then names[item.id]=item.name end
      end
    end
    sources[#sources+1]=source
  end
  -- The live snapshot is authoritative for bags, including newly looted items.
  local snapshot=ns.BagSnapshot and ns.BagSnapshot()
  if snapshot then
    local section={observedAt=GetServerTime(),items={}}
    for _,bag in ipairs(snapshot.bags or {})do if not bag.keyring then
      for _,slot in ipairs(bag.slots or {})do local info=slot.info
        if info and info.itemID then section.items[#section.items+1]={id=info.itemID,count=info.stackCount or 1,name=info.hyperlink and info.hyperlink:match("%[(.-)%]")}end
      end
    end end
    add("Dans mes sacs","bags",section)
  else add("Mes sacs","bags",character.bags)end
  if scope>=2 then
    add("Banque personnelle","bank",character.bank)
    local guild=GetGuildInfo and GetGuildInfo("player")
    local db=DeliriumBankDB or {};local tabs=db.guild==guild and guild and (not db.guildKey or db.guildKey==ns.CurrentGuildKey()) and db.guildTabs or {}
    local ids={};for id in pairs(tabs)do ids[#ids+1]=id end;table.sort(ids,function(a,b)return tonumber(a)<tonumber(b)end)
    if #ids==0 then missing[#missing+1]="Banque de guilde" end
    for _,id in ipairs(ids)do add("Guilde · "..(tabs[id].name or ("Onglet "..id)),"guild",tabs[id])end
    if scope>=3 and guild then
      local seen={};local shares=ns.GuildShareStore()
      local actors={};for key in pairs(shares)do actors[#actors+1]=key end;table.sort(actors)
      for _,key in ipairs(actors)do
        local share=shares[key];local actor=canonical(share.actor)
        if actor~=canonical(ns.PlayerName) and not seen[actor] and ns.GuildShareVisible(share.actor)then
          seen[actor]=true
          for id,section in pairs(share.sections or {})do
            local bag=tonumber(id)
            if bag and bag>=0 and bag<=5 then add(share.actor.." · sac "..bag,"member",section,share.actor)end
          end
        end
      end
    end
  end
  return sources,names,missing
end
