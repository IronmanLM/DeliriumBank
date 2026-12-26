local _,ns=...
ns=ns or DeliriumBankAPI
local ISSUE_URL="https://github.com/IronmanLM/DeliriumBank/issues/new"
local window,pending,scheduled,offer
local seen,seenOrder={},{}
local function combat()return InCombatLockdown and InCombatLockdown()end
local function literal(value)return (value:gsub("(%W)","%%%1"))end
local function clean(value,limit)
  local text=tostring(value or "")
  local private=ns.Private()
  local names={ns.PlayerName,GetGuildInfo and GetGuildInfo("player"),GetRealmName and GetRealmName()}
  for _,character in pairs(private.characters or {})do names[#names+1]=character.name end
  for _,name in pairs(names)do if type(name)=="string" and #name>1 then text=text:gsub(literal(name),"[masqué]")end end
  text=text:gsub("|H.-|h(.-)|h","%1"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
  text=text:gsub("%a:[^\r\n]-[\\/]Interface","Interface"):gsub("Player%-[%w%-]+","[GUID masqué]")
  text=text:gsub("[\001-\008\011\012\014-\031]",""):gsub("`","'")
  if #text>(limit or 1200)then
    local last=limit or 1200
    while last>0 and text:byte(last+1) and text:byte(last+1)>=128 and text:byte(last+1)<192 do last=last-1 end
    text=text:sub(1,last).."…"
  end
  return text
end
local function encode(text)return (text:gsub("([^%w%-%._~])",function(c)return string.format("%%%02X",c:byte())end))end
function ns.BugReportText(report)
  if not report then return "Aucun problème enregistré."end
  local lines={"## Problème rencontré","Décrire ici l’action effectuée et le résultat attendu.","","## Diagnostic Délirium Bank",
    "Version : "..report.version,"Type : "..report.kind,"Action : "..report.action,
    "Combat : "..(report.combat and "oui"or "non"),"Panneaux : "..table.concat(report.panels,", ")}
  if report.message~=""then lines[#lines+1]="Message : "..report.message end
  if report.stack~=""then lines[#lines+1]="";lines[#lines+1]="Pile d’appels :";lines[#lines+1]="```";lines[#lines+1]=report.stack;lines[#lines+1]="```"end
  return table.concat(lines,"\n")
end
function ns.BugReportURL(report)
  local title="["..report.version.."] "..report.kind.." : "..report.action
  local body=ns.BugReportText(report)
  local url=ISSUE_URL.."?title="..encode(title).."&body="..encode(body)
  -- Keep the address copyable by browsers/proxies even for long Lua traces.
  if #url>6000 then
    local short=ns.Copy(report);short.stack=clean(report.stack,350);short.message=clean(report.message,350);short.panels={}
    for i=1,math.min(4,#report.panels)do short.panels[i]=clean(report.panels[i],40)end
    body=ns.BugReportText(short).."\n\nRapport abrégé : le rapport complet peut être copié depuis le jeu."
    url=ISSUE_URL.."?title="..encode(title).."&body="..encode(body)
  end
  return url
end
local function label(parent,text,x,y,width)
  local f=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  f:SetPoint("TOPLEFT",x,y);f:SetWidth(width);f:SetJustifyH("LEFT");f:SetText(text);return f
end
local function button(parent,name,text,x,y,width,click)
  local b=CreateFrame("Button",name,parent,"UIPanelButtonTemplate")
  b:SetSize(width,26);b:SetPoint("TOPLEFT",x,y);b:SetText(text);b:SetScript("OnClick",click);return b
end
local function selectText(edit,text)
  edit:SetText(text);edit:SetFocus();edit:HighlightText()
end
local function create()
  if window then return end
  window=CreateFrame("Frame","DeliriumBankBugReport",UIParent,"BackdropTemplate")
  window:SetSize(610,420);window:SetPoint("CENTER");window:SetFrameStrata("DIALOG");window:SetClampedToScreen(true)
  window:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16})
  window:SetBackdropColor(0.035,0.045,0.065,0.98);window:SetBackdropBorderColor(0.65,0.49,0.20,1)
  label(window,"Délirium Bank · Rapport de bug",20,-18,570)
  window.help=label(window,"Un problème a été détecté. Souhaites-tu préparer un rapport pour GitHub ?\nRien n’est envoyé automatiquement. Tu pourras vérifier le contenu avant de publier.",20,-48,570)
  window.preview=CreateFrame("ScrollFrame",nil,window,"UIPanelScrollFrameTemplate")
  window.preview:SetPoint("TOPLEFT",20,-106);window.preview:SetSize(548,210)
  window.text=CreateFrame("EditBox","DeliriumBankBugText",window.preview)
  window.text:SetSize(540,210);window.text:SetMultiLine(true);window.text:SetAutoFocus(false);window.text:SetFontObject("ChatFontNormal")
  window.preview:SetScrollChild(window.text)
  window.text:SetScript("OnTextChanged",function(self)
    if self.GetStringHeight then self:SetHeight(math.max(210,self:GetStringHeight()+20))end
    if window.preview.UpdateScrollChildRect then window.preview:UpdateScrollChildRect()end
  end)
  window.text:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
  window.address=CreateFrame("EditBox","DeliriumBankBugURL",window,"InputBoxTemplate")
  window.address:SetPoint("TOPLEFT",26,-335);window.address:SetSize(554,26);window.address:SetAutoFocus(false);window.address:SetMaxLetters(7000)
  window.address:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
  window:SetScript("OnHide",function()if pending then offer()end end)
  window.prepare=button(window,"DeliriumBankBugPrepare","Préparer le rapport",20,-376,178,function()
    window:SetHeight(420);window.later:ClearAllPoints();window.later:SetPoint("TOPLEFT",400,-376)
    window.prepared=true;window.preview:Show();window.address:Show();window.link:Show();window.copy:Show();window.prepare:Hide()
    window.help:SetText("GitHub : copie le lien, connecte-toi puis valide la création de l’issue.\nSans compte : clique sur Copier le rapport et transmets-le au responsable. Tu peux aussi lui transmettre le lien prérempli.")
    window.address:SetText(ns.BugReportURL(window.report));window.text:SetText(ns.BugReportText(window.report))
    selectText(window.address,window.address:GetText())
  end)
  window.link=button(window,"DeliriumBankBugLink","Sélectionner le lien",20,-376,178,function()selectText(window.address,ns.BugReportURL(window.report))end)
  window.copy=button(window,"DeliriumBankBugCopy","Copier le rapport",206,-376,174,function()selectText(window.text,ns.BugReportText(window.report));window.help:SetText("Rapport sélectionné : Ctrl+C pour le copier, puis transmets-le au responsable avec les étapes du problème. Aucun compte GitHub nécessaire pour cette méthode.\nSi tu le publies sur GitHub, le rapport sera public.")end)
  window.later=button(window,"DeliriumBankBugLater","Plus tard",400,-376,178,function()window.text:ClearFocus();window.address:ClearFocus();window:Hide()end)
  window:Hide()
end
function ns.ShowBugReport(report)
  report=report or ns.Private().lastBugReport
  if not report then print("Délirium : aucun problème enregistré.");return end
  if combat()then pending=report;return end
  create();window.report=report;window.prepared=false
  window:SetHeight(172)
  window.prepare:ClearAllPoints();window.prepare:SetPoint("TOPLEFT",20,-120)
  window.later:ClearAllPoints();window.later:SetPoint("TOPLEFT",400,-120)
  window.text:ClearFocus();window.address:ClearFocus();window.preview:Hide();window.address:Hide();window.link:Hide();window.copy:Hide();window.prepare:Show()
  window.help:SetText("Un problème a été détecté : "..report.action..".\nPréparer un rapport public sur GitHub ? Tu pourras le vérifier. Le rapport ne lit pas tes inventaires ou courriers et masque les noms connus. Rien n’est envoyé automatiquement.")
  window:Show();ns.Private().bugReportPending=nil
end
offer=function()
  if scheduled then return end
  scheduled=true
  C_Timer.After(1,function()
    scheduled=false
    if combat()or not pending or(window and window:IsShown())then return end
    local report=pending;pending=nil;ns.ShowBugReport(report)
  end)
end
function ns.RecordBug(error)
  local report={version=clean(error.version or ns.Version,40),kind=clean(error.event or "Erreur Lua",70),action=clean(error.action or "Erreur Lua",100),combat=error.combat==true,
    message=clean(error.message,1200),stack=clean(error.stack,1800),panels={}}
  local panels=error.panels
  if not panels then
    panels={}
    for _,name in ipairs({"BankFrame","GuildBankFrame","MerchantFrame","MailFrame","TradeFrame","AuctionHouseFrame","TradeSkillFrame","CraftFrame","ProfessionsFrame","DeliriumBankWindow"})do
      local frame=_G[name];if frame and frame.IsShown and frame:IsShown()then panels[#panels+1]=name end
    end
  end
  for _,name in ipairs(panels)do report.panels[#report.panels+1]=clean(name,80);if #report.panels==12 then break end end
  local private=ns.Private();private.lastBugReport=report
  local key=report.version..":"..report.kind..":"..report.action..":"..report.message
  if seen[key]then return end
  seen[key]=true;seenOrder[#seenOrder+1]=key
  if #seenOrder>64 then seen[table.remove(seenOrder,1)]=nil end
  pending=report;private.bugReportPending=report;offer()
end
SLASH_DELIRIUMBUG1="/deliriumbug"
SlashCmdList.DELIRIUMBUG=function(argument)
  if argument=="test"then
    ns.ShowBugReport({version=ns.Version,kind="Test manuel",action="Test du rapport (aucun bug réel)",combat=false,message="Exemple de rapport pour vérifier la fenêtre. Ne pas publier cette issue de test.",stack="",panels={}})
  else ns.ShowBugReport()end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED");events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent",function(_,event)
  if event=="PLAYER_ENTERING_WORLD"then pending=pending or ns.Private().bugReportPending end
  if pending then offer()end
end)
-- Preserve the installed error handler and its output. Only our own Lua paths
-- are reportable; never intercept errors belonging to another addon.
if geterrorhandler and seterrorhandler then
  local previous=geterrorhandler()
  local recording=false
  seterrorhandler(function(message,...)
    local value=tostring(message or ""):gsub("\\","/")
    if not recording and value:find("AddOns/DeliriumBank/",1,true)then
      recording=true
      pcall(ns.RecordBug,{event="Erreur Lua",action="Erreur Lua",message=value,combat=combat(),stack=debugstack and debugstack(2,15,15)or ""})
      recording=false
    end
    return previous(message,...)
  end)
end
