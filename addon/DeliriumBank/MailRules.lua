local _,ns=...
ns=ns or DeliriumBankAPI
ns.MailProfessions={{165,"Travail du cuir"},{186,"Minage"},{393,"Dépeçage"},{164,"Forge"},{171,"Alchimie"},{182,"Herboristerie"},{197,"Couture"},{202,"Ingénierie"},{333,"Enchantement"},{185,"Cuisine"},{129,"Secourisme"},{356,"Pêche"}}
local recipeSkills={[1]=165,[2]=197,[3]=202,[4]=164,[5]=185,[6]=171,[8]=333,[9]=356,[10]=129}
local gathering={[186]={[2770]=1,[2771]=65,[2772]=125,[2775]=75,[2776]=155,[3858]=175,[7911]=230,[10620]=245,[11370]=230},[393]={[2934]=1,[2318]=1,[2319]=100,[4234]=150,[4304]=200,[8170]=250},[165]={[2934]=1,[2318]=1,[2319]=100,[4234]=150,[4304]=200,[8170]=250}}
-- Gathering ranks are extraction requirements, not item levels. Other material
-- ranks are derived only from observed recipes with a known required rank.
local function rulesStore()
  local p=ns.Private();p.mailRules=p.mailRules or {};local key=ns.PlayerKey or "pending"
  p.mailRules[key]=p.mailRules[key]or {nextID=1,rules={}};return p.mailRules[key]
