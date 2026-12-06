local _, ns = ...
ns = ns or DeliriumBankAPI
local plates={}
local detailsFrame,pendingTooltip
local function hideDetails()pendingTooltip=nil;if detailsFrame then detailsFrame:Hide()end end
local function allowed()local p=ns.Private().preferences or {};return p.clothIcons==true or p.skinningIcons==true end
local function tooltipAllowed()local p=ns.Private().preferences or {};return (p.clothIcons and p.clothTooltip~=false) or (p.skinningIcons and p.skinningTooltip~=false) end
function ns.SkinningMinimum()
  return math.max(0,math.min(100,tonumber((ns.Private().preferences or {}).skinningMinimum) or 0))
end
function ns.SetSkinningMinimum(value)
  local number=tonumber((tostring(value):gsub(",",".")))
  if not number or number~=number or number<0 or number>100 then return nil,"Indiquez un pourcentage entre 0 et 100." end
  local p=ns.Private();p.preferences=p.preferences or {};p.preferences.skinningMinimum=number
  local ok,err=pcall(ns.RefreshClothIcons);if not ok then ns.ClothError=tostring(err)end
  return true
end
function ns.SetSkinningIcons(value)
  local p=ns.Private();p.preferences=p.preferences or {};p.preferences.skinningIcons=value==true
  local ok,err=pcall(ns.RefreshClothIcons);if not ok then ns.ClothError=tostring(err)end
end
function ns.SetSkinningTooltip(value)
  local p=ns.Private();p.preferences=p.preferences or {};p.preferences.skinningTooltip=value==true
  hideDetails()
