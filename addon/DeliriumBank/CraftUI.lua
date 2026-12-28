local _,ns=...
ns=ns or DeliriumBankAPI
local panel,h
local view,profession,recursive="recipes",nil,true
local difficultyFilter
local difficultyLabels={optimal="+ Gain garanti",medium="! Gain possible",easy="~ Faible chance",trivial="- Aucun gain",unknown="? Non relevée"}
local arrow="|TInterface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up:12:12|t"
local function combat()return InCombatLockdown and InCombatLockdown()end
local function place(f,x,y,w,height)
  f:ClearAllPoints();f:SetPoint("TOPLEFT",x,-y);if w then f:SetWidth(w)end;if height then f:SetHeight(height)end
end
local function tip(f,title,body)
  f:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine(title,1,.82,.35);GameTooltip:AddLine(type(body)=="function" and body(self) or body,.85,.85,.85,true);GameTooltip:Show()end end)
  f:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
end
local function say(s)ns.CraftStatus=s;panel.message:SetText(s or "")end
local function icon(parent,x,y,id)
  local hit=CreateFrame("Frame",nil,parent);hit:SetPoint("TOPLEFT",x,-y);hit:SetSize(30,30);hit:EnableMouse(true);hit.itemID=id
  hit:SetScript("OnEnter",function(self)if self.itemID and GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..self.itemID);GameTooltip:Show()end end)
  hit:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  local t=hit:CreateTexture(nil,"ARTWORK");t:SetPoint("TOPLEFT",0,0);t:SetSize(30,30);t.hit=hit
  t:SetTexture((C_Item and C_Item.GetItemIconByID and id and C_Item.GetItemIconByID(id)) or 134400);return t
end
local function setIcon(t,id)t.hit.itemID=id;t.hit:SetShown(id~=nil);t:SetTexture((C_Item and C_Item.GetItemIconByID and id and C_Item.GetItemIconByID(id))or 134400)end
local function name(id)return ns.Text(ns.CraftItemName(id))end
local function recipeTooltip(self)
  local r=self.row.recipe
  if not r or not GameTooltip then return end
  GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
  GameTooltip:AddLine(ns.Text(r.name),1,.82,.35)
  GameTooltip:AddLine("Pour 1 lot : "..(r.outputMin or 1).." objet(s) produit(s)",.85,.85,.85)
  GameTooltip:AddLine(" ");GameTooltip:AddLine("Composants nécessaires",1,.82,.35)
  for _,mat in ipairs(r.reagents or {})do
    GameTooltip:AddLine((mat.count or 0).." × "..ns.Text(mat.name or ns.CraftItemName(mat.id)),1,1,1,true)
  end
  if #(r.reagents or {})==0 then GameTooltip:AddLine("Composants non relevés : actualise les recettes.",.85,.85,.85,true)end
  GameTooltip:AddLine(" ");GameTooltip:AddLine("Matériel et installations",1,.82,.35)
  if r.tools then
    if #r.tools==0 then GameTooltip:AddLine("Aucun matériel supplémentaire indiqué par le jeu.",.85,.85,.85,true)
    else for _,tool in ipairs(r.tools)do GameTooltip:AddLine(ns.Text(tool),1,1,1,true)end end
  else GameTooltip:AddLine("Matériel non relevé : actualise les recettes de ce métier.",.85,.85,.85,true)end
  if r.unsupported then GameTooltip:AddLine(r.unsupported,1,.55,.3,true)end
  GameTooltip:Show()
end
local difficulties={optimal={"|cffff8040","+ · Orange : gain de compétence garanti pour une fabrication réussie.","+"},medium={"|cffffff00","! · Jaune : gain de compétence possible.","!"},easy={"|cff40c040","~ · Vert : faible chance de gagner un point.","~"},trivial={"|cff909090","- · Gris : aucun gain de compétence.","-"}}
function ns.CraftDifficultyText(recipe)
  local d=difficulties[recipe.difficulty]
  return d and d[1]..d[3].."|r" or "|cffb0b0b0?|r",d and d[2]or "Difficulté non relevée : actualise les recettes de ce métier."
