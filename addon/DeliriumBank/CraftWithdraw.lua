local _,ns=...
ns=ns or DeliriumBankAPI
local bankOpen,guildOpen,running=false,false,nil
local function call(fn,...)
  if type(fn)~="function" then return end
  local ok,a,b,c,d,e,f=pcall(fn,...);if ok then return a,b,c,d,e,f end
end
local function refresh()if ns.RenderCrafts then ns.RenderCrafts()end end
local function combat()return InCombatLockdown and InCombatLockdown()end
local function cursor()return type(GetCursorInfo)~="function" or GetCursorInfo()~=nil end
local function stop(message)
  running=nil;ns.CraftStatus=message;refresh()
end
local function bagTotal(id)
  local total=0;local C=C_Container or {}
  for bag=0,5 do for slot=1,(call(C.GetContainerNumSlots,bag) or 0)do
    local info=call(C.GetContainerItemInfo,bag,slot)
    if info and info.itemID==id then total=total+(info.stackCount or 1)end
  end end
  return total
end
local function destination()
  local C=C_Container or {}
  -- General-purpose empty slots only: no swaps or incompatible specialty bags.
  for bag=0,5 do
    local free,family=call(C.GetContainerNumFreeSlots,bag)
    if free and free>0 and family==0 then
      for slot=1,(call(C.GetContainerNumSlots,bag) or 0)do
        if not call(C.GetContainerItemInfo,bag,slot)then return bag,slot end
      end
    end
  end
