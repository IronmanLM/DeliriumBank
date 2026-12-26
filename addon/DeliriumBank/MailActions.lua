local _,ns=...
ns=ns or DeliriumBankAPI
local opened,ready,sending,collecting,session=false,false,false,nil,0
local bulk
local function combat()return InCombatLockdown and InCombatLockdown()end
function ns.MailSessionReady()return opened and ready and not combat()end
function ns.MailSessionToken()return session end
function ns.MailTSMActive()
  if TSM_API and TSM_API.IsUIVisible then local ok,value=pcall(TSM_API.IsUIVisible,"MAILING");return ok and value==true end
  return false
end
local function gate(allowBulk)
  if not ns.MailSessionReady()then return nil,"Ouvre une boîte aux lettres et attends son chargement, hors combat."end
  if ns.MailTSMActive()then return nil,"Dans TSM, clique sur WoW UI avant d’utiliser les actions Délirium."end
  if sending or collecting or (bulk and not allowBulk)then return nil,"Une opération de courrier est déjà en cours."end
  if C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending()then return nil,"Le serveur traite encore le courrier."end
  return true
end
ns.MailCanAct=gate
function ns.MailDraft()
  local p=ns.Private();p.mailDrafts=p.mailDrafts or {};local key=ns.PlayerKey or "pending"
  p.mailDrafts[key]=p.mailDrafts[key]or {recipient="",subject="",body="",amount="0",cod=false}
  return p.mailDrafts[key]
end
function ns.MailCopper(text)
  local value=tostring(text or ""):gsub(",",".")
  if not value:match("^%d+%.?%d*$")then return nil end
  local integer,fraction=value:match("^(%d+)%.?(%d*)$")
  if #fraction>4 then return nil end
  local n=tonumber(integer)*10000+tonumber((fraction.."0000"):sub(1,4))
  if n>10000000000 then return nil end
  return n
end
function ns.MailCurrency(gold,silver,copper)
  local values={gold,silver,copper};local numbers={}
  for i=1,3 do
    local text=tostring(values[i]or "");if text==""then text="0"end
    if not text:match("^%d+$")then return nil end
    numbers[i]=tonumber(text)
  end
  if numbers[2]>99 or numbers[3]>99 then return nil end
  local total=numbers[1]*10000+numbers[2]*100+numbers[3]
  if total>10000000000 then return nil end
  return total
end
function ns.MailMoneyFields()
  local draft=ns.MailDraft();local fields=draft.moneyFields
  if not fields or fields.source~=draft.amount then
    local amount=ns.MailCopper(draft.amount)or 0
    fields={gold=tostring(math.floor(amount/10000)),silver=tostring(math.floor(amount/100)%100),copper=tostring(amount%100),source=draft.amount}
    draft.moneyFields=fields
  end
  return fields
end
function ns.SetMailMoneyFields(gold,silver,copper)
  local amount=ns.MailCurrency(gold,silver,copper)
  local draft=ns.MailDraft()
  draft.amount=amount and string.format("%d.%04d",math.floor(amount/10000),amount%10000)or "invalide"
  draft.moneyFields={gold=gold,silver=silver,copper=copper,source=draft.amount}
  return amount