end
local function professionLevels()
  local slots={}
  if type(GetProfessions)=="function" and type(GetProfessionInfo)=="function"then
    local ok,a,b,_,fish,cook,aid=pcall(GetProfessions)
    if ok then
      for position,index in pairs({[1]=a,[2]=b,[3]=cook,[4]=fish,[5]=aid})do
        if index then local success,title,_,rank,maximum=pcall(GetProfessionInfo,index)
          if success and title then slots[position]=ns.Text(title).." ("..tostring(rank or 0).."/"..tostring(maximum or 0)..")"end
        end
      end
    end
  end
  -- Forever keeps First Aid as skill 129, but omits it from GetProfessions.
  if not slots[5] and C_SkillInfo and type(C_SkillInfo.GetSkillLineInfoByID)=="function"then
    local ok,info=pcall(C_SkillInfo.GetSkillLineInfoByID,129)
    if ok and type(info)=="table" and (tonumber(info.maxRank)or 0)>0 then
      slots[5]="Secourisme ("..tostring(info.rank or 0).."/"..tostring(info.maxRank)..")"
    end
  end
  return slots
end
local function dropdown(label,options,choose)
  local b=h.button(panel,label.."  "..arrow,0,0,180,function(self)
    local menu=self.menu
    if menu:IsShown()then menu:Hide();return end
    for _,other in ipairs({panel.profession,panel.recursive,panel.difficultyFilter})do if other and other.menu then other.menu:Hide()end end
    local entries=options();menu:SetSize(self:GetWidth(),#entries*28+8)
    for i,entry in ipairs(entries)do
      local row=menu.rows[i]
      if not row then
        row=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate,SecureActionButtonTemplate");row:RegisterForClicks("AnyUp","AnyDown")
        row:SetScript("PreClick",function(button)
          if combat()then return end
          local selected=self==panel.profession and type(button.value)=="string" and button.value
          button:SetAttribute("type",selected and "spell" or nil);button:SetAttribute("spell",selected and ns.CraftProfessionSpell({profession=selected}) or nil)
          if selected then ns.CraftConcealProfession(true)end
        end)
        row:HookScript("OnClick",function(button,_,down)if down or combat()then return end;choose(button.value);menu:Hide();ns.RenderCrafts()end);menu.rows[i]=row
      end
      row.value=entry.value;row:SetText(entry.label);place(row,4,4+(i-1)*28,self:GetWidth()-8,26);row:Show()
    end
    for i=#entries+1,#menu.rows do menu.rows[i]:Hide()end;menu:Show()
  end)
  b.menu=CreateFrame("Frame",nil,b,"BackdropTemplate");b.menu:SetPoint("TOPLEFT",b,"BOTTOMLEFT",0,-2);b.menu:SetFrameStrata("DIALOG")
  b.menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});b.menu:SetBackdropColor(.06,.07,.10,1);b.menu.rows={};b.menu:Hide()
  return b
end
local function commit(row)
  if row.automatic or not row.recipe then return end
  local n=tonumber(row.quantity:GetText()) or 0;n=math.floor(math.max(0,math.min(1000000000,n)))
  if n>0 then ns.CraftDraft()[row.recipe.key]=n*(row.recipe.outputMin or 1) else ns.CraftDraft()[row.recipe.key]=nil end
end
local function switch(nextView)
  if nextView=="recipes"then ns.CraftCleanupFinished()end
  panel.profession.menu:Hide();panel.recursive.menu:Hide();panel.difficultyFilter.menu:Hide();view=nextView;ns.RenderCrafts()
end
local function commitFocused()
  for _,row in ipairs(panel.list.rows)do if row:IsShown()and row.quantity:HasFocus()then commit(row);row.quantity:ClearFocus()end end
end
local function confirmAction(text,action)
  panel.confirm.text:SetText(text);panel.confirm.acceptAction=action;panel.confirm:Show()
