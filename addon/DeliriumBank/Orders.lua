local _, ns = ...
ns = ns or DeliriumBankAPI
local PREFIX = "DELIBANK_ORD1"
local function guild()return GetGuildInfo("player")end
local priority = { CREATE = 0, TAKE = 1, DEPOSIT = 2, CLOSE = 3, CANCEL = 4 }
local function canonical(name)
  if type(Ambiguate) == "function" then name = Ambiguate(name, "none") end
  return tostring(name or ""):gsub("%-[^%-]+$", ""):lower()
end
local function member() return ns.CurrentGuildKey()~=nil end
local function valid(event)
  if type(event) ~= "table" or not priority[event.kind] or not member() or event.guild ~= guild() then return false end
  if event.guildKey and event.guildKey~=ns.CurrentGuildKey()then return false end
  if not event.guildKey and (guild()~="Délirium" or GetCurrentRegion()~=3)then return false end
  for _, key in ipairs({"id", "orderId"}) do
    if type(event[key]) ~= "string" or #event[key] > 80 or not event[key]:match("^[%w_:%-]+$") then return false end
  end
  if type(event.actor) ~= "string" or #event.actor < 1 or #event.actor > 120 then return false end
  if type(event.at) ~= "number" or event.at % 1 ~= 0 or event.at < 1 or event.at > GetServerTime() + 300 then return false end
  if event.kind == "CREATE" then
    if event.requestType~=nil and event.requestType~="craft" and event.requestType~="materials"then return false end
    if event.id ~= event.orderId or type(event.items) ~= "table" or #event.items < 1 or #event.items > 50 or type(event.note or "") ~= "string" or #(event.note or "") > 1000 then return false end
    for _, item in ipairs(event.items) do
      if type(item) ~= "table" or type(item.name) ~= "string" or #item.name < 1 or #item.name > 200 or type(item.count) ~= "number" or item.count % 1 ~= 0 or item.count < 1 or item.count > 1000000 then return false end
      if item.id~=nil and (type(item.id)~="number"or item.id<1 or item.id>2147483647 or item.id%1~=0)then return false end
    end
  end
  return true