end
function ns.MailRules()return rulesStore().rules end
local function integer(n,maximum)return type(n)=="number"and n>=0 and n%1==0 and n<=maximum end
function ns.SaveMailRule(value)
  if type(value)~="table"or not({gold=true,disenchant=true,profession=true})[value.kind]then return nil,"Choisis un type de règle."end
  local recipient=tostring(value.recipient or ""):match("^%s*(.-)%s*$")
  if recipient==""or #recipient>120 or recipient:find("[%c|]")then return nil,"Renseigne un destinataire valide."end
  local reserve=ns.MailCopper(value.reserve or "0")
  if value.kind=="gold"and not reserve then return nil,"Réserve d’or invalide."end
  local known;for _,p in ipairs(ns.MailProfessions)do if p[1]==value.profession then known=true end end
  if value.kind=="profession"and not known then return nil,"Choisis un métier."end
  if not integer(value.qualityMin or 0,4)or not integer(value.qualityMax or 4,4)or (value.qualityMin or 0)>(value.qualityMax or 4)then return nil,"Intervalle de qualité invalide."end
  if value.kind=="profession"and value.materials==false and value.recipes==false then return nil,"Choisis les composants ou les recettes."end
  if value.rankMode~="any"and value.rankMode~="min"and value.rankMode~="max"then return nil,"Filtre de compétence invalide."end
  if value.rankMode~="any"and not integer(tonumber(value.rank),1000)then return nil,"Compétence : saisis un entier entre 0 et 1000."end
  local store=rulesStore();local target
  for _,r in ipairs(store.rules)do if r.id==value.id then target=r end end
  if value.id and not target then return nil,"Cette règle n’existe plus."end
  if not target then target={id=store.nextID};store.nextID=store.nextID+1;store.rules[#store.rules+1]=target end
  for _,key in ipairs({"kind","profession","materials","recipes","qualityMin","qualityMax","rankMode"})do target[key]=value[key]end
  target.recipient=recipient;target.subject=tostring(value.subject or ""):sub(1,64);target.body=tostring(value.body or ""):sub(1,500)
  target.reserve=tostring(value.reserve or "0");target.rank=tonumber(value.rank)or 0
  return target
end
function ns.DeleteMailRule(id)
  for i,r in ipairs(ns.MailRules())do if r.id==id then table.remove(ns.MailRules(),i);return true end end
end
function ns.MailRuleTitle(rule)
  if rule.kind=="gold"then return "Or au-delà de "..tostring(rule.reserve).." or"end
  if rule.kind=="disenchant"then return "Équipements à désenchanter"end
  for _,p in ipairs(ns.MailProfessions)do if p[1]==rule.profession then return p[2]end end
  return "Métier"
end
local function info(id)
  local get=C_Item and C_Item.GetItemInfo or GetItemInfo
  if not get then return end
  local name,link,quality,level,minLevel,kind,sub,stack,equip,icon,price,class,subclass=get(id)
  if not name then return end
  if not class then local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant;if instant then class,subclass=select(6,instant(id))end end
  return {quality=quality,level=level,class=class,subclass=subclass,equip=equip}
end
local function rankPass(rule,ranks)
  if rule.rankMode=="any"then return true end
  local limit=tonumber(rule.rank);if not limit then return false end
  for _,rank in ipairs(ranks or {})do if (rule.rankMode=="min"and rank>=limit)or(rule.rankMode=="max"and rank<=limit)then return true end end
  return false
end
function ns.MailRuleMatches(rule,id,data,index)
  if not data or data.quality==nil or data.quality<(rule.qualityMin or 0)or data.quality>(rule.qualityMax or 4)then return false end
  if rule.kind=="disenchant"then
    -- Conservative candidates only: actual disenchantability remains visible in
    -- the draft, never execute a disenchant or assume every green item qualifies.
    local equip=C_Item and C_Item.IsEquippableItem or IsEquippableItem
    return (data.class==2 or data.class==4)and data.quality>=2 and data.quality<=4 and equip and equip(id)==true
  end
  if data.class==9 and rule.recipes~=false and recipeSkills[data.subclass]==rule.profession then
    local get=C_TooltipInfo and C_TooltipInfo.GetItemByID
    local ranks={};if get then local tip=get(id)
      for _,line in ipairs(tip and tip.lines or {})do
        local text=line.leftText or ""
        -- Recipe tooltips expose the profession requirement in parentheses.
        for _,p in ipairs(ns.MailProfessions)do if p[1]==rule.profession then
          if text:find(p[2],1,true)then local n=tonumber(text:match("%((%d+)%)"));if n then ranks[#ranks+1]=n end end
        end end
      end
    end
    return rankPass(rule,ranks)
  end
  if rule.materials==false then return false end
  local ranks=index[id];if ranks and (#ranks>0 or rule.rankMode=="any")then return rankPass(rule,ranks)end
  local rank=gathering[rule.profession]and gathering[rule.profession][id]
  if rank then return rankPass(rule,{rank})end
  -- Classification of raw materials is independent of the player's professions.
  local categories={[165]={[6]=true},[393]={[6]=true},[186]={[7]=true},[182]={[9]=true},[197]={[5]=true},[129]={[5]=true},[333]={[12]=true},[185]={[8]=true},[202]={[1]=true,[2]=true,[3]=true}}
  return data.class==7 and categories[rule.profession]and categories[rule.profession][data.subclass]and rankPass(rule,{})or false
end
local function materialIndex(rule)
  local index={};local title
  for _,p in ipairs(ns.MailProfessions)do if p[1]==rule.profession then title=p[2]end end
  for _,character in pairs(ns.Private().characters)do
    for _,r in pairs(character.crafting and character.crafting.recipes or {})do if r.profession==title then
      for _,mat in ipairs(r.reagents or {})do index[mat.id]=index[mat.id]or {};if tonumber(r.requiredRank)then table.insert(index[mat.id],r.requiredRank)end end
    end end
  end
  return index
end
function ns.MailRulePlan(rule)
  local plan={items={},amount=0,total=0,unknown=0};local index=materialIndex(rule)
  if rule.kind=="gold"then
    local reserve=ns.MailCopper(rule.reserve);if not reserve then return nil,"Réserve invalide."end
    plan.amount=math.max(0,(GetMoney and GetMoney()or 0)-reserve-(GetSendMailPrice and GetSendMailPrice()or 30))
    if plan.amount==0 then return nil,"Aucun excédent après la réserve et les frais."end
    return plan
  end
  for _,bag in ipairs((ns.BagSnapshot()or {}).bags or {})do for _,slot in ipairs(bag.slots or {})do
    local live=C_Container.GetContainerItemInfo(bag.bag,slot.slot)
    local quest=C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag.bag,slot.slot)
    local pinned=ns.BagPins and ns.BagPins()[bag.bag..":"..slot.slot]
    if live and live.isBound==false and not live.isLocked and not pinned and not(quest and (quest.isQuestItem or quest.questID))then
      local data=info(live.itemID)
      if not data then plan.unknown=plan.unknown+1
      elseif ns.MailRuleMatches(rule,live.itemID,data,index)then
        plan.total=plan.total+1
        if #plan.items<(ATTACHMENTS_MAX_SEND or 12)then plan.items[#plan.items+1]={bag=bag.bag,slot=slot.slot,id=live.itemID,count=live.stackCount or 1,link=live.hyperlink}end
      end
    end
  end end
  if #plan.items==0 then return nil,"Aucun objet admissible dans les sacs. Les objets liés, réservés, de quête et les données inconnues sont exclus."end
  return plan
end
local preparation
function ns.MailRulePreparing()return preparation~=nil end
function ns.MailDraftNotEmpty()
  local d=ns.MailDraft();return #ns.MailAttachments()>0 or (d.recipient or "")~=""or(d.subject or "")~=""or(d.body or "")~=""or(ns.MailCopper(d.amount)or 0)>0
end
function ns.PrepareMailRule(rule,replace)
  local ok,err=ns.MailCanAct();if not ok then return nil,err end
  if preparation then return nil,"Préparation déjà en cours."end
  if CursorHasItem and CursorHasItem()then return nil,"Vide d’abord le curseur."end
  if ns.MailDraftNotEmpty()and not replace then return nil,"Un brouillon existe déjà. Confirme son remplacement.",true end
  -- Compute only after returning old attachments, so their current locations are used.
  if ns.MailDraftNotEmpty()then local cleared,message=ns.MailClearDraft();if not cleared then return nil,message end end
  local plan,message=ns.MailRulePlan(rule);if not plan then return nil,message end
  local d=ns.MailDraft();d.recipient=rule.recipient;d.subject=rule.subject;d.body=rule.body;d.cod=false
  d.amount=string.format("%d.%04d",math.floor(plan.amount/10000),plan.amount%10000)
  if #plan.items==0 then return true,"Brouillon préparé. Vérifie le récapitulatif avant d’envoyer."end
  local job={index=1,added=0,plan=plan,session=ns.MailSessionToken()};preparation=job
  local function stop(text)
    job.stopText=text;preparation=nil;ns.MailActionStatus=text;if ns.RenderMail then ns.RenderMail()end
  end
  local function nextItem()
    if preparation~=job then return end
    if job.session~=ns.MailSessionToken()then stop("La boîte a été fermée. Préparation arrêtée.");return end
    local allowed,why=ns.MailCanAct();if not allowed then stop(why);return end
    if CursorHasItem and CursorHasItem()then stop("Préparation arrêtée : un objet est au curseur.");return end
    local item=plan.items[job.index]
    if not item then stop(job.added.." pile(s) préparée(s) sur "..plan.total.." admissible(s). Vérifie les pièces jointes avant l’envoi.");return end
    local current=C_Container.GetContainerItemInfo(item.bag,item.slot)
    local pinned=ns.BagPins and ns.BagPins()[item.bag..":"..item.slot]
    local quest=C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(item.bag,item.slot)
    if not current or current.itemID~=item.id or(current.stackCount or 1)~=item.count or current.isBound~=false or current.isLocked or pinned or(quest and(quest.isQuestItem or quest.questID))then stop("Les sacs ont changé. Préparation arrêtée ; vérifie le brouillon.");return end
    local before=#ns.MailAttachments()
    C_Container.PickupContainerItem(item.bag,item.slot)
    if not(CursorHasItem and CursorHasItem())then stop("L’objet n’a pas pu être pris. Préparation arrêtée.");return end
    local attached,why=ns.MailAttach(nil,false)
    C_Timer.After(.25,function()
      if preparation~=job then return end
      if job.session~=ns.MailSessionToken()then stop("La boîte a été fermée. Préparation arrêtée.");return end
      if not attached or(CursorHasItem and CursorHasItem())or #ns.MailAttachments()~=before+1 then
        if CursorHasItem and CursorHasItem()and ClearCursor then ClearCursor()end
        stop(why or "Pièce jointe non confirmée. Préparation arrêtée ; vérifie le brouillon.");return
      end
      job.added=job.added+1;job.index=job.index+1;nextItem()
    end)
  end
  nextItem();return true,job.stopText or "Préparation des pièces jointes en cours…"
end
local events=CreateFrame("Frame")
events:RegisterEvent("MAIL_CLOSED");events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent",function()
  if preparation then preparation=nil;ns.MailActionStatus="Préparation interrompue ; vérifie le brouillon avant de reprendre."end
end)
