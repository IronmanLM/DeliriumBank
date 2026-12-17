-- Addon indépendant : aucune dépendance à PatchVault.
-- Aucun accès réseau. WoW écrit ce relevé à la déconnexion ou /reload.
local _, ns = ...
ns = ns or DeliriumBankAPI or {}
DeliriumBankAPI = ns
ns.Version = "2.1.2"
local TARGET = "Grandgourou Skippy"
local GUILD = "Délirium"
local active, contributor, bankOpen, guildOpen = false, false, false, false
local playerKey
local function notify() if ns.RefreshUI then ns.RefreshUI() end end
local frame = CreateFrame("Frame")
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e = pcall(fn, ...)
  if ok then return a, b, c, d, e end
end
local function timestamp() return GetServerTime() end
local function diagnostics(event)
  if type(DeliriumBankDB) ~= "table" then return end
  DeliriumBankDB.addonVersion = ns.Version
  local d = DeliriumBankDB.diagnostics or { events = {} }
  d.at = timestamp()
  d.events = d.events or {}
  if event then d.events[event] = (d.events[event] or 0) + 1 end
  d.api = {}
  for _, key in ipairs({"GetGuildBankItemLink", "GetGuildBankItemInfo", "GetNumGuildBankTabs", "GetCurrentGuildBankTab", "GetGuildBankTabInfo"}) do d.api[key] = type(_G[key]) end
  for _, namespace in ipairs({"C_GuildBank", "C_Bank", "C_Container"}) do
    local value = _G[namespace]
    d.api[namespace] = type(value)
    if type(value) == "table" then
      for key, fn in pairs(value) do if type(fn) == "function" then d.api[namespace .. "." .. key] = "function" end end
    end
  end
  DeliriumBankDB.diagnostics = d
end
local function identity()
  local first, last = UnitName("player")
  if last and last ~= "" and last ~= GetRealmName() and not first:find(" " .. last, 1, true) then
    first = first .. " " .. last
  end
  return first
end
local function aggregate(rows, id, count, name, bound)
  local key = tostring(id) .. ":" .. tostring(bound)
  if not rows[key] then rows[key] = { id = id, count = 0, name = name or "", bound = bound } end
  rows[key].count = rows[key].count + count
