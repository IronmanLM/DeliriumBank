local _, ns = ...
ns = ns or DeliriumBankAPI
local button
local function preferences()
  local private=ns.Private()
  private.preferences=private.preferences or {}
  return private.preferences
end
local function position(angle)
  -- Les gestionnaires de boutons peuvent déplacer l'icône dans leur propre tiroir.
  if not button or button:GetParent()~=Minimap then return end
  local radians=math.rad(angle)
  local x,y=math.cos(radians),math.sin(radians)
  if GetMinimapShape and GetMinimapShape()=="SQUARE" then
    local scale=math.max(math.abs(x),math.abs(y))
    x,y=x/scale,y/scale
  end
  button:ClearAllPoints()
  button:SetPoint("CENTER",Minimap,"CENTER",x*(Minimap:GetWidth()/2+8),y*(Minimap:GetHeight()/2+8))
end
local function drag(self)
  if self:GetParent()~=Minimap then return end
  local x,y=GetCursorPosition()
  local cx,cy=Minimap:GetCenter()
  if not cx or not cy then return end
  local scale=Minimap:GetEffectiveScale()
  x,y=x/scale-cx,y/scale-cy
  local angle=math.deg(math.atan2 and math.atan2(y,x) or math.atan(y,x))%360
  preferences().minimapAngle=angle
  position(angle)
end
local function initialize()
  if not Minimap then return end
  if button then position(tonumber(preferences().minimapAngle) or 225);return end
  button=CreateFrame("Button","DeliriumBankMinimapButton",Minimap)
  button:SetSize(31,31)
  button:SetFrameStrata("MEDIUM")
  button:RegisterForClicks("LeftButtonUp","RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon=button:CreateTexture(nil,"BACKGROUND")
  icon:SetTexture(133784)
  icon:SetSize(20,20)
  icon:SetPoint("CENTER",button,"CENTER",0,1)
  local border=button:CreateTexture(nil,"OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(54,54)
  border:SetPoint("TOPLEFT",button,"TOPLEFT",0,0)
  button:SetScript("OnEnter",function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_LEFT")
    GameTooltip:AddLine("Délirium Bank",1,0.82,0)
    GameTooltip:AddLine("Clic gauche : ouvrir / fermer",1,1,1)
    GameTooltip:AddLine("Clic droit : configuration",1,1,1)
    GameTooltip:AddLine("Glisser : déplacer l’icône",0.8,0.8,0.8)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  button:SetScript("OnClick",function(self,mouse)
    if self.dragging or self.suppressClick then return end
    if InCombatLockdown and InCombatLockdown() then
      print("Délirium : l’accès par la minicarte est disponible après le combat.")
      return
    end
    local window=DeliriumBankWindow
    if mouse=="RightButton" then ns.ToggleUI(4)
    elseif window and window:IsShown() then window:Hide()
    else ns.ToggleUI(window and window.tab or 1) end
  end)
  button:SetScript("OnDragStart",function(self)
    if self:GetParent()~=Minimap then return end
    self.dragging=true
    if GameTooltip then GameTooltip:Hide()end
    self:SetScript("OnUpdate",drag)
    drag(self)
  end)
  button:SetScript("OnDragStop",function(self)
    if not self.dragging then return end
    drag(self)
    self.dragging=nil;self.suppressClick=true
    self:SetScript("OnUpdate",nil)
    C_Timer.After(0,function()self.suppressClick=nil end)
  end)
  position(tonumber(preferences().minimapAngle) or 225)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",initialize)
initialize()
