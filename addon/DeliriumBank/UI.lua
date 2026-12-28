local _, ns = ...
ns = ns or DeliriumBankAPI
local ui, selectedOrder, draft,mailWindow
local function finishWindowMotion(frame)
  -- A drag may start out of combat and end after lockdown begins. The stop
  -- itself is protected then, even when IsProtected does not report it.
  if InCombatLockdown and InCombatLockdown()then frame.motionDeferred=true;return end
  frame.motionDeferred=nil
  frame:StopMovingOrSizing()
  if frame.resizing then
    frame.resizing=nil
    local layout=frame.applyLayout or frame.layout
    if layout then layout()end
    frame.saveSize()
  end
  frame.savePosition()
end
local names = { OPEN = "À prendre", TAKEN = "En fabrication", DEPOSITED = "Dépôt déclaré", CLOSED = "Réception validée", CANCELLED = "Annulée" }
local function label(parent, text, x, y, width, font)
  local f = parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
  f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
  f:SetWidth(width); f:SetJustifyH("LEFT"); f:SetText(text)
  return f
end
local function button(parent, text, x, y, width, click)
  local b = CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
  b:SetSize(width,26); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",click)
  return b
end
local function navIcon(parent,text,icon,y,click)
  local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
  b:SetSize(44,44);b:SetPoint("TOPLEFT",16,-y)
  b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
  b:SetBackdropColor(0.08,0.10,0.15,1);b:SetBackdropBorderColor(0.35,0.30,0.20,1)
  b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",7,-7);b.icon:SetSize(30,30);b.icon:SetTexture(icon);b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
  b:SetScript("OnClick",click)
  b:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine(self.tooltipText or text,1,0.82,0.35);GameTooltip:Show()end end)
  b:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  b.Select=function(self,active)self:SetBackdropColor(active and 0.21 or 0.08,active and 0.16 or 0.10,active and 0.08 or 0.15,1);self:SetBackdropBorderColor(active and 1 or 0.35,active and 0.72 or 0.30,active and 0.28 or 0.20,1)end
  return b
end
local function surface(parent,x,y,w,h,r,g,b)
  local t=parent:CreateTexture(nil,"BACKGROUND");t:SetPoint("TOPLEFT",x,-y);t:SetSize(w,h);t:SetColorTexture(r,g,b,1);return t
end
local function edit(parent, x, y, width, limit)
  local e = CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
  e:SetSize(width,26); e:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); e:SetAutoFocus(false); e:SetMaxLetters(limit)
  e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
  return e
end
local function scroll(parent, name, y, height)
  local s = CreateFrame("ScrollFrame",name,parent,"UIPanelScrollFrameTemplate")
  s:SetPoint("TOPLEFT",parent,"TOPLEFT",0,y); s:SetSize(866,height)
  local child = CreateFrame("Frame",nil,s); child:SetSize(860,1); s:SetScrollChild(child)
  s.content, s.rows = child, {}
  return s
end
local function place(frame,x,y,width,height)
  frame:ClearAllPoints();frame:SetPoint("TOPLEFT",x,-y)
  if width then frame:SetWidth(width) end
  if height then frame:SetHeight(height) end
end
local function sizeScroll(frame,y,width,height)
  place(frame,0,y,width-24,math.max(40,height));frame.content:SetWidth(width-30)
end
local function when(at) return at and date("%d/%m %H:%M",at) or "Non relevé" end
local function status(text, error)
  if ui.tab==1 then ui.status:Hide() else ui.status:Show() end
  ui.status:SetText(text or "")
  ui.status:SetTextColor(error and 1 or 0.6,error and 0.35 or 0.9,error and 0.35 or 0.65)
end
local renderDraft, renderOrders, showOrderMode
local function itemArtwork(id)
  local getIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
  local ok, icon
  if type(getIcon) == "function" then ok, icon = pcall(getIcon,id) end
  local quality
  local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  if type(getInfo) == "function" then
    local success, name, link, q = pcall(getInfo,id)
    if success then quality = q end
  end
  local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  return ok and icon or 134400, color