end
local function list(rows)
  local out = {}
  for _, row in pairs(rows) do out[#out + 1] = row end
  table.sort(out, function(a,b) if a.id == b.id then return tostring(a.bound) < tostring(b.bound) end return a.id < b.id end)
  return out
end
local function scan(ids)
  local C = C_Container or {}
  local getSlots = C.GetContainerNumSlots or GetContainerNumSlots
  local getInfo = C.GetContainerItemInfo
  if type(getSlots) ~= "function" or type(getInfo) ~= "function" then return nil end
  local rows, readable, seen, containers = {}, false, {}, {}
  for _, bag in ipairs(ids) do
    if not seen[bag] then
    seen[bag] = true
    local slots = call(getSlots, bag)
    if type(slots) ~= "number" then return nil end
    if slots > 0 then readable = true end
    local containerRows={}
    for slot = 1, slots do
      local ok, info = pcall(getInfo, bag, slot)
      if not ok then return nil end
      if info and info.itemID then
        local name = info.hyperlink and info.hyperlink:match("%[(.-)%]") or call(C_Item and C_Item.GetItemNameByID, info.itemID)
        aggregate(rows, info.itemID, info.stackCount or 1, name, info.isBound)
        aggregate(containerRows, info.itemID, info.stackCount or 1, name, info.isBound)
      elseif info and info.hyperlink then return nil end
    end
    if slots>0 then containers[bag]={observedAt=timestamp(),items=list(containerRows)}end
    end
  end
  if not readable then return nil end -- Inaccessible != vide.
  return { observedAt = timestamp(), items = list(rows), containers=containers }
end
local function captureBags()
  if not playerKey then return end
  local data = scan({0,1,2,3,4,5})
  if data then
    if ns.StorePersonal then ns.StorePersonal(playerKey, identity(), "bags", data) end
    if ns.RefreshSharing then ns.RefreshSharing() elseif active then DeliriumBankDB.bags = data end
    notify()
  end
end
local function captureBank()
  if not playerKey or not bankOpen then return end
  local B = Enum and Enum.BagIndex or {}
  local ids = {}
  if B.Bank then ids[#ids+1] = B.Bank elseif B.Keyring ~= -1 then ids[#ids+1] = -1 end
  for i = 6,14 do if not B.AccountBankTab_1 or i < B.AccountBankTab_1 then ids[#ids+1] = i end end
  local data = scan(ids)
  if data then
    if ns.StorePersonal then ns.StorePersonal(playerKey, identity(), "bank", data) end
    if ns.RefreshSharing then ns.RefreshSharing() elseif active then DeliriumBankDB.bank = data end
    notify()
  end
end
local function captureGuild(tab)
  if not contributor or not guildOpen or type(tab) ~= "number" or tab < 1 then return end
  local _, _, view = call(GetGuildBankTabInfo, tab)
  if not view then return end
  local rows = {}
  for slot=1,98 do
    local linkOk, link = pcall(GetGuildBankItemLink, tab, slot)
    local infoOk, _, count = pcall(GetGuildBankItemInfo, tab, slot)
    if not linkOk or not infoOk then return end
    if link then
      local id = tonumber(link:match("item:(%d+)"))
      if not id or not count then return end
      aggregate(rows, id, count, link:match("%[(.-)%]"), false)
    elseif count and count > 0 then return end
  end
  local name = call(GetGuildBankTabInfo, tab)
  DeliriumBankDB.guildTabs[tab] = { name = name or tostring(tab), observedAt = timestamp(), capturedBy = identity(), items = list(rows) }
  notify()
end
local function openGuild()
  guildOpen = true
  DeliriumBankDB.guildApi = type(GetGuildBankItemLink) == "function" and type(GetNumGuildBankTabs) == "function"
  DeliriumBankDB.guildTabCount = call(GetNumGuildBankTabs)
end
local function isGuildInteraction(kind)
  local types = Enum and Enum.PlayerInteractionType or {}
  return kind ~= nil and (kind == types.GuildBanker or kind == types.GuildBank)
end
local pending = false
local function refresh()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    pending = false
    captureBags()
    captureBank()
  end)
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_LOGOUT"}) do frame:RegisterEvent(event) end
-- Enregistrer un événement absent sur ce client ne doit jamais bloquer l'addon.
for _, event in ipairs({"GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "GUILDBANKBAGSLOTS_CHANGED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE"}) do pcall(frame.RegisterEvent,frame,event) end
frame:SetScript("OnEvent",function(_,event,interactionType)
  if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_GUILD_UPDATE" then
    guildOpen=false
    local region = ({"US","KR","EU","TW","CN"})[call(GetCurrentRegion)]
    ns.PlayerName = identity()
    playerKey = region and (ns.PlayerName .. "-" .. region .. "@forever") or nil
    ns.PlayerKey = playerKey
    contributor = ns.CurrentGuildKey()~=nil
    active = region=="EU" and call(GetGuildInfo,"player")==GUILD and identity() == TARGET
    if contributor then
    local who = TARGET .. "-" .. (region or "UNKNOWN") .. "@forever"
    if type(DeliriumBankDB) ~= "table" or DeliriumBankDB.character ~= who then
      DeliriumBankDB = { schemaVersion = 1, character = who, guildTabs = {} }
    end
    DeliriumBankDB.guildTabs = DeliriumBankDB.guildTabs or {}
    local guild = call(GetGuildInfo,"player")
    local guildKey=ns.CurrentGuildKey()
    local p=ns.Private();p.guildVaults=p.guildVaults or {}
    if DeliriumBankDB.guildKey then p.guildVaults[DeliriumBankDB.guildKey]=DeliriumBankDB.guildTabs end
    if DeliriumBankDB.guildKey~=guildKey and (DeliriumBankDB.guildKey or DeliriumBankDB.guild~=guild)then DeliriumBankDB.guildTabs=p.guildVaults[guildKey]or {} end
    DeliriumBankDB.guildKey=guildKey
    DeliriumBankDB.guild = guild
    DeliriumBankDB.guildApi = type(GetGuildBankItemLink) == "function" and type(GetNumGuildBankTabs) == "function"
    diagnostics(event)
    end
    refresh()
  else
    if contributor then diagnostics(event) end
    if event == "BANKFRAME_OPENED" then bankOpen = true; refresh()
    elseif event == "BANKFRAME_CLOSED" then bankOpen = false
    elseif contributor and (event == "GUILDBANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and isGuildInteraction(interactionType))) then
      openGuild()
      -- Ne pas exporter une liste locale vide avant réception des données serveur.
    elseif event == "GUILDBANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and isGuildInteraction(interactionType)) then guildOpen = false
    elseif contributor and event == "GUILDBANKBAGSLOTS_CHANGED" then
      -- Une UI déjà ouverte au /reload peut ne pas réémettre son événement d'ouverture.
      if not guildOpen and call(GuildBankFrame and GuildBankFrame.IsShown, GuildBankFrame) then openGuild() end
      captureGuild(call(GetCurrentGuildBankTab))
    elseif event == "PLAYER_LOGOUT" then if contributor then DeliriumBankDB.savedAt = timestamp() end
    else refresh() end
  end
end)
SLASH_DELIRIUMBANK1 = "/deliriumbank"
SlashCmdList.DELIRIUMBANK = function(command)
  command = (command or ""):lower():match("^%s*(.-)%s*$")
  if command == "" or command == "ouvrir" or command == "commandes" or command == "coffres" or command == "config" or command=="courrier" or command=="crafts" then
    if ns.ToggleUI then ns.ToggleUI(command=="crafts" and 6 or command=="courrier" and 5 or command=="config" and 4 or command == "commandes" and 3 or command == "coffres" and 2 or 1) end
    return
  end
  if not contributor then print("Délirium : ce personnage doit appartenir à une guilde."); return end
  if command == "aide" or command == "help" then
    print("Délirium : /deliriumbank = fenêtre ; /deliriumbank commandes = bordereaux ; /deliriumbank etat = diagnostic. /reload enregistre le relevé.")
    return
  end
  captureBags(); captureBank()
  local function state(label, section)
    print("Délirium — " .. label .. ": " .. (section and (#section.items .. " références, relevé du " .. date("%d/%m %H:%M", section.observedAt)) or "pas encore visité"))
  end
  if active then state("sacs",DeliriumBankDB.bags); state("banque",DeliriumBankDB.bank)
  else print("Délirium : ce personnage contribue uniquement au coffre de guilde ; son inventaire personnel reste privé.") end
  if not DeliriumBankDB.guildApi then print("Délirium — banque de guilde : API indisponible sur ce client.")
  else for tab,section in pairs(DeliriumBankDB.guildTabs) do state("guilde, onglet " .. tab,section) end end
  print("Délirium : visitez la banque et chaque onglet de guilde accessible, puis /reload pour enregistrer le relevé.")
end