end
local function source(id,kind)
  local C=C_Container or {}
  if kind=="bank" then
    local B=Enum and Enum.BagIndex or {};local ids={}
    if B.Bank then ids[#ids+1]=B.Bank elseif B.Keyring~=-1 then ids[#ids+1]=-1 end
    for bag=6,14 do if not B.AccountBankTab_1 or bag<B.AccountBankTab_1 then ids[#ids+1]=bag end end
    for _,bag in ipairs(ids)do for slot=1,(call(C.GetContainerNumSlots,bag) or 0)do
      local info=call(C.GetContainerItemInfo,bag,slot)
      if info and info.itemID==id and not info.isLocked then return bag,slot,info.stackCount or 1 end
    end end
  else
    -- Only the displayed tab has authoritative withdrawal permissions and contents.
    local tab=call(GetCurrentGuildBankTab)
    if not tab then return end
    local _,_,view,_,_,remaining=call(GetGuildBankTabInfo,tab)
    if not view or type(remaining)~="number" or remaining==0 then return end
    for slot=1,98 do
      local link=call(GetGuildBankItemLink,tab,slot)
      local _,count,locked=call(GetGuildBankItemInfo,tab,slot)
      if link and tonumber(link:match("item:(%d+)"))==id and count and count>0 and not locked then return tab,slot,count end
    end
  end
end
function ns.CraftCanWithdraw()
  local plan=ns.CurrentCraftPlan()
  return (bankOpen or guildOpen) and not combat() and not running and not ns.CraftIsPending() and plan and not plan.done and not cursor()
end
function ns.CraftWithdrawalPending()return running~=nil end
function ns.WithdrawCraftComponents()
  if not ns.CraftCanWithdraw()then return nil,"Ouvre la banque personnelle ou de guilde, hors combat et sans objet sur le curseur." end
  local C=C_Container or {}
  if type(C.PickupContainerItem)~="function" or type(C.SplitContainerItem)~="function" then return nil,"Retrait indisponible sur ce client." end
  local plan=ns.CurrentCraftPlan();local kind=guildOpen and "guild" or "bank"
  local needs={}
  for _,entry in ipairs(plan.withdrawals or {})do if entry.kind==kind then
    for id,n in pairs(entry.items)do needs[id]=(needs[id] or 0)+n end
  end end
  if not next(needs)then return nil,"Aucun composant à retirer dans ce coffre pour le plan actuel." end
  local token={job=ns.CraftStore().job,kind=kind,targets={}}
  for id,n in pairs(needs)do token.targets[id]=bagTotal(id)+n end
  running=token
  local function valid()
    return running==token and ns.CraftStore().job==token.job and not combat() and not ns.CraftIsPending() and (kind=="guild" and guildOpen or kind=="bank" and bankOpen)
  end
  local advance
  advance=function()
    if not valid()then if running==token then stop("Retrait arrêté : coffre fermé, combat ou plan modifié.")end;return end
    if cursor()then stop("Retrait arrêté : un objet est sur le curseur. Range-le avant de réessayer.");return end
    local id,a,b,count,needed
    local ids={};for item in pairs(token.targets)do ids[#ids+1]=item end;table.sort(ids)
    for _,item in ipairs(ids)do
      local n=token.targets[item]-bagTotal(item)
      if n>0 then
        local x,y,total=source(item,kind)
        if x then id,a,b,count,needed=item,x,y,total,n;break end
      end
    end
    if not id then
      local left=false;for item,target in pairs(token.targets)do if bagTotal(item)<target then left=true end end
      stop(left and "Retrait partiel : vérifie les stocks, verrous et droits. En guilde, ouvre l’onglet suivant puis reclique." or "Composants récupérés. Le plan se met à jour avec les sacs.");return
    end
    local bag,slot=destination()
    if not bag then stop("Retrait arrêté : libère une case dans un sac général puis réessaie.");return end
    local take=math.min(count,needed);local before=bagTotal(id)
    local pickup=kind=="guild" and PickupGuildBankItem or C.PickupContainerItem
    local split=kind=="guild" and SplitGuildBankItem or C.SplitContainerItem
    local fn=take<count and split or pickup
    if type(fn)~="function" then stop("Le jeu ne permet pas ce retrait. Utilise le coffre natif.");return end
    local ok=pcall(fn,a,b,take<count and take or nil)
    local cursorType,cursorID=call(GetCursorInfo)
    if not ok or cursorType~="item" or cursorID~=id then stop("Retrait refusé par le jeu : vérifie le coffre natif et le curseur.");return end
    local placed=pcall(C.PickupContainerItem,bag,slot)
    if not placed or cursor()then stop("Retrait interrompu : range l’objet du curseur avant de réessayer.");return end
    local attempts=0
    local function confirm()
      if not valid()then if running==token then stop("Retrait arrêté : coffre fermé, combat ou plan modifié.")end;return end
      if bagTotal(id)>=before+take then C_Timer.After(0.2,advance)
      else
        attempts=attempts+1
        if attempts>=20 then stop("Retrait non confirmé : vérifie tes sacs avant de réessayer.")else C_Timer.After(0.25,confirm)end
      end
    end
    C_Timer.After(0.25,confirm)
  end
  ns.CraftStatus="Récupération des composants en cours…";refresh();advance()
  return true,ns.CraftStatus
end
local events=CreateFrame("Frame")
for _,event in ipairs({"BANKFRAME_OPENED","BANKFRAME_CLOSED","GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED","PLAYER_INTERACTION_MANAGER_FRAME_SHOW","PLAYER_INTERACTION_MANAGER_FRAME_HIDE","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","CURSOR_CHANGED"})do pcall(events.RegisterEvent,events,event)end
events:SetScript("OnEvent",function(_,event,interaction)
  local types=Enum and Enum.PlayerInteractionType or {}
  local guild=interaction~=nil and (interaction==types.GuildBanker or interaction==types.GuildBank)
  if event=="BANKFRAME_OPENED"then bankOpen=true
  elseif event=="BANKFRAME_CLOSED"then bankOpen=false
  elseif event=="GUILDBANKFRAME_OPENED" or (event=="PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and guild)then guildOpen=true
  elseif event=="GUILDBANKFRAME_CLOSED" or (event=="PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and guild)then guildOpen=false end
  if running and (combat() or not (running.kind=="bank" and bankOpen or running.kind=="guild" and guildOpen))then stop("Retrait arrêté : coffre fermé ou combat.")else refresh()end
end)