end
local function openMaterials(confirmed)
  if view~="recipes"then switch("materials");return end
  commitFocused()
  local job=ns.CraftStore().job
  if ns.CraftSelectionMatches(job,recursive)and not ns.CraftJobFinished(job)then switch("materials");return end
  if #ns.CraftSelections()==0 then if job and not ns.CraftJobFinished(job)then switch("materials")else say("Coche au moins une recette.")end;return end
  if job and not ns.CraftJobFinished(job)and not confirmed then
    confirmAction("Le plan actuel n’est pas terminé. Remplacer ses étapes par la nouvelle sélection ?",function()openMaterials(true)end);return
  end
  local ok,err=ns.NewCraftSelection(recursive);if ok then switch("materials")else say(err)end
end
local function reset()
  commitFocused()
  local ok,err=ns.ResetCraftSelection();if ok then switch("recipes")else say(err)end
end
function ns.OpenOrderCraft(orderId,confirmed)
  local ok,err,reason=ns.NewOrderCraftJob(orderId,confirmed)
  if not ok and reason~="confirm"then return nil,err end
  ns.OpenCraftWindow()
  if reason=="confirm"then
    confirmAction(err,function()local done,message=ns.OpenOrderCraft(orderId,true);if not done then say(message)end end)
  else recursive=true;switch("materials");say("Commande de "..ns.Text(ns.CraftStore().job.orderCreator).." · Quantités en objets ; lots arrondis au supérieur.")end
  return true
