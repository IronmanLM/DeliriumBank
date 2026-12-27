local _, ns = ...
ns = ns or DeliriumBankAPI
local opened,mode,pending,scheduled
local seenCasts,castOrder={},{}
local function call(fn,...)
  if type(fn)~="function" then return end
  local ok,a,b,c,d,e=pcall(fn,...);if ok then return a,b,c,d,e end
end
local function itemID(link)return type(link)=="string" and tonumber(link:match("item:(%d+)")) or nil end
local function spellID(link)return type(link)=="string" and tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)")) or nil end
local function captureTools(fn,index,focus)
  if type(fn)~="function"and type(focus)~="function"then return nil end
  local rows,seen={},{}
  local function add(value)if type(value)=="string"and value~=""and not seen[value]then seen[value]=true;rows[#rows+1]=value end end
  if type(fn)=="function"then
    local values={pcall(fn,index)}
    if not values[1]then return nil end
    for i=2,#values do add(values[i])end
  end
  if type(focus)=="function"then local ok,value=pcall(focus,index);if not ok then return nil end;add(value)end
  return rows
end
local function store()
  if not ns.PlayerKey then return {recipes={},scans={}} end
  local p=ns.Private();p.characters[ns.PlayerKey]=p.characters[ns.PlayerKey] or {name=ns.PlayerName}
  local c=p.characters[ns.PlayerKey];c.crafting=c.crafting or {recipes={},scans={}}
  return c.crafting
end
ns.CraftStore=store
function ns.CraftItemName(id)
  local name=call(C_Item and C_Item.GetItemNameByID,id) or call(C_Item and C_Item.GetItemInfo or GetItemInfo,id)
  if not name then
    for _,r in pairs(store().recipes)do
      if r.itemID==id then return r.name end
      for _,mat in ipairs(r.reagents or {})do if mat.id==id and mat.name then return mat.name end end
    end
  end
  return name or ("Objet #"..id)
end
local function refresh()
  ns.CraftRevision=(ns.CraftRevision or 0)+1
  if ns.RenderCrafts then ns.RenderCrafts()end
end
local function modernProfession()
  local info=call(C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo)
  return info and (info.parentProfessionName or info.professionName)
end
function ns.CaptureCrafts()
  if not opened or not ns.PlayerKey then return false end
  local recipes,profession,full={},nil,false
  local C=C_TradeSkillUI
  if C and type(C.GetRecipeSchematic)=="function" then
    if call(C.IsTradeSkillLinked) or call(C.IsTradeSkillGuild) or call(C.IsNPCCrafting) then return false end
    profession=modernProfession()
    local ids=call(C.GetAllRecipeIDs)
    full=type(ids)=="table"
    ids=ids or call(C.GetFilteredRecipeIDs,{})
    if not profession or type(ids)~="table" or #ids==0 then return false end
    for _,id in ipairs(ids)do
      local info=call(C.GetRecipeInfo,id)
      if not info then full=false end
      if info and info.learned==true then
        local schematic=call(C.GetRecipeSchematic,id,false)
        local link=call(C.GetRecipeItemLink,id)
        local r={key="modern:"..id,spellID=id,mode="modern",profession=profession,name=info.name or ("Recette #"..id),itemID=itemID(link),reagents={},observedAt=GetServerTime()}
        r.difficulty=({[0]="optimal",[1]="medium",[2]="easy",[3]="trivial"})[info.relativeDifficulty]
        local requirements=call(C.GetRecipeRequirements,id)
        if type(requirements)=="table"then
          r.tools={};for _,requirement in ipairs(requirements)do if type(requirement.name)=="string"then r.tools[#r.tools+1]=requirement.name end end
        end
        if not schematic then r.incomplete=true;r.unsupported="Détails de recette non chargés : rouvre le métier."
        else
          r.outputMin=math.max(1,tonumber(schematic.quantityMin) or 1)
          r.outputMax=math.max(r.outputMin,tonumber(schematic.quantityMax) or r.outputMin)
          for _,slot in ipairs(schematic.reagentSlotSchematics or {})do
            local basic=Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
            if slot.required or (basic~=nil and slot.reagentType==basic) then
              local options=slot.reagents or {};local mat=options[1]
              if #options~=1 or not mat or not mat.itemID or not slot.quantityRequired or slot.quantityRequired<1 then
                r.unsupported="Choix de composants ou qualité variable : utiliser le métier natif."
              else r.reagents[#r.reagents+1]={id=mat.itemID,count=slot.quantityRequired,name=call(C_Item and C_Item.GetItemNameByID,mat.itemID)}end
            end
          end
        end
        if not r.itemID then r.unsupported="Recette sans objet produit : consulter le métier natif." end
        local old=store().recipes[r.key]
        recipes[r.key]=r.incomplete and old and not old.unsupported and old or r
      end
    end
  else
    local craft=mode=="craft"
    profession=craft and call(GetCraftDisplaySkillLine) or call(GetTradeSkillLine)
    local count=call(craft and GetNumCrafts or GetNumTradeSkills)
    if not profession or type(count)~="number" then return false end
    for index=1,count do
      local name,kind,available
      if craft then local sub;name,sub,kind,available=call(GetCraftInfo,index)
      else name,kind,available=call(GetTradeSkillInfo,index)end
      if name and kind~="header" then
        local link=call(craft and GetCraftItemLink or GetTradeSkillItemLink,index)
        local spell=spellID(call(craft and GetCraftRecipeLink or GetTradeSkillRecipeLink,index))
        local r={key=(craft and "craft:" or "trade:")..profession..":"..(spell or name),spellID=spell,mode=craft and "craft" or "trade",profession=profession,name=name,itemID=itemID(link),reagents={},observedAt=GetServerTime()}
        r.difficulty=kind
        if craft then r.tools=captureTools(GetCraftTools,index,GetCraftSpellFocus)
        else r.tools=captureTools(GetTradeSkillTools,index)end
        r.outputMin,r.outputMax=call(craft and GetCraftNumMade or GetTradeSkillNumMade,index)
        r.outputMin=math.max(1,tonumber(r.outputMin) or 1);r.outputMax=math.max(r.outputMin,tonumber(r.outputMax) or r.outputMin)
        local total=call(craft and GetCraftNumReagents or GetTradeSkillNumReagents,index)
        if type(total)~="number" then r.unsupported="Composants non chargés."
        else for matIndex=1,total do
          local mat,_,required=call(craft and GetCraftReagentInfo or GetTradeSkillReagentInfo,index,matIndex)
          local id=itemID(call(craft and GetCraftReagentItemLink or GetTradeSkillReagentItemLink,index,matIndex))
          if not id or not required or required<1 then r.unsupported="Composant non chargé : rouvre le métier."
          else r.reagents[#r.reagents+1]={id=id,count=required,name=mat}end
        end end
        if not r.itemID then r.unsupported="Recette sans objet produit : consulter le métier natif." end
        recipes[r.key]=r
      end
    end
  end
  local cache=store()
  if full then for key,r in pairs(cache.recipes)do if r.profession==profession then cache.recipes[key]=nil end end end
  for key,r in pairs(recipes)do cache.recipes[key]=r end
  local count=0;for _ in pairs(recipes)do count=count+1 end
  cache.scans[profession]={observedAt=GetServerTime(),count=count,partial=not full}
  if ns.ShareGuildRecipes then ns.ShareGuildRecipes(false)end
  ns.CraftStatus=count.." recette(s) relevée(s) · "..profession..(full and "" or " · Vue du métier, relevé cumulatif")
  refresh();return true
end
function ns.NewCraftJob(key,quantity,scope,recursive)
  local r=store().recipes[key];local n=tonumber(quantity)
  if pending or (ns.CraftWithdrawalPending and ns.CraftWithdrawalPending()) then return nil,"Attends la fin de la fabrication ou du retrait en cours." end
  if not r or not n or n<1 or n>ns.CraftBatchLimit or n~=math.floor(n) then return nil,"Choisis une recette et un nombre entier de lots (1 à 100 000)." end
  if r.unsupported or #r.reagents==0 then return nil,r.unsupported or "Composants indisponibles." end
  store().job={key=key,batches=n,completed=0,scope=scope or 3,recursive=recursive~=false,createdAt=GetServerTime()}
  refresh();return true
end
function ns.CurrentCraftPlan()
  local cache=store();local job=cache.job
  if not job then return end
  local r=cache.recipes[job.key];if not r then return nil,"Recette à relever de nouveau." end
  if job.completed>=job.batches then return {done=true,recipe=r,batches=0,steps={},withdrawals={},missing={},issues={}} end
  local sources,names,unseen=ns.CraftSources(job.scope)
  local plan,err=ns.PlanCraft(r,job.batches-job.completed,cache.recipes,sources,job.recursive)
  if plan then plan.names=names;plan.unseen=unseen end
  return plan,err
end
function ns.CraftNextBatch(maxBatches)
  if ns.CraftWithdrawalPending and ns.CraftWithdrawalPending() then return nil,"Attends la fin du retrait des composants." end
  if InCombatLockdown and InCombatLockdown() then return nil,"Fabrication indisponible en combat." end
  if pending or call(UnitCastingInfo,"player") or call(UnitChannelInfo,"player") then return nil,"Une fabrication ou incantation est déjà en cours." end
  local job=store().job;local plan,err=ns.CurrentCraftPlan()
  if not plan then return nil,err or "Prépare d’abord un plan." end
  if plan.done then return nil,"Objectif terminé." end
  local step=plan.steps[1]
  if not step then return nil,"Aucune étape fabricable dans ce plan." end
  local r=step.recipe
  -- Never craft from remote or bank quantities: re-read only live bags.
  local bagSources=ns.CraftSources(1)
  local ready=ns.PlanCraft(r,1,store().recipes,bagSources,false)
  if not ready or not ready.feasible then return nil,"Récupère d’abord les composants de cette étape dans tes sacs." end
  if r.mode~="modern" and not opened then return nil,"Initialise le métier depuis le bouton de création." end
  local fn,index
  if r.mode=="modern" then
    local C=C_TradeSkillUI;local info=call(C and C.GetRecipeInfo,r.spellID)
    if not info or not info.learned or modernProfession()~=r.profession or call(C.IsTradeSkillLinked) or call(C.IsTradeSkillGuild) or call(C.IsNPCCrafting) then return nil,"Métier en cours d’initialisation : reclique sur Créer quand il est prêt." end
    for _,requirement in ipairs(call(C.GetRecipeRequirements,r.spellID) or {})do
      if requirement.met==false then return nil,requirement.name or "Outil ou poste de fabrication manquant." end
    end
    local cd=call(C.GetRecipeCooldown,r.spellID);if cd and cd>0 then return nil,"Cette recette est en recharge." end
    fn,index=C.CraftRecipe,r.spellID
  else
    local craft=r.mode=="craft"
    local profession=craft and call(GetCraftDisplaySkillLine) or call(GetTradeSkillLine)
    if profession~=r.profession or (craft and mode~="craft") then return nil,"Ouvre le métier "..r.profession.."." end
    for i=1,(call(craft and GetNumCrafts or GetNumTradeSkills) or 0)do
      local link=call(craft and GetCraftRecipeLink or GetTradeSkillRecipeLink,i)
      local name=call(craft and GetCraftInfo or GetTradeSkillInfo,i)
      if (r.spellID and spellID(link)==r.spellID) or (not r.spellID and name==r.name) then index=i;break end
    end
    fn=craft and DoCraft or DoTradeSkill
    if not r.spellID then return nil,"Le jeu ne fournit pas l’identifiant du sort : réalise cette étape dans le métier natif." end
  end
  if not index or type(fn)~="function" then return nil,"Recette non visible : retire les filtres du métier." end
  local quantity=math.max(1,math.min(step.batches,tonumber(maxBatches) or 1,1000))
  quantity=math.floor(quantity)
  local available=ns.CraftCapacity(r,store().recipes,bagSources,false) or 0
  quantity=math.min(quantity,available)
  if quantity<1 then return nil,"Composants de cette étape indisponibles dans les sacs." end
  local token={key=r.key,spellID=r.spellID,root=step.root,stepIndex=step.index,job=job,player=ns.PlayerKey,remaining=quantity,lastActivity=GetServerTime()}
  pending=token
  local ok,result=pcall(fn,index,quantity)
  if not ok or result==false then pending=nil;return nil,"Le jeu a refusé la fabrication ; utilise la recette dans le métier natif." end
  local function timeout()
    if pending~=token then return end
    if GetServerTime()-token.lastActivity>=45 then
      pending=nil;ns.CraftStatus="Fabrication non confirmée. Vérifie le métier natif avant de relancer.";refresh()
    else C_Timer.After(45,timeout)end
  end
  C_Timer.After(45,timeout)
  return true,"Fabrication de "..quantity.." lot(s) : "..r.name..". La prochaine recette se lance avec un nouveau clic."
end
function ns.CraftIsPending()return pending~=nil end
local function schedule()
  if scheduled then return end;scheduled=true
  C_Timer.After(0.3,function()scheduled=nil;if opened then ns.CaptureCrafts()else refresh()end end)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_DATA_SOURCE_CHANGED","NEW_RECIPE_LEARNED","LEARNED_SPELL_IN_SKILL_LINE","LEARNED_SPELL_IN_TAB","SKILL_LINES_CHANGED","CRAFT_SHOW","CRAFT_CLOSE","CRAFT_UPDATE","BAG_UPDATE_DELAYED","BANKFRAME_CLOSED","GUILDBANKBAGSLOTS_CHANGED","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED","PLAYER_REGEN_ENABLED"})do pcall(events.RegisterEvent,events,event)end
events:SetScript("OnEvent",function(_,event,unit,castGUID,spell)
  if event=="TRADE_SKILL_SHOW" or event=="CRAFT_SHOW" then opened=true;mode=event=="CRAFT_SHOW" and "craft" or "trade";schedule()
  elseif event=="TRADE_SKILL_CLOSE" or event=="CRAFT_CLOSE" then opened=false;refresh()
  elseif event=="NEW_RECIPE_LEARNED" or event=="LEARNED_SPELL_IN_SKILL_LINE" or event=="LEARNED_SPELL_IN_TAB" then
    schedule()
    -- Recipe details may arrive after the learning notification.
    C_Timer.After(1,schedule);C_Timer.After(3,schedule)
  elseif event=="UNIT_SPELLCAST_SUCCEEDED" or event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" then
    if unit=="player" and pending and spell==pending.spellID and (not castGUID or not seenCasts[castGUID]) then
      if castGUID then
        seenCasts[castGUID]=true;castOrder[#castOrder+1]=castGUID
        if #castOrder>40 then seenCasts[table.remove(castOrder,1)]=nil end
      end
      local done=pending
      if event=="UNIT_SPELLCAST_SUCCEEDED" then
        done.remaining=(done.remaining or 1)-1;done.lastActivity=GetServerTime()
        if done.remaining<=0 then pending=nil end
      else pending=nil end
      if event=="UNIT_SPELLCAST_SUCCEEDED" and done.player==ns.PlayerKey and store().job==done.job then
        if done.job.batch then ns.CraftRecordBatchSuccess(done.job,done.stepIndex)
        elseif done.root then done.job.completed=math.min(done.job.batches,done.job.completed+1)end
      end
      ns.CraftStatus=event=="UNIT_SPELLCAST_SUCCEEDED" and "Lot terminé. Le plan se met à jour avec les sacs." or "Fabrication interrompue ; aucun lot validé."
      schedule()
    end
  else schedule()end
end)
