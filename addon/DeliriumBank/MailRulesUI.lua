local _,ns=...
ns=ns or DeliriumBankAPI
local ui,h,edit,prepare
local types={{"Or au-delà d’une réserve","gold"},{"Objets à désenchanter","disenchant"},{"Composants / recettes d’un métier","profession"}}
local qualities={{"Médiocre (gris)",0},{"Commun (blanc)",1},{"Inhabituel (vert)",2},{"Rare (bleu)",3},{"Épique (violet)",4}}
local function closeMenus()for _,b in ipairs(ui.dropdowns)do b.menu:Hide()end end
local function selectBox(parent,name,x,y,width,entries,choose)
  local b=h.button(parent,name.."  v",x,y,width,function(self)
    local shown=self.menu:IsShown();closeMenus();if shown then return end
    local values=type(entries)=="function"and entries()or entries
    self.menu:SetSize(width,#values*26+8)
    self.menu:ClearAllPoints()
    if self.GetBottom and (self:GetBottom()or 0)<#values*26+8 then
      self.menu:SetPoint("BOTTOMLEFT",self,"TOPLEFT",0,2)
    else self.menu:SetPoint("TOPLEFT",self,"BOTTOMLEFT",0,-2)end
    for i,entry in ipairs(values)do
      local row=self.menu.rows[i]
      if not row then row=h.button(self.menu,"",4,-4-(i-1)*26,width-8,function(button)self.value=button.value;self:SetText(button.title.."  v");self.menu:Hide();choose(button.value)end);self.menu.rows[i]=row end
      row.value=entry[2];row.title=entry[1];row:SetText(entry[1]);row:Show()
    end
    for i=#values+1,#self.menu.rows do self.menu.rows[i]:Hide()end
    self.menu:Show()
  end)
  b.menu=CreateFrame("Frame",nil,b,"BackdropTemplate");b.menu:SetPoint("TOPLEFT",b,"BOTTOMLEFT",0,-2);b.menu:SetFrameStrata("DIALOG");b.menu:SetFrameLevel(150)
  b.menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});b.menu:SetBackdropColor(.04,.05,.08,1);b.menu.rows={};b.menu:Hide()
  ui.dropdowns[#ui.dropdowns+1]=b;return b
end
local function selectValue(b,entries,value)
  b.value=value;for _,e in ipairs(entries)do if e[2]==value then b:SetText(e[1].."  v");return end end
end
local function professions()local entries={};for _,p in ipairs(ns.MailProfessions)do entries[#entries+1]={p[2],p[1]}end;return entries end
local function showEditor(rule)
  closeMenus();ui.editing={};for k,v in pairs(rule or {kind="gold",reserve="100",profession=165,materials=true,recipes=true,rankMode="any",rank=0,qualityMin=0,qualityMax=4})do ui.editing[k]=v end
  local r=ui.editing
  ui.recipient:SetText(r.recipient or "");ui.subject:SetText(r.subject or "");ui.body:SetText(r.body or "");ui.reserve:SetText(r.reserve or "100");ui.rank:SetText(tostring(r.rank or 0))
  selectValue(ui.kind,types,r.kind);selectValue(ui.profession,professions(),r.profession)
  selectValue(ui.rankMode,{{"Sans limite","any"},{"Au moins (>=)","min"},{"Au plus (<=)","max"}},r.rankMode)
  selectValue(ui.qualityMin,qualities,r.qualityMin or 0);selectValue(ui.qualityMax,{{"Épique (violet)",4},{"Rare (bleu)",3},{"Inhabituel (vert)",2},{"Commun (blanc)",1},{"Médiocre (gris)",0}},r.qualityMax or 4)
  ui.editor:SetVerticalScroll(0);ui.message:SetText("");ns.RenderMailRules()
end
function ns.CreateMailRulesUI(scroll,helpers,makeEdit,onPrepare,onContacts)
  ui={scroll=scroll,dropdowns={},rows={}};h,edit,prepare=helpers,makeEdit,onPrepare;ns.MailRulesUI=ui
  local content=scroll.content
  ui.heading=h.label(content,"Règles d’envoi",0,0,280,"GameFontNormalLarge")
  ui.add=h.button(content,"Ajouter une règle",330,0,210,function()showEditor()end)
  ui.help=h.label(content,"Chaque règle prépare un brouillon ; tu vérifies puis confirmes l’envoi à la boîte.",0,-36,540)
  ui.list=CreateFrame("Frame",nil,content);ui.list:SetPoint("TOPLEFT",0,-72);ui.list:SetSize(550,250)
  ui.empty=h.label(ui.list,"Aucune règle. Clique sur Ajouter une règle.",0,0,540)
  ui.editor=CreateFrame("ScrollFrame","DeliriumBankMailRuleEditorScroll",scroll:GetParent(),"UIPanelScrollFrameTemplate")
  ui.editor:SetPoint("TOPLEFT",0,-120);ui.editor:SetSize(550,330)
  local form=CreateFrame("Frame",nil,ui.editor);ui.form=form;form:SetSize(550,690);ui.editor:SetScrollChild(form)
  ui.editor:EnableMouseWheel(true);ui.editor:SetScript("OnMouseWheel",function(self,delta)self:SetVerticalScroll(math.max(0,math.min(math.max(0,form:GetHeight()-self:GetHeight()),self:GetVerticalScroll()-delta*40)))end)
  h.label(form,"Règle d’envoi",0,0,540,"GameFontNormalLarge")
  h.label(form,"Type",0,-40,110)
  ui.kind=selectBox(form,"Type",120,-34,416,types,function(v)ui.editing.kind=v;ns.RenderMailRules()end)
  h.label(form,"Destinataire",0,-78,110);ui.recipient=edit(form,"DeliriumBankRuleRecipient",126,-70,274)
  ui.contacts=h.button(form,"Contacts…",408,-70,130,onContacts)
  h.label(form,"Sujet",0,-114,110);ui.subject=edit(form,"DeliriumBankRuleSubject",126,-106,410);ui.subject:SetMaxLetters(64)
  h.label(form,"Message",0,-150,110)
  local bodyFrame=CreateFrame("ScrollFrame",nil,form,"UIPanelScrollFrameTemplate");bodyFrame:SetPoint("TOPLEFT",120,-146);bodyFrame:SetSize(394,74)
  local bg=bodyFrame:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(bodyFrame);bg:SetColorTexture(.06,.07,.09,1)
  ui.body=edit(bodyFrame,"DeliriumBankRuleBody",6,0,382,true);ui.body:SetHeight(74);ui.body:SetMaxLetters(500);bodyFrame:SetScrollChild(ui.body)
  ui.body:SetScript("OnTextChanged",function(self)if self.GetStringHeight then self:SetHeight(math.max(74,self:GetStringHeight()+12))end end)
  ui.moneyLabel=h.label(form,"Réserve d’or à garder",0,-242,230);ui.reserve=edit(form,"DeliriumBankRuleReserve",246,-234,110)
  ui.moneyHelp=h.label(form,"Le courrier contient seulement l’excédent, après les frais d’envoi.",0,-276,540)
  ui.profLabel=h.label(form,"Métier",0,-242,110);ui.profession=selectBox(form,"Métier",120,-234,416,professions,function(v)ui.editing.profession=v end)
  ui.materials=h.button(form,"",0,-274,260,function()ui.editing.materials=not ui.editing.materials;ns.RenderMailRules()end)
  ui.recipes=h.button(form,"",276,-274,260,function()ui.editing.recipes=not ui.editing.recipes;ns.RenderMailRules()end)
  ui.rankLabel=h.label(form,"Compétence requise",0,-318,170)
  ui.rankMode=selectBox(form,"Sans limite",180,-310,224,{{"Sans limite","any"},{"Au moins (>=)","min"},{"Au plus (<=)","max"}},function(v)ui.editing.rankMode=v;ns.RenderMailRules()end)
  ui.rank=edit(form,"DeliriumBankRuleRank",424,-310,110);ui.rank:SetNumeric(true);ui.rank:SetMaxLetters(4)
  ui.rankHelp=h.label(form,"Limites incluses. Niveau de récolte ou requis par une recette relevée ; niveau inconnu exclu si filtré. Un composant peut servir à plusieurs métiers.",0,-350,540)
  ui.qualityLabel=h.label(form,"Qualité : de / à",0,-412,170)
  ui.qualityMin=selectBox(form,"Toutes",180,-404,170,qualities,function(v)ui.editing.qualityMin=v end)
  ui.qualityMax=selectBox(form,"Épique",366,-404,170,{{"Épique (violet)",4},{"Rare (bleu)",3},{"Inhabituel (vert)",2},{"Commun (blanc)",1},{"Médiocre (gris)",0}},function(v)ui.editing.qualityMax=v end)
  ui.warning=h.label(form,"Désenchantement : armes et armures non liées de qualité verte à épique, à vérifier dans le brouillon. Objets réservés et de quête exclus.",0,-452,540)
  ui.message=h.label(form,"",0,-514,540)
  ui.save=h.button(form,"Enregistrer la règle",276,-584,260,function()
    local r=ui.editing;r.recipient=ui.recipient:GetText();r.subject=ui.subject:GetText();r.body=ui.body:GetText();r.reserve=ui.reserve:GetText();r.rank=ui.rank:GetText()
    local saved,err=ns.SaveMailRule(r)
    if saved then ui.editing=nil;closeMenus();ns.MailActionStatus="Règle enregistrée pour ce personnage.";ns.RenderMail()else ui.message:SetText(err)end
  end)
  ui.cancel=h.button(form,"Annuler",0,-584,130,function()ui.editing=nil;closeMenus();ns.RenderMail()end)
  ui.editor:Hide()
end
function ns.RenderMailRules(visible)
  if not ui then return end
  if visible~=nil then ui.visible=visible end
  if not ui.visible then
    ui.editor:Hide();closeMenus()
    for _,e in ipairs({ui.recipient,ui.subject,ui.body,ui.reserve,ui.rank})do e:ClearFocus()end
    return
  end
  local editing=ui.editing~=nil;ui.editor:SetShown(editing);ui.scroll:SetShown(not editing)
  if editing then
    local r=ui.editing;local gold=r.kind=="gold";local profession=r.kind=="profession"
    ui.moneyLabel:SetShown(gold);ui.reserve:SetShown(gold);ui.moneyHelp:SetShown(gold)
    for _,f in ipairs({ui.profLabel,ui.profession,ui.materials,ui.recipes,ui.rankLabel,ui.rankMode,ui.rank,ui.rankHelp})do f:SetShown(profession)end
    ui.materials:SetText((r.materials and "[x] "or "[ ] ").."Composants");ui.recipes:SetText((r.recipes and "[x] "or "[ ] ").."Recettes à apprendre")
    ui.rank:SetEnabled(r.rankMode~="any")
    ui.qualityLabel:SetShown(not gold);ui.qualityMin:SetShown(not gold);ui.qualityMax:SetShown(not gold);ui.warning:SetShown(r.kind=="disenchant")
    local function move(f,x,y)f:ClearAllPoints();f:SetPoint("TOPLEFT",x,-y)end
    local bottom=gold and 312 or profession and 514 or 382
    if not gold then
      local q=profession and 404 or 240
      move(ui.qualityLabel,0,q+8);move(ui.qualityMin,180,q);move(ui.qualityMax,366,q);move(ui.warning,0,q+48)
    end
    move(ui.message,0,bottom);move(ui.cancel,0,bottom+62);move(ui.save,276,bottom+62)
    ui.form:SetHeight(bottom+108)
    return
  end
  local rules=ns.MailRules();ui.empty:SetShown(#rules==0)
  for i,r in ipairs(rules)do
    local row=ui.rows[i]
    if not row then
      row=CreateFrame("Frame",nil,ui.list);row:SetSize(550,88);row:SetPoint("TOPLEFT",0,-(i-1)*92)
      row.title=h.label(row,"",0,0,540);row.description=h.label(row,"",0,-22,540,"GameFontHighlightSmall")
      row.prepare=h.button(row,"Préparer le courrier",0,-48,210,function(self)prepare(self.rule,self.replacing);self.replacing=nil end)
      row.modify=h.button(row,"Modifier",224,-48,140,function(self)showEditor(self.rule)end)
      row.remove=h.button(row,"Supprimer",378,-48,158,function(self)
        if self.confirmed==self.rule.id then ns.DeleteMailRule(self.rule.id);self.confirmed=nil;ns.RenderMail()else self.confirmed=self.rule.id;self:SetText("Confirmer suppression")end
      end)
      ui.rows[i]=row
    end
    row.title:SetText(ns.Text(ns.MailRuleTitle(r)).." vers "..ns.Text(r.recipient))
    local desc=r.kind=="profession"and ((r.materials and "Composants "or "")..(r.recipes and "+ recettes "or "")..(r.rankMode=="min"and " · >= "..r.rank or r.rankMode=="max"and " · <= "..r.rank or ""))or r.kind=="gold"and "Réserve conservée + frais déduits"or "Équipements verts à épiques non liés · à vérifier"
    row.description:SetText(desc..((r.subject or "")~=""and " · Sujet : "..ns.Text(r.subject)or ""))
    for _,b in ipairs({row.prepare,row.modify,row.remove})do b.rule=r end
    row.prepare:SetEnabled(ns.MailSessionReady()and not ns.MailBusy()and not ns.MailTSMActive())
    if row.remove.confirmed~=r.id then row.remove:SetText("Supprimer")end
    row:Show()
  end
  for i=#rules+1,#ui.rows do ui.rows[i]:Hide()end
  ui.scroll.content:SetHeight(math.max(140,72+#rules*92))
end
function ns.ResizeMailRules(width,height)
  if not ui then return end
  ui.editor:SetSize(width-24,math.max(90,height-170))
end