end
function ns.CreateCraftPanel(parent,helpers)
  panel,h=parent,helpers
  panel.title=h.label(panel,"Mes crafts",0,0,350,"GameFontNormalLarge")
  panel.scan=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate,SecureActionButtonTemplate");panel.scan:SetSize(160,26);panel.scan:SetText("Actualiser les recettes");panel.scan:RegisterForClicks("AnyUp","AnyDown")
  panel.scan:SetScript("PreClick",function(self)
    if combat()then return end
    local C=C_TradeSkillUI or {};local info=C.GetBaseProfessionInfo and C.GetBaseProfessionInfo()
    local selected=profession or (info and (info.parentProfessionName or info.professionName))
    if not selected then
      local latest=0;for name,scan in pairs(ns.CraftStore().scans)do if (scan.observedAt or 0)>=latest then selected=name;latest=scan.observedAt or 0 end end
    end
    self:SetAttribute("type",selected and "spell" or nil);self:SetAttribute("spell",selected and ns.CraftProfessionSpell({profession=selected}) or nil)
    ns.CraftConcealProfession(true)
  end)
  panel.scan:HookScript("OnClick",function(_,_,down)
    if down or combat()then return end
    C_Timer.After(.4,function()if not ns.CaptureCrafts()then say("Choisis un métier puis clique sur Actualiser les recettes pour relever ses recettes.")end;ns.CraftConcealProfession(true)end)
  end)
  tip(panel.scan,"Actualiser les recettes","Initialise le métier sélectionné et relit ses recettes, sans désactiver le remplacement Blizzard. Sur Tous les métiers, utilise le métier courant ou le dernier relevé.")
  panel.search=h.edit(panel,0,0,200,100);panel.search:SetScript("OnTextChanged",function()if panel.list then panel.list:SetVerticalScroll(0);ns.RenderCrafts()end end)
  ns.SearchClear(panel.search)
  panel.profession=dropdown("Tous les métiers",function()
    local entries={{label="Tous les métiers",value=false}};local seen={};local names={}
    for _,r in pairs(ns.CraftStore().recipes)do if not seen[r.profession]then seen[r.profession]=true;names[#names+1]=r.profession end end
    table.sort(names);for _,n in ipairs(names)do entries[#entries+1]={label=n,value=n}end;return entries
  end,function(value)profession=value or nil;panel.list:SetVerticalScroll(0)end)
  panel.recursive=dropdown("Composants inclus",function()return{{label="Composants inclus",value=true},{label="Composants en stock",value=false}}end,function(value)recursive=value end)
  tip(panel.recursive,"Composants intermédiaires","Inclus : ajoute les sous-recettes connues et réserve leurs matières premières. En stock : utilise uniquement les composants existants.")
  panel.difficultyFilter=dropdown("Toutes les difficultés",function()
    local entries={{label="Toutes les difficultés",value=false}}
    for _,kind in ipairs({"optimal","medium","easy","trivial","unknown"})do entries[#entries+1]={label=difficultyLabels[kind],value=kind}end
    return entries
  end,function(value)difficultyFilter=value or nil;panel.list:SetVerticalScroll(0)end)
  tip(panel.difficultyFilter,"Difficulté des recettes","Filtre par symbole de progression. Les sélections déjà cochées restent conservées, même lorsqu’elles sont masquées.")
  panel.recipesButton=h.button(panel,"Recettes",0,0,100,function()switch("recipes")end)
  panel.plan=h.button(panel,"Liste des composants",0,0,200,function()openMaterials(false)end)
  panel.reset=h.button(panel,"Reset",0,0,90,function()
    local job=ns.CraftStore().job
    if job and not ns.CraftJobFinished(job)then confirmAction("Abandonner le plan inachevé et vider toutes les sélections ?",reset)else reset()end
  end)
  panel.stepsButton=h.button(panel,"Fabriquer",0,0,190,function()local p=ns.CurrentCraftPlan();if p and p.ready then switch("steps")end end)
  panel.source=h.label(panel,"Sacs + banque personnelle + guilde",0,0,400,"GameFontNormal")
  panel.heading=h.label(panel,"Recette",0,0,180,"GameFontNormal")
  panel.headers={};for _,text in ipairs({"Sacs","+ Banques","+ Membres","Lots"})do panel.headers[#panel.headers+1]=h.label(panel,text,0,0,65,"GameFontNormalSmall")end
  panel.list=h.scroll(panel,"DeliriumBankCraftRecipes",-132,210)
  panel.list:EnableMouseWheel(true)
  panel.list:SetScript("OnMouseWheel",function(self,delta)
    local limit=math.max(0,self.content:GetHeight()-self:GetHeight())
    self:SetVerticalScroll(math.max(0,math.min(limit,self:GetVerticalScroll()-delta*48)))
  end)
  panel.list:HookScript("OnVerticalScroll",function()if not panel.list.rendering then ns.RenderCrafts()end end)
  panel.detailScroll=h.scroll(panel,"DeliriumBankCraftPlan",-108,250)
  panel.professionLevels={};for i=1,5 do panel.professionLevels[i]=h.label(panel,"",0,0,200,"GameFontHighlightSmall")end
  panel.withdraw=h.button(panel,"Ouvrir la banque",0,0,210,function()local _,message=ns.WithdrawCraftComponents();say(message);ns.RenderCrafts()end)
  tip(panel.withdraw,"Récupérer les composants","Ouvre la banque personnelle ou un onglet de guilde. Le bouton récupère les quantités du plan affectées à cette source, sans prendre les autres objets. En guilde, ouvre successivement les onglets nécessaires.")
  panel.message=h.label(panel,"",0,0,580,"GameFontHighlightSmall")
  panel.empty=h.label(panel.list.content,"",4,-6,550)
  panel.SetView=switch
  panel.confirm=CreateFrame("Frame",nil,panel,"BackdropTemplate");panel.confirm:SetAllPoints(panel);panel.confirm:SetFrameStrata("FULLSCREEN_DIALOG");panel.confirm:SetFrameLevel(500);panel.confirm:EnableMouse(true)
  panel.confirm:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"});panel.confirm:SetBackdropColor(.04,.05,.07,.98)
  panel.confirm.title=h.label(panel.confirm,"Confirmer la modification",24,-28,500,"GameFontNormalLarge")
  panel.confirm.text=h.label(panel.confirm,"",24,-70,500)
  panel.confirm.accept=h.button(panel.confirm,"Confirmer",24,-140,140,function()local action=panel.confirm.acceptAction;panel.confirm:Hide();panel.confirm.acceptAction=nil;if action then action()end end)
  panel.confirm.cancel=h.button(panel.confirm,"Annuler",180,-140,140,function()panel.confirm:Hide();panel.confirm.acceptAction=nil end);panel.confirm:Hide()
  panel:SetScript("OnShow",function()if ns.CraftCleanupFinished()then view="recipes"end;ns.CraftPanelVisible=true;ns.CraftConcealProfession(true)end)
  panel:SetScript("OnHide",function()commitFocused();if ns.CraftCleanupFinished()then view="recipes"end;ns.CraftPanelVisible=false;ns.CraftConcealProfession(false);panel.profession.menu:Hide();panel.recursive.menu:Hide();panel.difficultyFilter.menu:Hide();panel.confirm:Hide();panel.confirm.acceptAction=nil end)
end
local function recipeRow(index)
  local row=panel.list.rows[index];if row then return row end
  row=CreateFrame("Frame",nil,panel.list.content)
  row.check=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate");place(row.check,0,8,26,26)
  row.icon=icon(row,30,7);row.name=h.label(row,"",88,-4,208);row.yield=h.label(row,"",66,-25,230,"GameFontHighlightSmall")
  row.nameHit=CreateFrame("Frame",nil,row);row.nameHit.row=row;row.nameHit:SetPoint("TOPLEFT",row,"TOPLEFT",88,-4);row.nameHit:SetSize(208,20);row.nameHit:EnableMouse(true)
  row.nameHit:SetScript("OnEnter",recipeTooltip)
  row.nameHit:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  row.difficulty=CreateFrame("Frame",nil,row);row.difficulty:SetPoint("TOPLEFT",row, "TOPLEFT",66,-4);row.difficulty:SetSize(14,18);row.difficulty:EnableMouse(true)
  row.difficulty.symbol=h.label(row.difficulty,"",0,0,14,"GameFontNormalLarge");row.difficulty.symbol:SetJustifyH("CENTER")
  tip(row.difficulty,"Progression du métier",function()local _,text=ns.CraftDifficultyText(row.recipe);return text end)
  row.counts={};for i=1,3 do row.counts[i]=h.label(row,"",0,-14,55,"GameFontHighlightSmall");row.counts[i]:SetJustifyH("CENTER")end
  row.quantity=h.edit(row,0,0,52,9);row.quantity:SetNumeric(true)
  row.maximum=h.button(row,arrow,0,0,24,function()
    if row.automatic then return end
    local r=row.recipe;local sources=ns.CraftUnreservedSources(ns.CraftSelections(),r.key,ns.CraftStore().recipes,ns.CraftSources(2),recursive)
    local lots=ns.CraftCapacity(r,ns.CraftStore().recipes,sources,recursive)
    if lots==nil then say("Maximum indisponible pour cette recette.");return end
    row.quantity:SetText(tostring(lots));commit(row);ns.RenderCrafts()
  end)
  tip(row.maximum,"Maximum sacs + banques","Nombre maximal de lots avec tes sacs, ta banque personnelle et le coffre de guilde, après réservation des autres recettes cochées. Les sacs des membres sont exclus de ce maximum.")
  row.check:SetScript("OnClick",function()
    if row.automatic then return end
    local draft=ns.CraftDraft();if draft[row.recipe.key]then draft[row.recipe.key]=nil else draft[row.recipe.key]=math.max(1,math.floor(tonumber(row.quantity:GetText())or 1))*(row.recipe.outputMin or 1)end;ns.RenderCrafts()
  end)
  row.quantity:SetScript("OnEnterPressed",function(self)commit(row);self:ClearFocus();ns.RenderCrafts()end)
  row.quantity:SetScript("OnEditFocusLost",function()commit(row);ns.RenderCrafts()end)
  tip(row.check,"Sélectionner la recette",function()return row.automatic and "Sous-recette ajoutée automatiquement. Son nombre de lots dépend des produits sélectionnés." or "Coche plusieurs produits. La quantité et les disponibilités sont exprimées en lots ; le rendement par lot est indiqué sous la recette." end)
  panel.list.rows[index]=row;return row
end
local function detailRow(index)
  local row=panel.detailScroll.rows[index];if row then return row end
  row=CreateFrame("Frame",nil,panel.detailScroll.content);row.icon=icon(row,4,6)
  row.text=h.label(row,"",44,-5,450);row.sub=h.label(row,"",44,-26,450,"GameFontHighlightSmall")
  row.action=CreateFrame("Button",nil,row,"UIPanelButtonTemplate,SecureActionButtonTemplate");row.action:SetSize(90,26);row.action:SetText("Créer");row.action:RegisterForClicks("AnyUp","AnyDown")
  row.action:SetScript("PreClick",function(self)
    if combat()then return end
    local plan=ns.CurrentCraftPlan();local step=plan and plan.steps[1]
    if not step or step.index~=row.stepIndex then return end
    ns.CraftConcealProfession(true)
    self:SetAttribute("type",not ns.CraftProfessionReady(step.recipe) and "spell" or nil)
    self:SetAttribute("spell",ns.CraftProfessionSpell(step.recipe))
  end)
  row.action:HookScript("OnClick",function(_,_,down)
    if down then return end
    local plan=ns.CurrentCraftPlan();local step=plan and plan.steps[1]
    if not step or step.index~=row.stepIndex then return end
    local ready,why=ns.CraftStepReadiness(row.stepIndex);if not ready then say(why);return end
    local _,message=ns.CraftNextBatch(step.batches);say(message);ns.CraftConcealProfession(true);ns.RenderCrafts()
  end)
  tip(row.action,"Créer cette étape",function()return row.reason or "" end)
  panel.detailScroll.rows[index]=row;return row
end
local function details(plan)
  local job=ns.CraftStore().job;local width=panel.detailScroll.content:GetWidth();local used,y=0,0
  local function line(id,text,sub,step)
    used=used+1;local row=detailRow(used);place(row,0,y,width,54);y=y+56
    setIcon(row.icon,id);row.icon:SetShown(id~=nil);row.text:SetText(text);row.sub:SetText(sub or "");row.stepIndex=step
    row.text:SetTextColor(1,.82,.35);row.text:SetWidth(width-(step and 160 or 55));row.sub:SetWidth(width-(step and 160 or 55));place(row.action,width-100,10,94,26)
    row.action:SetShown(step~=nil);row:Show();return row
  end
  if not job or not plan then line(nil,"Aucun plan préparé.","Coche les recettes souhaitées puis clique sur Liste des composants.")
  elseif not job.batch then line(nil,"Plan de l’ancienne présentation.","Retourne aux recettes et prépare ta sélection pour utiliser les nouvelles étapes.")
  elseif view=="materials"then
    if job.orderId then line(nil,"Bordereau de "..ns.Text(job.orderCreator),"Quantités demandées en objets · dépôt et réception à déclarer dans Bordereaux")end
    for _,selection in ipairs(job.selections)do local r=ns.CraftStore().recipes[selection.key];line(r.itemID,ns.Text(r.name),selection.batches.." lot(s), soit "..selection.batches*(r.outputMin or 1).." objet(s)")end
    line(nil,"Composants à réunir","Dans mes sacs / quantité nécessaire")
    for _,m in ipairs(plan.requirements)do
      local color=m.have>=m.needed and "|cff77dd77" or "|cffffbb66"
      line(m.id,name(m.id),color..m.have.." / "..m.needed.."|r")
    end
    if #plan.requirements==0 then line(nil,"Composants réunis ou déjà consommés.","Consulte les étapes pour poursuivre.")end
    for id,n in pairs(plan.missing)do line(id,"À acquérir : "..name(id),"Manquant dans les sources : "..n)end
  else
    local total=#job.steps
    for _,step in ipairs(plan.steps)do
      local r=step.recipe;local ready,why=ns.CraftStepReadiness(step.index)
      local row=line(r.itemID,"Étape de création "..step.index.." / "..total.." : "..ns.Text(r.name),step.completed*(r.outputMin or 1).." / "..step.total*(r.outputMin or 1).." objet(s) · "..(ready and "Prêt" or why),step.index)
      row.reason=why;row.action:SetEnabled(ready)
      row.text:SetTextColor(ready and 1 or .6,ready and .82 or .6,ready and .35 or .6)
    end
    for _,step in ipairs(plan.completedSteps)do
      local r=step.recipe;local row=line(r.itemID,"Étape "..step.index.." / "..total.." terminée : "..ns.Text(r.name),step.completed*(r.outputMin or 1).." / "..step.batches*(r.outputMin or 1).." objet(s)")
      row.text:SetTextColor(.5,.5,.5)
    end
    if plan.done then line(nil,"Toutes les étapes sont terminées.","La progression est enregistrée pour ce personnage.")end
  end
  for i=used+1,#panel.detailScroll.rows do panel.detailScroll.rows[i]:Hide()end
  panel.detailScroll.content:SetHeight(math.max(40,y))
end
function ns.RenderCrafts()
  if not panel or not panel:IsShown() or panel.list.rendering then return end
  if combat()then panel.message:SetText("Fabrication indisponible en combat.");return end
  ns.CraftPanelVisible=true;ns.CraftConcealProfession(true)
  local recipes=ns.CraftStore().recipes;local job=ns.CraftStore().job;local catalog=view=="recipes"
  panel.list:SetShown(catalog);panel.detailScroll:SetShown(not catalog)
  for _,f in ipairs({panel.search,panel.profession,panel.recursive,panel.difficultyFilter,panel.heading})do f:SetShown(catalog)end
  local levels=professionLevels()
  for i,label in ipairs(panel.professionLevels)do label:SetText(levels[i]or ({"Métier principal : —","Récolte : —","Cuisine : —","Pêche : —","Secourisme : —"})[i])end
  for _,f in ipairs(panel.headers)do f:SetShown(catalog)end
  panel.source:SetShown(not catalog);panel.withdraw:SetShown(view=="materials")
  panel.recipesButton:SetShown(not catalog);panel.plan:SetShown(catalog);panel.plan:SetEnabled(not ns.CraftIsPending()and not ns.CraftWithdrawalPending())
  panel.reset:SetEnabled(not ns.CraftIsPending()and not ns.CraftWithdrawalPending())
  local plan=ns.CurrentCraftPlan()
  panel.stepsButton:SetShown(view=="materials");panel.stepsButton:SetEnabled(plan and job and job.batch and plan.ready and not ns.CraftWithdrawalPending())
  local withdraw=ns.CraftCanWithdraw();panel.withdraw:SetEnabled(withdraw)
  panel.withdraw:SetText(withdraw and "Récupérer les composants" or ns.CraftWithdrawalPending() and "Retrait en cours…" or "Ouvrir la banque")
  local status=ns.CraftStatus or "";panel.message:SetText(catalog and status:find("recette(s) relevée(s)",1,true)and "" or status)
  panel.profession:SetText((profession or "Tous les métiers").."  "..arrow);panel.recursive:SetText((recursive and "Composants inclus" or "Composants en stock").."  "..arrow)
  panel.difficultyFilter:SetText((difficultyLabels[difficultyFilter]or "Toutes les difficultés").."  "..arrow)
  if not catalog then details(plan);return end
  local draftPlan=ns.CraftDraftPlan(recursive,2);local automatic={}
  for _,step in ipairs(draftPlan and draftPlan.steps or {})do if not step.root and not ns.CraftDraft()[step.recipe.key]then automatic[step.recipe.key]=(automatic[step.recipe.key]or 0)+step.output end end
  local rows={};local query=panel.search:GetText():lower()
  for _,r in pairs(recipes)do if (not profession or r.profession==profession)and(not difficultyFilter or r.difficulty==difficultyFilter or (difficultyFilter=="unknown" and not difficulties[r.difficulty]))and(query=="" or r.name:lower():find(query,1,true)or tostring(r.itemID)==query)then rows[#rows+1]=r end end
  table.sort(rows,function(a,b)local aAuto,bAuto=automatic[a.key]~=nil,automatic[b.key]~=nil;if aAuto~=bAuto then return aAuto end;if a.name==b.name then return a.key<b.key end;return a.name<b.name end)
  panel.list.rendering=true
  panel.list.content:SetHeight(math.max(40,#rows*48))
  local limit=math.max(0,panel.list.content:GetHeight()-panel.list:GetHeight())
  local offset=math.min(panel.list:GetVerticalScroll(),limit);panel.list:SetVerticalScroll(offset)
  local first=math.floor(offset/48)+1
  local last=math.min(#rows,math.ceil((offset+panel.list:GetHeight())/48))
  panel.empty:SetText(#rows==0 and "Aucune recette dans ce filtre. Les métiers déjà relevés restent disponibles ici." or "")
  local width=panel.list.content:GetWidth();local used=0;local selections=ns.CraftSelections();local stocks={ns.CraftSources(1)};stocks[2]=ns.CraftSources(2);stocks[3]=ns.CraftSources(3)
  for index=first,last do
    used=used+1;local r=rows[index];local row=recipeRow(used)
    if row.recipe and row.recipe.key~=r.key and row.quantity:HasFocus()then commit(row);row.quantity:ClearFocus()end
    row.recipe=r;row.automatic=automatic[r.key]~=nil;place(row,0,(index-1)*48,width,46)
    row.nameHit:SetWidth(math.max(68,width-352))
    row.difficulty.symbol:SetText(ns.CraftDifficultyText(r))
    setIcon(row.icon,r.itemID);row.name:SetText(ns.Text(r.name));row.name:SetWidth(math.max(68,width-352));row.yield:SetWidth(math.max(90,width-330));row.yield:SetText((row.automatic and "Sous-recette · " or "")..ns.Text(r.profession).." · "..(r.outputMin or 1).." / lot")
    row.check:SetChecked(row.automatic or ns.CraftDraft()[r.key]~=nil);row.check:SetEnabled(not row.automatic and not r.unsupported)
    row.quantity:SetEnabled(not row.automatic and not r.unsupported);row.maximum:SetEnabled(not row.automatic and not r.unsupported)
    if not row.quantity:HasFocus()then row.quantity:SetText(tostring(math.ceil((automatic[r.key] or ns.CraftDraft()[r.key] or 0)/(r.outputMin or 1))))end
    place(row.quantity,width-90,10,52,26);place(row.maximum,width-30,10,26,26)
    for i=1,3 do
      local available=ns.CraftUnreservedSources(selections,r.key,recipes,stocks[i],recursive)
      local count=ns.CraftCapacity(r,recipes,available,recursive)
      place(row.counts[i],width-265+(i-1)*55,14,55);row.counts[i]:SetText(count==nil and "—" or tostring(count))
    end
    row:Show()
  end
  for i=used+1,#panel.list.rows do panel.list.rows[i]:Hide()end
  panel.list.rendering=false
end
function ns.ResizeCrafts(width,height)
  if not panel then return end
  local column=width/3
  place(panel.scan,column*2,height-30,column-6,26);panel.title:SetWidth(width)
  for i,label in ipairs(panel.professionLevels)do local col=i<=2 and 0 or i<=4 and 1 or 2;local second=i==2 or i==4;place(label,col*column,height-(second and 24 or 52),column-10,20)end
  place(panel.search,6,36,math.max(80,width-210));place(panel.profession,width-194,36,194)
  place(panel.recursive,0,70,200);place(panel.difficultyFilter,210,70,math.max(100,width-310));place(panel.reset,width-90,70,90)
  place(panel.recipesButton,0,36,100);place(panel.plan,width-200,height-124,200);place(panel.stepsButton,0,height-124,210)
  panel.confirm.text:SetWidth(width-48)
  place(panel.source,115,43,width-115)
  place(panel.heading,4,110,math.max(100,width-330))
  for i,f in ipairs(panel.headers)do place(f,i<4 and width-295+(i-1)*55 or width-112,110,i<4 and 60 or 100)end
  place(panel.list,0,136,width-24,math.max(40,height-280));panel.list.content:SetWidth(width-30);panel.empty:SetWidth(width-42)
  place(panel.detailScroll,0,106,width-24,math.max(40,height-247));panel.detailScroll.content:SetWidth(width-30)
  place(panel.withdraw,width-225,height-124,225);place(panel.message,0,height-88,width,22)
  ns.RenderCrafts()
end
