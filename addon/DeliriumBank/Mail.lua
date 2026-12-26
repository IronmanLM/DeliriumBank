local _, ns = ...
ns = ns or DeliriumBankAPI
local panel,helpers,opened,ready,mailKey,queued
local function cached()
  local character=ns.Private().characters[ns.PlayerKey] or {}
  return character.mail
end
function ns.ReadMailNotice(arrival)
  if not ns.PlayerKey then return end
  local pending,senders=false,{}
  if type(HasNewMail)=="function" then local ok,value=pcall(HasNewMail);if ok then pending=value==true or value==1 end end
  if pending and type(GetLatestThreeSenders)=="function" then
    local ok,a,b,c=pcall(GetLatestThreeSenders)
    if ok then local values={a,b,c};for index=1,3 do local name=values[index];if type(name)=="string" and name~="" then senders[#senders+1]=name end end end
  end
  local previous=cached()
  local oldNotice=(ns.Private().characters[ns.PlayerKey] or {}).mailNotice
  local changed=not oldNotice or not oldNotice.pending or table.concat(oldNotice.senders or {},"\n")~=table.concat(senders,"\n")
  if pending and not opened and previous and changed then previous.stale=true end
  local now=GetServerTime()
  local unseen=oldNotice and oldNotice.unseen==true or false
  if not pending then unseen=false
  elseif changed or (arrival and (not oldNotice or now-(oldNotice.arrivalAt or 0)>2)) then unseen=true end
  ns.StorePersonal(ns.PlayerKey,ns.PlayerName,"mailNotice",{pending=pending,senders=senders,observedAt=now,unseen=unseen,arrivalAt=arrival and now or oldNotice and oldNotice.arrivalAt})
  if ns.UpdateMailBadge then ns.UpdateMailBadge()end
end
function ns.AcknowledgeMailNotice()
  local character=ns.Private().characters[ns.PlayerKey]
  if character and character.mailNotice then character.mailNotice.unseen=false end
  if ns.UpdateMailBadge then ns.UpdateMailBadge()end
end
function ns.CaptureMail()
  if not ns.PlayerKey or (opened and (not ready or mailKey~=ns.PlayerKey)) then return end
  if type(GetInboxNumItems)~="function" or type(GetInboxHeaderInfo)~="function" then return end
  local ok,loaded,total=pcall(GetInboxNumItems)
  if not ok or type(loaded)~="number" or loaded<0 or loaded%1~=0 or loaded>1000 then return end
  total=type(total)=="number" and total or loaded
  if total<loaded or (loaded==0 and (total>0 or not opened)) then return end
  local data={observedAt=GetServerTime(),total=total,messages={},remote=not opened,stale=not opened and cached() and cached().stale or nil}
  for index=1,loaded do
    local success,_,_,sender,subject,money,cod,days,items,wasRead=pcall(GetInboxHeaderInfo,index)
    if not success or type(sender)~="string" or type(subject)~="string" or type(money)~="number" or type(cod)~="number" then
      ns.MailError="Relevé incomplet ; l’ancien relevé est conservé."
      return
    end
    local live=ns.MailLiveHeader and ns.MailLiveHeader(index)
    data.messages[#data.messages+1]={index=index,key=live and live.key,items=live and live.items,sender=sender,subject=subject,money=math.max(0,math.floor(money)),cod=math.max(0,math.floor(cod)),read=wasRead==true or wasRead==1,attachments=tonumber(items) or 0,expiresAt=type(days)=="number" and math.floor(GetServerTime()+days*86400) or nil}
  end
  local previous=cached()
  if not opened and previous and previous.total==data.total and #previous.messages==#data.messages then
    local same=true
    for index,message in ipairs(data.messages)do
      local old=previous.messages[index]
      for _,field in ipairs({"sender","subject","money","cod","read","attachments"})do if old[field]~=message[field] then same=false end end
    end
    if same then return end -- Le cache local inchangé ne constitue pas un nouveau relevé.
  end
  ns.StorePersonal(ns.PlayerKey,ns.PlayerName,"mail",data)
  ns.MailError=nil
  if ns.RefreshUI then ns.RefreshUI()end
end
local function schedule()
  if queued then return end
  queued=true
  C_Timer.After(0.15,function()queued=false;ns.ReadMailNotice();ns.CaptureMail();ns.RenderMail()end)
end
function ns.RefreshMailbox()
  ns.ReadMailNotice()
  if not opened then ns.CaptureMail();ns.RenderMail();return end
  if opened and type(CheckInbox)=="function" then
    local ok,err=pcall(CheckInbox)
    if not ok then ns.MailError="Actualisation indisponible : "..tostring(err)end
  end
end
function ns.CreateMailPanel(parent,h)
  panel,helpers=parent,h
  panel.heading=h.label(panel,"Courrier",0,0,500,"GameFontNormalLarge")
  panel.refresh=h.button(panel,"Actualiser",0,0,126,ns.RefreshMailbox)
  panel.filter=h.button(panel,"Tous",0,-34,126,function(self)panel.unreadOnly=not panel.unreadOnly;self:SetText(panel.unreadOnly and "Non lus" or "Tous");ns.RenderMail()end)
  panel.count=h.label(panel,"",0,-38,430)
  panel.date=h.label(panel,"",0,-68,580,"GameFontHighlightSmall")
  panel.scroll=h.scroll(panel,"DeliriumBankMailScroll",-96,300)
  panel.empty=h.label(panel.scroll.content,"",4,-5,550)
  panel.refresh:SetScript("OnEnter",function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine("Actualiser le courrier",1,0.82,0.35)
    GameTooltip:AddLine("Hors boîte : affiche les notifications et en-têtes déjà fournis par le jeu. À la boîte : interroge le serveur. Les lettres ne sont pas marquées lues, aucun argent n’est récupéré.",0.85,0.85,0.85,true);GameTooltip:Show()
  end)
  panel.refresh:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  if ns.CreateMailWorkspace then ns.CreateMailWorkspace(panel,h)end
end
function ns.RenderMail()
  if not panel or not panel:IsShown() then return end
  ns.AcknowledgeMailNotice()
  if ns.RenderMailWorkspace and ns.RenderMailWorkspace()then return end
  local data=cached();local notice=(ns.Private().characters[ns.PlayerKey] or {}).mailNotice or {};local unread,money=0,0
  for _,message in ipairs(data and data.messages or {})do
    if not message.read then unread=unread+1 end
    money=money+message.money
  end
  panel.heading:SetText("Courrier · "..ns.Text(ns.PlayerName or "Ce personnage"))
  panel.refresh:SetEnabled(true)
  local announced=notice.pending and (not data or data.stale)
  panel.count:SetText(data and (#data.messages.." lettre(s) relevée(s) · "..unread.." non lue(s) · "..ns.CoinText(money)..(announced and " · Courrier annoncé" or "")) or notice.pending and "Nouveau courrier signalé · montants indisponibles" or "Aucune nouvelle lettre signalée par le jeu")
  local note=data and ((data.remote and "En-têtes locaux du " or "Relevé de boîte du ")..date("%d/%m %H:%M",data.observedAt)) or "Les détails complets ne sont pas encore fournis par le jeu."
  if data and data.total>#data.messages then note=note.." · Partiel : "..#data.messages.." / "..data.total end
  if ns.MailTSMActive and ns.MailTSMActive()then note="TSM utilise la boîte : clique sur WoW UI dans TSM pour agir ici."
  elseif ns.MailActionStatus then note=ns.MailActionStatus elseif ns.MailError then note=ns.MailError elseif data and data.stale then note=note.." · À actualiser" elseif data and notice.pending then note=note.." · Courrier annoncé" end
  panel.date:SetText(note)
  local visible={}
  if announced then
    for _,sender in ipairs(notice.senders or {})do visible[#visible+1]={sender=sender,subject="Courrier signalé · sujet non transmis",pending=true,read=false,attachments=0,cod=0}end
    if #visible==0 then visible[1]={sender="Expéditeur non transmis",subject="Courrier signalé · détails non transmis",pending=true,read=false,attachments=0,cod=0}end
  end
  for _,message in ipairs(data and data.messages or {})do
    local query=panel.search and panel.search:GetText():lower()or ""
    if (not panel.unreadOnly or not message.read)and(query==""or (message.subject.." "..message.sender):lower():find(query,1,true))then visible[#visible+1]=message end
  end
  panel.visibleMessages=visible
  panel.empty:SetText(not data and "" or #visible==0 and (panel.unreadOnly and "Aucun courrier non lu dans le relevé." or "Boîte aux lettres vide.") or "")
  local width=panel.scroll.content:GetWidth()
  for index,message in ipairs(visible)do
    local row=panel.scroll.rows[index]
    if not row then
      row=CreateFrame("Button",nil,panel.scroll.content)
      row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
      row.subject=helpers.label(row,"",4,-4,350)
      row.sender=helpers.label(row,"",4,-24,350,"GameFontHighlightSmall")
      row.money=helpers.label(row,"",360,-4,200,"GameFontHighlightSmall");row.money:SetJustifyH("RIGHT")
      row.state=helpers.label(row,"",360,-25,200,"GameFontHighlightSmall");row.state:SetJustifyH("RIGHT")
      row:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        local m=self.message
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine(ns.Text(m.subject),1,0.82,0.35)
        GameTooltip:AddLine("De : "..ns.Text(m.sender),1,1,1)
        GameTooltip:AddLine(m.read and "Lu" or "Non lu",0.8,0.8,0.8)
        GameTooltip:AddLine("Argent joint : "..(m.pending and "non transmis par le jeu" or ns.CoinText(m.money)),1,1,1)
        if m.cod>0 then GameTooltip:AddLine("Contre-remboursement à payer : "..ns.CoinText(m.cod),1,0.55,0.2)end
        if m.attachments>0 then GameTooltip:AddLine(m.attachments.." pièce(s) jointe(s)",0.8,0.8,0.8)end
        if m.expiresAt then GameTooltip:AddLine("Expiration estimée : "..date("%d/%m %H:%M",m.expiresAt),0.8,0.8,0.8)end
        GameTooltip:Show()
      end)
      row:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
      row:SetScript("OnClick",function(self)if ns.OpenMailDetail then ns.OpenMailDetail(self.message)end end)
      panel.scroll.rows[index]=row
    end
    row.message=message;row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(index-1)*52);row:SetSize(width,50)
    row.subject:SetWidth(width-188);row.sender:SetWidth(width-188)
    for _,field in ipairs({row.money,row.state})do field:ClearAllPoints();field:SetPoint("TOPLEFT",width-180,field==row.money and -4 or -25);field:SetWidth(176)end
    row.subject:SetText((message.read and "" or "|cffffd36b● |r")..ns.Text(message.subject))
    row.sender:SetText(ns.Text(message.sender));row.money:SetText(message.pending and "Montant inconnu" or message.cod>0 and ("|cffff9955CR : |r"..ns.CoinText(message.cod)) or ns.CoinText(message.money))
    row.state:SetText(message.pending and "|cffffd36bNon lu · signalé|r" or message.read and "Lu" or "|cffffd36bNon lu|r");row:Show()
  end
  for index=#visible+1,#panel.scroll.rows do panel.scroll.rows[index]:Hide()end
  panel.scroll.content:SetHeight(math.max(40,#visible*52))
end
function ns.ResizeMail(width,height)
  panel.heading:SetWidth(width-140)
  panel.refresh:ClearAllPoints();panel.refresh:SetPoint("TOPRIGHT",0,0)
  panel.filter:ClearAllPoints();panel.filter:SetPoint("TOPRIGHT",0,-34)
  panel.count:SetWidth(width-140);panel.date:SetWidth(width)
  panel.scroll:SetSize(width-24,math.max(90,height-186));panel.scroll.content:SetWidth(width-30);panel.empty:SetWidth(width-42)
  if ns.ResizeMailWorkspace then ns.ResizeMailWorkspace(width,height)end
  ns.RenderMail()
end
local events=CreateFrame("Frame")
for _,event in ipairs({"MAIL_SHOW","MAIL_CLOSED","MAIL_INBOX_UPDATE","UPDATE_PENDING_MAIL","PLAYER_ENTERING_WORLD"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(_,event)
  if event=="MAIL_SHOW" or (event=="PLAYER_ENTERING_WORLD" and MailFrame and MailFrame:IsShown()) then
    opened=true;ready=false;mailKey=ns.PlayerKey;ns.RefreshMailbox()
  elseif event=="MAIL_INBOX_UPDATE" then if opened then ready=true end;ns.ReadMailNotice();schedule()
  elseif event=="MAIL_CLOSED" then ns.CaptureMail();opened=false;ready=false
  elseif event=="UPDATE_PENDING_MAIL" then
    local data=cached();if data then data.stale=true end;ns.ReadMailNotice(true);schedule()
    local key=ns.PlayerKey
    C_Timer.After(1,function()if ns.PlayerKey==key then ns.ReadMailNotice();ns.RenderMail()end end)
  elseif event=="PLAYER_ENTERING_WORLD" then ns.ReadMailNotice();schedule()end
  if ns.RenderMail then ns.RenderMail()end
end)
-- Observer la lecture par le joueur, sans appeler GetInboxText nous-mêmes.
if type(hooksecurefunc)=="function" and type(GetInboxText)=="function" then hooksecurefunc("GetInboxText",function()if opened and ready then schedule()end end)end
