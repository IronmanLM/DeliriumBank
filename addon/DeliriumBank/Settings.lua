local _, ns = ...
ns = ns or DeliriumBankAPI
function ns.SharingPrefs()
  local private=ns.Private()
  private.sharing=private.sharing or {}
  local key=ns.PlayerKey or "pending"
  if not private.sharing[key] then
    local value={enabled=false,containers={}}
    private.sharing[key]=value
  end
  return private.sharing[key]
end
function ns.ConfigChanged()
  if ns.RefreshSharing then ns.RefreshSharing(true,true) end
  if ns.RefreshClothIcons then ns.RefreshClothIcons() end
  if ns.RefreshPetLearning then ns.RefreshPetLearning() end
  if ns.RefreshUI then ns.RefreshUI() end
end
local panel,helpers
local function tooltip(self)
  if not self.helpText or not GameTooltip then return end
  GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
  GameTooltip:AddLine(self.helpTitle or "Configuration",1,0.82,0.35)
  GameTooltip:AddLine(self.helpText,0.85,0.85,0.85,true)
  GameTooltip:Show()
end
local function leave()if GameTooltip then GameTooltip:Hide()end end
function ns.CreateConfigPanel(parent,h)
  panel,helpers=parent,h
  panel.scroll=h.scroll(parent,"DeliriumBankConfigScroll",-280,300)
  panel.rows={};panel.fixedRows={};panel.availableHeight=400