end
function ns.OrderList(events)
  local sorted, orders = {}, {}
  for _, event in pairs(events or {}) do if valid(event) then sorted[#sorted + 1] = event end end
  table.sort(sorted, function(a,b)
    if a.at ~= b.at then return a.at < b.at end
    if priority[a.kind] ~= priority[b.kind] then return priority[a.kind] < priority[b.kind] end
    if a.actor ~= b.actor then return a.actor < b.actor end
    return a.id < b.id
  end)
  for _, event in ipairs(sorted) do
    local order = orders[event.orderId]
    if event.kind == "CREATE" and not order then
      orders[event.orderId] = { id = event.id, creator = event.actor, createdAt = event.at, updatedAt = event.at, items = ns.Copy(event.items), note = event.note or "", requestType=event.requestType or "craft", status = "OPEN" }
    elseif order and event.at >= order.createdAt then
      local creator = canonical(order.creator) == canonical(event.actor)
      local assignee = order.claimedBy and canonical(order.claimedBy) == canonical(event.actor)
      local oldStatus = order.status
      if event.kind == "TAKE" and order.status == "OPEN" then order.status, order.claimedBy = "TAKEN", event.actor
      elseif event.kind == "DEPOSIT" and order.status == "TAKEN" and assignee then order.status = "DEPOSITED"
      elseif event.kind == "CLOSE" and order.status == "DEPOSITED" and creator then order.status = "CLOSED"
      elseif event.kind == "CANCEL" and creator and order.status ~= "CLOSED" then order.status = "CANCELLED" end
      if oldStatus ~= order.status then order.updatedAt = event.at end
    end
  end
  local list = {}
  for _, order in pairs(orders) do list[#list + 1] = order end
  table.sort(list, function(a,b) if a.createdAt == b.createdAt then return a.id < b.id end return a.createdAt > b.createdAt end)
  return list
end
local function enc(value) return (tostring(value or ""):gsub("([^%w_.%-])",function(c) return string.format("%%%02X",c:byte()) end)) end
local function dec(value) return (value:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)) end
local function split(value, separator)
  local out = {}
  for v in (value .. separator):gmatch("(.-)" .. separator) do out[#out + 1] = v end
  return out
end
function ns.EncodeOrder(event)
  local items = {}
  for _, item in ipairs(event.items or {}) do items[#items + 1] = enc(item.name) .. "," .. item.count..","..(item.id or "") end
  return table.concat({"E2", event.id, event.orderId, event.kind, event.at, enc(event.actor), enc(event.guild), enc(event.note), table.concat(items,";"),event.requestType or "craft",enc(event.guildKey or ns.CurrentGuildKey())},"|")
end
function ns.DecodeOrder(wire)
  if type(wire) ~= "string" or #wire > 20000 then return nil end
  local p = split(wire,"|")
  local modern=p[1]=="E2"
  if not ((modern and #p==11)or(p[1]=="E1"and #p==9)) then return nil end
  local event = { id = p[2], orderId = p[3], kind = p[4], at = tonumber(p[5]), actor = dec(p[6]), guild = dec(p[7]), note = dec(p[8]), items = {} }
  if modern then event.requestType=p[10];event.guildKey=dec(p[11]);if event.guildKey==""then return nil end end
  if p[9] ~= "" then
    for _, cell in ipairs(split(p[9],";")) do
      local values = split(cell,",")
      if #values ~= (modern and 3 or 2) then return nil end
      if modern and values[3]~=""and not tonumber(values[3])then return nil end
      event.items[#event.items + 1] = { name = dec(values[1]), count = tonumber(values[2]),id=modern and tonumber(values[3])or nil }
    end
  end
  return valid(event) and event or nil
end
local queue, pumping, assemblies, announced = {}, false, {}, {}
local announcementSeq = 0
local queueGuild
local function context()
  local key=ns.CurrentGuildKey()
  if key~=queueGuild then queueGuild=key;queue={};assemblies={};announced={}end
end
local function pump()
  context()
  if #queue == 0 then pumping = false; return end
  local message = table.remove(queue,1)
  if member() and C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, "GUILD")
    if not ok or (type(result) == "number" and result ~= 0) then
      ns.CommStatus = "Envoi refusé par le jeu ; réessaie la synchronisation hors combat et hors instance."
      ns.CommError = true
      queue, pumping = {}, false
      if ns.RefreshOrders then ns.RefreshOrders() end
      return
    end
  end
  C_Timer.After(0.15,pump)
end
local function enqueue(message)
  context()
  if #queue >= 4000 then return nil, "Synchronisation occupée ; réessaie dans quelques instants." end
  queue[#queue + 1] = message
  if not pumping then pumping = true; C_Timer.After(0.05,pump) end
  return true
end
local function ready()
  context()
  if not member() then return nil, "Rejoins une guilde pour publier une demande." end
  if not C_ChatInfo or type(C_ChatInfo.SendAddonMessage) ~= "function" or type(C_ChatInfo.RegisterAddonMessagePrefix) ~= "function" then return nil, "Le canal d'addon de guilde n'est pas disponible." end
  local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX)
  if not ok or result == false then return nil, "Impossible d'ouvrir le canal d'addon de guilde." end
  return true
end
local function eventStore()
  local private = ns.Private()
  private.guildEvents = private.guildEvents or {}
  return private.guildEvents
end
ns.OrderEvents=eventStore
local function eventCount()
  local total = 0
  for _ in pairs(eventStore()) do total = total + 1 end
  return total
end
local function newid()
  local guid = type(UnitGUID) == "function" and UnitGUID("player") or "local"
  return tostring(guid):gsub("[^%w%-]","") .. ":" .. GetServerTime() .. ":" .. string.format("%08x",math.random(0,2147483647))
end
local function broadcast(event, replica)
  local wire = ns.EncodeOrder(event)
  if #wire > 20000 then return nil, "Bordereau trop long pour le canal de guilde." end
  local total = math.ceil(#wire/180)
  if #queue + total + 1 > 4000 then return nil, "Canal occupé ; réessaie dans quelques instants." end
  enqueue("H1|" .. event.id)
  local transfer = string.format("%x%08x",GetServerTime(),math.random(0,2147483647))
  for i = 1,total do enqueue(table.concat({replica and "S1" or "D1",transfer,i,total,wire:sub((i-1)*180+1,i*180)},"|")) end
  return true
end
local function changed()
  if ns.RefreshOrders then ns.RefreshOrders() end
end
function ns.PublishDraft(draft)
  local ok, err = ready()
  if not ok then return nil, err end
  if #draft.items < 1 then return nil, "Ajoute au moins un objet au bordereau." end
  if eventCount() >= 1000 then return nil, "Le registre local est plein." end
  local id = newid()
  local event = { id = id, orderId = id, kind = "CREATE", at = GetServerTime(), actor = ns.PlayerName, guild = guild(), guildKey=ns.CurrentGuildKey(), requestType=draft.requestType or "craft",items = ns.Copy(draft.items), note = draft.note or "" }
  if not valid(event) then return nil, "Le bordereau contient des valeurs invalides." end
  ok, err = broadcast(event,false)
  if not ok then return nil, err end
  eventStore()[id] = event
  ns.CommStatus = "Bordereau publié sur le canal de guilde (membres équipés de l'addon)."
  ns.CommError = false
  changed()
  return id
end
function ns.OrderAction(orderId, kind)
  local ok, err = ready()
  if not ok then return nil, err end
  local order
  for _, current in ipairs(ns.OrderList(eventStore())) do if current.id == orderId then order = current end end
  if not order then return nil, "Commande introuvable ; synchronise le registre." end
  local actor = canonical(ns.PlayerName)
  local allowed = (kind == "TAKE" and order.status == "OPEN") or
    (kind == "DEPOSIT" and order.status == "TAKEN" and canonical(order.claimedBy) == actor) or
    (kind == "CLOSE" and order.status == "DEPOSITED" and canonical(order.creator) == actor) or
    (kind == "CANCEL" and order.status ~= "CLOSED" and order.status ~= "CANCELLED" and canonical(order.creator) == actor)
  if not allowed then return nil, "Cette action n'est plus disponible pour ce personnage." end
  if eventCount() >= 1000 then return nil, "Le registre local est plein." end
  local event = { id = newid(), orderId = orderId, kind = kind, at = math.max(GetServerTime(),order.updatedAt), actor = ns.PlayerName, guild = guild(),guildKey=ns.CurrentGuildKey() }
  ok, err = broadcast(event,false)
  if not ok then return nil, err end
  eventStore()[event.id] = event
  changed()
  return true
end
local requestedAt = 0
function ns.RequestOrders()
  local ok, err = ready()
  if not ok then return nil, err end
  if GetServerTime() - requestedAt < 10 then return true end
  requestedAt = GetServerTime()
  enqueue("R1")
  ns.CommStatus = "Recherche des bordereaux auprès des membres connectés…"
  ns.CommError = false
  return true
end
function ns.ReceiveOrders(prefix, message, channel, sender)
  context()
  if prefix ~= PREFIX or channel ~= "GUILD" or not member() or type(message) ~= "string" or #message > 255 then return end
  if message == "R1" then
    if canonical(sender) == canonical(ns.PlayerName) then return end
    ns._requests = ns._requests or {}
    if GetServerTime() - (ns._requests[sender] or 0) < 20 then return end
    ns._requests[sender] = GetServerTime()
    local requestSeq,requestGuild = announcementSeq,ns.CurrentGuildKey()
    C_Timer.After(1 + math.random()*2,function()
      if not member()or requestGuild~=ns.CurrentGuildKey() then return end
      for _, event in pairs(eventStore()) do
        if valid(event)and (announced[event.id] or 0) <= requestSeq then broadcast(event,true) end
      end
    end)
    return
  end
  local announcement = message:match("^H1|([%w_:%-]+)$")
  if announcement then
    if eventStore()[announcement] then announcementSeq = announcementSeq + 1; announced[announcement] = announcementSeq end
    return
  end
  local mode, transfer, index, total, chunk = message:match("^([DS]1)|(%x+)|(%d+)|(%d+)|(.*)$")
  index, total = tonumber(index), tonumber(total)
  if not mode or #transfer > 32 or not total or total < 1 or total > 112 or index < 1 or index > total or #chunk > 180 then return end
  local count = 0
  for key, pending in pairs(assemblies) do
    if GetServerTime() - pending.at > 60 then assemblies[key] = nil else count = count + 1 end
  end
  local key = sender .. ":" .. transfer
  if not assemblies[key] and count >= 32 then return end
  local pending = assemblies[key] or { at = GetServerTime(), total = total, mode = mode, parts = {}, count = 0 }
  assemblies[key] = pending
  if pending.total ~= total or pending.mode ~= mode then assemblies[key] = nil; return end
  if not pending.parts[index] then pending.parts[index] = chunk; pending.count = pending.count + 1 end
  if pending.count ~= total then return end
  assemblies[key] = nil
  local event = ns.DecodeOrder(table.concat(pending.parts))
  if not event or (mode == "D1" and canonical(event.actor) ~= canonical(sender)) then return end
  local store = eventStore()
  if store[event.id] or eventCount() >= 1000 then return end
  store[event.id] = event
  ns.CommStatus = "Registre de guilde mis à jour."
  changed()
end
local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("PLAYER_LOGIN")
local function register()
  if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX) end
end
register()
events:SetScript("OnEvent",function(_,event,prefix,message,channel,sender)
  if event == "PLAYER_LOGIN" then register() else ns.ReceiveOrders(prefix,message,channel,sender) end
end)