end
function ns.MailAttachments()
  local items={}
  for i=1,(ATTACHMENTS_MAX_SEND or 12)do
    if GetSendMailItem then local name,id,icon,count=GetSendMailItem(i)
      if name then items[#items+1]={slot=i,name=name,id=id,icon=icon,count=count or 1,link=GetSendMailItemLink and GetSendMailItemLink(i)}end
    end
  end
  return items
end
function ns.MailClearDraft()
  if ns.MailRulePreparing and ns.MailRulePreparing()then return nil,"Attends la fin de la préparation."end
  local ok,err=gate();if not ok then return nil,err end
  if ClearSendMail then ClearSendMail()else return nil,"Retour des pièces jointes indisponible sur ce client."end
  local d=ns.MailDraft();d.recipient="";d.subject="";d.body="";d.amount="0";d.cod=false
  return true
end
function ns.MailAttach(slot,remove)
  local ok,err=gate();if not ok then return nil,err end
  if not ClickSendMailItemButton then return nil,"Pièces jointes indisponibles sur ce client."end
  if remove then
    if CursorHasItem and CursorHasItem()then return nil,"Vide d’abord le curseur."end
  elseif not(CursorHasItem and CursorHasItem())then return nil,"Prends un objet dans tes sacs puis dépose-le ici."end
  if slot==nil and not remove and GetSendMailItem then
    for i=1,(ATTACHMENTS_MAX_SEND or 12)do if not GetSendMailItem(i)then slot=i;break end end
  end
  if type(slot)~="number"or slot<1 or slot>(ATTACHMENTS_MAX_SEND or 12)or slot%1~=0 then return nil,"Aucun emplacement de pièce jointe disponible."end
  ClickSendMailItemButton(slot,remove==true)
  return true
end
local function attachmentKey()
  local out={}
  for _,item in ipairs(ns.MailAttachments())do out[#out+1]=item.slot..":"..tostring(item.link or item.id or item.name)..":"..item.count end
  return table.concat(out,"|")
end
function ns.MailReview()
  if ns.MailRulePreparing and ns.MailRulePreparing()then return nil,"Attends la fin de la préparation."end
  local ok,err=gate();if not ok then return nil,err end
  local draft=ns.MailDraft();local recipient=(draft.recipient or ""):match("^%s*(.-)%s*$")
  if recipient=="" or #recipient>120 or recipient:find("[%c|]")then return nil,"Renseigne un destinataire valide."end
  local amount=ns.MailCopper(draft.amount)
  if not amount then return nil,"Montant invalide : saisis des nombres entiers, avec 0 à 99 pour l’argent et le cuivre."end
  local items=ns.MailAttachments();local price=GetSendMailPrice and GetSendMailPrice()or 30
  if draft.cod and (#items==0 or amount==0)then return nil,"Un contre-remboursement exige des objets joints et un montant positif."end
  if amount==0 and #items==0 and (draft.body or "")=="" and (draft.subject or "")==""then return nil,"Le courrier est vide."end
  if (GetMoney and GetMoney()or 0)<price+(draft.cod and 0 or amount)then return nil,"Argent insuffisant pour le montant et les frais."end
  local review={recipient=recipient,subject=(draft.subject or "")~="" and draft.subject or "Envoi Délirium",body=draft.body or "",amount=amount,cod=draft.cod==true,price=price,items=items,
    attachmentKey=attachmentKey(),session=session,nativeMoney=GetSendMailMoney and GetSendMailMoney()or 0,nativeCOD=GetSendMailCOD and GetSendMailCOD()or 0}
  return review
end
function ns.MailSend(review)
  if not review then return nil,"Vérifie d’abord le récapitulatif."end
  local current,err=ns.MailReview();if not current then return nil,err end
  for _,key in ipairs({"recipient","subject","body","amount","cod","price","attachmentKey","session","nativeMoney","nativeCOD"})do
    if current[key]~=review[key]then return nil,"Le courrier a changé ; vérifie à nouveau le récapitulatif."end
  end
  if not SendMail or not SetSendMailMoney or not SetSendMailCOD then return nil,"Envoi indisponible sur ce client."end
  SetSendMailMoney(0);SetSendMailCOD(0)
  if review.cod then SetSendMailCOD(review.amount)else SetSendMailMoney(review.amount)end
  sending=review
  local ok,message=pcall(SendMail,review.recipient,review.subject,review.body)
  if not ok then sending=false;return nil,tostring(message)end
  return true
end
function ns.MailContacts(group)
  local out,seen={},{}
  local function add(name)
    if type(name)=="string" and name~="" and name~=ns.PlayerName and not seen[name:lower()]then seen[name:lower()]=true;out[#out+1]=name end
  end
  if group=="Récents"then for _,name in ipairs((ns.Private().mailRecipients or {})[ns.PlayerKey]or {})do add(name)end
  elseif group=="Rerolls"then for _,character in pairs(ns.Private().characters)do add(character.name)end
  elseif group=="Guilde"and GetNumGuildMembers and GetGuildRosterInfo then for i=1,(GetNumGuildMembers()or 0)do add(GetGuildRosterInfo(i))end
  elseif group=="Amis"and C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
    for i=1,C_FriendList.GetNumFriends()do local info=C_FriendList.GetFriendInfoByIndex(i);if info then add(info.name)end end
  end
  table.sort(out);return out
end
function ns.MailLiveHeader(index)
  if not ns.MailSessionReady()or not GetInboxHeaderInfo then return end
  local _,_,sender,subject,money,cod,_,attachments,read=GetInboxHeaderInfo(index)
  if not sender or not subject then return end
  local parts={sender,subject,tostring(money),tostring(cod),tostring(attachments or 0)}
  local items={}
  for slot=1,(ATTACHMENTS_MAX_RECEIVE or 16)do if GetInboxItem then
    local name,id,icon,count=GetInboxItem(index,slot)
    if name then items[#items+1]={slot=slot,name=name,id=id,icon=icon,count=count or 1,link=GetInboxItemLink and GetInboxItemLink(index,slot)};parts[#parts+1]=tostring(id or name)..":"..tostring(count)end
  end end
  return {index=index,sender=sender,subject=subject,money=money or 0,cod=cod or 0,read=read,items=items,key=table.concat(parts,"\031")}
end
function ns.MailRead(index,key)
  local ok,err=gate();if not ok then return nil,err end
  local header=ns.MailLiveHeader(index)
  if not header or header.key~=key then return nil,"La liste a changé ; sélectionne à nouveau la lettre."end
  header.body=GetInboxText and GetInboxText(index)or "Texte indisponible."
  return header
end
function ns.MailCollect(index,key,internal)
  local ok,err=gate(internal);if not ok then return nil,err end
  local header=ns.MailLiveHeader(index)
  if not header or header.key~=key then return nil,"La liste a changé ; sélectionne à nouveau la lettre."end
  if header.cod>0 then return nil,"Contre-remboursement : utilise l’interface Blizzard pour valider le paiement."end
  if header.money==0 and #header.items==0 then return nil,"Cette lettre ne contient rien à récupérer."end
  if not AutoLootMailItem then return nil,"Récupération indisponible sur ce client."end
  collecting={index=index,key=key,session=session}
  local token=collecting
  local ok,message=pcall(AutoLootMailItem,index)
  if not ok then collecting=nil;return nil,tostring(message)end
  C_Timer.After(5,function()if collecting==token then collecting=nil;bulk=nil;ns.MailActionStatus="Récupération non confirmée. Vérifie les places libres dans tes sacs et réessaie.";if ns.RenderMail then ns.RenderMail()end end end)
  return true
end
local function nextBulk()
  if not bulk then return end
  if not ns.MailSessionReady()then bulk=nil;return end
  local next=table.remove(bulk,1)
  if not next then bulk=nil;ns.MailActionStatus="Récupération des courriers affichés terminée (contre-remboursements exclus).";if ns.RenderMail then ns.RenderMail()end;return end
  local ok,err=ns.MailCollect(next.index,next.key,true)
  if not ok then bulk=nil;ns.MailActionStatus=err end
end
function ns.MailCollectMany(messages)
  local ok,err=gate();if not ok then return nil,err end
  local rows={}
  for _,message in ipairs(messages or {})do
    if not message.pending and message.key and message.cod==0 and ((message.money or 0)>0 or (message.attachments or 0)>0)then rows[#rows+1]={index=message.index,key=message.key}end
  end
  if #rows==0 then return nil,"Aucun courrier récupérable dans la liste affichée."end
  table.sort(rows,function(a,b)return a.index>b.index end);bulk=rows;nextBulk();return true
end
function ns.MailBusy()return sending~=false or collecting~=nil or bulk~=nil or (ns.MailRulePreparing and ns.MailRulePreparing())end
local events=CreateFrame("Frame")
for _,event in ipairs({"MAIL_SHOW","MAIL_CLOSED","MAIL_INBOX_UPDATE","MAIL_SEND_SUCCESS","MAIL_FAILED","MAIL_SEND_INFO_UPDATE","PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(_,event)
  if event=="MAIL_SHOW"or(event=="PLAYER_ENTERING_WORLD"and MailFrame and MailFrame:IsShown())then opened=true;ready=false;session=session+1;ns.MailActionStatus=nil
  elseif event=="MAIL_CLOSED"then opened=false;ready=false;sending=false;collecting=nil;bulk=nil;session=session+1
  elseif event=="MAIL_INBOX_UPDATE"then
    if opened then ready=true end
    if collecting then
      local header=ns.MailLiveHeader(collecting.index)
      if not header or header.key~=collecting.key then
        collecting=nil;ns.MailActionStatus="Courrier actualisé après récupération."
        local context=session;C_Timer.After(0.35,function()if session==context then nextBulk()end end)
      end
    end
  elseif event=="MAIL_SEND_SUCCESS"then
    if sending then
      local p=ns.Private();p.mailRecipients=p.mailRecipients or {};local contacts=p.mailRecipients[ns.PlayerKey]or {};p.mailRecipients[ns.PlayerKey]=contacts
      for i=#contacts,1,-1 do if contacts[i]==sending.recipient then table.remove(contacts,i)end end
      table.insert(contacts,1,sending.recipient);while #contacts>20 do table.remove(contacts)end
      local draft=ns.MailDraft();draft.subject="";draft.body="";draft.amount="0";draft.cod=false
      ns.MailActionStatus="Courrier envoyé à "..sending.recipient.."."
    end
    sending=false
  elseif event=="MAIL_FAILED"then sending=false;collecting=nil;bulk=nil;ns.MailActionStatus="Échec signalé par le jeu. Le brouillon est conservé."
  elseif event=="PLAYER_REGEN_DISABLED"then bulk=nil
  end
  if ns.RenderMail then ns.RenderMail()end
end)