end
local function renderSummary()
  if not ui or ui.tab ~= 2 then return end
  local data = ns.Summary(DeliriumBankPrivate,DeliriumBankDB,ui.search:GetText(),ui.scope)
  ui.summaryCount:SetText(data.references .. " objets différents  •  " .. data.units .. " unités  •  " .. #data.sources .. " emplacements")
  ui.summaryEmpty:SetText(#data.rows == 0 and "Aucun objet dans les relevés correspondant à cette recherche." or "")
  ui.summaryHint:SetText(data.missing .. " emplacement(s) non relevé(s). Visitez les banques pour actualiser leur contenu. Les dates restent celles des relevés.")
  local layout = ns.IconLayout(data,ui.search:GetText() ~= "")
  ui.summaryScroll.headers = ui.summaryScroll.headers or {}
  for index, group in ipairs(layout.groups) do
    local header = ui.summaryScroll.headers[index]
    if not header then
      header = CreateFrame("Frame",nil,ui.summaryScroll.content); header:SetSize(850,28)
      header.name = label(header,"",4,-3,510,"GameFontNormal")
      header.info = label(header,"",520,-3,325,"GameFontHighlightSmall"); header.info:SetJustifyH("RIGHT")
      ui.summaryScroll.headers[index] = header
    end
    local width=ui.summaryScroll.content:GetWidth()
    header:SetWidth(width);header.name:SetWidth(width*0.52)
    place(header.info,width*0.53,3,width*0.46)
    header:ClearAllPoints(); header:SetPoint("TOPLEFT",0,-group.y)
    header.name:SetText(ns.Text(group.label))
    header.info:SetText(group.heading and "" or group.missing and "Non relevé — visiter ce coffre" or (group.references .. " objets · " .. group.units .. " unités · " .. when(group.observedAt)..((group.missingParts or 0)>0 and " · relevé incomplet" or "")))
    header:Show()
  end
  for index = #layout.groups+1,#ui.summaryScroll.headers do ui.summaryScroll.headers[index]:Hide() end
  for index, cell in ipairs(layout.cells) do
    local value = cell.item
    local row = ui.summaryScroll.rows[index]
    if not row then
      row = CreateFrame("Button",nil,ui.summaryScroll.content,"BackdropTemplate")
      row:SetSize(36,36)
      row:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
      row:SetBackdropColor(0.035,0.04,0.055,1)
      row.icon = row:CreateTexture(nil,"ARTWORK"); row.icon:SetPoint("TOPLEFT",3,-3); row.icon:SetSize(30,30); row.icon:SetTexCoord(0.07,0.93,0.07,0.93)
      row:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
      row.quantity = label(row,"",0,-22,32,"NumberFontNormal"); row.quantity:SetJustifyH("RIGHT")
      row.bound = label(row,"",4,-3,18,"GameFontNormalSmall")
      row:SetScript("OnClick",function(self)
        ui.selectTab(3); showOrderMode("draft")
        ui.item:SetText(self.item.name);ui.itemID=self.item.id; ui.quantity:SetText("1"); ui.quantity:SetFocus()
      end)
      row:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local ok = pcall(GameTooltip.SetHyperlink,GameTooltip,"item:" .. self.item.id)
        if not ok then GameTooltip:ClearLines(); GameTooltip:AddLine(ns.Text(self.item.name),1,1,1) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.Text(self.item.location),1,0.82,0,true)
        if self.item.origins then local origins={};for name in pairs(self.item.origins)do origins[#origins+1]=name end;table.sort(origins);GameTooltip:AddLine(table.concat(origins," + "),0.7,0.75,0.8,true)end
        GameTooltip:AddDoubleLine("Quantité cumulée",tostring(self.item.count),0.8,0.8,0.8,1,1,1)
        GameTooltip:AddDoubleLine("Dernier relevé",when(self.item.observedAt),0.8,0.8,0.8,1,1,1)
        if self.item.bound then GameTooltip:AddLine("Lié : conservé dans ce résumé personnel.",1,0.65,0.25,true)
        elseif self.item.bound == nil then GameTooltip:AddLine("Liaison de l'objet à vérifier.",0.7,0.7,0.7,true) end
        GameTooltip:AddLine("Cliquer : préparer une commande",0.4,0.9,0.5)
        GameTooltip:Show()
      end)
      row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
      ui.summaryScroll.rows[index] = row
    end
    row.item = value
    row:ClearAllPoints(); row:SetPoint("TOPLEFT",cell.x,-cell.y)
    local icon, color = itemArtwork(value.id)
    row.icon:SetTexture(icon)
    row:SetBackdropBorderColor(color and color.r or 0.3,color and color.g or 0.3,color and color.b or 0.35,1)
    row.quantity:SetText(value.count); row.bound:SetText(value.bound and "|cffffb050L|r" or ""); row:Show()
  end
  for index = #layout.cells + 1,#ui.summaryScroll.rows do ui.summaryScroll.rows[index]:Hide() end
  ui.summaryScroll.content:SetHeight(layout.height)
end
local function loadDraft()
  if not draft then draft = ns.Draft(DeliriumBankPrivate,ns.PlayerKey) end
  ui.note:SetText(draft.note or "")
end
renderDraft = function()
  if not ui or not draft then return end
  ui.draftHeading:SetText((draft.requestType=="materials"and "Besoin de composants"or "Objets à crafter").." · " .. ns.Text(ns.PlayerName or "ce personnage") .. " — " .. #draft.items .. " ligne(s)")
  for index, value in ipairs(draft.items) do
    local row = ui.draftScroll.rows[index]
    if not row then
      row = CreateFrame("Frame",nil,ui.draftScroll.content); row:SetSize(850,32); row:SetPoint("TOPLEFT",0,-(index-1)*32)
      row.name = label(row,"",6,-5,560); row.quantity = label(row,"",570,-5,120)
      row.remove = button(row,"Retirer",735,0,100,function(self)
        table.remove(draft.items,self.index); status("Brouillon modifié, non publié."); renderDraft()
      end)
      ui.draftScroll.rows[index] = row
    end
    local width=ui.draftScroll.content:GetWidth()
    row:SetWidth(width);row.name:SetWidth(width-220)
    place(row.quantity,width-200,5,85)
    place(row.remove,width-104,0,100)
    row.name:SetText(ns.Text(value.name)); row.quantity:SetText("× " .. value.count); row.remove.index = index; row:Show()
  end
  for index = #draft.items+1,#ui.draftScroll.rows do ui.draftScroll.rows[index]:Hide() end
  ui.draftScroll.content:SetHeight(math.max(1,#draft.items*32))
end
local function orderEvents() return DeliriumBankPrivate and DeliriumBankPrivate.guildEvents or {} end
local function act(kind)
  if not selectedOrder then status("Sélectionne un bordereau.",true); return end
  local ok, err = ns.OrderAction(selectedOrder,kind)
  status(ok and (kind == "DEPOSIT" and "Dépôt déclaré : le demandeur devra vérifier le coffre et valider la réception." or "Bordereau mis à jour dans la guilde.") or err,not ok)
  renderOrders()
end
renderOrders = function()
  if not ui or ui.tab ~= 3 or ui.mode ~= "board" then return end
  local orders = ns.OrderList(orderEvents())
  ui.orderCount:SetText(#orders .. " bordereau(x) connu(s) · Membres connectés équipés de Delirium Bank")
  ui.orderEmpty:SetText(#orders == 0 and "Aucun bordereau connu. Synchronisez le registre ou créez une commande." or "")
  local selected
  for index, order in ipairs(orders) do
    local row = ui.orderScroll.rows[index]
    if not row then
      row = CreateFrame("Button",nil,ui.orderScroll.content); row:SetSize(850,38); row:SetPoint("TOPLEFT",0,-(index-1)*38)
      row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
      row.title = label(row,"",6,-3,360); row.author = label(row,"",380,-3,260,"GameFontHighlightSmall"); row.state = label(row,"",650,-3,190)
      row:SetScript("OnClick",function(self) selectedOrder = self.order.id; renderOrders() end)
      ui.orderScroll.rows[index] = row
    end
    local width=ui.orderScroll.content:GetWidth()
    row:SetWidth(width);row.title:SetWidth(width*0.43)
    place(row.author,width*0.45,3,width*0.29)
    place(row.state,width*0.76,3,width*0.23)
    row.order = order
    local first = order.items[1]
    row.title:SetText((order.id == selectedOrder and "|cffffd100▶ " or "") ..(order.requestType=="materials"and "[Composants] "or "[Craft] ").. ns.Text(first.name) .. " × " .. first.count .. (#order.items>1 and (" + " .. (#order.items-1) .. " ligne(s)") or "") .. "|r")
    row.author:SetText(ns.Text(order.creator) .. "\n" .. when(order.createdAt))
    row.state:SetText(order.requestType=="materials"and order.status=="TAKEN"and "En préparation"or names[order.status]); row:Show()
    if order.id == selectedOrder then selected = order end
  end
  for index = #orders+1,#ui.orderScroll.rows do ui.orderScroll.rows[index]:Hide() end
  ui.orderScroll.content:SetHeight(math.max(1,#orders*38))
  local details = {}
  if selected then
    details[#details+1]=selected.requestType=="materials"and "Besoin de composants"or "Commande à un artisan"
    for _, item in ipairs(selected.items) do details[#details+1] = ns.Text(item.name) .. " × " .. item.count end
    if selected.claimedBy then details[#details+1] = "Pris en charge par " .. ns.Text(selected.claimedBy) end
    if selected.note ~= "" then details[#details+1] = "Note : " .. ns.Text(selected.note) end
  end
  ui.orderDetails:SetText(selected and table.concat(details,"\n") or "Sélectionne une commande pour voir son contenu et les actions disponibles.")
  ui.detailsScroll.content:SetHeight(math.max(100,ui.orderDetails:GetStringHeight()+8))
  local me = (ns.PlayerName or ""):lower()
  ui.take:SetEnabled(selected and selected.status == "OPEN" or false)
  ui.prepareOrder:SetEnabled(selected and selected.requestType~="materials"and(selected.status=="OPEN"or(selected.status=="TAKEN"and(selected.claimedBy or""):lower()==me))or false)
  ui.deposit:SetEnabled(selected and selected.status == "TAKEN" and selected.claimedBy:lower() == me or false)
  ui.closeOrder:SetEnabled(selected and selected.status == "DEPOSITED" and selected.creator:lower() == me or false)
  ui.cancel:SetEnabled(selected and selected.status ~= "CLOSED" and selected.status ~= "CANCELLED" and selected.creator:lower() == me or false)
end
showOrderMode = function(mode,requestType)
  ui.mode = mode
  ui.board:SetShown(mode == "board"); ui.composer:SetShown(mode == "draft")
  ui.catalog:SetShown(mode=="catalog")
  ui.boardButton:SetEnabled(mode ~= "board");ui.catalogButton:SetEnabled(mode~="catalog"or ui.catalog.materials)
  if mode == "draft" then loadDraft();if requestType then draft.requestType=requestType end; renderDraft()
  elseif mode=="catalog"then ns.RequestGuildRecipes();ui.catalog.render()
  else renderOrders() end
  ui.draftButton:SetEnabled(mode~="draft"or draft.requestType=="materials")
  ui.materialsButton:SetEnabled(mode~="draft"or draft.requestType~="materials")
end
local function createMailWindow()
  local prefs=ns.Preferences()
  local f=CreateFrame("Frame","DeliriumBankMailWindow",UIParent,"BackdropTemplate");mailWindow=f
  f:SetSize(math.max(680,math.min(1200,tonumber(prefs.mailWindowWidth)or 740)),math.max(540,math.min(1000,tonumber(prefs.mailWindowHeight)or 650)))
  f:SetResizable(true);f:SetResizeBounds(680,540,math.max(680,UIParent:GetWidth()-24),math.max(540,UIParent:GetHeight()-24))
  f:SetClampedToScreen(true);f:SetFrameStrata("DIALOG");f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag("LeftButton")
  f:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
  f:SetBackdropColor(.035,.045,.065,.98);f:SetBackdropBorderColor(.55,.42,.18)
  local pos=prefs.mailWindowPosition
  if type(pos)=="table"and type(pos.x)=="number"and type(pos.y)=="number"and pos.x==pos.x and pos.y==pos.y and math.abs(pos.x)<1000000 and math.abs(pos.y)<1000000 then
    f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",pos.x,pos.y)
  else f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",32,-90)end
  f.content=CreateFrame("Frame",nil,f);f.content:SetPoint("TOPLEFT",20,-38)
  label(f,"Délirium · Courrier",20,-12,400,"GameFontNormalLarge")
  local close=CreateFrame("Button","DeliriumBankMailClose",f,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-4,-4)
  close:SetScript("OnClick",function()ns.CloseMailWindow(true)end)
  f.savePosition=function()
    local left,top=f:GetLeft(),f:GetTop()
    if left and top then ns.Preferences().mailWindowPosition={x=left,y=top-UIParent:GetHeight()}end
  end
  f:SetScript("OnDragStart",function(self)if not InCombatLockdown or not InCombatLockdown()then self:StartMoving()end end)
  f:SetScript("OnDragStop",finishWindowMotion)
  f.saveSize=function()
    local p=ns.Preferences();p.mailWindowWidth=math.floor(f:GetWidth());p.mailWindowHeight=math.floor(f:GetHeight())
  end
  ns.CreateMailPanel(f.content,{label=label,button=button,scroll=scroll})
  f.layout=function()
    local w,h=f:GetWidth()-40,f:GetHeight()-60
    f.content:SetSize(w,h);ns.ResizeMail(w,h)
  end
  local grip=CreateFrame("Button","DeliriumBankMailResizeGrip",f)
  grip:SetSize(22,22);grip:SetPoint("BOTTOMRIGHT",-4,4)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown",function(_,mouse)if mouse=="LeftButton"and not(InCombatLockdown and InCombatLockdown())then f:StartSizing("BOTTOMRIGHT");f.resizing=true end end)
  grip:SetScript("OnMouseUp",function()
    if not f.resizing then return end
    finishWindowMotion(f)
  end)
  f:SetScript("OnSizeChanged",function()f.layout()end)
  f:Hide();f.layout()
  return f.content
end
local function create()
  ui = CreateFrame("Frame","DeliriumBankWindow",UIParent,"BackdropTemplate")
  local preferences=ns.Preferences()
  local maxW=math.max(720,math.min(1600,UIParent:GetWidth()-24))
  local maxH=math.max(540,math.min(1200,UIParent:GetHeight()-24))
  ui:SetResizable(true);ui:SetResizeBounds(720,540,maxW,maxH)
  ui:SetSize(math.max(720,math.min(maxW,tonumber(preferences.windowWidth) or 820)),math.max(540,math.min(maxH,tonumber(preferences.windowHeight) or 640)))
  ui:SetClampedToScreen(true)
  local position=preferences.windowPosition
  if type(position)=="table" and type(position.x)=="number" and type(position.y)=="number" and position.x==position.x and position.y==position.y and math.abs(position.x)<1000000 and math.abs(position.y)<1000000 then
    ui:SetPoint("TOPLEFT",UIParent,"TOPLEFT",position.x,position.y)
  else ui:SetPoint("CENTER")end
  ui:SetFrameStrata("DIALOG")
  ui:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
  ui:SetBackdropColor(0.035,0.045,0.065,0.98); ui:SetBackdropBorderColor(0.55,0.42,0.18)
  ui.rail=surface(ui,8,8,62,480,0.045,0.055,0.08)
  ui.version=ui:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  ui.version:SetPoint("BOTTOMLEFT",ui,"BOTTOMLEFT",8,12)
  ui.version:SetWidth(62);ui.version:SetJustifyH("CENTER")
  ui.version:SetText(ns.Version or "?");ui.version:SetTextColor(0.65,0.62,0.5)
  ui:EnableMouse(true); ui:SetMovable(true); ui:RegisterForDrag("LeftButton")
  ui:SetScript("OnDragStart",function(self) if not InCombatLockdown or not InCombatLockdown() then self:StartMoving() end end); ui:SetScript("OnDragStop",finishWindowMotion)
  -- Échap conserve la fenêtre ouverte ; les champs libèrent seulement le focus.
  local bagsButton = navIcon(ui,"Sacs",133633,16,function() ui.selectTab(1) end)
  local summaryButton = navIcon(ui,"Banques",133784,68,function() ui.selectTab(2) end)
  local ordersButton = navIcon(ui,"Bordereaux de commande",134939,120,function() ui.selectTab(3) end)
  local craftsButton=navIcon(ui,"Mes crafts","Interface\\Icons\\INV_SideTab_Professions_c60",224,function()ui.selectTab(6)end)
  local configButton=navIcon(ui,"Configuration",134063,276,function()ui.selectTab(4)end)
  local mailButton=navIcon(ui,"Courrier",133469,172,function()ns.ToggleUI(5)end)
  ui.closeButton=navIcon(ui,"Fermer", "Interface\\Buttons\\UI-Panel-MinimizeButton-Up",328,function()
    if GameTooltip then GameTooltip:Hide()end
    ns.CloseUI()
  end)
  mailButton.badge=label(mailButton,"",30,-1,14,"GameFontNormalSmall")
  mailButton.mailGlow=mailButton:CreateTexture(nil,"OVERLAY")
  mailButton.mailGlow:SetPoint("CENTER");mailButton.mailGlow:SetSize(64,64)
  mailButton.mailGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border");mailButton.mailGlow:SetBlendMode("ADD");mailButton.mailGlow:SetVertexColor(1,0.70,0.15,0.8)
  ns.UpdateMailBadge=function()
    local notice=(ns.Private().characters[ns.PlayerKey] or {}).mailNotice
    local pending=notice and notice.unseen==true or false
    mailButton.badge:SetText(pending and "|cffff7733!|r" or "")
    mailButton.mailGlow:SetShown(pending)
    mailButton.icon:SetVertexColor(1,pending and 0.82 or 1,pending and 0.30 or 1)
    mailButton.tooltipText=pending and "Courrier · nouveau message arrivé" or "Courrier"
  end
  ns.UpdateMailBadge()
  ui.mail=createMailWindow()
  ui.crafts=CreateFrame("Frame",nil,ui);ui.crafts:SetPoint("TOPLEFT",84,-16)
  ns.CreateCraftPanel(ui.crafts,{label=label,button=button,edit=edit,scroll=scroll})
  ui.config=CreateFrame("Frame",nil,ui);ui.config:SetPoint("TOPLEFT",84,-16)
  ns.CreateConfigPanel(ui.config,{label=label,button=button,scroll=scroll})
  ui.bags = CreateFrame("Frame",nil,ui); ui.bags:SetPoint("TOPLEFT",84,-16); ui.bags:SetSize(910,490)
  ns.CreateBagPanel(ui.bags,{label=label,button=button,edit=edit,scroll=scroll,status=status})
  ui.summary = CreateFrame("Frame",nil,ui); ui.summary:SetPoint("TOPLEFT",84,-16); ui.summary:SetSize(910,490)
  label(ui.summary,"Recherche",0,-5,75)
  ui.search = edit(ui.summary,88,0,360,100); ui.search:SetScript("OnTextChanged",renderSummary)
  ns.SearchClear(ui.search)
  ui.scope = "all"
  local scopes = {"all","personal","guild"}; local scopeNames = {all="Tous les coffres",personal="Partages + perso",guild="Guilde"}
  local filter = button(ui.summary,scopeNames.all,470,0,190,function(self)
    local current = 1; for i,v in ipairs(scopes) do if v == ui.scope then current = i end end
    ui.scope = scopes[current%#scopes+1]; self:SetText(scopeNames[ui.scope]); renderSummary()
  end)
  ui.summaryRefresh=button(ui.summary,"Actualiser",680,0,205,renderSummary)
  ui.summaryCount = label(ui.summary,"",0,-42,880,"GameFontNormal")
  ui.summaryLegend=label(ui.summary,"14 cases par ligne · Votre guilde, ses partages et votre banque",0,-64,880,"GameFontHighlightSmall")
  ui.summaryScroll = scroll(ui.summary,"DeliriumBankSummaryScroll",-98,327)
  ui.summaryEmpty = label(ui.summary,"",12,-115,820)
  ui.summaryHint = label(ui.summary,"",0,-440,890,"GameFontHighlightSmall")
  ui.summaryPrivacy=label(ui.summary,"Consultation personnelle, sans publication. Cliquez sur un objet pour préparer une commande.",0,-472,890,"GameFontHighlightSmall")
  ui.orders = CreateFrame("Frame",nil,ui); ui.orders:SetPoint("TOPLEFT",84,-16); ui.orders:SetSize(910,490)
  ui.boardButton = button(ui.orders,"Commandes de guilde",0,0,220,function() showOrderMode("board") end)
  ui.draftButton = button(ui.orders,"Objet à crafter",236,0,210,function() showOrderMode("draft","craft") end)
  ui.materialsButton=button(ui.orders,"Composants",0,0,110,function()showOrderMode("draft","materials")end)
  ui.catalogButton=button(ui.orders,"Artisans",0,0,110,function()ui.catalog.materials=false;ui.catalog.selectedProfession=nil;ui.catalog.profession:SetText("Tous les métiers  v");ui.catalog.list:SetVerticalScroll(0);showOrderMode("catalog")end)
  ui.orderSync=button(ui.orders,"Synchroniser le registre",660,0,225,function()
    local ok, err = ns.RequestOrders(); status(ok and ns.CommStatus or err,not ok)
    ns.RequestGuildRecipes()
  end)
  ui.board = CreateFrame("Frame",nil,ui.orders); ui.board:SetPoint("TOPLEFT",0,-42); ui.board:SetSize(900,440)
  ui.orderCount = label(ui.board,"",0,0,880,"GameFontHighlightSmall")
  ui.orderScroll = scroll(ui.board,"DeliriumBankOrdersScroll",-30,220)
  ui.orderEmpty = label(ui.board,"",12,-52,820)
  local detailsScroll = scroll(ui.board,"DeliriumBankOrderDetailsScroll",-267,100)
  ui.detailsScroll = detailsScroll
  ui.orderDetails = label(detailsScroll.content,"",6,0,830,"GameFontHighlightSmall")
  ui.take = button(ui.board,"Prendre en charge",0,-383,190,function() act("TAKE") end)
  ui.prepareOrder=button(ui.board,"Préparer le craft",0,0,180,function()
    if not selectedOrder then return end
    local ok,err=ns.OpenOrderCraft(selectedOrder);if not ok then status(err,true)end
  end)
  ui.deposit = button(ui.board,"J'ai déposé au coffre",202,-383,215,function() act("DEPOSIT") end)
  ui.closeOrder = button(ui.board,"Valider la réception",429,-383,210,function() act("CLOSE") end)
  ui.cancel = button(ui.board,"Annuler",651,-383,180,function() act("CANCEL") end)
  ui.boardHint=label(ui.board,"Le demandeur vérifie le coffre avant de valider le dépôt déclaré par le fabricant.",0,-420,880,"GameFontHighlightSmall")
  ui.composer = CreateFrame("Frame",nil,ui.orders); ui.composer:SetPoint("TOPLEFT",0,-42); ui.composer:SetSize(900,440)
  ui.draftHeading = label(ui.composer,"",0,0,880,"GameFontNormal")
  ui.componentCatalog=button(ui.composer,"Catalogue composants",0,0,190,function()
    ui.catalog.materials=true;ui.catalog.selectedProfession=nil;ui.catalog.profession:SetText("Tous les métiers  v");ui.catalog.search:SetText("");ui.catalog.list:SetVerticalScroll(0);showOrderMode("catalog")
  end)
  ui.itemLabel=label(ui.composer,"Objet ou lien d'objet",0,-28,470); ui.quantityLabel=label(ui.composer,"Quantité",512,-28,110)
  ui.item = edit(ui.composer,6,-52,480,200); ui.quantity = edit(ui.composer,518,-52,90,7); ui.quantity:SetNumeric(true); ui.quantity:SetText("1")
  ui.item:SetScript("OnTextChanged",function()ui.itemID=nil end)
  ui.addItem=button(ui.composer,"Ajouter",638,-52,180,function()
    local ok, err = ns.AddLine(draft,ui.item:GetText(),ui.quantity:GetText(),ui.itemID)
    if not ok then status(err,true); return end
    ui.item:SetText(""); ui.quantity:SetText("1"); status("Brouillon modifié, non publié."); renderDraft()
  end)
  ui.draftScroll = scroll(ui.composer,"DeliriumBankDraftScroll",-94,205)
  ui.noteLabel=label(ui.composer,"Note pour les membres",0,-318,880)
  ui.note = edit(ui.composer,6,-342,840,1000)
  ui.note:SetScript("OnTextChanged",function(self) if draft then draft.note = self:GetText() end end)
  ui.saveDraft=button(ui.composer,"Enregistrer le brouillon",0,-388,240,function()
    local ok, err = ns.SaveDraft(ns.PlayerKey,draft); status(ok and "Brouillon enregistré sur ce PC. Rien n'a été publié." or err,not ok)
  end)
  ui.publish = button(ui.composer,"Publier dans la guilde",262,-388,250,function()
    local id, err = ns.PublishDraft(draft)
    if not id then status(err,true); return end
    ns.SaveDraft(ns.PlayerKey,draft); selectedOrder = id; showOrderMode("board"); status(ns.CommStatus)
  end)
  ui.composerHint=label(ui.composer,"Seul « Publier dans la guilde » partage le bordereau. Aucun envoi vers Discord.",0,-428,880,"GameFontHighlightSmall")
  ui.catalog=ns.CreateOrderCatalog(ui.orders,{label=label,edit=edit,scroll=scroll},function(recipe)
    showOrderMode("draft",recipe.material and "materials"or "craft");ui.item:SetText(recipe.name);ui.itemID=recipe.itemID;ui.quantity:SetText("1");ui.quantity:SetFocus()
  end);ui.catalog:SetPoint("TOPLEFT",0,-42)
  ui.status = label(ui,"",24,-618,905,"GameFontHighlightSmall")
  ui.selectTab = function(index)
    if index==5 then ns.OpenMailWindow();return end
    if InCombatLockdown and InCombatLockdown() and ui.IsProtected and ui:IsProtected() then return end
    if ns.ClaimBagReplacement then ns.ClaimBagReplacement()end
    local previous=ui.tab
    ui.tab = index
    if index==1 then
      ui.bagContentHeight=nil;ui:SetResizeBounds(720,410,maxW,maxH)
    elseif previous==1 then
      ui:SetResizeBounds(720,540,maxW,maxH)
      ui:SetHeight(math.max(540,math.min(maxH,tonumber(ns.Preferences().windowHeight) or 640)))
      ui.applyLayout()
    end
    ui.bags:SetShown(index==1); ui.summary:SetShown(index==2); ui.orders:SetShown(index==3);ui.config:SetShown(index==4);ui.crafts:SetShown(index==6)
    bagsButton:Select(index==1); summaryButton:Select(index==2); ordersButton:Select(index==3);configButton:Select(index==4);mailButton:Select(index==5);craftsButton:Select(index==6); status("")
    if index == 1 then ns.RenderBags(); if not ns.BagRenderError then ns.CloseNativeBags() end
    elseif index == 2 then renderSummary()
    elseif index==4 then ns.RenderConfig()
    elseif index==5 then ns.RefreshMailbox();ns.RenderMail()
    elseif index==6 then ns.RenderCrafts()
    else showOrderMode(ui.mode or "board"); local ok, err = ns.RequestOrders(); status(ok and ns.CommStatus or err,not ok) end
    if index~=1 and not ns.BagRenderError then ns.CloseNativeBags()end
  end
  ui.applyLayout=function()
    if InCombatLockdown and InCombatLockdown() then ui.layoutDeferred=true;return end
    ui.layoutDeferred=nil
    local width,height=ui:GetWidth()-108,ui:GetHeight()-60
    ui.rail:SetSize(62,ui:GetHeight()-16)
    for _,p in ipairs({ui.bags,ui.summary,ui.orders,ui.config,ui.crafts})do p:SetSize(width,height)end
    ui.bags:SetHeight(ui:GetHeight()-30)
    ns.ResizeBagPanel(width,ui:GetHeight()-30)
    ns.ResizeConfig(width,height)
    ns.ResizeCrafts(width,height)
    local searchW=width-382
    ui.search:SetWidth(searchW);place(filter,100+searchW,0,160);place(ui.summaryRefresh,272+searchW,0,110)
    ui.summaryCount:SetWidth(width);ui.summaryLegend:SetWidth(width);ui.summaryEmpty:SetWidth(width-24)
    sizeScroll(ui.summaryScroll,82,width,height-142)
    place(ui.summaryHint,0,height-52,width);place(ui.summaryPrivacy,0,height-20,width)
    local navW=math.floor((width-24)/5)
    ui.boardButton:SetText("Demandes");ui.orderSync:SetText("Synchroniser")
    for i,b in ipairs({ui.boardButton,ui.draftButton,ui.materialsButton,ui.catalogButton,ui.orderSync})do place(b,(i-1)*(navW+6),0,navW)end
    local innerH=height-42
    ui.board:SetSize(width,innerH);ui.composer:SetSize(width,innerH)
    ui.catalog.layout(width,innerH)
    ui.orderCount:SetWidth(width);ui.orderEmpty:SetWidth(width-24)
    local listH=math.max(80,math.floor((innerH-145)*0.58))
    sizeScroll(ui.orderScroll,30,width,listH)
    local detailsY=42+listH
    sizeScroll(ui.detailsScroll,detailsY,width,innerH-detailsY-74)
    ui.orderDetails:SetWidth(width-42)
    local actionW=math.floor((width-24)/5)
    ui.take:SetText(actionW<150 and "Prendre"or "Prendre en charge");ui.deposit:SetText(actionW<150 and "Dépôt effectué"or "J’ai déposé au coffre");ui.closeOrder:SetText(actionW<150 and "Réception"or "Valider la réception")
    for index,b in ipairs({ui.take,ui.prepareOrder,ui.deposit,ui.closeOrder,ui.cancel})do place(b,(index-1)*(actionW+6),innerH-62,actionW)end
    place(ui.boardHint,0,innerH-27,width)
    ui.draftHeading:SetWidth(width-200);place(ui.componentCatalog,width-190,-4,190)
    local itemW=width-230
    ui.itemLabel:SetWidth(itemW);place(ui.quantityLabel,itemW+18,28,90)
    place(ui.item,6,52,itemW);place(ui.quantity,itemW+18,52,72);place(ui.addItem,itemW+102,52,110)
    local draftH=math.max(60,innerH-239)
    sizeScroll(ui.draftScroll,94,width,draftH)
    local noteY=94+draftH+16
    place(ui.noteLabel,0,noteY,width);place(ui.note,6,noteY+24,width-18)
    local saveW=math.floor((width-16)/2)
    place(ui.saveDraft,0,noteY+68,saveW);place(ui.publish,saveW+16,noteY+68,saveW)
    place(ui.composerHint,0,innerH-20,width)
    ui.status:ClearAllPoints();ui.status:SetPoint("BOTTOMLEFT",ui,"BOTTOMLEFT",84,12);ui.status:SetWidth(width-22)
    if ui:IsShown() then ns.RefreshUI();renderOrders();renderDraft()end
  end
  ui.savePosition=function()
    local left,top=ui:GetLeft(),ui:GetTop()
    if not left or not top then return end
    local private=ns.Preferences()
    private.windowPosition={x=left,y=top-UIParent:GetHeight()}
  end
  ui.saveSize=function()
    local private=ns.Preferences()
    private.windowWidth=math.floor(ui:GetWidth());private.windowHeight=math.floor(ui:GetHeight())
  end
  local grip=CreateFrame("Button","DeliriumBankResizeGrip",ui)
  grip:SetSize(22,22);grip:SetPoint("BOTTOMRIGHT",-4,4)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown",function(_,mouse)
    if mouse~="LeftButton" then return end
    if InCombatLockdown and InCombatLockdown() then status("Redimensionnement disponible après le combat.",true);return end
    ui:StartSizing("BOTTOMRIGHT");ui.resizing=true
  end)
  grip:SetScript("OnMouseUp",function()
    if not ui.resizing then return end
    finishWindowMotion(ui)
  end)
  ui:SetScript("OnSizeChanged",function()
    if ui.layoutQueued then return end
    ui.layoutQueued=true
    C_Timer.After(0.05,function()ui.layoutQueued=nil;ui.applyLayout()end)
  end)
  ui:Hide()
  ui.applyLayout()
end
function ns.FitBagWindow(contentHeight)
  if not ui or ui.tab~=1 or ui.bagContentHeight==contentHeight then return end
  if InCombatLockdown and InCombatLockdown() then return end
  ui.bagContentHeight=contentHeight
  local maxHeight=math.max(410,math.min(1200,UIParent:GetHeight()-24))
  ui:SetHeight(math.max(410,math.min(maxHeight,contentHeight+96)))
  ui.applyLayout()
end
function ns.RefreshUI()
  if mailWindow and mailWindow:IsShown()then ns.RenderMail()end
  if ui and ui:IsShown() then if ui.tab == 1 then ns.RenderBags() elseif ui.tab==4 then ns.RenderConfig() elseif ui.tab==6 then ns.RenderCrafts() else renderSummary() end end
end
function ns.RefreshOrders()
  if ui and ui:IsShown() then renderOrders(); if ns.CommError then status(ns.CommStatus,true) end end
end
function ns.ToggleUI(tab)
  if tab==5 then if ns.IsMailWindowShown()then ns.CloseMailWindow(true)else ns.OpenMailWindow()end;return end
  if InCombatLockdown and InCombatLockdown() and (not ui or (ui.IsProtected and ui:IsProtected())) then return end
  if not ui then create() end
  if ui:IsShown() and ui.tab == tab then ns.CloseUI(); return end
  ui:Show(); ui.selectTab(tab or 1)
end
function ns.IsBagWindowShown() return ui and ui:IsShown() and ui.tab==1 end
function ns.OpenCraftWindow()
  if InCombatLockdown and InCombatLockdown()then return false end
  if not ui then create()end
  ui:Show();if ui.tab~=6 then ui.selectTab(6)else ns.RenderCrafts()end
  return true
end
function ns.OpenMailWindow()
  if InCombatLockdown and InCombatLockdown()then return false end
  if not ui then create()end
  mailWindow:Show();mailWindow.layout();ns.RefreshMailbox();ns.RenderMail();return true
end
function ns.IsMailWindowShown()return mailWindow and mailWindow:IsShown()or false end
function ns.CloseMailWindow(closeSession)
  if mailWindow then mailWindow:Hide()end
  if closeSession and ns.MailSessionReady()and CloseMail then CloseMail()end
end
function ns.CloseUI(userAction)
  if not ui then return true end
  if InCombatLockdown and InCombatLockdown() and ui.IsProtected and ui:IsProtected() then return false end
  if userAction~=false and ns.NoteBagWindowClosed then ns.NoteBagWindowClosed()end
  ui:Hide();return true
end
function ns.OpenBagWindow()
  if InCombatLockdown and InCombatLockdown() and (not ui or (ui.IsProtected and ui:IsProtected())) then return false end
  if not ui then create() end
  ui:Show(); ui.selectTab(1)
  return not ns.BagRenderError
end
function ns.CloseBagWindow(userAction)
  if ns.IsBagWindowShown() then
    if InCombatLockdown and InCombatLockdown() and ui.IsProtected and ui:IsProtected() then return false end
    return ns.CloseUI(userAction)
  end
  return true
end
function ns.WindowShown() return ui and ui:IsShown() end
SLASH_DELIRIUMWINDOW1 = "/delirium"
SlashCmdList.DELIRIUMWINDOW = function() ns.ToggleUI(1) end
local artworkEvents = CreateFrame("Frame")
artworkEvents:RegisterEvent("GET_ITEM_INFO_RECEIVED")
artworkEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
artworkEvents:SetScript("OnEvent",function(_,event,_,success)
  if event=="PLAYER_REGEN_ENABLED" then
    for _,frame in pairs({ui,mailWindow})do if frame.motionDeferred then finishWindowMotion(frame)end end
    if ui and ui.layoutDeferred then ui.applyLayout()end
  elseif event=="GET_ITEM_INFO_RECEIVED" and success then ns.RefreshUI() end
end)
