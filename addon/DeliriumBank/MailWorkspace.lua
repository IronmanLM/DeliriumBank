local _,ns=...
ns=ns or DeliriumBankAPI
local panel,h,mode="",nil,"inbox"
local concealed,bypass,claimed,manualSession,nativeSwitch
local replace
local function status(ok,err)
  ns.MailActionStatus=ok and "Action demandée ; attente de la réponse du jeu."or err
  if ns.RenderMail then ns.RenderMail()end
end
local function edit(parent,name,x,y,width,multiline)
  local template;if not multiline then template="InputBoxTemplate"end
  local e=CreateFrame("EditBox",name,parent,template)
  e:SetPoint("TOPLEFT",x,y);e:SetSize(width,multiline and 96 or 26);e:SetAutoFocus(false);e:SetMaxLetters(multiline and 4000 or 120)
  e:SetFontObject("ChatFontNormal");if multiline then e:SetMultiLine(true)end
  e:SetScript("OnEscapePressed",function(self)self:ClearFocus()end);return e
end
local function wheel(scroll,content)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel",function(self,delta)
    local maximum=math.max(0,content:GetHeight()-self:GetHeight())
    if self.UpdateScrollChildRect then self:UpdateScrollChildRect()end
    self:SetVerticalScroll(math.max(0,math.min(maximum,self:GetVerticalScroll()-delta*40)))
  end)
end
local function setMode(value)
  if panel.ruleConfirm then panel.ruleConfirm:Hide();panel.pendingRule=nil end
  for _,e in ipairs({panel.recipient,panel.subject,panel.body,panel.goldAmount,panel.silverAmount,panel.copperAmount})do if e then e:ClearFocus()end end
  mode=value;panel.review=nil;panel.detail=nil;panel.contacts:Hide();ns.RenderMail()
