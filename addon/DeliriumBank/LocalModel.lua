local _, ns = ...
ns = ns or {}
DeliriumBankAPI = ns

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end
ns.Copy = copy
function ns.Private()
  DeliriumBankPrivate = DeliriumBankPrivate or { schemaVersion = 1, characters = {}, drafts = {} }
  DeliriumBankPrivate.characters = DeliriumBankPrivate.characters or {}
  DeliriumBankPrivate.drafts = DeliriumBankPrivate.drafts or {}
  return DeliriumBankPrivate
end
function ns.PreferenceKey()
  local key=ns.PlayerKey
  if not key then
    local first,last
    if UnitName then first,last=UnitName("player")end
    local realm=GetRealmName and GetRealmName()or ""
    local region=GetCurrentRegion and ({"US","KR","EU","TW","CN"})[GetCurrentRegion()]
    if not first or first==""or not region then return end
    if last and last~=""and last~=realm and not first:find(" "..last,1,true)then first=first.." "..last end
    key=first.."-"..region.."@forever"
  end
  return key.."@"..(GetRealmName and GetRealmName()or "")
end
function ns.Preferences()
  local private=ns.Private();local key=ns.PreferenceKey()
  -- No persistent profile until the character identity is available.
  if not key then return copy(private.preferenceDefaults or private.preferences or {})end
  if not private.preferenceDefaults then
    -- Freeze the former account settings once. Later characters inherit this
    -- snapshot, never the latest changes made on the first migrated character.
    private.preferenceDefaults=copy(private.preferences or {})
  end
  private.characterPreferences=private.characterPreferences or {}
  if not private.characterPreferences[key]then private.characterPreferences[key]=copy(private.preferenceDefaults)end
  return private.characterPreferences[key]
end
function ns.StorePersonal(key, name, section, data)
  if not key or not data then return end
  local private = ns.Private()
  private.characters[key] = private.characters[key] or { name = name }
  private.characters[key][section] = copy(data)
end
local function text(value) return (tostring(value or ""):gsub("|", "||"):gsub("[\r\n]", " ")) end
ns.Text = text
function ns.CurrentGuildKey()
  local guild=GetGuildInfo and GetGuildInfo("player")
  if not guild or guild=="" then return nil end
  local realm=GetRealmName and GetRealmName()or ""
  if realm=="" then return guild,guild end
  return guild.."@"..realm.."#"..tostring(GetCurrentRegion and GetCurrentRegion()or 0),guild
end
function ns.GuildShareStore()
  local key=ns.CurrentGuildKey();if not key then return {} end
  local p=ns.Private();p.guildShares=p.guildShares or {};p.guildShares[key]=p.guildShares[key]or {}
  return p.guildShares[key]
end
function ns.GuildShareVisible(actor)
  if not ns.CurrentGuildKey()then return false end
  if not GetNumGuildMembers or not GetGuildRosterInfo then return true end
  local wanted=tostring(actor or ""):lower()
  local function clean(n)return tostring(n or ""):gsub("%-[^%-]+$",""):lower()end
  if clean(ns.PlayerName)==clean(wanted)then return true end
  for i=1,GetNumGuildMembers()do if clean(GetGuildRosterInfo(i))==clean(wanted)then return true end end
  return false
