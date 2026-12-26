local _, ns = ...
ns = ns or DeliriumBankAPI
local PREFIX="DELIBANK_INV1"
local assemblies,queue,pumping,queued={}, {},false,false
local generation=0
local replyAfterPump=false
local discoveryRequested=false
local function member()return ns.CurrentGuildKey()~=nil end
local context
local function resetContext()
  local key=ns.CurrentGuildKey()
  if key==context then return end
  context=key;generation=generation+1;queue={};assemblies={};queued=false;replyAfterPump=false
  ns.lastShareSignature=nil;ns.lastInventoryRequest=nil;discoveryRequested=false
end
local function canonical(name)
  if type(Ambiguate)=="function" then name=Ambiguate(name,"none")end
  return tostring(name or ""):gsub("%-[^%-]+$",""):lower()
end
local function enc(value)return (tostring(value):gsub("([^%w_.%-])",function(c)return string.format("%%%02X",c:byte())end))end
local function dec(value)return (value:gsub("%%(%x%x)",function(h)return string.char(tonumber(h,16))end))end
local function split(value,sep)local out={};for part in (value..sep):gmatch("(.-)"..sep)do out[#out+1]=part end;return out end
local function store()
  return ns.GuildShareStore()
end
function ns.SelectedInventory()
  local settings=ns.SharingPrefs();local character=ns.Private().characters[ns.PlayerKey] or {}
  local selected={}
  if settings.enabled and member() then
    for _,part in ipairs({"bags","bank"})do
      local cached=character[part]
      local containers=cached and cached.containers or {}
      if cached and not cached.containers then
        local all=true;local first,last=part=="bags" and 0 or 6,part=="bags" and 5 or 14
        for id=first,last do if not settings.containers[id] then all=false end end
        if all then containers={[first]=cached}end
      end
      for id,section in pairs(containers)do
        if settings.containers[id] then
          local value={observedAt=section.observedAt,items={}}
          for _,item in ipairs(section.items or {})do
            if item.bound~=true and item.id~=6948 then value.items[#value.items+1]=ns.Copy(item)end
          end
          selected[id]=value
        end
      end
    end
  end
  return selected
end
local function publicPart(selected,bank,force)
  local result={observedAt=GetServerTime(),items={}}
  for id,section in pairs(selected)do
    if (id>=6)==bank then
      if not force then result.observedAt=math.min(result.observedAt,section.observedAt)end
      for _,item in ipairs(section.items)do result.items[#result.items+1]=ns.Copy(item)end
    end
  end
  return result
end
local function pump()
  resetContext()
  local message=table.remove(queue,1)
  if not message then
    pumping=false
    if replyAfterPump then replyAfterPump=false;ns.RefreshSharing(true)end
    return
  end
  if member() then
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,PREFIX,message,"GUILD")
    if not ok or (type(result)=="number" and result~=0) then
      ns.ShareStatus="Partage refusé par le jeu ; réessayez Synchroniser.";queue={};pumping=false;return
    end
  end
  C_Timer.After(0.18,pump)
end
local function send(message)
  queue[#queue+1]=message
  if not pumping then pumping=true;C_Timer.After(0.1,pump)end
end
function ns.RefreshSharing(force,permissionsChanged)
  resetContext()
  if not ns.PlayerKey or not member() then return end
  local prefs=ns.SharingPrefs();local selected=ns.SelectedInventory()
  -- Le chemin Discord existant reste limité à Skippy, avec les mêmes choix.
  if ns.PlayerName=="Grandgourou Skippy" and GetGuildInfo("player")=="Délirium" and GetCurrentRegion()==3 and DeliriumBankDB then
    DeliriumBankDB.bags=publicPart(selected,false,force);DeliriumBankDB.bank=publicPart(selected,true,force)
  end
  if not prefs.enabled and not prefs.published and not force then return end
  local signature={prefs.enabled and "on" or "off"}
  local ids={};for id in pairs(selected)do ids[#ids+1]=id end;table.sort(ids)
  for _,id in ipairs(ids)do
    signature[#signature+1]=tostring(id)
    for _,item in ipairs(selected[id].items)do signature[#signature+1]=item.id..":"..item.count..":"..tostring(item.bound)..":"..(item.name or "")end
  end
  local fingerprint=table.concat(signature,"|")
  if not force and ns.lastShareSignature==fingerprint then return end
  ns.lastShareSignature=fingerprint
  if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
  if permissionsChanged then queue={};replyAfterPump=false
  elseif pumping then replyAfterPump=true;return end
  if queued and not force then return end
  queued=true;generation=generation+1;local scheduled=generation
  -- Une demande de synchronisation ne doit pas couper un relevé en cours.
  C_Timer.After(0.8,function()
    resetContext()
    if scheduled~=generation then return end
    queued=false
    if not member() then return end
    local sections=ns.SelectedInventory();local settings=ns.SharingPrefs()
    local rev=math.max(tonumber(settings.revision) or 0,GetServerTime()*1000.0)+1;settings.revision=string.format("%.0f",rev)
    local chunks={"I1",string.format("%.0f",rev),enc(ns.PlayerName)}
    local ids={};for id in pairs(sections)do ids[#ids+1]=id end;table.sort(ids)
    for _,id in ipairs(ids)do
      local section=sections[id];local items={}
      for _,item in ipairs(section.items)do items[#items+1]=table.concat({item.id,item.count,item.bound==false and "f" or "u",enc((item.name or ""):sub(1,200))},",")end
      chunks[#chunks+1]=id..":"..math.floor(section.observedAt)..":"..table.concat(items,";")
    end
    local wire=table.concat(chunks,"|")
    if #wire>180000 then ns.ShareStatus="Partage trop volumineux ; sélectionnez moins d’emplacements.";return end
    store()[canonical(ns.PlayerName)]={actor=ns.PlayerName,revision=string.format("%.0f",rev),sections=sections}
    settings.published=true
    local total=math.ceil(#wire/180)
    for i=1,total do send(table.concat({string.format("%.0f",rev),i,total,wire:sub((i-1)*180+1,i*180)},"|"))end
    ns.ShareStatus=settings.enabled and "Emplacements sélectionnés partagés avec les addons de guilde." or "Partage désactivé ; retrait annoncé aux membres connectés."
    if ns.RefreshUI then ns.RefreshUI()end
  end)
end
function ns.RequestInventory()
  resetContext()
  if member() and C_ChatInfo and C_ChatInfo.SendAddonMessage then if ns.SharingPrefs().enabled or ns.SharingPrefs().published then ns.RefreshSharing(true)end;send("Q1")end
end
function ns.ReceiveInventory(prefix,message,channel,sender)
  resetContext()
  if prefix~=PREFIX or channel~="GUILD" or not member() or type(message)~="string" or #message>255 then return end
  if message=="Q1" then
    if canonical(sender)~=canonical(ns.PlayerName) and (ns.SharingPrefs().enabled or ns.SharingPrefs().published) then
      local now=GetServerTime()
      if now-(ns.lastInventoryRequest or 0)>=20 then ns.lastInventoryRequest=now;ns.RefreshSharing(true)end
    end
    return
  end
  local rev,index,total,chunk=message:match("^(%d+)|(%d+)|(%d+)|(.*)$")
  rev,index,total=tonumber(rev),tonumber(index),tonumber(total)
  if not rev or rev<1 or rev>(GetServerTime()+300)*1000.0 or not total or total<1 or total>1000 or index<1 or index>total or #chunk>180 then return end
  local count=0
  for key,a in pairs(assemblies)do if GetServerTime()-a.at>300 then assemblies[key]=nil else count=count+1 end end
  local key=sender..":"..rev
  if not assemblies[key] and count>=16 then return end
  local a=assemblies[key] or {at=GetServerTime(),parts={},count=0,total=total};assemblies[key]=a
  if a.total~=total then assemblies[key]=nil;return end
  if not a.parts[index] then a.parts[index]=chunk;a.count=a.count+1 end
  if a.count~=total then return end
  assemblies[key]=nil
  local values=split(table.concat(a.parts),"|")
  local actor=values[3] and dec(values[3])
  if values[1]~="I1" or tonumber(values[2])~=rev or not actor or #actor>120 or canonical(actor)~=canonical(sender) then return end
  local old=store()[canonical(actor)]
  if old and (tonumber(old.revision) or 0)>=rev then return end
  local sections={};local itemCount=0
  for i=4,#values do
    local id,at,items=values[i]:match("^(%d+):(%d+):(.*)$");id,at=tonumber(id),tonumber(at)
    if not id or id>14 or not at or at<1 or at>GetServerTime()+300 or sections[id] then return end
    local section={observedAt=at,items={}};sections[id]=section
    if items~="" then for _,cell in ipairs(split(items,";"))do
      local fields=split(cell,",");local item,quantity=tonumber(fields[1]),tonumber(fields[2]);local name=fields[4] and dec(fields[4])
      if #fields~=4 or not item or item<1 or item%1~=0 or item==6948 or not quantity or quantity<1 or quantity%1~=0 or quantity>1000000 or not name or #name>200 or (fields[3]~="f" and fields[3]~="u") then return end
      local entry={id=item,count=quantity,name=name};if fields[3]=="f" then entry.bound=false end
      section.items[#section.items+1]=entry;itemCount=itemCount+1
      if itemCount>2000 then return end
    end end
  end
  store()[canonical(actor)]={actor=actor,revision=string.format("%.0f",rev),sections=sections}
  if ns.RefreshUI then ns.RefreshUI()end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"CHAT_MSG_ADDON","PLAYER_ENTERING_WORLD","PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(_,event,...)
  resetContext()
  if event=="GUILD_ROSTER_UPDATE" and ns.RefreshUI then ns.RefreshUI()end
  if event=="CHAT_MSG_ADDON" then ns.ReceiveInventory(...)
  elseif member() and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    if event~="GUILD_ROSTER_UPDATE" then
      local roster=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
      if roster then pcall(roster)end
    end
    if not discoveryRequested then
      discoveryRequested=true
      C_Timer.After(3,function()if member() then ns.RequestInventory()end end)
    end
  else discoveryRequested=false end
end)