end
function ns.CreateMailWorkspace(parent,helpers)
  panel,h=parent,helpers
  panel.tabs={}
  for i,entry in ipairs({{"Réception","inbox"},{"Envoyer","send"},{"Outils","tools"}})do local value=entry[2]
    panel.tabs[i]=h.button(panel,entry[1],(i-1)*112,-34,106,function()setMode(value)end)
  end
  panel.native=h.button(panel,"Boîte Blizzard",0,0,126,function()
    if not ns.MailSessionReady()then status(nil,"Ouvre d’abord une boîte aux lettres, hors combat.");return end
    bypass=true;manualSession=nil;ns.RestoreMailFrame();if MailFrame and MailFrame.Show then MailFrame:Show()end
    if ns.CloseMailWindow then ns.CloseMailWindow()end
  end)
  panel.search=edit(panel,"DeliriumBankMailSearch",6,-120,400)
  panel.search:SetScript("OnTextChanged",function()if mode=="inbox"then ns.RenderMail()end end)
  ns.SearchClear(panel.search)
  panel.collect=h.button(panel,"Récupérer affichés",0,0,180,function()status(ns.MailCollectMany(panel.visibleMessages))end)
  panel.composer=h.scroll(panel,"DeliriumBankMailComposerScroll",-120,330);local content=panel.composer.content
  h.label(content,"Destinataire",0,-7,112)
  panel.recipient=edit(content,"DeliriumBankMailRecipient",124,0,274)
  panel.pick=h.button(content,"Contacts…",408,0,130,function()panel.ruleContact=nil;panel.contacts:SetShown(not panel.contacts:IsShown())end)
  h.label(content,"Sujet (optionnel)",0,-43,112)
  panel.subject=edit(content,"DeliriumBankMailSubject",124,-36,412)
  panel.subject:SetMaxLetters(64)
  h.label(content,"Message (optionnel)",0,-76,540)
  panel.bodyScroll=CreateFrame("ScrollFrame",nil,content,"UIPanelScrollFrameTemplate")
  panel.bodyScroll:SetPoint("TOPLEFT",0,-100);panel.bodyScroll:SetSize(510,96)
  local bodyBackground=panel.bodyScroll:CreateTexture(nil,"BACKGROUND");bodyBackground:SetAllPoints(panel.bodyScroll);bodyBackground:SetColorTexture(0.06,0.07,0.09,0.95)
  panel.body=edit(panel.bodyScroll,"DeliriumBankMailBody",6,0,500,true)
  panel.bodyScroll:SetScrollChild(panel.body)
  wheel(panel.bodyScroll,panel.body)
  panel.body:SetMaxLetters(500)
  h.label(content,"Pièces jointes",0,-212,260)
  panel.attachments={}
  for i=1,(ATTACHMENTS_MAX_SEND or 12)do local slot=i
    local b=CreateFrame("Button","DeliriumBankMailAttachment"..i,content,"BackdropTemplate")
    b:SetSize(38,38);b:SetPoint("TOPLEFT",((i-1)%6)*44,-236-math.floor((i-1)/6)*44)
    b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10});b:SetBackdropColor(0.06,0.08,0.11,1)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",3,-3);b.icon:SetSize(32,32)
    b.count=h.label(b,"",3,-22,32,"GameFontHighlightSmall")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnReceiveDrag",function()status(ns.MailAttach(slot,false))end)
    b:SetScript("OnClick",function(_,button)status(ns.MailAttach(slot,button=="RightButton"))end)
    b:SetScript("OnEnter",function(self)if self.link and GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink(self.link);GameTooltip:Show()end end)
    b:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
    panel.attachments[i]=b
  end
  panel.moneyInputs={}
  for i,entry in ipairs({{"Or","gold","goldAmount",80},{"Argent","silver","silverAmount",64},{"Cuivre","copper","copperAmount",64}})do
    local x=({280,374,452})[i]
    h.label(content,entry[1],x,-212,entry[4])
    local input=edit(content,"DeliriumBankMail"..entry[3],x+6,-236,entry[4])
    input:SetNumeric(true);input:SetMaxLetters(i==1 and 7 or 2)
    panel[entry[3]]=input;panel.moneyInputs[entry[2]]=input
    input:SetScript("OnTextChanged",function()
      if panel.loading then return end
      ns.SetMailMoneyFields(panel.goldAmount:GetText(),panel.silverAmount:GetText(),panel.copperAmount:GetText());panel.review=nil
    end)
  end
  panel.cod=h.button(content,"Argent joint",280,-272,242,function()local d=ns.MailDraft();d.cod=not d.cod;ns.RenderMail()end)
  panel.cost=h.label(content,"",0,-342,540)
  panel.clear=h.button(content,"Vider le brouillon",280,-304,242,function()
    local ok,err=ns.MailClearDraft();panel.review=nil
    if ok then
      for _,e in ipairs({panel.recipient,panel.subject,panel.body,panel.goldAmount,panel.silverAmount,panel.copperAmount})do e:ClearFocus()end
      ns.MailActionStatus="Brouillon vidé ; pièces jointes restituées aux sacs.";ns.RenderMail()
    else status(nil,err)end
  end)
  content:SetHeight(382)
  for field,e in pairs({recipient=panel.recipient,subject=panel.subject,body=panel.body})do local key=field
    e:SetScript("OnTextChanged",function(self)
      if key=="body"and self.GetStringHeight then self:SetHeight(math.max(96,self:GetStringHeight()+12))end
      if not panel.loading then ns.MailDraft()[key]=self:GetText();panel.review=nil end
    end)
  end
  panel.reviewButton=h.button(panel,"Vérifier l’envoi",0,0,180,function()
    local review,err=ns.MailReview();if not review then status(nil,err);return end
    panel.review=review;panel.detail=nil;mode="confirm";ns.RenderMail()
  end)
  panel.confirm=h.button(panel,"Confirmer l’envoi",0,0,180,function()
    local ok,err=ns.MailSend(panel.review);panel.review=nil;mode="send";status(ok,err)
  end)
  panel.back=h.button(panel,"Retour",0,0,110,function()setMode(mode=="confirm"and "send"or "inbox")end)
  panel.detailScroll=h.scroll(panel,"DeliriumBankMailDetailScroll",-120,330)
  panel.details=h.label(panel.detailScroll.content,"",4,-4,530)
  panel.take=h.button(panel,"Récupérer",0,0,180,function()local d=panel.detail;if d then status(ns.MailCollect(d.index,d.key))end end)
  panel.reply=h.button(panel,"Répondre",0,0,120,function()
    local detail=panel.detail;if not detail then return end
    local d=ns.MailDraft();d.recipient=detail.sender;d.subject=("Re: "..detail.subject):sub(1,64);setMode("send")
  end)
  panel.tools=h.scroll(panel,"DeliriumBankMailToolsScroll",-120,330);local tools=panel.tools.content
  panel.ruleConfirm=CreateFrame("Frame",nil,panel,"BackdropTemplate")
  panel.ruleConfirm:SetPoint("TOPLEFT",0,-120);panel.ruleConfirm:SetSize(550,120);panel.ruleConfirm:SetFrameLevel(100)
  panel.ruleConfirm:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});panel.ruleConfirm:SetBackdropColor(.04,.05,.08,1)
  h.label(panel.ruleConfirm,"Remplacer le brouillon actuel ? Les pièces jointes seront remises dans les sacs avant la préparation de la règle.",12,-12,520)
  local function prepareRule(rule,confirmed)
    local ok,err,replace=ns.PrepareMailRule(rule,confirmed)
    if replace then
      panel.pendingRule={};for k,v in pairs(rule)do panel.pendingRule[k]=v end
      panel.ruleConfirm:Show();return
    end
    if ok then setMode("send")end
    ns.MailActionStatus=err;ns.RenderMail()
  end
  h.button(panel.ruleConfirm,"Remplacer le brouillon",12,-78,260,function()
    local rule=panel.pendingRule;panel.pendingRule=nil;panel.ruleConfirm:Hide();if rule then prepareRule(rule,true)end
  end)
  h.button(panel.ruleConfirm,"Annuler",300,-78,180,function()panel.pendingRule=nil;panel.ruleConfirm:Hide()end)
  panel.ruleConfirm:Hide()
  ns.CreateMailRulesUI(panel.tools,h,edit,prepareRule,function()
    panel.ruleContact=true;panel.contacts:SetShown(not panel.contacts:IsShown())
  end)
  panel.contacts=CreateFrame("Frame","DeliriumBankMailContacts",panel,"BackdropTemplate")
  panel.contacts:SetSize(550,250);panel.contacts:SetPoint("TOPLEFT",0,-120);panel.contacts:SetFrameLevel(60)
  panel.contacts:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});panel.contacts:SetBackdropColor(0.04,0.05,0.08,1)
  panel.contacts.scroll=h.scroll(panel.contacts,"DeliriumBankMailContactsScroll",-40,194)
  panel.contacts.scroll:SetSize(520,194);panel.contacts.scroll.content:SetWidth(510)
  local function contacts(group)
    local names=ns.MailContacts(group);local s=panel.contacts.scroll
    for i,name in ipairs(names)do
      local row=s.rows[i];if not row then row=h.button(s.content,"",4,-(i-1)*28,490,function(self)
        if panel.ruleContact and ns.MailRulesUI and ns.MailRulesUI.editing then
          ns.MailRulesUI.recipient:SetText(self.contact);ns.MailRulesUI.recipient:ClearFocus()
        else ns.MailDraft().recipient=self.contact end
        panel.contacts:Hide();ns.RenderMail()
      end);s.rows[i]=row end
      row.contact=name;row:SetText(ns.Text(name));row:Show()
    end
    for i=#names+1,#s.rows do s.rows[i]:Hide()end
    s.content:SetHeight(math.max(40,#names*28))
  end
  for i,group in ipairs({"Récents","Rerolls","Amis","Guilde"})do local value=group;h.button(panel.contacts,group,8+(i-1)*133,-8,126,function()contacts(value)end)end
  panel.contacts:SetScript("OnShow",function()contacts("Récents")end);panel.contacts:Hide()
  for _,s in ipairs({panel.composer,panel.detailScroll,panel.tools,panel.contacts.scroll})do wheel(s,s.content)end
  local elapsed,tsm=0,ns.MailTSMActive()
  panel:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt;if elapsed<0.3 then return end;elapsed=0
    local active=ns.MailTSMActive()
    if active~=tsm then
      tsm=active
      if active then ns.RestoreMailFrame()elseif replace then replace()end
      ns.RenderMail()
    end
  end)
end
function ns.OpenMailDetail(message)
  if not message or not message.key then status(nil,"Ouvre la boîte aux lettres pour lire cette lettre.");return end
  local detail,err=ns.MailRead(message.index,message.key)
  if not detail then status(nil,err);return end
  panel.detail=detail;mode="read";ns.RenderMail()
end
function ns.RenderMailWorkspace()
  if not panel or panel==""then return false end
  if mode=="read"and panel.detail then
    local current=ns.MailLiveHeader(panel.detail.index)
    if not current or current.key~=panel.detail.key then panel.detail=nil;mode="inbox"end
  end
  local inbox=mode=="inbox";local send=mode=="send";local detail=mode=="read"or mode=="confirm"
  panel.composer:SetShown(send);panel.tools:SetShown(mode=="tools");panel.detailScroll:SetShown(detail)
  if ns.RenderMailRules then ns.RenderMailRules(mode=="tools")end
  panel.scroll:SetShown(inbox);panel.empty:SetShown(inbox);panel.search:SetShown(inbox);panel.filter:SetShown(inbox);panel.collect:SetShown(inbox)
  panel.reviewButton:SetShown(send);panel.confirm:SetShown(mode=="confirm");panel.take:SetShown(mode=="read");panel.back:SetShown(detail)
  panel.reply:SetShown(mode=="read")
  local active=ns.MailSessionReady()and not ns.MailBusy()and not ns.MailTSMActive()
  panel.native:SetEnabled(ns.MailSessionReady()and not ns.MailBusy()and not ns.MailTSMActive())
  panel.clear:SetEnabled(active)
  panel.collect:SetEnabled(active);panel.reviewButton:SetEnabled(active);panel.confirm:SetEnabled(active);panel.take:SetEnabled(active and panel.detail and panel.detail.cod==0)
  if inbox then return false end
  panel.heading:SetText("Courrier · "..(send and "Envoyer"or mode=="tools"and "Outils"or mode=="confirm"and "Vérifier l’envoi"or "Lire"))
  panel.count:SetText(ns.MailSessionReady()and "Boîte aux lettres ouverte"or "Brouillon privé · ouvre une boîte aux lettres pour agir")
  panel.date:SetText(ns.MailTSMActive()and "TSM utilise la boîte : clique sur WoW UI dans TSM pour agir ici."or ns.MailActionStatus or "")
  if send then
    local d=ns.MailDraft();panel.loading=true
    for _,e in ipairs({panel.recipient,panel.subject,panel.body,panel.goldAmount,panel.silverAmount,panel.copperAmount,panel.cod,panel.pick})do e:SetEnabled(not ns.MailBusy())end
    for key,e in pairs({recipient=panel.recipient,subject=panel.subject,body=panel.body})do if not e:HasFocus()then e:SetText(d[key]or "")end end
    local money=ns.MailMoneyFields()
    for key,e in pairs(panel.moneyInputs)do if not e:HasFocus()then e:SetText(money[key]or "0")end end
    panel.loading=false;panel.cod:SetText(d.cod and "Contre-remboursement"or "Argent joint")
    local slots={};for _,item in ipairs(ns.MailAttachments())do slots[item.slot]=item end
    for i,b in ipairs(panel.attachments)do local item=slots[i];b.icon:SetTexture(item and item.icon or "Interface\\Buttons\\UI-EmptySlot");b.count:SetText(item and item.count>1 and item.count or "");b.link=item and item.link;b:SetEnabled(active)end
    panel.cost:SetText("Frais d’envoi : "..ns.CoinText(GetSendMailPrice and GetSendMailPrice()or 30).." · Argent détenu : "..ns.CoinText(GetMoney and GetMoney()or 0))
  elseif mode=="confirm"and panel.review then
    local r=panel.review;local lines={"À : "..ns.Text(r.recipient),"Sujet : "..ns.Text(r.subject),"",r.cod and "Contre-remboursement demandé : "..ns.CoinText(r.amount)or "Argent envoyé : "..ns.CoinText(r.amount),"Frais : "..ns.CoinText(r.price),"","Pièces jointes :"}
    for _,item in ipairs(r.items)do lines[#lines+1]=item.count.." × "..ns.Text(item.name)end
    lines[#lines+1]="\n"..ns.Text(r.body);panel.details:SetText(table.concat(lines,"\n"))
  elseif mode=="read"and panel.detail then
    local d=panel.detail;local lines={"De : "..ns.Text(d.sender),"Sujet : "..ns.Text(d.subject),"Argent : "..ns.CoinText(d.money),"Contre-remboursement : "..ns.CoinText(d.cod),"",ns.Text(d.body),"","Pièces jointes :"}
    for _,item in ipairs(d.items)do lines[#lines+1]=item.count.." × "..ns.Text(item.name)end
    panel.details:SetText(table.concat(lines,"\n"))
  end
  panel.detailScroll.content:SetHeight(math.max(100,panel.details:GetStringHeight()+20))
  return true
end
function ns.ResizeMailWorkspace(width,height)
  if not panel or panel==""then return end
  panel.heading:SetWidth(width-272)
  panel.native:ClearAllPoints();panel.native:SetPoint("TOPRIGHT",-136,0)
  panel.count:ClearAllPoints();panel.count:SetPoint("TOPLEFT",0,-72)
  panel.date:ClearAllPoints();panel.date:SetPoint("TOPLEFT",0,-96)
  panel.search:SetWidth(width-40)
  panel.scroll:ClearAllPoints();panel.scroll:SetPoint("TOPLEFT",0,-156)
  for _,s in ipairs({panel.composer,panel.detailScroll,panel.tools})do s:SetSize(width-24,math.max(90,height-170));s.content:SetWidth(width-40)end
  panel.subject:SetWidth(math.max(120,width-174));panel.bodyScroll:SetWidth(width-56);panel.body:SetWidth(width-86);panel.cost:SetWidth(width-56)
  panel.details:SetWidth(width-50)
  if ns.ResizeMailRules then ns.ResizeMailRules(width,height)end
  for _,b in ipairs({panel.collect,panel.reviewButton,panel.confirm,panel.take})do b:ClearAllPoints();b:SetPoint("TOPRIGHT",0,-height+30)end
  panel.back:ClearAllPoints();panel.back:SetPoint("TOPLEFT",0,-height+30)
  panel.reply:ClearAllPoints();panel.reply:SetPoint("TOPLEFT",120,-height+30)
end
function ns.RestoreMailFrame()
  if not concealed or(InCombatLockdown and InCombatLockdown())then return end
  for frame,state in pairs(concealed)do if state.alpha then frame:SetAlpha(state.alpha)end;if state.mouse~=nil then frame:EnableMouse(state.mouse)end end
  concealed=nil
end
replace=function()
  if bypass or not(manualSession or ns.Preferences().replaceMail)or not ns.MailSessionReady()or ns.MailTSMActive()then return end
  if not claimed and ns.OpenMailWindow then claimed=ns.OpenMailWindow()end
  if MailFrame and not concealed then
    concealed={}
    local function mask(frame)
      concealed[frame]={mouse=frame.IsMouseEnabled and frame:IsMouseEnabled()}
      if frame.EnableMouse then frame:EnableMouse(false)end
      if frame.GetChildren then for _,child in ipairs({frame:GetChildren()})do mask(child)end end
    end
    mask(MailFrame);concealed[MailFrame].alpha=MailFrame:GetAlpha();MailFrame:SetAlpha(0)
  end
end
function ns.SetMailReplacement(value)
  if InCombatLockdown and InCombatLockdown()then return end
  local p=ns.Preferences();p.replaceMail=value==true;bypass=nil;manualSession=nil
  if value then replace()else ns.RestoreMailFrame()end
  if ns.RefreshUI then ns.RefreshUI()end
end
function ns.InstallNativeMailSwitch()
  if nativeSwitch or not MailFrame or(InCombatLockdown and InCombatLockdown())then return end
  nativeSwitch=CreateFrame("Button","DeliriumBankNativeMailSwitch",MailFrame,"UIPanelButtonTemplate")
  nativeSwitch:SetSize(112,22);nativeSwitch:SetPoint("TOPRIGHT",MailFrame,"TOPRIGHT",-24,-34);nativeSwitch:SetText("Délirium")
  nativeSwitch:SetScript("OnClick",function()
    if not ns.MailSessionReady()then ns.MailActionStatus="Attends le chargement de la boîte, hors combat.";return end
    bypass=nil;claimed=nil;manualSession=true;replace()
  end)
  nativeSwitch:SetScript("OnEnter",function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine("Courrier Délirium",1,0.82,0.35)
    GameTooltip:AddLine("Basculer pour cette session. Le remplacement automatique reste un choix distinct dans Configuration.",1,1,1,true);GameTooltip:Show()
  end)
  nativeSwitch:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"MAIL_SHOW","MAIL_CLOSED","MAIL_INBOX_UPDATE","MAIL_SEND_INFO_UPDATE","MAIL_SEND_SUCCESS","MAIL_FAILED","PLAYER_REGEN_ENABLED","ADDON_LOADED"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(_,event)
  ns.InstallNativeMailSwitch()
  if event=="PLAYER_REGEN_ENABLED"and not ns.MailSessionReady()then ns.RestoreMailFrame()end
  if event=="MAIL_SHOW"then bypass=nil;claimed=nil;manualSession=nil
  elseif event=="MAIL_CLOSED"then claimed=nil;manualSession=nil;ns.RestoreMailFrame();if ns.CloseMailWindow then ns.CloseMailWindow()end;if panel and panel~=""then panel.review=nil;panel.detail=nil;if mode=="read"or mode=="confirm"then mode="inbox"end end end
  C_Timer.After(0.2,function()if event~="MAIL_CLOSED"then replace()end;if ns.RenderMail then ns.RenderMail()end end)
end)
ns.InstallNativeMailSwitch()
