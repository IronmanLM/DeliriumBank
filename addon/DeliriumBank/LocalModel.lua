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
function ns.StorePersonal(key, name, section, data)
  if not key or not data then return end
  local private = ns.Private()
  private.characters[key] = private.characters[key] or { name = name }
  private.characters[key][section] = copy(data)
end
local function text(value) return (tostring(value or ""):gsub("|", "||"):gsub("[\r\n]", " ")) end
ns.Text = text
function ns.Summary(private, shared, search, scope)
  private, shared = private or {}, shared or {}
  search, scope = (search or ""):lower(), scope or "all"
  local sources, characters, seen = {}, {}, {}
  for key, character in pairs(private.characters or {}) do characters[key] = character end
  if shared.character then
    local old = characters[shared.character] or { name = shared.character:gsub("%-EU@forever$", "") }
    local current = { name = old.name }
    for _, part in ipairs({"bags", "bank"}) do
      local a, b = old[part], shared[part]
      current[part] = a and (not b or a.observedAt >= b.observedAt) and a or b
    end
    characters[shared.character] = current
  end
  if scope ~= "personal" then
    local tabs = {}
    for tab in pairs(shared.guildTabs or {}) do tabs[#tabs + 1] = tab end
    table.sort(tabs, function(a,b) return tonumber(a) < tonumber(b) end)
    for _, tab in ipairs(tabs) do
      local section = shared.guildTabs[tab]
      sources[#sources + 1] = { label = "Onglet " .. tab .. " · " .. (section.name or "Sans nom"), section = section }
    end
  end
  for _,source in ipairs(sources)do source.heading="Banque de guilde · "..(shared.guild or "Délirium") end
  if scope~="guild" then
    local target=shared.character or "Grandgourou Skippy-EU@forever"
    local character=characters[target] or {}
    local parts={};local merged={};local byID={};local oldest;local missingParts=0
    for _,part in ipairs({"bank","bags"})do
      local section=character[part]
      if not section then missingParts=missingParts+1
      else
        oldest=math.min(oldest or section.observedAt,section.observedAt)
        for _,item in ipairs(section.items or {})do
          if item.bound~=true and item.id~=6948 then
          local key=tostring(item.id)..":"..tostring(item.bound)
          local value=byID[key]
          if not value then value=copy(item);value.count=0;value.origins={};byID[key]=value;merged[#merged+1]=value end
          value.count=value.count+item.count
          value.observedAt=math.min(value.observedAt or section.observedAt,section.observedAt)
          value.origins[part=="bank" and "Banque de Skippy" or "Sacs de Skippy"]=true
          end
        end
      end
    end
    sources[#sources+1]={label="Skippy · Banque + sacs",heading="Grandgourou Skippy",section=oldest and {observedAt=oldest,items=merged} or nil,missingParts=missingParts}
    local shares=private.guildShares and private.guildShares["Délirium"] or {}
    local names={};for name in pairs(shares)do names[#names+1]=name end;table.sort(names)
    for _,name in ipairs(names)do
      local share=shares[name]
      if share.actor~= "Grandgourou Skippy" then
        local ids={};for id in pairs(share.sections or {})do ids[#ids+1]=id end;table.sort(ids)
        for _,id in ipairs(ids)do
          sources[#sources+1]={label=share.actor.." · "..(id<6 and (id==0 and "Sac à dos" or id==5 and "Composants" or "Sac "..id) or "Banque, onglet "..(id-5)),heading="Partages des membres",section=share.sections[id]}
        end
      end
    end
    if ns.PlayerKey and ns.PlayerKey~=target then
      local personal=characters[ns.PlayerKey] or {}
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
function ns.AddLine(draft, name, quantity)
  name = tostring(name or ""):match("^%s*(.-)%s*$")
  quantity = tonumber(quantity)
  if name == "" or #name > 200 then return nil, "Indique un objet (200 caractères maximum)." end
  if not quantity or quantity < 1 or quantity > 1000000 or quantity ~= math.floor(quantity) then return nil, "La quantité doit être un nombre entier entre 1 et 1 000 000." end
  if #draft.items >= 50 then return nil, "Le bordereau peut contenir 50 lignes maximum." end
  draft.items[#draft.items + 1] = { name = name, count = quantity }
  return true
end
function ns.SaveDraft(key, draft)
  if not key then return nil, "Le personnage n'est pas encore prêt." end
  if #draft.items > 50 or #(draft.note or "") > 1000 then return nil, "Bordereau trop long." end
  local checked = { items = {}, note = draft.note or "", savedAt = GetServerTime() }
  for _, item in ipairs(draft.items) do
    local ok, err = ns.AddLine(checked, item.name, item.count)
    if not ok then return nil, err end
  end
  ns.Private().drafts[key] = checked
  return true
end