end
local function lootRows(id,forTooltip)
  local p=ns.Private().preferences or {};local result={}
  local function append(data,active,tooltip,minimum,kind)
    if not active or (forTooltip and tooltip==false) then return end
    for _,row in ipairs((data or {})[id] or {})do
      if forTooltip or minimum==0 or (type(row[2])=="number" and row[2]>0 and row[2]>=minimum*100)then
        result[#result+1]={row[1],row[2],kind}
      end
    end
  end
  append(ns.ClothData,p.clothIcons,p.clothTooltip,ns.ClothMinimum(),"cloth")
  append(ns.SkinningData,p.skinningIcons,p.skinningTooltip,ns.SkinningMinimum(),"skin")
  return result
end
function ns.SetClothTooltip(value)
  local private=ns.Private();private.preferences=private.preferences or {};private.preferences.clothTooltip=value==true
  if not value then hideDetails()end
end
function ns.ClothMinimum()
  return math.max(0,math.min(100,tonumber((ns.Private().preferences or {}).clothMinimum) or 0))
end
function ns.SetClothMinimum(value)
  local number=tonumber((tostring(value):gsub(",",".")))
  if not number or number~=number or number<0 or number>100 then return nil,"Indiquez un pourcentage entre 0 et 100." end
  local private=ns.Private();private.preferences=private.preferences or {};private.preferences.clothMinimum=number
  local ok,err=pcall(ns.RefreshClothIcons);if not ok then ns.ClothError=tostring(err)end
  return true
end
local function npcID(guid)
  if type(guid)~="string" then return end
  local kind,id=guid:match("^([^-]+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)%-")
  if kind=="Creature" or kind=="Vehicle" then return tonumber(id)end
end
local function hide(plate)
  if plate and plate.deliriumCloth then for _,icon in ipairs(plate.deliriumCloth)do icon:Hide()end end
end
local function update(unit)
  if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
  local plate=C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  if plate.IsForbidden and plate:IsForbidden() then return end
  hide(plate);plates[unit]=plate
  if not allowed() then return end
  if not UnitCanAttack("player",unit) or UnitIsDeadOrGhost(unit) or UnitIsPlayer(unit) then return end
  local rows=lootRows(npcID(UnitGUID(unit)),false)
  if #rows==0 then return end
  local anchor=plate.UnitFrame and (plate.UnitFrame.name or plate.UnitFrame.Name) or plate
  if not anchor then return end
  plate.deliriumCloth=plate.deliriumCloth or {}
  local index=0
  for _,row in ipairs(rows)do
    index=index+1
    local icon=plate.deliriumCloth[index]
    if not icon then icon=plate:CreateTexture(nil,"OVERLAY");plate.deliriumCloth[index]=icon end
    icon:ClearAllPoints();icon:SetPoint("LEFT",anchor,"RIGHT",4+(index-1)*15,0);icon:SetSize(14,14)
    icon:SetTexture(C_Item.GetItemIconByID(row[1]) or 134400);icon:SetTexCoord(0.07,0.93,0.07,0.93);icon:Show()
  end
end
local function safeUpdate(unit)
  local ok,err=pcall(update,unit)
  if not ok then ns.ClothError=tostring(err) end
end
function ns.RefreshClothIcons()
  if not tooltipAllowed() then hideDetails()end
  ns.ClothError=nil
  for unit,plate in pairs(plates)do
    if allowed() then safeUpdate(unit) else hide(plate)end
  end
  if allowed() and C_NamePlate and C_NamePlate.GetNamePlates then
    for _,plate in ipairs(C_NamePlate.GetNamePlates())do
      local unit=plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
      if unit then safeUpdate(unit)end
    end
  end
end
function ns.SetClothIcons(value)
  local private=ns.Private();private.preferences=private.preferences or {}
  private.preferences.clothIcons=value==true
  local ok,err=pcall(ns.RefreshClothIcons)
  if not ok then ns.ClothError=tostring(err)end
end
function ns.ClothStatus()
  if not (ns.Private().preferences or {}).clothIcons then return "Icônes de tissu : désactivées." end
  local get=C_CVar and C_CVar.GetCVar or GetCVar
  local names=get and get("nameplateShowEnemies")
  if names=="0" or names==false then return "Icônes activées, mais les barres de nom ennemies sont masquées.",true end
  return "Icônes de tissu : activées. Elles apparaissent sur les ennemis connus de la base."
end
function ns.ClothTargetStatus()
  local id=npcID(UnitGUID("target"))
  if not id then return "Ciblez une créature pour vérifier ses tissus possibles." end
  local rows=ns.ClothData[id]
  if not rows then return "Cible PNJ #"..id.." : aucun tissu répertorié dans la base." end
  return "Cible PNJ #"..id.." : "..#rows.." tissu(s) répertorié(s)."
end
function ns.ShowEnemyNameplates()
  if InCombatLockdown and InCombatLockdown() then return end
  local set=C_CVar and C_CVar.SetCVar or SetCVar
  if set then set("nameplateShowEnemies","1") end
  ns.RefreshClothIcons()
end
local clothNames={
  [2589]="Étoffe de lin",[2592]="Étoffe de laine",[4306]="Étoffe de soie",
  [4338]="Étoffe de tisse-mage",[14047]="Étoffe runique",[14256]="Étoffe corrompue",
  [3182]="Soie d’araignée",[4337]="Soie d’araignée épaisse",[10285]="Soie des ombres",
  [2318]="Cuir léger",[2319]="Cuir moyen",[4234]="Cuir lourd",[4304]="Cuir épais",[8170]="Cuir robuste",
  [2934]="Lanières de cuir déchirées",[783]="Peau légère",[4232]="Peau moyenne",[4235]="Peau lourde",[8169]="Peau épaisse",[8171]="Peau robuste",
}
function ns.ClothDropRate(rate)
  if type(rate)~="number" or rate<=0 then return "Taux inconnu" end
  return (string.format("%.2f %%",rate/100):gsub("%.",","))
end
function ns.AddClothTooltip(tooltip,data,expectedGuid)
  if detailsFrame then detailsFrame:Hide()end
  if not tooltipAllowed() or tooltip~=GameTooltip or not tooltip.GetUnit then return end
  if tooltip.IsForbidden and tooltip:IsForbidden() then return end
  local ok,_,unit=pcall(tooltip.GetUnit,tooltip)
  if not ok or not unit or (issecretvalue and issecretvalue(unit)) then return end
  if not UnitCanAttack("player",unit) or UnitIsPlayer(unit) then return end
  local guid=UnitGUID(unit)
  if issecretvalue and issecretvalue(guid) then return end
  if expectedGuid and guid~=expectedGuid then return end
  local rows=lootRows(npcID(guid),true)
  if #rows==0 then return end
  if not detailsFrame then
    detailsFrame=CreateFrame("Frame","DeliriumClothDetails",UIParent,"BackdropTemplate")
    detailsFrame:SetFrameStrata("TOOLTIP");detailsFrame:SetClampedToScreen(true);detailsFrame:EnableMouse(false)
    detailsFrame:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
    detailsFrame:SetBackdropColor(0.04,0.045,0.06,1);detailsFrame:SetBackdropBorderColor(0.6,0.45,0.2)
    detailsFrame.title=detailsFrame:CreateFontString(nil,"OVERLAY","GameFontNormal");detailsFrame.title:SetPoint("TOPLEFT",12,-12);detailsFrame.title:SetText("Tissus possibles · ForeverDB")
    detailsFrame.footer=detailsFrame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");detailsFrame.footer:SetJustifyH("LEFT");detailsFrame.footer:SetText("Taux de la base ; le butin peut varier sur Forever.")
    detailsFrame.rows={}
  end
  local hasCloth,hasSkin=false,false
  for _,row in ipairs(rows)do if row[3]=="skin" then hasSkin=true else hasCloth=true end end
  detailsFrame.title:SetText((hasCloth and hasSkin and "Tissus et dépeçage" or hasSkin and "Dépeçage possible" or "Tissus possibles").." · ForeverDB")
  local width=math.max(280,math.min(420,tooltip.GetWidth and tooltip:GetWidth() or 320))
  local height=64+#rows*22
  detailsFrame:SetSize(width,height);detailsFrame:ClearAllPoints()
  if tooltip.GetBottom and tooltip:GetBottom() and tooltip:GetBottom()<height+8 then
    detailsFrame:SetPoint("BOTTOMLEFT",tooltip,"TOPLEFT",0,3)
  else detailsFrame:SetPoint("TOPLEFT",tooltip,"BOTTOMLEFT",0,-3)end
  for index,record in ipairs(rows)do
    local line=detailsFrame.rows[index]
    if not line then
      line={name=detailsFrame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"),rate=detailsFrame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")}
      line.name:SetJustifyH("LEFT");line.rate:SetJustifyH("RIGHT");detailsFrame.rows[index]=line
    end
    local id,rate=record[1],record[2]
    local name=C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or clothNames[id] or ("Objet #"..id)
    local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or 134400
    line.name:ClearAllPoints();line.name:SetPoint("TOPLEFT",12,-34-(index-1)*22);line.name:SetWidth(width-116)
    line.rate:ClearAllPoints();line.rate:SetPoint("TOPRIGHT",-12,-34-(index-1)*22);line.rate:SetWidth(90)
    line.name:SetText("|T"..icon..":14:14|t "..(record[3]=="skin" and "Dépeçage : " or "")..ns.Text(name));line.rate:SetText(ns.ClothDropRate(rate));line.name:Show();line.rate:Show()
  end
  for index=#rows+1,#detailsFrame.rows do detailsFrame.rows[index].name:Hide();detailsFrame.rows[index].rate:Hide()end
  detailsFrame.footer:ClearAllPoints();detailsFrame.footer:SetPoint("TOPLEFT",12,-40-#rows*22);detailsFrame.footer:SetWidth(width-24)
  detailsFrame:Show()
end
local tooltipHooked
local function tooltipCallback(tooltip,data)
  if tooltip~=GameTooltip then return end
  hideDetails()
  if not tooltipAllowed() or not tooltip.GetUnit then return end
  local ok,_,unit=pcall(tooltip.GetUnit,tooltip)
  if not ok or not unit or (issecretvalue and issecretvalue(unit)) then return end
  local guid=UnitGUID(unit)
  if type(guid)~="string" or (issecretvalue and issecretvalue(guid)) then return end
  local pending={};pendingTooltip=pending
  C_Timer.After(0,function()
    if pendingTooltip~=pending or not tooltip:IsShown() then return end
    pendingTooltip=nil
    local success,err=pcall(ns.AddClothTooltip,tooltip,data,guid)
    if not success then ns.ClothError=tostring(err);hideDetails()end
  end)
end
local function installTooltip()
  if tooltipHooked or not GameTooltip then return end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit,tooltipCallback)
  elseif GameTooltip.HasScript and GameTooltip:HasScript("OnTooltipSetUnit") then
    GameTooltip:HookScript("OnTooltipSetUnit",tooltipCallback)
  else return end
  if GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipCleared",hideDetails)
    GameTooltip:HookScript("OnHide",hideDetails)
  end
  tooltipHooked=true
end
installTooltip()
local events=CreateFrame("Frame")
for _,event in ipairs({"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_FLAGS","UNIT_FACTION","GET_ITEM_INFO_RECEIVED","CVAR_UPDATE","PLAYER_TARGET_CHANGED","PLAYER_LOGIN","ADDON_LOADED"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(_,event,unit)
  if event=="PLAYER_LOGIN" or event=="ADDON_LOADED" then installTooltip()
  elseif event=="NAME_PLATE_UNIT_REMOVED" then hide(plates[unit]);plates[unit]=nil
  elseif event=="GET_ITEM_INFO_RECEIVED" then ns.RefreshClothIcons()
  elseif event=="CVAR_UPDATE" or event=="PLAYER_TARGET_CHANGED" then ns.RefreshClothIcons();if ns.RefreshUI then ns.RefreshUI()end
  elseif unit then safeUpdate(unit)end
end)