end
function ns.Summary(private, shared, search, scope)
  private, shared = private or {}, shared or {}
  search, scope = (search or ""):lower(), scope or "all"
  local sources,seen={},{}
  local guildKey,guild=ns.CurrentGuildKey()
  if scope~="personal" and guildKey and shared.guild==guild and (not shared.guildKey or shared.guildKey==guildKey)then
    local tabs={};for id in pairs(shared.guildTabs or {})do tabs[#tabs+1]=id end
    table.sort(tabs,function(a,b)return tonumber(a)<tonumber(b)end)
    for _,id in ipairs(tabs)do local section=shared.guildTabs[id]
      sources[#sources+1]={label="Onglet "..id.." · "..(section.name or "Sans nom"),heading="Banque de guilde · "..guild,section=section}
    end
  end
  if scope~="guild" then
    local shares=guildKey and private.guildShares and private.guildShares[guildKey]or {}
    local names={};for name in pairs(shares)do names[#names+1]=name end;table.sort(names)
    for _,name in ipairs(names)do local share=shares[name]
      if share.actor~=ns.PlayerName and ns.GuildShareVisible(share.actor)then
        local ids={};for id in pairs(share.sections or {})do ids[#ids+1]=id end;table.sort(ids)
        for _,id in ipairs(ids)do
          sources[#sources+1]={label=share.actor.." · "..(id<6 and (id==0 and "Sac à dos" or id==5 and "Composants" or "Sac "..id)or "Banque, onglet "..(id-5)),heading="Partages des membres · "..guild,section=share.sections[id]}
        end
      end
    end
    if ns.PlayerKey then local personal=(private.characters or {})[ns.PlayerKey]or {}
      sources[#sources+1]={label=personal.name or ns.PlayerName or "Ce personnage",heading="Banque personnelle",section=personal.bank}
    end
  end
  local rows, units, missing = {}, 0, 0
  for _, source in ipairs(sources) do
    missing=missing+(source.missingParts or 0)
    if not source.section then missing = missing + ((source.missingParts or 0)>0 and 0 or 1)
    else for _, item in ipairs(source.section.items or {}) do
      local name = item.name ~= "" and item.name or ("Objet #" .. item.id)
      if search == "" or name:lower():find(search, 1, true) or source.label:lower():find(search, 1, true) or tostring(item.id) == search then
        rows[#rows + 1] = { id = item.id, name = name, count = item.count, bound = item.bound, location = source.label, observedAt = item.observedAt or source.section.observedAt, origins=item.origins }
        units = units + item.count
        seen[item.id] = true
      end
    end end
  end
  table.sort(rows, function(a,b) if a.name == b.name then return a.location < b.location end return a.name < b.name end)
  local references = 0
  for _ in pairs(seen) do references = references + 1 end
  return { rows = rows, units = units, references = references, missing = missing, sources = sources }
end
function ns.Draft(private, key)
  return copy(private and private.drafts and private.drafts[key] or { items = {}, note = "" })
end
function ns.IconLayout(summary, filtered)
  local byLocation, layout, y = {}, { groups = {}, cells = {} }, 0
  for _, item in ipairs(summary.rows) do
    byLocation[item.location] = byLocation[item.location] or {}
    table.insert(byLocation[item.location],item)
  end
  local heading
  for _, source in ipairs(summary.sources) do
    local items = byLocation[source.label] or {}
    if #items > 0 or not filtered then
      if source.heading and source.heading~=heading then
        heading=source.heading;layout.groups[#layout.groups+1]={label=heading,y=y,heading=true};y=y+28
      end
      local units = 0
      for _, item in ipairs(items) do units = units + item.count end
      layout.groups[#layout.groups+1] = { label = source.label, y = y, references = #items, units = units, observedAt = source.section and source.section.observedAt, missing = not source.section,missingParts=source.missingParts }
      y = y + 28
      for index, item in ipairs(items) do
        layout.cells[#layout.cells+1] = { item = item, x = ((index-1)%14)*40 + 4, y = y + math.floor((index-1)/14)*40 }
      end
      y = y + math.ceil(#items/14)*40 + 12
    end
  end
  layout.height = math.max(1,y)
  return layout
end
function ns.AddLine(draft, name, quantity, id)
  local linkID=type(name)=="string" and tonumber(name:match("item:(%d+)"))
  if linkID then id=linkID;name=name:match("%[(.-)%]") or name end
  name = tostring(name or ""):match("^%s*(.-)%s*$")
  quantity = tonumber(quantity)
  if name == "" or #name > 200 then return nil, "Indique un objet (200 caractères maximum)." end
  if not quantity or quantity < 1 or quantity > 1000000 or quantity ~= math.floor(quantity) then return nil, "La quantité doit être un nombre entier entre 1 et 1 000 000." end
  if #draft.items >= 50 then return nil, "Le bordereau peut contenir 50 lignes maximum." end
  if id~=nil and (type(id)~="number" or id<1 or id>2147483647 or id%1~=0)then return nil,"Identifiant d’objet invalide."end
  draft.items[#draft.items + 1] = { name = name, count = quantity, id=id }
  return true
end
function ns.SaveDraft(key, draft)
  if not key then return nil, "Le personnage n'est pas encore prêt." end
  if #draft.items > 50 or #(draft.note or "") > 1000 then return nil, "Bordereau trop long." end
  local checked = { items = {}, note = draft.note or "", requestType=draft.requestType or "craft", savedAt = GetServerTime() }
  if checked.requestType~="craft" and checked.requestType~="materials"then return nil,"Type de demande invalide."end
  for _, item in ipairs(draft.items) do
    local ok, err = ns.AddLine(checked, item.name, item.count,item.id)
    if not ok then return nil, err end
  end
  ns.Private().drafts[key] = checked
  return true
end
