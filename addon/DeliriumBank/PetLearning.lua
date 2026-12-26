local _, ns = ...
ns = ns or DeliriumBankAPI
local plates, indexed, byID, ranks = {}, nil, {}, {}
local function hunter()return UnitClass and select(2,UnitClass("player"))=="HUNTER"end
function ns.SetPetLearningIcons(value)
  ns.Preferences().petLearningIcons=value==true
  ns.RefreshPetLearning()
end
function ns.PetLearningStatus()
  if not hunter()then return false,"Réservé aux chasseurs."end
  local data=TrainerSpellsHunterBeasts
  if type(data)~="table"or data.teacherSource~="petopia"or type(data.beasts)~="table"or type(data.abilities)~="table"then
    return false,"TrainerSpells Forever récent doit être installé et activé."
  end
  local store=TrainerSpells_Character
  if type(store)~="table"or not store.beastKnownExactRanks or type(store.beastKnown)~="table"then
    return false,"Ouvrez Dressage des bêtes pour initialiser les rangs appris dans TrainerSpells."
  end
  return true,"Source : TrainerSpells. Ouvrez Dressage des bêtes pour actualiser les rangs appris."
end
local function index()
  local data=TrainerSpellsHunterBeasts
  if indexed==data then return end
  indexed=data;byID={};ranks={}
  local trained={}
  for _,spells in pairs(TrainerSpellsBuiltin_HunterPet or {})do for id in pairs(spells)do trained[id]=true end end
  for _,ability in pairs(data.abilities)do
    local trainer=false
    for _,rank in ipairs(ability.ranks or {})do if trained[rank.spell]then trainer=true end end
    for _,rank in ipairs(ability.ranks or {})do ranks[rank.spell]={rank=rank.rank,trainer=trainer}end
  end
  for _,beast in ipairs(data.beasts)do byID[beast.id]=beast end