end
function ns.RenderConfig()
  if not panel or not panel:IsShown() then return end
  local prefs=ns.Preferences()
  local share=ns.SharingPrefs()
  local checked,readable=0,0
  for _,enabled in pairs(share.containers)do if enabled then checked=checked+1 end end
  for _ in pairs(ns.SelectedInventory())do readable=readable+1 end
  local clothStatus,hidden=ns.ClothStatus()
  if prefs.skinningIcons then
    local get=C_CVar and C_CVar.GetCVar or GetCVar
    local names=get and get("nameplateShowEnemies")
    hidden=hidden or names=="0" or names==false
  end
  local clothHelp="Affiche près des noms ennemis les tissus possibles de la base ForeverDB, ainsi que leurs taux dans un bloc attaché à l’infobulle de l’ennemi. Les barres de nom ennemies doivent être visibles. Le butin n’est pas garanti.\n\n"..clothStatus.."\n"..ns.ClothTargetStatus()
  if ns.ClothError then clothHelp=clothHelp.."\nDiagnostic : "..ns.ClothError end
  local shareHelp="Partage interne aux membres de votre guilde équipés de l’addon. Seuls les emplacements cochés sont transmis, sans objets liés ni pierre de foyer. Les partages d’autres guildes sont masqués.\nVisitez la banque après installation pour relever le détail par onglet."
  shareHelp=shareHelp.."\n\n"..checked.." emplacement(s) coché(s), "..readable.." relevé(s) disponible(s)."
  if ns.ShareStatus then shareHelp=shareHelp.."\n"..ns.ShareStatus end
  local entries={
    {title="Configuration personnelle · "..(ns.PlayerName or "Personnage")},
    {text="Présentation des sacs",value=prefs.bagMode=="separate" and "Séparés" or "Regroupés",help="Le sac de composants reste séparé à droite dans les deux modes.",click=function()ns.SetBagMode(prefs.bagMode=="separate" and "combined" or "separate")end},
    {text="Remplacer les sacs Blizzard",value=prefs.replaceBags~=false and "Oui" or "Non",help="B utilise les sacs Délirium hors combat. Les sacs Blizzard restent accessibles en combat. Ce réglage se modifie hors combat.",disabled=InCombatLockdown and InCombatLockdown(),click=function()ns.SetBagReplacement(prefs.replaceBags==false)end},
    {text="Garder la fenêtre ouverte en combat",value=prefs.keepOpenInCombat and "Oui" or "Non",help="Conserve les sacs Délirium visibles au passage en combat. Leur affichage et leur disposition restent figés puis sont actualisés après le combat. Le tri est indisponible ; B conserve le comportement Blizzard en combat.",click=function()prefs.keepOpenInCombat=not prefs.keepOpenInCombat end},
    {text="Remplacer l’interface des métiers Blizzard",value=ns.CraftReplacementEnabled()and "Oui"or "Non",disabled=InCombatLockdown and InCombatLockdown(),help="Oui : ouvrir un de tes métiers affiche Mes crafts et masque la fenêtre Blizzard. Non : l’interface Blizzard reste disponible et Mes crafts reste accessible séparément. Ce réglage est indépendant du remplacement des sacs.",click=function()ns.SetCraftReplacement(not ns.CraftReplacementEnabled())end},
    {text="Remplacer la boîte aux lettres Blizzard",value=prefs.replaceMail and "Oui"or "Non",disabled=InCombatLockdown and InCombatLockdown(),help="Ouvre Courrier à la boîte sans fermer la session serveur. Si TSM utilise son interface courrier, clique d’abord sur WoW UI dans TSM. Le bouton Boîte Blizzard restitue l’interface native pour la session.",click=function()ns.SetMailReplacement(not prefs.replaceMail)end},
    {text="Icônes de tissu sur les ennemis",value=prefs.clothIcons and "Activées" or "Désactivées",help=clothHelp,click=function()ns.SetClothIcons(not ns.Preferences().clothIcons)end},
    {text="Afficher les taux dans l’infobulle",indent=true,value=prefs.clothTooltip~=false and "Oui" or "Non",disabled=not prefs.clothIcons,help="Affiche ou masque uniquement le bloc de tissus attaché à l’infobulle ennemie. Les icônes et leur seuil restent inchangés. L’infobulle d’origine du jeu reste toujours affichée.",click=function()ns.SetClothTooltip(prefs.clothTooltip==false)end},
    {text="Taux minimum de tissu (%)",value="Valider",number=true,help="Entre 0 et 100, puis Entrée ou Valider. Seules les icônes de tissus dont le taux atteint ce seuil sont affichées. Avec un seuil positif, les taux inconnus sont exclus. 0 affiche tout. Le bloc de détail conserve tous les taux."},
    {text="Icônes de dépeçage sur les ennemis",value=prefs.skinningIcons and "Activées" or "Désactivées",help="Affiche les cuirs, peaux et écailles obtenus au dépeçage des créatures répertoriées dans ForeverDB, séparément du butin normal. Les barres de nom ennemies doivent être visibles. Les taux de la base ne garantissent pas le butin ni votre capacité à dépecer la cible.",click=function()ns.SetSkinningIcons(not ns.Preferences().skinningIcons)end},
    {text="Afficher les taux de dépeçage",indent=true,value=prefs.skinningTooltip~=false and "Oui" or "Non",disabled=not prefs.skinningIcons,help="Ajoute les matériaux et probabilités de dépeçage au bloc sous l’infobulle ennemie, sans modifier les informations du jeu. Ce réglage est indépendant des tissus.",click=function()ns.SetSkinningTooltip(prefs.skinningTooltip==false)end},
    {text="Taux minimum de dépeçage (%)",value="Valider",number=true,getNumber=ns.SkinningMinimum,setNumber=ns.SetSkinningMinimum,help="Entre 0 et 100. Avec 30, seules les icônes dont le taux de dépeçage atteint au moins 30 % sont affichées. 0 affiche tout ; les taux inconnus sont exclus avec un seuil positif. Le détail conserve tous les taux."},
    {text="Compétences de bêtes manquantes",value=prefs.petLearningIcons and "Activées"or "Désactivées",help="Chasseur : icônes à gauche du nom des créatures enseignant un rang inconnu après apprivoisement et utilisation. Près du portrait de votre familier, les compétences qu’il possède et que votre chasseur doit encore apprendre restent affichées jusqu’à confirmation de l’apprentissage. TrainerSpells Forever requis. Les rangs appris et compétences de dresseur sont exclus. Les barres de nom doivent être visibles pour les créatures sauvages. Une créature trop haut niveau peut être signalée pour plus tard.\n\n"..select(2,ns.PetLearningStatus())..(ns.PetLearningError and "\nDiagnostic : "..ns.PetLearningError or ""),click=function()ns.SetPetLearningIcons(not prefs.petLearningIcons)end},
    {title="Organisation des sacs"},
    {text="Classement visuel des objets",value=prefs.bagCategories and "Catégories" or "Classique",disabled=InCombatLockdown and InCombatLockdown(),help="Catégories : emplacements épinglés, quêtes, butin, mauvaise qualité et places libres. Les composants et clés restent à droite. Ce classement ne déplace aucun objet réel et regroupe l’affichage des sacs normaux.",click=function()ns.SetBagCategories(not prefs.bagCategories)end},
    {text="Ordre dans les catégories",value=ns.BagLootOrderNames[prefs.bagLootOrder or "name"],disabled=InCombatLockdown and InCombatLockdown(),help="Alterner entre nom, qualité décroissante et type. Les emplacements épinglés restent dans leur ordre de sac et de case, même vides.",click=ns.CycleBagLootOrder},
    {text="Mode épinglage des emplacements",value=ns.BagPinMode and "Actif" or "Inactif",disabled=InCombatLockdown and InCombatLockdown(),help="Dans Sacs, cliquez sur le cadenas puis sur les cases à réserver aux potions, nourriture, équipement et outils. Désactivez le cadenas pour utiliser vos objets. Le choix est mémorisé par personnage. L’épinglage concerne la case, pas l’objet : déplacer manuellement un objet reste possible.",click=function()ns.SetBagPinMode(not ns.BagPinMode)end},
    {title="Partage avec la guilde · ce personnage"},
    {text="Partager les emplacements sélectionnés",value=share.enabled and (checked==0 and "Oui · vide" or "Oui") or "Non",help=shareHelp,click=function()share.enabled=not share.enabled;ns.ConfigChanged()end},
  }
  for id=0,5 do
    local bag=id
    entries[#entries+1]={text=id==0 and "Sac à dos" or id==5 and "Sac de composants" or ("Sac "..id),value=share.containers[id] and "Oui" or "Non",help="Partage uniquement cet emplacement quand le partage général est activé.",disabled=not share.enabled,click=function()share.containers[bag]=not share.containers[bag];ns.ConfigChanged()end}
  end
  local B=Enum and Enum.BagIndex or {}
  local first,last=B.CharacterBankTab_1 or B.Bank or 6,14
  if B.AccountBankTab_1 then last=math.min(last,B.AccountBankTab_1-1)end
  for id=first,last do
    local bank=id
    entries[#entries+1]={text="Banque · onglet "..(id-first+1),value=share.containers[id] and "Oui" or "Non",help="Visitez la banque pour relever cet onglet. Il reste privé lorsque ce réglage est Non.",disabled=not share.enabled,click=function()share.containers[bank]=not share.containers[bank];ns.ConfigChanged()end}
  end
  entries[#entries+1]={text="Partages des membres connectés",value="Synchroniser",help=ns.ShareStatus or "Recherche les relevés des membres connectés équipés de l’addon.",click=function()ns.RequestInventory()end}
  if ns.ShowBugReport then entries[#entries+1]={text="Dernier rapport de bug",value="Consulter",disabled=not ns.Private().lastBugReport,help="Prépare un lien GitHub prérempli à copier dans le navigateur. Le rapport est visible avant publication ; rien n’est envoyé automatiquement. Aussi accessible avec /deliriumbug.",click=function()ns.ShowBugReport()end}end
  if hidden then entries[#entries+1]={text="Barres de nom ennemies",value="Afficher",help="Les icônes de tissu ou de dépeçage sont activées, mais les barres ennemies sont masquées. Ce bouton les affiche hors combat.",disabled=InCombatLockdown and InCombatLockdown(),click=ns.ShowEnemyNameplates}end
  for _,pool in ipairs({panel.rows,panel.fixedRows})do for _,row in pairs(pool)do row.used=false end end
  local width=panel.scroll.content:GetWidth()
  local y=0
  for index,entry in ipairs(entries)do
    local fixed=index<=8
    local pool=fixed and panel.fixedRows or panel.rows
    local slot=fixed and index or index-8
    local row=pool[slot]
    if not row then
      row=CreateFrame("Button",nil,fixed and panel or panel.scroll.content)
      row.label=helpers.label(row,"",0,-5,400)
      row.toggle=helpers.button(row,"",420,0,120,function(self)if self.action then self.action();ns.RenderConfig()end end)
      row.input=CreateFrame("EditBox",nil,row,"InputBoxTemplate");row.input:SetSize(64,26);row.input:SetAutoFocus(false);row.input:SetMaxLetters(6)
      row.input:SetScript("OnEnterPressed",function(self)if row.toggle.action then row.toggle.action();ns.RenderConfig()end end)
      row.input:SetScript("OnEscapePressed",function(self)self:SetText(tostring((row.getNumber or ns.ClothMinimum)()));self:ClearFocus()end)
      row.help=CreateFrame("Button",nil,row);row.help:SetSize(22,26)
      row.help.label=helpers.label(row.help,"|cffcbb37c?|r",5,-5,16)
      for _,control in ipairs({row,row.toggle,row.help})do control:SetScript("OnEnter",tooltip);control:SetScript("OnLeave",leave)end
      row:SetScript("OnClick",function(self)if self.action and not self.disabled then self.action();ns.RenderConfig()end end)
      pool[slot]=row
    end
    row:ClearAllPoints();row:SetPoint("TOPLEFT",0,fixed and -(index-1)*34 or -y);row:SetSize(width,32)
    row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",entry.indent and 16 or 0,-5)
    row.label:SetWidth(entry.title and width or width-(entry.number and 256 or 174));row.label:SetText(entry.title and ("|cffffd36b"..entry.title.."|r") or entry.text)
    row.toggle:ClearAllPoints();row.toggle:SetPoint("TOPRIGHT",0,0);row.toggle:SetWidth(132)
    row.getNumber=entry.getNumber or ns.ClothMinimum
    row.setNumber=entry.setNumber or ns.SetClothMinimum
    row.toggle:SetText(entry.value or "");row.toggle:SetShown(not entry.title);row.toggle:SetEnabled(not entry.disabled);row.toggle.action=entry.number and function()
      local ok=row.setNumber(row.input:GetText());if not ok then row.input:SetText(tostring(row.getNumber()))end;row.input:ClearFocus()
    end or entry.click
    row.input:ClearAllPoints();row.input:SetPoint("TOPRIGHT",-144,0);row.input:SetShown(entry.number==true)
    if entry.number and not row.input:HasFocus() then row.input:SetText(tostring(row.getNumber()))end
    row.action=entry.click;row.disabled=entry.disabled
    row.help:ClearAllPoints();row.help:SetPoint("TOPRIGHT",entry.number and -222 or -140,0);row.help:SetShown(entry.help~=nil)
    for _,control in ipairs({row,row.toggle,row.help})do control.helpTitle=entry.text;control.helpText=entry.help end
    row.used=true;row:Show();if not fixed then y=y+34 end
  end
  for _,pool in ipairs({panel.rows,panel.fixedRows})do for _,row in pairs(pool)do if not row.used then row:Hide()end end end
  panel.scroll.content:SetHeight(math.max(1,y))
end
function ns.ResizeConfig(width,height)
  panel.availableHeight=height
  panel.scroll:SetSize(width-24,math.max(90,height-280));panel.scroll.content:SetWidth(width-30)
  ns.RenderConfig()
end
