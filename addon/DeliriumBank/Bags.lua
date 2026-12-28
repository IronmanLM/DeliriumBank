local _, ns = ...
ns = ns or DeliriumBankAPI
local panel, widgets, pending, bypass, nativeOwner, guildOpening, manualNative
local userClosed=false
local function resetBagRequests(closed)
  userClosed=closed;pending=nil;guildOpening=nil;ns._bagHookPending=nil
end
function ns.NoteBagWindowClosed()
  if not (InCombatLockdown and InCombatLockdown())then resetBagRequests(true)end
end
local hooked, hookedFrames = {}, {}
local bindingOwner, bindingButton
local wrappedBagButtons={}
local installedBagHandlers={}
local mouseIntent
local function traceBagClick(event,fields)
  local p=ns.Private();local key=event=="native-request" and "bagNativeRequests" or "bagClickTrace"
  p[key]=p[key] or {}
  fields=fields or {};fields.event=event;fields.at=GetServerTime()
  p[key][#p[key]+1]=fields
  while #p[key]>40 do table.remove(p[key],1)end
end
local function bagBarButtons()
  local buttons={}
  local function add(button)if button then buttons[button]=true end end
  add(MainMenuBarBackpackButton)
  for index=0,4 do add(_G["CharacterBag"..index.."Slot"])end
  add(CharacterReagentBag0Slot)
  -- Les versions récentes peuvent fournir des boutons créés dynamiquement.
  if MainMenuBarBagManager and type(MainMenuBarBagManager.EnumerateBagButtons)=="function" then
    pcall(function()for _,button in MainMenuBarBagManager:EnumerateBagButtons()do add(button)end end)
  end
  return buttons
end
local replacementWatch=CreateFrame("Frame")
local function combat() return type(InCombatLockdown)=="function" and InCombatLockdown() end
local function enabled()
  local preferences = ns.Preferences()
  return preferences.replaceBags ~= false
end
function ns.UsesBagReplacement()
  return enabled() and not manualNative and not ns.BagRenderError and not combat()
end
local offhandBridges={}
function ns.InstallOffhandBagCompatibility()
  if type(Offhand)~="table" then return end
  -- Offhand rétablit sinon le coffre natif à chaque OnUpdate, car sa liste
  -- d'addons de sacs ne contient pas Délirium. Déclarer le propriétaire actif
  -- sans modifier ses positions enregistrées ni les fichiers d'Offhand.
  local owners={Offhand}
  if type(Offhand.HUDCompatibility)=="table"then owners[#owners+1]=Offhand.HUDCompatibility end
  for _,owner in ipairs(owners)do
    local original=owner.HasCustomBagAddon
    local installed=offhandBridges[owner]
    if type(original)=="function" and (not installed or original~=installed.wrapper)then
      local wrapper=function(...)
        if ns.UsesBagReplacement()then return true end
        return original(...)
      end
      owner.HasCustomBagAddon=wrapper
      offhandBridges[owner]={wrapper=wrapper}
      ns.OffhandBagCompatibility=true
    end
  end
end
local specialtyNames={soul="Sac d’âmes",quiver="Carquois",ammo="Giberne"}
local function bagSpecialty(bag)
  -- Container family flags: arrows=1, bullets=2, soul shards=4. Read the
  -- equipped bag, including when empty; never infer its type from its items.
  if bag<1 or bag>4 then return end
  local get=C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
  if type(get)~="function"then return end
  local ok,_,family=pcall(get,bag)
  if not ok or type(family)~="number" or family<0 then return end
  if math.floor(family/4)%2==1 then return "soul" end
  if family%2==1 then return "quiver" end
  if math.floor(family/2)%2==1 then return "ammo" end
end
function ns.BagSnapshot()
  local snapshot = { bags = {}, capacity = 0, free = 0 }
  if not C_Container or not C_Container.GetContainerNumSlots or not C_Container.GetContainerItemInfo then return snapshot end
  for bag=0,5 do
    local count = C_Container.GetContainerNumSlots(bag) or 0
    if count > 0 then
      local name = C_Container.GetBagName and C_Container.GetBagName(bag)
      local reagentID = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or 5
      local group = { bag = bag, reagent = bag==reagentID, specialty = bag~=reagentID and bagSpecialty(bag) or nil, capacity = count, free = 0, slots = {}, name = name or (bag==0 and "Sac à dos" or ("Sac "..bag)) }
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
function ns.BagPins()
  local private=ns.Private();private.bagPins=private.bagPins or {}
  local key=ns.PlayerKey or "pending"
  private.bagPins[key]=private.bagPins[key] or {}
  return private.bagPins[key]
end
function ns.HasBagPins()return next(ns.BagPins())~=nil end
function ns.SetBagCategories(value)
  if combat()then return end
  local private=ns.Preferences();private.bagCategories=value==true
  ns.RenderBags()
end
function ns.SetBagPinMode(value)
  if combat()then return end
  ns.BagPinMode=value==true;ns.RenderBags()
end
function ns.ToggleBagPin(bag,slot)
  if combat()then return end
  local pins=ns.BagPins();local key=bag..":"..slot
  pins[key]=not pins[key] or nil;ns.RenderBags()
end
local lootOrders={"name","quality","type"}
ns.BagLootOrderNames={name="Nom",quality="Qualité",type="Type"}
function ns.CycleBagLootOrder()
  if combat()then return end
  local p=ns.Preferences()
  local current=p.bagLootOrder or "name"
  for index,order in ipairs(lootOrders)do if order==current then p.bagLootOrder=lootOrders[index%#lootOrders+1];break end end
  ns.RenderBags()
end
local function categorizedSections(normal)
  local groups={}
  for _,name in ipairs({"Épinglés · emplacements réservés","Quêtes","Objets liés","Butin","Mauvaise qualité","Places libres"})do
    groups[#groups+1]={name=name,capacity=0,free=0,slots={},category=true}
  end
  local pins=ns.BagPins()
  local metadata={}
  for _,bag in ipairs(normal)do for _,slot in ipairs(bag.slots)do
    local info=slot.info;local id=info and info.itemID
    local name,quality,classID,subclass
    if id then
      if C_Item and C_Item.GetItemInfo then local n,_,q=C_Item.GetItemInfo(id);name,quality=n,q end
      if C_Item and C_Item.GetItemInfoInstant then local _,_,_,_,_,c,s=C_Item.GetItemInfoInstant(id);classID,subclass=c,s end
    end
    quality=info and info.quality or quality
    local quest=info and info.isQuestItem
    if id and C_Container.GetContainerItemQuestInfo then
      local q=C_Container.GetContainerItemQuestInfo(slot.bag,slot.slot)
      quest=quest or (q and (q.isQuestItem or (type(q.questID)=="number" and q.questID>0)))
    end
    local category=pins[slot.bag..":"..slot.slot] and 1 or not id and 6 or (quest or classID==12) and 2 or (info and info.isBound==true)and 3 or quality==0 and 5 or 4
    local group=groups[category];group.slots[#group.slots+1]=slot;group.capacity=group.capacity+1
    if not id then group.free=group.free+1 end
    metadata[slot]={name=(name or (info and info.hyperlink) or tostring(id or "")):lower(),quality=quality or -1,classID=classID or 999,subclass=subclass or 999}
  end end
  local order=ns.Preferences().bagLootOrder or "name"
  local function compare(a,b)
    local x,y=metadata[a],metadata[b]
    if order=="quality" and x.quality~=y.quality then return x.quality>y.quality end
    if order=="type" then
      if x.classID~=y.classID then return x.classID<y.classID end
      if x.subclass~=y.subclass then return x.subclass<y.subclass end
    end
    if x.name~=y.name then return x.name<y.name end
    return a.bag==b.bag and a.slot<b.slot or a.bag<b.bag
  end
  for index=2,5 do table.sort(groups[index].slots,compare)end
  local result={};for _,group in ipairs(groups)do if group.capacity>0 then result[#result+1]=group end end
  return result
end
function ns.BagLayout(snapshot, mode)
  local sections, normal, reagent, specialized, keys = {}, {}, {}, {}, {}
  for _, bag in ipairs(snapshot.bags) do
    if bag.keyring then keys[#keys+1]=bag elseif bag.reagent then reagent[#reagent+1]=bag elseif bag.specialty then specialized[#specialized+1]=bag else normal[#normal+1]=bag end
  end
  if ns.Preferences().bagCategories then sections=categorizedSections(normal)
  elseif mode~="separate" and #normal>0 then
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
  for _,bag in ipairs(specialized)do
    sections[#sections+1]={name=specialtyNames[bag.specialty]or bag.name,capacity=bag.capacity,free=bag.free,slots=bag.slots,specialty=bag.specialty}
  end
  for _,bag in ipairs(keys)do sections[#sections+1]=bag end
  local layout={sections={},cells={},height=1}; local normalY,reagentY=0,0
  for _,section in ipairs(sections) do
    local right=section.reagent or section.specialty or section.keyring
    local columns=right and 4 or 10
    local x=right and 424 or 4
    local y=right and reagentY or normalY
    local headerHeight=section.category and 26 or 42
    layout.sections[#layout.sections+1]={name=section.name,x=x,y=y,width=columns*40-4,capacity=section.capacity,free=section.free,reagent=section.reagent,specialty=section.specialty,keyring=section.keyring,category=section.category}
    for index,slot in ipairs(section.slots) do
      layout.cells[#layout.cells+1]={slot=slot,x=x+((index-1)%columns)*40,y=y+headerHeight+math.floor((index-1)/columns)*40}
    end
    local bottom=y+headerHeight+math.ceil(section.capacity/columns)*40+12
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
local function transferContext()
  for _,name in ipairs({"MerchantFrame","BankFrame","GuildBankFrame","MailFrame","SendMailFrame","TradeFrame","AuctionFrame","AuctionHouseFrame","ItemSocketingFrame"})do
    local frame=_G[name]
    -- IsShown describes this frame only: SendMailFrame can remain shown while
    -- its MailFrame parent is hidden. Such a stale child is not a transfer UI.
    local visible=frame and frame.IsShown and frame:IsShown()
    local parent=visible and frame.GetParent and frame:GetParent()
    while visible and parent do
      if parent.IsShown and not parent:IsShown()then visible=false;break end
      parent=parent.GetParent and parent:GetParent()
    end
    if visible then return true end
  end
  return false
end
function ns.TryBagSplit(item,button)
  if button~="LeftButton" or not IsModifiedClick or not IsModifiedClick("SPLITSTACK")then return end
  local debug={at=GetServerTime(),version=ns.Version,bag=item:GetBagID(),slot=item:GetID()}
  ns.Private().bagSplitDebug=debug
  local function blocked(reason)debug.result=reason end
  if combat()then return blocked("combat")end
  if CursorHasItem and CursorHasItem()then return blocked("curseur occupé")end
  local chat=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
  if chat and chat.HasFocus and chat:HasFocus()then return blocked("saisie du chat")end
  if not StackSplitFrame or not StackSplitFrame.OpenStackSplitFrame or not C_Container.SplitContainerItem then return blocked("API de division indisponible")end
  local info=C_Container.GetContainerItemInfo(item:GetBagID(),item:GetID())
  if not info then return blocked("case vide")end
  debug.itemID=info.itemID;debug.count=info.stackCount
  if info.isLocked then return blocked("pile verrouillée")end
  if (info.stackCount or 0)<2 then return blocked("pile non divisible")end
  if StackSplitFrame.owner==item and StackSplitFrame:IsShown()then debug.result="déjà ouverte";return true end
  local bag,slot,itemID=item:GetBagID(),item:GetID(),info.itemID
  item.SplitStack=function(self,count)
    local current=C_Container.GetContainerItemInfo(bag,slot)
    -- The native quantity dialog allows the whole stack. Recheck the item,
    -- too: sorting or moving an item while the dialog is open must not split
    -- whatever has since replaced it in this slot.
    if not combat() and self:GetBagID()==bag and self:GetID()==slot and current and current.itemID==itemID and not current.isLocked and type(count)=="number" and count==math.floor(count) and count>0 and count<=(current.stackCount or 0) and not(CursorHasItem and CursorHasItem())then
      C_Container.SplitContainerItem(bag,slot,count)
    end
  end
  StackSplitFrame:OpenStackSplitFrame(info.stackCount,item,"BOTTOMRIGHT","TOPRIGHT")
  -- Our inventory is a DIALOG; keep the quantity popup above it.
  if StackSplitFrame.SetFrameStrata then StackSplitFrame:SetFrameStrata("FULLSCREEN_DIALOG")end
  debug.result="ouverture demandée"
  debug.shown=StackSplitFrame:IsShown()
  debug.visible=StackSplitFrame.IsVisible and StackSplitFrame:IsVisible() or nil
  return true
end
-- Forever turned these former off-hand items into weapon imbues. Their
-- inherited armor classification (or an incomplete item cache) must not send
-- them back through the insecure native Lua click handler on our bag slots.
local firestones={[1254]=true,[13699]=true,[13700]=true,[13701]=true}
-- These trade goods have an on-use conversion in both directions. Item spell
-- data may not be cached yet; never fall back to the insecure native use path
-- just because GetItemSpell temporarily returns nil. Ordinary dust stays native.
local convertibleEssences={
  [10938]=true,[10939]=true, -- magic
  [10998]=true,[11082]=true, -- astral
  [11134]=true,[11135]=true, -- mystic
  [11174]=true,[11175]=true, -- nether
  [16202]=true,[16203]=true, -- eternal
}
local function updateUseAction(item,info)
  -- Le script OnClick natif, sur une case créée par un addon, ne constitue
  -- pas une voie sécurisée pour utiliser tous les objets sur Forever.
  -- Seul le clic droit simple passe par SecureActionButtonTemplate.
  local usable=false
  if info and info.itemID then
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if get then
      local _,_,_,_,_,classID=get(info.itemID)
      -- Consommables, recettes, objets de quête et divers (caisses, commissions,
      -- pierre de foyer...). Ne pas détourner les clics d'équipement ordinaire.
      usable=classID==0 or classID==9 or classID==12 or classID==15
    end
    usable=usable or info.hasLoot==true or firestones[info.itemID]==true or convertibleEssences[info.itemID]==true
    local spell=C_Item and C_Item.GetItemSpell or GetItemSpell
    local equippable=C_Item and C_Item.IsEquippableItem or IsEquippableItem
    if not usable and spell and equippable and equippable(info.itemID)==false then usable=spell(info.itemID)~=nil end
  end
  -- Les contextes de transfert doivent garder leur script natif : vendre,
  -- déposer, joindre au courrier ou échanger au lieu d'utiliser l'objet.
  if transferContext()then usable=false end
  if not usable then if item.useAction then item.useAction:Hide()end;return end
  local action=item.useAction
  if not action then
    action=CreateFrame("Button",item:GetName().."UseAction",item,"SecureActionButtonTemplate")
    action:SetSize(36,36);action:SetPoint("CENTER",item,"CENTER",0,0)
    action:RegisterForClicks("RightButtonUp")
    action:SetPassThroughButtons("LeftButton","MiddleButton")
    action:SetAttribute("type2","item")
    action:SetAttribute("useOnKeyDown",false)
    action:SetAttribute("shift-type2","")
    action:SetAttribute("ctrl-type2","")
    action:SetAttribute("alt-type2","")
    action:HookScript("OnMouseUp",function(_,button)ns.TryBagSplit(item,button)end)
    action:SetScript("OnEnter",function()
      local enter=item:GetScript("OnEnter");if enter then enter(item)end
    end)
    action:SetScript("OnLeave",function()
      local leave=item:GetScript("OnLeave");if leave then leave(item)elseif GameTooltip then GameTooltip:Hide()end
    end)
    item.useAction=action
  end
  -- Cibler la case, pas le nom ou l'ID : deux recettes identiques peuvent
  -- occuper des cases différentes. Ne jamais modifier ces attributs en combat.
  action:SetAttribute("item2",item:GetBagID().." "..item:GetID())
  action:Show()
end
local function prepareCombatUse(item)
  -- Prepare every real slot, including empty/uncached slots, before lockdown.
  -- The game controls visibility; no Lua use call or protected reconfiguration
  -- is attempted when combat starts or the contents change during combat.
  if item.combatUseAction or type(RegisterStateDriver)~="function"then return end
  local action=CreateFrame("Button",item:GetName().."CombatUse",item,"SecureActionButtonTemplate")
  action:SetSize(36,36);action:SetPoint("CENTER",item,"CENTER",0,0)
  if action.SetFrameLevel and item.GetFrameLevel then action:SetFrameLevel(item:GetFrameLevel()+30)end
  action:RegisterForClicks("RightButtonUp");action:SetPassThroughButtons("LeftButton","MiddleButton")
  action:SetAttribute("type2","item");action:SetAttribute("item2",item:GetBagID().." "..item:GetID());action:SetAttribute("useOnKeyDown",false)
  action:SetAttribute("shift-type2","");action:SetAttribute("ctrl-type2","");action:SetAttribute("alt-type2","")
  action:HookScript("OnMouseUp",function(_,button)
    ns.Private().bagLastCombatClick={at=GetServerTime(),bag=item:GetBagID(),slot=item:GetID(),button=button,pinMode=ns.BagPinMode==true,version=ns.Version}
  end)
  action:SetScript("OnEnter",function()local enter=item:GetScript("OnEnter");if enter then enter(item)end end)
  action:SetScript("OnLeave",function()local leave=item:GetScript("OnLeave");if leave then leave(item)elseif GameTooltip then GameTooltip:Hide()end end)
  action:Hide();RegisterStateDriver(action,"visibility","[combat]show;hide");item.combatUseAction=action
end
local function updatePinAction(item,bag,slot)
  if not item.pinMark then
    item.pinMark=item:CreateTexture(nil,"OVERLAY")
    item.pinMark:SetTexture("Interface\\Buttons\\LockButton-Locked-Up")
    item.pinMark:SetSize(14,14);item.pinMark:SetPoint("TOPLEFT",0,0)
    local overlay=CreateFrame("Button",nil,item)
    overlay:SetSize(36,36);overlay:SetPoint("CENTER",item,"CENTER",0,0)
    if overlay.SetFrameLevel and item.GetFrameLevel then overlay:SetFrameLevel(item:GetFrameLevel()+20)end
    overlay:RegisterForClicks("LeftButtonUp");overlay:SetPassThroughButtons("RightButton","MiddleButton");overlay:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    overlay:SetScript("OnClick",function()ns.ToggleBagPin(bag,slot)end)
    overlay:SetScript("OnEnter",function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
      GameTooltip:AddLine(ns.BagPins()[bag..":"..slot] and "Libérer cet emplacement" or "Épingler cet emplacement",1,0.82,0.35)
      GameTooltip:AddLine("Cette case reste réservée, même vide. Désactivez le mode épinglage pour utiliser les objets.",1,1,1,true)
      GameTooltip:Show()
    end)
    overlay:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
    item.pinAction=overlay
  end
  item.pinMark:SetShown(ns.BagPins()[bag..":"..slot]==true)
  item.pinAction:SetShown(ns.BagPinMode==true)
  local rule=ns.BagPinMode and "[combat]hide;show"or "hide"
  if RegisterStateDriver and item.pinAction.pinRule~=rule then RegisterStateDriver(item.pinAction,"visibility",rule);item.pinAction.pinRule=rule end
end
local function render()
  if not ContainerFrameItemButtonMixin or type(ContainerFrameItemButtonMixin.Initialize)~="function" then error("Boutons natifs de conteneur indisponibles") end
  local snapshot = ns.BagSnapshot()
  panel.count:SetText(snapshot.free.." / "..snapshot.capacity.." cases libres")
  local query = panel.search:GetText():lower()
  local mode=ns.Preferences().bagMode or "combined"
  local layout=ns.BagLayout(snapshot,mode)
  if ns.FitBagWindow then ns.FitBagWindow(layout.height) end
  panel.money:ClearAllPoints();panel.money:SetPoint("TOPLEFT",424,-layout.moneyY)
  panel.money:SetText(ns.CoinText(GetMoney and GetMoney() or 0))
  local organized=ns.Preferences().bagCategories or ns.HasBagPins()
  panel.sort:SetEnabled(not combat() and (organized or (C_Container and type(C_Container.SortBags)=="function")))
  panel.pin:SetEnabled(not combat())
  panel.pin:SetAlpha(1)
  panel.pin:SetBackdropColor(ns.BagPinMode and .35 or .10,ns.BagPinMode and .22 or .12,.07,1)
  panel.pin:SetBackdropBorderColor(1,ns.BagPinMode and .85 or .62,.15,1)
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
    local title=section.name=="Épinglés · emplacements réservés"and "Épinglés"or ns.Text(section.name)
    header:SetText(section.category and(title.."  |cff9ba9bd"..section.free.." / "..section.capacity.." libres|r")or section.keyring and ("Trousseau\n|cff9ba9bd"..section.capacity.." clé(s)|r") or (section.reagent and "Composants" or title).."\n|cff9ba9bd"..section.free.." / "..section.capacity.." cases libres|r");header:Show()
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
        local modified=item.OnModifiedClick
        item.OnModifiedClick=function(self,button)
          if ns.TryBagSplit(self,button)then return end
          if modified then return modified(self,button)end
        end
        item:HookScript("OnClick",function(self,button)ns.TryBagSplit(self,button)end)
        item:SetSize(36,36)
        group.buttons[slot.slot] = item
      end
      updateButton(item,slot.info)
      updateUseAction(item,slot.info)
      updatePinAction(item,bag.bag,slot.slot)
      prepareCombatUse(item)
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
    widgets.status("Combat : clic droit sécurisé ; classement et contenu affiché actualisés après le combat.",false)
    return
  end
  local ok, err = pcall(render)
  ns.BagRenderError = not ok and tostring(err) or nil
  if not ok then
    ns.Private().bagDiagnostic = tostring(err)
    if ns.RecordBug then pcall(ns.RecordBug,{event="Erreur des sacs",action="Afficher les sacs",message=tostring(err),combat=combat()})end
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
  resetBagRequests(false)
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
  local p=ns.Preferences();p.bagMode=mode=="separate" and "separate" or "combined"
  ns.RenderBags()
end
function ns.SetBagReplacement(value)
  if combat() then return end
  local p=ns.Preferences();p.replaceBags=value==true
  ns.UpdateBagBindings()
  if value and ns.IsBagWindowShown() then ns.CloseNativeBags()end
end
function ns.CreateBagPanel(parent, helpers)
  panel, widgets = parent, helpers
  panel.groups = {}
  helpers.label(panel,"Recherche",0,-5,75)
  panel.search = helpers.edit(panel,88,0,320,100)
  panel.search:SetScript("OnTextChanged",function() if ns.IsBagWindowShown and ns.IsBagWindowShown() then ns.RenderBags() end end)
  ns.SearchClear(panel.search)
  panel.native=helpers.button(panel,"Sacs Blizzard",430,0,180,ns.OpenNativeBags)
  panel.count = helpers.label(panel,"",0,-36,380,"GameFontHighlightSmall")
  panel.sort=CreateFrame("Button","DeliriumBankSortBags",panel)
  panel.sort:SetSize(26,26);panel.sort:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
  local sortIcon=panel.sort:CreateTexture(nil,"ARTWORK");sortIcon:SetPoint("TOPLEFT",2,-2);sortIcon:SetSize(22,22);sortIcon:SetAtlas("bags-button-autosort-up")
  panel.sort:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  panel.sort:SetScript("OnClick",function()
    if combat()then return end
    if ns.Preferences().bagCategories or ns.HasBagPins() then ns.SetBagCategories(true);ns.RenderBags();return end
    if combat() or not C_Container or type(C_Container.SortBags)~="function" then return end
    local ok,err=pcall(C_Container.SortBags)
    if not ok then ns.Private().bagDiagnostic=tostring(err);widgets.status("Tri des sacs indisponible.",true) end
  end)
  panel.sort:SetScript("OnEnter",function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_LEFT")
    local visual=ns.Preferences().bagCategories or ns.HasBagPins()
    GameTooltip:AddLine(visual and "Classer l’affichage par catégories" or "Ranger les sacs avec Blizzard",1,0.82,0.35)
    GameTooltip:AddLine(visual and "Les objets restent dans leurs cases réelles. Les emplacements épinglés sont conservés." or "Déplace réellement les objets. Épinglez vos cases habituelles pour passer au classement visuel.",1,1,1,true)
    GameTooltip:Show()
  end)
  panel.pin=CreateFrame("Button","DeliriumBankPinSlots",panel,"BackdropTemplate")
  panel.pin:SetSize(44,38);panel.pin:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
  panel.pin:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10})
  local pin=panel.pin:CreateTexture(nil,"ARTWORK");pin:SetTexture("Interface\\Buttons\\LockButton-Locked-Up");pin:SetSize(40,40);pin:SetPoint("CENTER")
  panel.pin:SetScript("OnClick",function()ns.SetBagPinMode(not ns.BagPinMode)end)
  panel.pin:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_LEFT");GameTooltip:AddLine(ns.BagPinMode and "Terminer l’épinglage" or "Épingler des emplacements",1,0.82,0.35);GameTooltip:AddLine("Activez, cliquez sur les cases à réserver, puis désactivez le cadenas. Le tri Blizzard est bloqué tant que des cases sont épinglées.",1,1,1,true);GameTooltip:Show()end end)
  panel.pin:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  panel.scroll = helpers.scroll(panel,"DeliriumBankLiveBagsScroll",-58,350)
  panel.money=helpers.label(panel.scroll.content,"",424,0,164,"GameFontHighlightSmall")
end
function ns.ResizeBagPanel(width,height)
  if not panel or combat() then return end
  local searchWidth=width-88-140-24-94
  panel.search:SetWidth(searchWidth)
  panel.native:ClearAllPoints();panel.native:SetPoint("TOPLEFT",88+searchWidth+12,0);panel.native:SetWidth(140)
  panel.sort:ClearAllPoints();panel.sort:SetPoint("TOPRIGHT",panel,"TOPRIGHT",0,0)
  panel.pin:ClearAllPoints();panel.pin:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-34,0)
  panel.count:SetWidth(width)
  panel.scroll:SetSize(width-24,math.max(90,height-66));panel.scroll.content:SetWidth(width-30)
end
local function request(action, bag)
  traceBagClick("native-request",{action=action,bag=type(bag)=="number" and bag or nil,bypass=bypass==true,manualNative=manualNative==true})
  -- Échap et les panneaux natifs ferment aussi les sacs Blizzard.
  -- Cela ne constitue pas un geste de fermeture de la fenêtre Délirium.
  if action=="close" then return end
  if mouseIntent or bypass or manualNative or not enabled() or combat() or (type(bag)=="number" and (bag<0 or bag>5)) then return end
  -- Les hooks s'exécutent au retour : l'appel englobant arrive en dernier.
  -- OpenAllBags peut appeler ToggleBackpack/ToggleBag en interne ; son
  -- intention d'ouverture doit remplacer ces bascules intermédiaires.
  pending=action
  if ns._bagHookPending then return end
  local token={};ns._bagHookPending=token
  C_Timer.After(0,function()
    if ns._bagHookPending~=token then return end
    local wanted=guildOpening and "open" or pending
    pending=nil;guildOpening=nil;ns._bagHookPending=nil
    if bypass or manualNative or not enabled() or combat() or not ns.OpenBagWindow then return end
    -- Un clic/B de fermeture annule les anciennes demandes. Les restaurations
    -- tardives ne doivent jamais transformer ce clic en nouvelle ouverture.
    if userClosed and wanted=="open" then ns.CloseNativeBags();return end
    if wanted=="toggle"then userClosed=false end
    if wanted=="toggle" then
      -- Une bascule native qui vient d'afficher ses cadres est une ouverture,
      -- même si Délirium était déjà visible (boutons de sacs, Offhand).
      for _,frame in ipairs(nativeBagFrames())do
        if frame:IsShown()then wanted="open";break end
      end
    end
    if wanted=="close" then ns.CloseBagWindow(false); return end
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
  ns.InstallOffhandBagCompatibility()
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
  end
  bindingOwner:SetAttribute("replace-bags",enabled() and not ns.BagRenderError)
  -- Les boutons natifs ne sont pas explicitement protégés : un wrapper
  -- SecureHandler peut y être installé sans jamais exécuter son pré-script.
  -- Observer le vrai geste sans remplacer les scripts ni ajouter d'overlay.
  for button in pairs(bagBarButtons())do
    if not wrappedBagButtons[button] and button.HookScript then
      button:HookScript("OnMouseDown",function(self,mouse)
        mouseIntent=nil
        if mouse~="LeftButton" or not enabled() or combat() or ns.BagRenderError
          or (CursorHasItem and CursorHasItem())
          or (IsShiftKeyDown and IsShiftKeyDown())
          or (IsControlKeyDown and IsControlKeyDown())
          or (IsAltKeyDown and IsAltKeyDown()) then return end
        local intent={button=self,open=not ns.IsBagWindowShown()}
        mouseIntent=intent
        traceBagClick("mouse-down",{name=self:GetName(),open=intent.open})
        -- Un glisser-déposer n'émet pas nécessairement OnClick.
        C_Timer.After(0.5,function()if mouseIntent==intent then mouseIntent=nil end end)
      end)
      button:HookScript("OnClick",function(self,mouse,down)
        if down then return end
        local intent=mouseIntent;mouseIntent=nil
        if not intent or intent.button~=self or mouse~="LeftButton" or combat()
          or not enabled() or ns.BagRenderError then return end
        resetBagRequests(not intent.open)
        manualNative=nil
        ns.CloseNativeBags()
        if intent.open then ns.OpenBagWindow()else ns.CloseBagWindow()end
        traceBagClick("icon-toggle",{name=self:GetName(),open=intent.open,windowShown=ns.IsBagWindowShown()})
        C_Timer.After(0.3,function()ns.Private().bagClickAfter=ns.CaptureBagDebug()end)
      end)
      wrappedBagButtons[button]=true
      installedBagHandlers[button]=button:GetScript("OnClick")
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
function ns.CaptureBagDebug()
  local d={version=ns.Version,at=GetServerTime(),combat=combat(),replacement=enabled(),manualNative=manualNative==true,renderError=ns.BagRenderError,buttons={},native={}}
  if bindingOwner and bindingOwner.GetAttribute then
    d.bindingEnabled=bindingOwner:GetAttribute("replace-bags")
    d.bindingCombat=bindingOwner:GetAttribute("state-combat")
  end
  for button in pairs(bagBarButtons())do
    d.buttons[#d.buttons+1]={name=button.GetName and button:GetName() or "anonyme",wrapped=wrappedBagButtons[button]==true,handlerIntact=button:GetScript("OnClick")==installedBagHandlers[button],shown=button:IsShown()}
  end
  for _,frame in ipairs(nativeBagFrames())do d.native[#d.native+1]={name=frame.GetName and frame:GetName() or "anonyme",shown=frame:IsShown()}end
  d.windowShown=ns.WindowShown and ns.WindowShown() or false
  d.split=ns.Private().bagSplitDebug
  d.offhandCompatibility=ns.OffhandBagCompatibility==true
  if type(Offhand)=="table" and type(Offhand.HasCustomBagAddon)=="function"then
    local ok,value=pcall(Offhand.HasCustomBagAddon);if ok then d.offhandCustomBags=value end
  end
  ns.Private().bagDebug=d
  return d
end
SLASH_DELIRIUMBAGDEBUG1="/deliriumdebugsacs"
SlashCmdList.DELIRIUMBAGDEBUG=function()
  local d=ns.CaptureBagDebug()
  print("Délirium "..d.version.." : diagnostic local prêt ; /reload pour l’enregistrer.")
  if d.split then print("Division : "..tostring(d.split.result).." · fenêtre affichée : "..tostring(d.split.shown))
  else print("Division : aucun Maj-clic reçu par le gestionnaire depuis le chargement.")end
  local error=ns.Private().bagSecurityError
  if error then
    print("Dernier blocage : "..tostring(error.action).." · version "..tostring(error.version or "inconnue").." · "..(error.combat and "en combat" or "hors combat"))
    print("Contexte : "..table.concat(error.panels or {},", "))
  else print("Aucun blocage Délirium enregistré.")end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","UPDATE_BINDINGS","CURSOR_CHANGED","ADDON_LOADED","BAG_UPDATE_DELAYED","ITEM_LOCK_CHANGED","BAG_UPDATE_COOLDOWN","PLAYER_MONEY","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","MERCHANT_SHOW","MERCHANT_CLOSED","GET_ITEM_INFO_RECEIVED","GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED","PLAYER_INTERACTION_MANAGER_FRAME_SHOW"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(_,event,interaction)
  if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" or event=="ADDON_LOADED" or event=="UPDATE_BINDINGS" then ns.InstallBagHooks();ns.UpdateBagBindings()
  elseif event=="CURSOR_CHANGED" then ns.UpdateBagBindings()
  elseif event=="GUILDBANKFRAME_OPENED" or (event=="PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and Enum and Enum.PlayerInteractionType and interaction==Enum.PlayerInteractionType.GuildBanker) then
    if enabled() and not combat() then
      resetBagRequests(false)
      nativeOwner=GuildBankFrame;guildOpening=true;ns.InstallBagHooks();request("open")
    end
  elseif event=="GUILDBANKFRAME_CLOSED" then
    guildOpening=nil
    if ns._bagHookPending then pending="close"end
    nativeOwner=nil
  elseif event=="PLAYER_REGEN_DISABLED" then
    if ns.Preferences().keepOpenInCombat then return end
    if ns.IsBagWindowShown and ns.IsBagWindowShown() and not ns.CloseBagWindow() then
      widgets.status("Combat : disposition figée. Les sacs Blizzard restent accessibles par leur raccourci habituel.",true)
    end
  else
    if event=="PLAYER_REGEN_ENABLED" then ns.UpdateBagBindings() end
    if ns.IsBagWindowShown and ns.IsBagWindowShown() then ns.RenderBags() end
  end
end)
ns.InstallBagHooks()
-- Les scripts de transfert peuvent changer sans modification du contenu des
-- sacs. Actualiser après que le panneau natif a terminé son affichage.
local contextEvents=CreateFrame("Frame")
for _,event in ipairs({"BANKFRAME_OPENED","BANKFRAME_CLOSED","GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED","MAIL_SHOW","MAIL_CLOSED","TRADE_SHOW","TRADE_CLOSED","MERCHANT_SHOW","MERCHANT_CLOSED","AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","SOCKET_INFO_UPDATE","SOCKET_INFO_CLOSE","TRADE_SKILL_SHOW","CRAFT_SHOW","PLAYER_INTERACTION_MANAGER_FRAME_SHOW","PLAYER_INTERACTION_MANAGER_FRAME_HIDE"})do pcall(contextEvents.RegisterEvent,contextEvents,event)end
contextEvents:SetScript("OnEvent",function(_,event)
  if not combat() and (event=="BANKFRAME_OPENED" or event=="MAIL_SHOW" or event=="TRADE_SHOW" or event=="MERCHANT_SHOW" or event=="AUCTION_HOUSE_SHOW" or event=="TRADE_SKILL_SHOW" or event=="CRAFT_SHOW")then
    resetBagRequests(false)
  end
  C_Timer.After(0,function()if ns.IsBagWindowShown and ns.IsBagWindowShown()then ns.RenderBags()end end)
end)
local debugEvents=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGOUT","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"})do debugEvents:RegisterEvent(event)end
debugEvents:SetScript("OnEvent",function(_,event,addon,action)
  if event=="PLAYER_LOGOUT"then pcall(ns.CaptureBagDebug)
  elseif addon=="DeliriumBank"then
    -- Preserve the refusal itself before querying any UI state. Never retry a
    -- forbidden operation or suppress Blizzard's warning from this handler.
    local private=ns.Private()
    local error={event=event,action=tostring(action),at=GetServerTime(),version=ns.Version,combat=combat(),panels={}}
    private.bagSecurityError=error
    for _,name in ipairs({"BankFrame","GuildBankFrame","MerchantFrame","MailFrame","TradeFrame","AuctionHouseFrame","TradeSkillFrame","CraftFrame","ProfessionsFrame","DeliriumBankWindow"})do
      local frame=_G[name]
      if frame and frame.IsShown and frame:IsShown()then error.panels[#error.panels+1]=name end
    end
    error.stack=debugstack and debugstack(2,20,20)or nil
    error.nativeRequests=ns.Copy(private.bagNativeRequests or {})
    error.clicks=ns.Copy(private.bagClickTrace or {})
    error.snapshot=ns.Copy(private.bagDebug or {})
    private.bagSecurityHistory=private.bagSecurityHistory or {}
    table.insert(private.bagSecurityHistory,error)
    while #private.bagSecurityHistory>10 do table.remove(private.bagSecurityHistory,1)end
    if ns.RecordBug then pcall(ns.RecordBug,error)end
    local signature=event..":"..tostring(action)
    if ns.lastSecurityNotice~=signature then
      ns.lastSecurityNotice=signature
      print("Délirium "..tostring(ns.Version).." : action refusée par le jeu : "..tostring(action)..". Diagnostic conservé ; /reload pour l’enregistrer.")
    end
  end
end)
