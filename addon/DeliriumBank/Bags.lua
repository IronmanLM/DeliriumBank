local _, ns = ...
ns = ns or DeliriumBankAPI
local panel, widgets, pending, bypass, nativeOwner, guildOpening, manualNative
local hooked, hookedFrames = {}, {}
local bindingOwner, bindingButton
local wrappedBagButtons={}
local replacementWatch=CreateFrame("Frame")
local function combat() return type(InCombatLockdown)=="function" and InCombatLockdown() end
local function enabled()
  local preferences = ns.Private().preferences or {}
  return preferences.replaceBags ~= false
end
function ns.BagSnapshot()
  local snapshot = { bags = {}, capacity = 0, free = 0 }
  if not C_Container or not C_Container.GetContainerNumSlots or not C_Container.GetContainerItemInfo then return snapshot end
  for bag=0,5 do
    local count = C_Container.GetContainerNumSlots(bag) or 0
    if count > 0 then
      local name = C_Container.GetBagName and C_Container.GetBagName(bag)
      local reagentID = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or 5
      local group = { bag = bag, reagent = bag==reagentID, capacity = count, free = 0, slots = {}, name = name or (bag==0 and "Sac à dos" or ("Sac "..bag)) }
      for slot=1,count do
        local info = C_Container.GetContainerItemInfo(bag,slot)
        group.slots[#group.slots+1] = { bag = bag, slot = slot, info = info }
        if not info or not info.itemID then group.free = group.free+1 end
      end
      snapshot.bags[#snapshot.bags+1] = group
      snapshot.capacity = snapshot.capacity+count; snapshot.free = snapshot.free+group.free
    end
  end
  local keyID=Enum and Enum.BagIndex and Enum.BagIndex.Keyring or KEYRING_CONTAINER
  if keyID then
    local count=C_Container.GetContainerNumSlots(keyID) or 0
    local supported=count>0 or (C_ActionBar and C_ActionBar.ShouldShowKeyring and C_ActionBar.ShouldShowKeyring())
    if supported then
      local keys={bag=keyID,keyring=true,name="Trousseau",capacity=0,physicalCapacity=count,free=0,slots={}}
      for slot=1,count do
        local info=C_Container.GetContainerItemInfo(keyID,slot)
        if info and info.itemID then keys.slots[#keys.slots+1]={bag=keyID,slot=slot,info=info} end
      end
      keys.capacity=#keys.slots;snapshot.bags[#snapshot.bags+1]=keys
    end
  end
  return snapshot
end
function ns.BagLayout(snapshot, mode)
  local sections, normal, reagent, keys = {}, {}, {}, {}
  for _, bag in ipairs(snapshot.bags) do
    if bag.keyring then keys[#keys+1]=bag elseif bag.reagent then reagent[#reagent+1]=bag else normal[#normal+1]=bag end
  end
  if mode~="separate" and #normal>0 then
    local combined={name="Sacs regroupés",capacity=0,free=0,slots={}}
    for _,bag in ipairs(normal) do
      combined.capacity=combined.capacity+bag.capacity; combined.free=combined.free+bag.free
      for _,slot in ipairs(bag.slots) do combined.slots[#combined.slots+1]=slot end
    end
    sections[#sections+1]=combined
  else for _,bag in ipairs(normal) do sections[#sections+1]=bag end end
  for _,bag in ipairs(reagent) do
    sections[#sections+1]={name="Composants · "..bag.name,capacity=bag.capacity,free=bag.free,slots=bag.slots,reagent=true}
  end
  for _,bag in ipairs(keys)do sections[#sections+1]=bag end
  local layout={sections={},cells={},height=1}; local normalY,reagentY=0,0
  for _,section in ipairs(sections) do
    local right=section.reagent or section.keyring
    local columns=right and 4 or 10
    local x=right and 424 or 4
    local y=right and reagentY or normalY
    layout.sections[#layout.sections+1]={name=section.name,x=x,y=y,width=columns*40-4,capacity=section.capacity,free=section.free,reagent=section.reagent,keyring=section.keyring}
    for index,slot in ipairs(section.slots) do
      layout.cells[#layout.cells+1]={slot=slot,x=x+((index-1)%columns)*40,y=y+42+math.floor((index-1)/columns)*40}
    end
    local bottom=y+42+math.ceil(section.capacity/columns)*40+12
    if right then reagentY=bottom else normalY=bottom end
    if section.reagent then layout.reagentHeight=bottom end
  end
  layout.reagentHeight=layout.reagentHeight or 0
  layout.moneyY=reagentY+4
  layout.height=math.max(1,normalY,layout.moneyY+26)
  return layout
end
function ns.CoinText(copper)
  copper=math.max(0,math.floor(tonumber(copper) or 0))
  return math.floor(copper/10000).." |TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t  "..math.floor(copper/100)%100 .." |TInterface\\MoneyFrame\\UI-SilverIcon:12:12|t  "..copper%100 .." |TInterface\\MoneyFrame\\UI-CopperIcon:12:12|t"
end
local function updateButton(item, info)
  local texture = info and info.iconFileID
  if info and info.itemID and not texture then texture = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(info.itemID) or 134400 end
  item:SetHasItem(texture)
  item:SetItemButtonTexture(texture)
  item:SyncAppearanceWithHasItem()
  SetItemButtonCount(item,info and info.stackCount or 0)
  SetItemButtonQuality(item,info and info.quality,info and info.hyperlink,false,info and info.isBound)
  SetItemButtonDesaturated(item,info and info.isLocked or false)
  item:SetReadable(info and info.isReadable or false)
  item:UpdateCooldown(texture)
  -- Les effets natifs doivent être synchronisés aussi pour les cases vides.
  local isNew=info and info.itemID and C_NewItems and C_NewItems.IsNewItem and C_NewItems.IsNewItem(item:GetBagID(),item:GetID())
  if isNew and item.UpdateNewItem then
    item:UpdateNewItem(info.quality)
  else
    for _,key in ipairs({"flashAnim","newitemglowAnim"})do
      if item[key] then item[key]:Stop() end
    end
    if item.NewItemTexture then item.NewItemTexture:Hide() end
    if item.BattlepayItemTexture then item.BattlepayItemTexture:Hide() end
    if item.flash then item.flash:SetAlpha(0) end
  end
  if item.UpdateJunkItem then item:UpdateJunkItem(info and info.quality,info and info.hasNoValue) end
  if item.UpdateQuestItem and C_Container.GetContainerItemQuestInfo then
    local quest = C_Container.GetContainerItemQuestInfo(item:GetBagID(),item:GetID())
    if quest then item:UpdateQuestItem(quest.isQuestItem,quest.questID,quest.isActive) end
  end
end
local function updateRecipeAction(item,info)
  -- Le script OnClick natif, sur une case créée par un addon, ne constitue
  -- pas une voie sécurisée pour apprendre une recette sur Forever.
  -- Seul le clic droit simple passe par SecureActionButtonTemplate.
  local recipe=false
  if info and info.itemID then
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if get then
      local _,_,_,_,_,classID=get(info.itemID)
      recipe=classID==((Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9)
    end
  end
  -- Chez un marchand, le clic droit doit vendre, et non apprendre la recette.
  if MerchantFrame and MerchantFrame:IsShown() then recipe=false end
  if not recipe then if item.recipeAction then item.recipeAction:Hide()end;return end
  local action=item.recipeAction
  if not action then
    action=CreateFrame("Button",item:GetName().."RecipeAction",item,"SecureActionButtonTemplate")
    action:SetSize(36,36);action:SetPoint("CENTER",item,"CENTER",0,0)
    action:RegisterForClicks("RightButtonUp")
    action:SetPassThroughButtons("LeftButton","MiddleButton")
    action:SetAttribute("type2","item")
    action:SetAttribute("useOnKeyDown",false)
    action:SetAttribute("shift-type2","")
    action:SetAttribute("ctrl-type2","")
    action:SetAttribute("alt-type2","")
    action:SetScript("OnEnter",function()
      local enter=item:GetScript("OnEnter");if enter then enter(item)end
    end)
    action:SetScript("OnLeave",function()
      local leave=item:GetScript("OnLeave");if leave then leave(item)elseif GameTooltip then GameTooltip:Hide()end
    end)
    item.recipeAction=action
  end
  -- Cibler la case, pas le nom ou l'ID : deux recettes identiques peuvent
  -- occuper des cases différentes. Ne jamais modifier ces attributs en combat.
  action:SetAttribute("item2",item:GetBagID().." "..item:GetID())
  action:Show()
end
local function render()
  if not ContainerFrameItemButtonMixin or type(ContainerFrameItemButtonMixin.Initialize)~="function" then error("Boutons natifs de conteneur indisponibles") end
  local snapshot = ns.BagSnapshot()
  panel.count:SetText(snapshot.free.." / "..snapshot.capacity.." cases libres")
  local query = panel.search:GetText():lower()
  local mode=(ns.Private().preferences or {}).bagMode or "combined"
  local layout=ns.BagLayout(snapshot,mode)
  if ns.FitBagWindow then ns.FitBagWindow(layout.height) end
  panel.money:ClearAllPoints();panel.money:SetPoint("TOPLEFT",424,-layout.moneyY)
  panel.money:SetText(ns.CoinText(GetMoney and GetMoney() or 0))
  panel.sort:SetEnabled(C_Container and type(C_Container.SortBags)=="function" and not combat())
  if not panel.reagentShade then
    panel.reagentShade=panel.scroll.content:CreateTexture(nil,"BACKGROUND")
    panel.reagentShade:SetPoint("TOPLEFT",416,0)
    panel.reagentShade:SetColorTexture(0.13,0.12,0.08,0.65)
  end
  panel.reagentShade:SetSize(168,math.max(1,layout.reagentHeight))
  local hasReagent=false
  for _,section in ipairs(layout.sections)do if section.reagent then hasReagent=true end end
  panel.reagentShade:SetShown(hasReagent)
  panel.headers=panel.headers or {}
  for index,section in ipairs(layout.sections) do
    local header=panel.headers[index]
    if not header then header=widgets.label(panel.scroll.content,"",4,0,800,"GameFontNormal");panel.headers[index]=header end
    header:ClearAllPoints();header:SetPoint("TOPLEFT",section.x,-section.y-2);header:SetWidth(section.width)
    header:SetText(section.keyring and ("Trousseau\n|cff9ba9bd"..section.capacity.." clé(s)|r") or (section.reagent and "Composants" or ns.Text(section.name)).."\n|cff9ba9bd"..section.free.." / "..section.capacity.." cases libres|r");header:Show()
  end
  for index=#layout.sections+1,#panel.headers do panel.headers[index]:Hide() end
  local visible={}
  for _, bag in ipairs(snapshot.bags) do
    local group = panel.groups[bag.bag]
    if not group then
      group = CreateFrame("Frame","DeliriumLiveBag"..bag.bag,panel.scroll.content)
      group:SetID(bag.bag); group:SetSize(850,1); group.buttons = {}
      -- Adapter utilisé par les boutons natifs ; leurs scripts restent ceux du jeu.
      group.IsCombinedBagContainer = function() return false end
      panel.groups[bag.bag] = group
    end
    visible[bag.bag] = true
    group:ClearAllPoints(); group:SetPoint("TOPLEFT",0,0)
    group:SetSize(panel.scroll.content:GetWidth(),layout.height)
    for _, slot in ipairs(bag.slots) do
      local item = group.buttons[slot.slot]
      if not item then
        item = CreateFrame("ItemButton","DeliriumLiveBag"..bag.bag.."Slot"..slot.slot,group,"ContainerFrameItemButtonTemplate")
        item:Initialize(group,bag.bag,slot.slot)
        item:SetSize(36,36)
        group.buttons[slot.slot] = item
      end
      updateButton(item,slot.info)
      updateRecipeAction(item,slot.info)
      local name = slot.info and (slot.info.hyperlink or tostring(slot.info.itemID)) or ""
      local match = query=="" or name:lower():find(query,1,true)~=nil
      item:SetAlpha(match and 1 or 0.22)
      item:Show()
    end
    if bag.keyring then
      local used={};for _,slot in ipairs(bag.slots)do used[slot.slot]=true end
      for slot,item in pairs(group.buttons)do if not used[slot] then item:Hide() end end
    else
      for slot=bag.capacity+1,#group.buttons do group.buttons[slot]:Hide() end
    end
    group:Show()
  end
  for _,cell in ipairs(layout.cells) do
    local item=panel.groups[cell.slot.bag].buttons[cell.slot.slot]
    item:ClearAllPoints();item:SetPoint("TOPLEFT",cell.x,-cell.y)
  end
  for bag,group in pairs(panel.groups) do if not visible[bag] then group:Hide() end end
  panel.scroll.content:SetHeight(layout.height)
end
function ns.RenderBags()
  if not panel or not panel:IsShown() then return end
  if combat() then
    widgets.status("En combat : utilisez les sacs Blizzard ; l'affichage Délirium sera actualisé après le combat.",true)
    return
  end
  local ok, err = pcall(render)
  ns.BagRenderError = not ok and tostring(err) or nil
  if not ok then
    ns.Private().bagDiagnostic = tostring(err)
    widgets.status("Affichage des sacs indisponible. Le bouton « Sacs Blizzard » conserve l'accès à vos objets.",true)
  end
end
function ns.OpenNativeBags()
  manualNative=true
  replacementWatch:SetScript("OnUpdate",nil)
  bypass = true
  if ns.CloseBagWindow then ns.CloseBagWindow() end
  local ok = true
  if type(OpenAllBags)=="function" then ok = pcall(OpenAllBags)
  elseif type(ToggleAllBags)=="function" then ok = pcall(ToggleAllBags) end
  bypass = false
  return ok
end
local function nativeBagFrames()
  local frames={}
  if ContainerFrameCombinedBags then frames[#frames+1]=ContainerFrameCombinedBags end
  for index=1,(NUM_CONTAINER_FRAMES or 13)do
    local frame=_G["ContainerFrame"..index]
    local id=frame and frame.GetID and frame:GetID()
    -- Ne jamais masquer les conteneurs de la banque personnelle.
    if frame and type(id)=="number" and id>=0 and id<=5 then frames[#frames+1]=frame end
  end
  return frames
end
function ns.CloseNativeBags()
  if combat() or not enabled() or manualNative then return false end
  local frames=nativeBagFrames()
  local visible=false
  for _,frame in ipairs(frames)do if frame:IsShown()then visible=true;break end end
  -- Éviter de toucher aux conteneurs natifs lorsqu'ils sont déjà fermés.
  if #frames>0 and not visible then return true end
  -- OpenAllBags peut réserver les sacs au panneau appelant (coffre de guilde).
  -- Refermer avec le même propriétaire, sans fermer le panneau lui-même.
  bypass=true
  local close=CloseAllBags or (C_Container and C_Container.CloseAllBags)
  local ok=type(close)=="function" and pcall(close,nativeOwner)
  -- Certaines restaurations Offhand montrent le cadre directement, sans
  -- mettre à jour l'état logique utilisé par CloseAllBags. Vérifier le visuel.
  for _,frame in ipairs(frames)do
    if frame:IsShown()then
      local hidden=pcall(frame.Hide,frame)
      ok=hidden and not frame:IsShown()
      if not ok then break end
    end
  end
  bypass=false
  return ok
end
function ns.ClaimBagReplacement()
  manualNative=nil
  if not enabled()then return end
  local elapsed=0
  replacementWatch:SetScript("OnUpdate",function(_,dt)
    if not ns.WindowShown or not ns.WindowShown() or not enabled() or manualNative then
      replacementWatch:SetScript("OnUpdate",nil);return
    end
    elapsed=elapsed+dt;if elapsed<0.2 then return end;elapsed=0
    if combat() or ns.BagRenderError then return end
    for _,frame in ipairs(nativeBagFrames())do
      if frame:IsShown()then ns.CloseNativeBags();break end
    end
  end)
end
function ns.SetBagMode(mode)
  local p=ns.Private();p.preferences=p.preferences or {};p.preferences.bagMode=mode=="separate" and "separate" or "combined"
  ns.RenderBags()
end
function ns.SetBagReplacement(value)
  if combat() then return end
  local p=ns.Private();p.preferences=p.preferences or {};p.preferences.replaceBags=value==true
  ns.UpdateBagBindings()
  if value and ns.IsBagWindowShown() then ns.CloseNativeBags()end
end
function ns.CreateBagPanel(parent, helpers)
  panel, widgets = parent, helpers
  panel.groups = {}
  helpers.label(panel,"Recherche",0,-5,75)
  panel.search = helpers.edit(panel,88,0,320,100)
  panel.search:SetScript("OnTextChanged",function() if ns.IsBagWindowShown and ns.IsBagWindowShown() then ns.RenderBags() end end)
  panel.native=helpers.button(panel,"Sacs Blizzard",430,0,180,ns.OpenNativeBags)
  panel.count = helpers.label(panel,"",0,-36,380,"GameFontHighlightSmall")
  panel.sort=CreateFrame("Button","DeliriumBankSortBags",panel)
  panel.sort:SetSize(26,26);panel.sort:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
  local sortIcon=panel.sort:CreateTexture(nil,"ARTWORK");sortIcon:SetPoint("TOPLEFT",2,-2);sortIcon:SetSize(22,22);sortIcon:SetAtlas("bags-button-autosort-up")
  panel.sort:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_LEFT");GameTooltip:AddLine("Trier automatiquement les sacs",1,0.82,0.35);GameTooltip:Show()end end)
  panel.sort:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  panel.sort:SetScript("OnClick",function()
    if combat() or not C_Container or type(C_Container.SortBags)~="function" then return end
    local ok,err=pcall(C_Container.SortBags)
    if not ok then ns.Private().bagDiagnostic=tostring(err);widgets.status("Tri des sacs indisponible.",true) end
  end)
  panel.scroll = helpers.scroll(panel,"DeliriumBankLiveBagsScroll",-58,350)
  panel.money=helpers.label(panel.scroll.content,"",424,0,164,"GameFontHighlightSmall")
end
function ns.ResizeBagPanel(width,height)
  if not panel or combat() then return end
  local searchWidth=width-88-140-24-36
  panel.search:SetWidth(searchWidth)
  panel.native:ClearAllPoints();panel.native:SetPoint("TOPLEFT",88+searchWidth+12,0);panel.native:SetWidth(140)
  panel.sort:ClearAllPoints();panel.sort:SetPoint("TOPRIGHT",panel,"TOPRIGHT",0,0)
  panel.count:SetWidth(width)
  panel.scroll:SetSize(width-24,math.max(90,height-66));panel.scroll.content:SetWidth(width-30)
end
local function request(action, bag)
  if bypass or manualNative or not enabled() or combat() or (type(bag)=="number" and (bag<0 or bag>5)) then return end
  -- Les hooks s'exécutent au retour : l'appel englobant arrive en dernier.
  -- OpenAllBags peut appeler ToggleBackpack/ToggleBag en interne ; son
  -- intention d'ouverture doit remplacer ces bascules intermédiaires.
  pending=action
  if ns._bagHookPending then return end
  ns._bagHookPending = true
  C_Timer.After(0,function()
    local wanted=guildOpening and "open" or pending
    pending=nil;guildOpening=nil;ns._bagHookPending=nil
    if bypass or manualNative or not enabled() or combat() or not ns.OpenBagWindow then return end
    if wanted=="toggle" then
      -- Une bascule native qui vient d'afficher ses cadres est une ouverture,
      -- même si Délirium était déjà visible (boutons de sacs, Offhand).
      for _,frame in ipairs(nativeBagFrames())do
        if frame:IsShown()then wanted="open";break end
      end
    end
    if wanted=="close" then ns.CloseBagWindow(); return end
    if wanted=="toggle" and ns.IsBagWindowShown() then
      ns.CloseNativeBags()
      ns.CloseBagWindow(); return
    end
    if wanted=="open" and ns.WindowShown() then ns.CloseNativeBags()
    else ns.OpenBagWindow() end
  end)
end
function ns.InstallBagHooks()
  if type(hooksecurefunc)~="function" then return end
  local actions={ToggleBackpack="toggle",ToggleAllBags="toggle",ToggleBag="toggle",OpenAllBags="open",OpenBackpack="open",OpenBag="open",CloseAllBags="close",CloseBackpack="close",CloseBag="close"}
  for _,source in ipairs({_G,C_Container or {}})do
   for name,action in pairs(actions) do
    local key=(source==_G and "global:" or "container:")..name
    if not hooked[key] and type(source[name])=="function" then
      local fn, operation = name, action
      local callback=function(bag)
        if not bypass and fn=="OpenAllBags" then nativeOwner=type(bag)=="table" and bag or nil end
        request(operation,(fn=="ToggleBag" or fn=="OpenBag" or fn=="CloseBag") and bag or nil)
      end
      if source==_G then hooksecurefunc(fn,callback)else hooksecurefunc(source,fn,callback)end
      hooked[key]=true
    end
   end
  end
  -- Certains panneaux/addons montrent directement les conteneurs, sans passer
  -- par OpenAllBags. Observer leurs apparitions couvre également ce chemin.
  local function watch(frame)
    if not frame or hookedFrames[frame] or not frame.HookScript then return end
    frame:HookScript("OnShow",function(self)
      local bag=self.GetID and self:GetID()
      if self==ContainerFrameCombinedBags then bag=nil end
      request("open",bag)
    end)
    hookedFrames[frame]=true
  end
  watch(ContainerFrameCombinedBags)
  for index=1,(NUM_CONTAINER_FRAMES or 13)do watch(_G["ContainerFrame"..index])end
end
-- Le clavier passe directement par Délirium : aucun sac Blizzard n'est ouvert
-- pour ensuite être refermé. Les raccourcis enregistrés restent intacts.
function ns.UpdateBagBindings()
  if combat() then return end
  if type(GetBindingKey)~="function" or type(SetOverrideBindingClick)~="function" or type(ClearOverrideBindings)~="function" or type(RegisterStateDriver)~="function" then return end
  if not bindingOwner then
    bindingOwner=CreateFrame("Frame","DeliriumBankBagBindings",UIParent,"SecureHandlerStateTemplate")
    bindingOwner:SetAttribute("_onstate-combat",[[if newstate == "combat" then self:ClearBindings() end]])
    RegisterStateDriver(bindingOwner,"combat","[combat] combat; normal")
    bindingButton=CreateFrame("Button","DeliriumBankToggleBags",UIParent)
    bindingButton:RegisterForClicks("AnyUp")
    bindingButton:SetScript("OnClick",function()
      if combat() then return end
      if enabled() and not ns.BagRenderError then
        if ns.IsBagWindowShown() then ns.CloseNativeBags();ns.CloseBagWindow()
        elseif ns.OpenBagWindow() then return
        else ns.CloseBagWindow();bypass=true;ToggleAllBags();bypass=false end
      else
        bypass=true;ToggleAllBags();bypass=false
      end
    end)
    bindingOwner.ToggleDeliriumBags=function()
      if not combat()then bindingButton:GetScript("OnClick")(bindingButton,"LeftButton")end
    end
  end
  bindingOwner:SetAttribute("replace-bags",enabled() and not ns.BagRenderError)
  bindingOwner:SetAttribute("cursor-item",CursorHasItem and CursorHasItem() or false)
  -- Intercepter AVANT le script Blizzard : un post-hook laisse déjà apparaître
  -- les conteneurs et déclenche les restaurations des autres addons.
  -- Le wrapper sécurisé conserve le script original, notamment en combat.
  if type(SecureHandlerWrapScript)=="function" then
    local buttons={}
    local function add(button)if button then buttons[button]=true end end
    add(MainMenuBarBackpackButton)
    for index=0,4 do add(_G["CharacterBag"..index.."Slot"])end
    add(CharacterReagentBag0Slot)
    for button in pairs(buttons)do
      if not wrappedBagButtons[button]then
        SecureHandlerWrapScript(button,"OnClick",bindingOwner,[[
          if button == "LeftButton" and control:GetAttribute("replace-bags")
            and control:GetAttribute("state-combat") ~= "combat"
            and not control:GetAttribute("cursor-item")
            and not IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown() then
            if not down then control:CallMethod("ToggleDeliriumBags") end
            return false
          end
        ]])
        wrappedBagButtons[button]=true
      end
    end
  end
  ClearOverrideBindings(bindingOwner)
  if not enabled() or ns.BagRenderError then return end
  for _,action in ipairs({"TOGGLEBACKPACK","OPENALLBAGS"})do
    local keys={GetBindingKey(action)}
    for _,key in ipairs(keys)do
      SetOverrideBindingClick(bindingOwner,true,key,"DeliriumBankToggleBags","LeftButton")
    end
  end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","UPDATE_BINDINGS","CURSOR_CHANGED","ADDON_LOADED","BAG_UPDATE_DELAYED","ITEM_LOCK_CHANGED","BAG_UPDATE_COOLDOWN","PLAYER_MONEY","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","MERCHANT_SHOW","MERCHANT_CLOSED","GET_ITEM_INFO_RECEIVED","GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED","PLAYER_INTERACTION_MANAGER_FRAME_SHOW"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(_,event,interaction)
  if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" or event=="ADDON_LOADED" or event=="UPDATE_BINDINGS" then ns.InstallBagHooks();ns.UpdateBagBindings()
  elseif event=="CURSOR_CHANGED" then ns.UpdateBagBindings()
  elseif event=="GUILDBANKFRAME_OPENED" or (event=="PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and Enum and Enum.PlayerInteractionType and interaction==Enum.PlayerInteractionType.GuildBanker) then
    if enabled() and not combat() then
      nativeOwner=GuildBankFrame;guildOpening=true;ns.InstallBagHooks();request("open")
    end
  elseif event=="GUILDBANKFRAME_CLOSED" then
    guildOpening=nil
    if ns._bagHookPending then pending="close"end
    nativeOwner=nil
  elseif event=="PLAYER_REGEN_DISABLED" then
    if (ns.Private().preferences or {}).keepOpenInCombat then return end
    if ns.IsBagWindowShown and ns.IsBagWindowShown() and not ns.CloseBagWindow() then
      widgets.status("Combat : disposition figée. Les sacs Blizzard restent accessibles par leur raccourci habituel.",true)
    end
  else
    if event=="PLAYER_REGEN_ENABLED" then ns.UpdateBagBindings() end
    if ns.IsBagWindowShown and ns.IsBagWindowShown() then ns.RenderBags() end
  end
end)
ns.InstallBagHooks()