end
local function missing(spells)
  local result={}
  if not ns.PetLearningStatus()then return result end
  index()
  local known=TrainerSpells_Character.beastKnown
  local seen={}
  for _,spell in ipairs(spells or {})do
    local rank=ranks[spell];local learned=false
    -- A pet knowing a spell does not mean the hunter has learned it.
    for source,found in pairs(known)do
      if type(source)=="string"and source~="tamed"and not source:find("^pet:")and type(found)=="table"and found[spell]then learned=true end
    end
    if rank and not rank.trainer and not learned and not seen[spell]then
      seen[spell]=true;result[#result+1]={spell=spell,rank=rank.rank}
    end
  end
  table.sort(result,function(a,b)return a.spell<b.spell end)
  return result
end
function ns.MissingPetAbilities(id)
  if not ns.PetLearningStatus()then return {}end
  index()
  return missing(byID[id]and byID[id].spells)
end
function ns.CurrentPetLearningAbilities()
  if not ns.PetLearningStatus()or not UnitExists or not UnitExists("pet")then return {}end
  local spells={}
  local book=C_SpellBook
  local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  if book and book.HasPetSpells and book.GetSpellBookItemInfo and bank then
    for i=1,book.HasPetSpells()or 0 do
      local info=book.GetSpellBookItemInfo(i,bank)
      if info and type(info.spellID)=="number"then spells[#spells+1]=info.spellID end
    end
  elseif HasPetSpells and GetSpellBookItemInfo then
    for i=1,HasPetSpells()or 0 do
      local _,id=GetSpellBookItemInfo(i,BOOKTYPE_PET or "pet")
      if type(id)=="number"then spells[#spells+1]=id end
    end
  end
  return missing(spells)
end
local petIcons={}
local function updatePetPortrait()
  for _,icon in ipairs(petIcons)do icon:Hide()end
  -- Separate, non-secure frames: never change the pet frame or its click actions.
  if not ns.Preferences().petLearningIcons or not hunter()or not PetFrame then return end
  for i,row in ipairs(ns.CurrentPetLearningAbilities())do
    local icon=petIcons[i]
    if not icon then
      icon=CreateFrame("Frame",nil,UIParent);petIcons[i]=icon
      icon:SetSize(22,22)
      icon.texture=icon:CreateTexture(nil,"OVERLAY");icon.texture:SetAllPoints()
      icon.texture:SetTexCoord(.07,.93,.07,.93)
      icon:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(self.spell)
        GameTooltip:SetText((info and info.name or "Compétence").." · Rang "..self.rank)
        GameTooltip:AddLine("À apprendre par votre chasseur",1,.82,0)
        GameTooltip:AddLine("Faites utiliser cette compétence à votre familier. L’icône disparaît quand l’apprentissage est confirmé.",1,1,1,true)
        GameTooltip:Show()
      end)
      icon:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
    end
    icon.spell=row.spell;icon.rank=row.rank
    -- Happiness extends beyond PetFrame's rectangle on the Forever portrait.
    -- Anchor after it when exposed; otherwise reserve its width plus a gap.
    local happiness=PetFrameHappiness or PetFrame.Happiness or PetFrame.happiness
    local anchor=happiness or PetFrame
    local gap=happiness and 6 or 32
    icon:ClearAllPoints();icon:SetPoint("LEFT",anchor,"RIGHT",gap+(i-1)*25,0)
    local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(row.spell)
    icon.texture:SetTexture(info and info.iconID or 132164)
    icon:SetShown(PetFrame:IsShown())
  end
end
local function hide(plate)
  for _,icon in ipairs(plate and plate.deliriumPetLearning or {})do icon:Hide()end
end
local function update(unit)
  if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
  local plate=C_NamePlate.GetNamePlateForUnit(unit);if not plate then return end
  if plate.IsForbidden and plate:IsForbidden()then return end
  hide(plate);plates[unit]=plate
  if not ns.Preferences().petLearningIcons or not hunter()then return end
  if UnitIsPlayer(unit)or UnitIsDeadOrGhost(unit)or (UnitIsFriend and UnitIsFriend("player",unit))then return end
  local guid=UnitGUID(unit)
  if (issecretvalue and issecretvalue(guid))or type(guid)~="string"then return end
  local id=tonumber(guid:match("^Creature%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)%-"))
  local rows=ns.MissingPetAbilities(id)
  local anchor=plate.UnitFrame and (plate.UnitFrame.name or plate.UnitFrame.Name)or plate
  plate.deliriumPetLearning=plate.deliriumPetLearning or {}
  for i,row in ipairs(rows)do
    local icon=plate.deliriumPetLearning[i]
    if not icon then icon=plate:CreateTexture(nil,"OVERLAY");plate.deliriumPetLearning[i]=icon end
    local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(row.spell)
    icon:ClearAllPoints();icon:SetPoint("RIGHT",anchor,"LEFT",-4-(i-1)*17,0);icon:SetSize(16,16)
    icon:SetTexture(info and info.iconID or 132164);icon:SetTexCoord(.07,.93,.07,.93);icon:Show()
  end
end
function ns.RefreshPetLearning()
  ns.PetLearningError=nil
  local ok,err=pcall(updatePetPortrait);if not ok then ns.PetLearningError=tostring(err)end
  for unit,plate in pairs(plates)do
    hide(plate)
    local ok,err=pcall(update,unit);if not ok then ns.PetLearningError=tostring(err)end
  end
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _,plate in ipairs(C_NamePlate.GetNamePlates())do
      local unit=plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
      if unit then local ok,err=pcall(update,unit);if not ok then ns.PetLearningError=tostring(err)end end
    end
  end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","PLAYER_LOGIN","ADDON_LOADED","SPELLS_CHANGED","PET_BAR_UPDATE","UNIT_PET","CHAT_MSG_SYSTEM","UNIT_FLAGS","UNIT_FACTION","PLAYER_TARGET_CHANGED"})do
  if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event)then
    pcall(events.RegisterEvent,events,event)
  end
end
local pending
local function schedule()
  if pending then return end;pending=true
  C_Timer.After(.2,function()pending=nil;ns.RefreshPetLearning()end)
end
events:SetScript("OnEvent",function(_,event,unit)
  if event=="NAME_PLATE_UNIT_REMOVED"then hide(plates[unit]);plates[unit]=nil
  elseif event=="NAME_PLATE_UNIT_ADDED"or event=="UNIT_FLAGS"or event=="UNIT_FACTION"then
    local ok,err=pcall(update,unit);if not ok then ns.PetLearningError=tostring(err)end
    -- On Forever the plate/unit can finish initialization after the added event.
    -- Re-enumerate live plates rather than retaining an obsolete unit token.
    schedule()
  else schedule()end
end)
-- Some Forever nameplates are rebuilt again after the initial delayed refresh.
-- Keep only this optional visual module current; no protected action is invoked.
local elapsed=0
events:SetScript("OnUpdate",function(_,delta)
  if not hunter()or not ns.Preferences().petLearningIcons then elapsed=0;return end
  elapsed=elapsed+delta
  if elapsed<.5 then return end
  elapsed=0;ns.RefreshPetLearning()
end)
