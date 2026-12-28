local _,ns=...
ns=ns or DeliriumBankAPI
local function totals(sources)
  local out={};for _,s in ipairs(sources)do for id,n in pairs(s.items)do out[id]=(out[id] or 0)+n end end;return out
end
function ns.CraftDraft()
  local cache=ns.CraftStore();cache.draft=cache.draft or {};return cache.draft
end
function ns.CraftSelections(exclude)
  local out={};for key,quantity in pairs(ns.CraftDraft())do
    local r=ns.CraftStore().recipes[key];local n=tonumber(quantity)
    if key~=exclude and r and n and n>0 then out[#out+1]={key=key,quantity=n,batches=math.ceil(n/(r.outputMin or 1))}end
  end
  table.sort(out,function(a,b)return a.key<b.key end);return out
end
function ns.CraftSelectionMatches(job,recursive)
  if not job or not job.batch or job.recursive~=recursive then return false end
  local selections=ns.CraftSelections();if #selections~=#job.selections then return false end
  for i,s in ipairs(selections)do local old=job.selections[i];if old.key~=s.key or old.quantity~=s.quantity then return false end end
  return true
end
function ns.CraftJobFinished(job)
  if not job then return false end
  if not job.batch then return (job.completed or 0)>=job.batches end
  for _,step in ipairs(job.steps)do if step.completed<step.batches then return false end end
  return true
end
local function clearFinishedDraft(job)
  -- Do not erase a new selection prepared while the previous job was running.
  if ns.CraftSelectionMatches(job,job.recursive)then ns.CraftStore().draft={}end
end
function ns.CraftCleanupFinished()
  local cache=ns.CraftStore();local job=cache.job
  if ns.CraftJobFinished(job)then clearFinishedDraft(job);cache.job=nil;ns.CraftStatus=nil;return true end
  return false
end
function ns.ResetCraftSelection()
  if InCombatLockdown and InCombatLockdown()then return nil,"Réinitialisation disponible après le combat."end
  if ns.CraftIsPending() or ns.CraftWithdrawalPending()then return nil,"Attends la fin de l’action en cours."end
  local cache=ns.CraftStore();cache.job=nil;cache.draft={};ns.CraftStatus=nil;return true
end
function ns.CraftDraftPlan(recursive,scope)
  local sources,names=ns.CraftSources(scope or 2)
  local plan,err=ns.PlanCraftSelection(ns.CraftSelections(),ns.CraftStore().recipes,sources,recursive)
  if plan then plan.names=names end;return plan,err
end
function ns.NewCraftSelection(recursive)
  if InCombatLockdown and InCombatLockdown()then return nil,"Préparation disponible après le combat." end
  if ns.CraftIsPending() or ns.CraftWithdrawalPending()then return nil,"Attends la fin de l’action en cours." end
  local selections=ns.CraftSelections();if #selections==0 then return nil,"Coche au moins une recette." end
  local plan,err=ns.CraftDraftPlan(recursive,2);if not plan then return nil,err end
  if next(plan.issues)then return nil,next(plan.issues)end
  local job={batch=true,selections=selections,scope=2,recursive=recursive,steps={},raw={},batches=0,completed=0,createdAt=GetServerTime()}
  for _,s in ipairs(plan.steps)do job.steps[#job.steps+1]={recipe=s.recipe,batches=s.batches,completed=0,root=s.root,output=s.output};if s.root then job.batches=job.batches+s.batches end end
  for id,n in pairs(plan.used)do job.raw[id]=n end
  for id,n in pairs(plan.missing)do job.raw[id]=(job.raw[id] or 0)+n end
  ns.CraftStore().job=job;return true
end
function ns.OrderCraftSelection(orderId)
  local order
  for _,o in ipairs(ns.OrderList(ns.OrderEvents()))do if o.id==orderId then order=o;break end end
  if not order or order.requestType=="materials"then return nil,"Sélectionne une commande d’objets à fabriquer."end
  if order.status~="OPEN"and not(order.status=="TAKEN"and(order.claimedBy or""):lower()==(ns.PlayerName or""):lower())then return nil,"Commande terminée ou prise par un autre artisan."end
  local recipes=ns.CraftStore().recipes;local draft={}
  for _,item in ipairs(order.items)do
    local matches={}
    for key,r in pairs(recipes)do
      if not r.unsupported and #(r.reagents or{})>0 and((item.id and r.itemID==item.id)or(not item.id and(r.name or""):lower()==item.name:lower()))then matches[#matches+1]={key=key,recipe=r}end
    end
    if #matches~=1 then return nil,(#matches==0 and "Recette non relevée ou indisponible : "or "Plusieurs recettes possibles : ")..ns.Text(item.name)..". Ouvre ton métier pour actualiser les recettes."end
    local m=matches[1];draft[m.key]=(draft[m.key]or 0)+item.count
    local output=m.recipe.outputMin or 1
    if type(output)~="number"or output<1 or output%1~=0 or math.ceil(draft[m.key]/output)>ns.CraftBatchLimit then return nil,"Quantité trop grande ou rendement invalide : "..ns.Text(item.name)end
  end
  if not next(draft)then return nil,"Cette commande ne contient aucun objet."end
  return draft,order
end
function ns.NewOrderCraftJob(orderId,confirmed)
  if InCombatLockdown and InCombatLockdown()then return nil,"Préparation disponible après le combat."end
  if ns.CraftIsPending()or ns.CraftWithdrawalPending()then return nil,"Attends la fin de l’action en cours."end
  local selection,order=ns.OrderCraftSelection(orderId);if not selection then return nil,order end
  local cache=ns.CraftStore();local oldJob,oldDraft=cache.job,cache.draft
  if oldJob and oldJob.orderId==orderId and oldJob.orderGuildKey==ns.CurrentGuildKey()and not ns.CraftJobFinished(oldJob)then return true end
  if not confirmed and((oldJob and not ns.CraftJobFinished(oldJob))or next(oldDraft or{}))then return nil,"Remplacer le plan et la sélection actuels par cette commande ?","confirm"end
  cache.draft=selection
  local ok,err=ns.NewCraftSelection(true)
  if not ok then cache.draft=oldDraft;cache.job=oldJob;return nil,err end
  if order.status=="OPEN"then
    ok,err=ns.OrderAction(orderId,"TAKE")
    if not ok then cache.draft=oldDraft;cache.job=oldJob;return nil,err end
  end
  cache.job.orderId=orderId;cache.job.orderGuildKey=ns.CurrentGuildKey();cache.job.orderCreator=order.creator
  return true
end
local legacyPlan=ns.CurrentCraftPlan
function ns.CurrentCraftPlan()
  local job=ns.CraftStore().job;if not job or not job.batch then return legacyPlan()end
  local sources,names,unseen=ns.CraftSources(job.scope)
  -- Materials may have been acquired since preparation (including ready-made
  -- intermediates). Rebuild before crafting starts instead of keeping the old
  -- raw-material bill. Once a step has progressed, retain its execution history.
  local started=false
  for _,step in ipairs(job.steps)do if step.completed>0 then started=true;break end end
  if not started and not ns.CraftIsPending() and not ns.CraftWithdrawalPending()then
    local fresh=ns.PlanCraftSelection(job.selections,ns.CraftStore().recipes,sources,job.recursive)
    if fresh and not next(fresh.issues)then
      job.steps={};job.raw={};job.batches=0
      for _,s in ipairs(fresh.steps)do
        job.steps[#job.steps+1]={recipe=s.recipe,batches=s.batches,completed=0,root=s.root,output=s.output}
        if s.root then job.batches=job.batches+s.batches end
      end
      for id,n in pairs(fresh.used)do job.raw[id]=n end
      for id,n in pairs(fresh.missing)do job.raw[id]=(job.raw[id]or 0)+n end
    end
  end
  if started and not ns.CraftIsPending()and not ns.CraftWithdrawalPending()then
    -- Replan only the remaining final crafts against current stock. Intermediates
    -- already produced (or converted manually) replace their former raw bill.
    local remaining={}
    for _,step in ipairs(job.steps)do
      if step.root and step.completed<step.batches then
        remaining[#remaining+1]={key=step.recipe.key,batches=step.batches-step.completed}
      end
    end
    local fresh=ns.PlanCraftSelection(remaining,ns.CraftStore().recipes,sources,job.recursive)
    if fresh and not next(fresh.issues)then
      local oldSteps,used,newSteps=job.steps,{},{}
      local active={}
      for _,s in ipairs(fresh.steps)do
        local reuse
        for i,old in ipairs(oldSteps)do
          if not used[i]and old.completed<old.batches and old.root==s.root and old.recipe.key==s.recipe.key then reuse=old;used[i]=true;break end
        end
        local step=reuse or {completed=0}
        step.recipe=s.recipe;step.root=s.root;step.batches=step.completed+s.batches;step.output=step.batches*(s.recipe.outputMin or 1)
        active[#active+1]=step
      end
      for i,old in ipairs(oldSteps)do
        if not used[i]and old.completed>0 then
          old.batches=old.completed;old.output=old.completed*(old.recipe.outputMin or 1)
          newSteps[#newSteps+1]=old
        end
      end
      for _,step in ipairs(active)do newSteps[#newSteps+1]=step end
      job.steps=newSteps;job.raw={}
      for id,n in pairs(fresh.used)do job.raw[id]=n end
      for id,n in pairs(fresh.missing)do job.raw[id]=(job.raw[id]or 0)+n end
    end
  end
  local bags=totals(ns.CraftSources(1));local available={}
  for i,s in ipairs(sources)do available[i]={label=s.label,kind=s.kind,actor=s.actor,observedAt=s.observedAt,items={}};for id,n in pairs(s.items)do available[i].items[id]=n end end
  local plan={selections=job.selections,steps={},completedSteps={},allSteps=job.steps,requirements={},withdrawals={},missing={},issues={},names=names,unseen=unseen,done=true,ready=true}
  for i,s in ipairs(job.steps)do
    s.index=i
    if s.completed<s.batches then
      plan.done=false;plan.steps[#plan.steps+1]={recipe=s.recipe,batches=s.batches-s.completed,completed=s.completed,total=s.batches,index=i,root=s.root,output=s.output}
    else plan.completedSteps[#plan.completedSteps+1]=s end
  end
  for id,n in pairs(job.raw)do if n>0 then
    plan.requirements[#plan.requirements+1]={id=id,needed=n,have=bags[id] or 0}
    if (bags[id] or 0)<n then plan.ready=false end
    local remaining=n
    for i,source in ipairs(available)do
      local take=math.min(remaining,source.items[id] or 0)
      if take>0 then
        local w=plan.withdrawals[i] or {kind=source.kind,label=source.label,actor=source.actor,observedAt=source.observedAt,items={}};plan.withdrawals[i]=w;w.items[id]=take;remaining=remaining-take
      end
    end
    if remaining>0 then plan.missing[id]=remaining end
  end end
  -- Keep an array even when no component was allocated to an earlier source.
  local packed={};for i=1,#sources do if plan.withdrawals[i]then packed[#packed+1]=plan.withdrawals[i]end end;plan.withdrawals=packed
  table.sort(plan.requirements,function(a,b)return a.id<b.id end)
  return plan
end
function ns.CraftRecordBatchSuccess(job,index)
  local step=job.steps[index];if not step or step.completed>=step.batches then return end
  step.completed=step.completed+1;if step.root then job.completed=job.completed+1 end
  for _,m in ipairs(step.recipe.reagents)do job.raw[m.id]=math.max(0,(job.raw[m.id] or 0)-m.count)end
  if ns.CraftJobFinished(job)then clearFinishedDraft(job)end
end
function ns.CraftStepReadiness(index)
  if InCombatLockdown and InCombatLockdown()then return false,"Indisponible en combat." end
  if ns.CraftIsPending() or ns.CraftWithdrawalPending()then return false,"Action en cours." end
  local plan=ns.CurrentCraftPlan();local nextStep=plan and plan.steps[1]
  if not nextStep or nextStep.index~=index then return false,"Termine d’abord l’étape précédente." end
  local r=nextStep.recipe
  local enough=ns.PlanCraft(r,1,ns.CraftStore().recipes,ns.CraftSources(1),false)
  if not enough or not enough.feasible then return false,"Composants de cette étape manquants dans les sacs." end
  local C=C_TradeSkillUI or {}
  if type(C.GetRecipeRequirements)~="function" then return false,"Prérequis indisponibles sur ce client." end
  local ok,requirements=pcall(C.GetRecipeRequirements,r.spellID)
  if not ok or type(requirements)~="table" then return false,"Prérequis pas encore chargés." end
  for _,v in ipairs(requirements)do if v.met==false then return false,v.name or "Outil ou poste requis." end end
  if C.GetRecipeCooldown then local success,cd=pcall(C.GetRecipeCooldown,r.spellID);if success and cd and cd>0 then return false,"Recette en recharge." end end
  return true,"Prérequis disponibles."
end

-- Preserve the profession session while presenting only Délirium. Never change
-- scale: native layouts anchored to the screen can stretch when it is restored.
-- Keep the frame transparent and its descendants non-interactive; never call Hide(),
-- whose native OnHide closes the trade-skill data source on this client.
local concealed={}
local function concealMouse(frame,state)
  if not state.mouse[frame]then
    local old={}
    if frame.IsMouseEnabled and frame.EnableMouse then old.enabled=frame:IsMouseEnabled();frame:EnableMouse(false)end
    state.mouse[frame]=old
  end
  if frame.EnableMouse then frame:EnableMouse(false)end
  if frame.GetChildren then for _,child in ipairs({frame:GetChildren()})do concealMouse(child,state)end end
end
function ns.CraftReplacementEnabled()return ns.Preferences().replaceCrafts~=false end
function ns.SetCraftReplacement(enabled)
  if InCombatLockdown and InCombatLockdown()then return false end
  local p=ns.Preferences();p.replaceCrafts=enabled==true
  ns.CraftConcealProfession(ns.CraftPanelVisible);return true
end
function ns.CraftConcealProfession(active)
  if InCombatLockdown and InCombatLockdown()then return end
  active=active and ns.CraftReplacementEnabled()
  for _,name in ipairs({"ProfessionsFrame","TradeSkillFrame","CraftFrame"})do
    local frame=_G[name]
    if frame then
      if active then
        if not concealed[frame]then concealed[frame]={alpha=frame.GetAlpha and frame:GetAlpha() or 1,mouse={}}end
        frame:SetAlpha(0);concealMouse(frame,concealed[frame])
      elseif not ns.CraftReplacementEnabled() and concealed[frame]then
        local old=concealed[frame];frame:SetAlpha(old.alpha)
        for object,mouse in pairs(old.mouse)do if mouse.enabled~=nil then object:EnableMouse(mouse.enabled)end end
        concealed[frame]=nil
      end
    end
  end
end
function ns.CraftProfessionSpell(recipe)
  local name=recipe and recipe.profession
  if name=="Minage" or name=="Mining"then local fn=C_Spell and C_Spell.GetSpellName or GetSpellInfo;return fn and fn(2656) or "Fondre"end
  return name
end
function ns.CraftProfessionReady(recipe)
  local C=C_TradeSkillUI;local info=C and C.GetBaseProfessionInfo and C.GetBaseProfessionInfo()
  return info and (info.parentProfessionName or info.professionName)==recipe.profession
end
local events=CreateFrame("Frame")
for _,event in ipairs({"TRADE_SKILL_SHOW","CRAFT_SHOW","ADDON_LOADED","PLAYER_REGEN_ENABLED","SPELL_UPDATE_USABLE","BAG_UPDATE_DELAYED","TRADE_SKILL_LIST_UPDATE"})do pcall(events.RegisterEvent,events,event)end
events:SetScript("OnEvent",function(_,event)
  if (event=="TRADE_SKILL_SHOW" or event=="CRAFT_SHOW")and ns.CraftReplacementEnabled()and ns.OpenCraftWindow and not(InCombatLockdown and InCombatLockdown())then
    local C=C_TradeSkillUI or {}
    local remote=(C.IsTradeSkillLinked and C.IsTradeSkillLinked())or(C.IsTradeSkillGuild and C.IsTradeSkillGuild())or(C.IsNPCCrafting and C.IsNPCCrafting())
    if not remote then ns.OpenCraftWindow()end
  end
  if ns.CraftPanelVisible then ns.CraftConcealProfession(true);if ns.RenderCrafts then ns.RenderCrafts()end end
  if not ns.CraftPanelVisible then ns.CraftConcealProfession(false)end
end)
