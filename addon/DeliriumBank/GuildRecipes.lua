local _,ns=...
ns=ns or DeliriumBankAPI
local PREFIX="DELIBANK_REC1"
local queue,assemblies={},{}
local pumping,context,enabled,lastRequest,lastReply,revision
local throttleRetries=0
local sentCatalog=false
local function key()return ns.CurrentGuildKey()end
local function canonical(name)
  if type(Ambiguate)=="function"then name=Ambiguate(name,"none")end
  return tostring(name or ""):gsub("%-[^%-]+$",""):lower()
end
local function enc(v)return(tostring(v or ""):gsub("([^%w_.%-])",function(c)return string.format("%%%02X",c:byte())end))end
local function dec(v)return(v:gsub("%%(%x%x)",function(h)return string.char(tonumber(h,16))end))end
local function split(v,s)local t={};for p in(v..s):gmatch("(.-)"..s)do t[#t+1]=p end;return t end
local function reset()
  local k=key();if k~=context then context=k;queue={};assemblies={};enabled=false;lastRequest=nil;lastReply=nil;revision=nil;throttleRetries=0;sentCatalog=false end
end
local function store()
  local k=key();if not k then return{}end
  local p=ns.Private();p.guildRecipes=p.guildRecipes or{};p.guildRecipes[k]=p.guildRecipes[k]or{};return p.guildRecipes[k]
end
local function changed()if ns.RefreshRecipeCatalog then ns.RefreshRecipeCatalog()end end
local function pump()
  reset();local m=queue[1]
  if not m then
    pumping=false
    if sentCatalog then sentCatalog=false;ns.RecipeCatalogStatus="Catalogue partagé. Les recettes reçues restent disponibles pour ta guilde.";changed()end
    return
  end
  if key()and C_ChatInfo and C_ChatInfo.SendAddonMessage then
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,PREFIX,m,"GUILD")
    if ok and(result==3 or result==8)and throttleRetries<5 then
      throttleRetries=throttleRetries+1;C_Timer.After(math.min(8,2^throttleRetries),pump);return
    end
    if not ok or(type(result)=="number"and result~=0)then queue={};pumping=false;sentCatalog=false;ns.RecipeCatalogStatus="Partage des recettes refusé ; réessaie Synchroniser.";changed();return end
  end
  if m:match("^C1|")then sentCatalog=true end
  table.remove(queue,1);throttleRetries=0;C_Timer.After(1.1,pump)
end
local function send(m)
  if #queue>=2200 then return false end
  queue[#queue+1]=m;if not pumping then pumping=true;C_Timer.After(.1,pump)end;return true
end
local function reagentWire(reagents)
  local parts={}
  for _,m in ipairs(reagents or{})do parts[#parts+1]=table.concat({m.id,m.count or 1,enc(m.name or("Objet #"..m.id))},",")end
  return table.concat(parts,"~")
end
function ns.EncodeGuildRecipes(actor,recipes,at)
  local lines={"C2|"..enc(key()).."|"..enc(actor).."|"..at}
  for _,r in ipairs(recipes)do lines[#lines+1]=table.concat({r.itemID,r.spellID or 0,enc(r.profession),enc(r.name),r.observedAt or at,reagentWire(r.reagents)},"|")end
  return table.concat(lines,";")
end
function ns.DecodeGuildRecipes(wire)
  if type(wire)~="string"or #wire>350000 then return end
  local lines=split(wire,";");local h=split(lines[1],"|");local at=tonumber(h[4])
  if #h~=4 or(h[1]~="C1"and h[1]~="C2")or dec(h[2])~=key()or not at or at%1~=0 or at<1 or at>GetServerTime()+300 or #lines>3001 then return end
  local actor=dec(h[3]);if #actor<1 or #actor>120 then return end
  local result={actor=actor,at=at,recipes={}}
  for i=2,#lines do
    local p=split(lines[i],"|");local id,spell,seen=tonumber(p[1]),tonumber(p[2]),tonumber(p[5])
    if #p~=(h[1]=="C2"and 6 or 5)or not id or id%1~=0 or id<1 or id>2147483647 or not spell or spell%1~=0 or spell<0 or spell>2147483647 or not seen or seen%1~=0 or seen<1 or seen>at+300 then return end
    local profession,name=dec(p[3]),dec(p[4]);if #profession<1 or #profession>120 or #name<1 or #name>200 then return end
    local reagents={}
    if p[6]and p[6]~=""then
      local materials=split(p[6],"~");if #materials>100 then return end
      for _,value in ipairs(materials)do
        local fields=split(value,",");local mid,count=tonumber(fields[1]),tonumber(fields[2]);local title=dec(fields[3]or"")
        if #fields~=3 or not mid or mid%1~=0 or mid<1 or mid>2147483647 or not count or count%1~=0 or count<1 or count>1000000000 or #title<1 or #title>200 then return end
        reagents[#reagents+1]={id=mid,count=count,name=title}
      end
    end
    result.recipes[#result.recipes+1]={itemID=id,spellID=spell~=0 and spell or nil,profession=profession,name=name,observedAt=seen,reagents=reagents}
  end
  return result
end
function ns.ShareGuildRecipes(force)
  reset();if not key()or not ns.PlayerKey or not ns.CraftStore then return end
  if not force and not enabled then return end
  if #queue>1 then return end
  local recipes={}
  for _,r in pairs(ns.CraftStore().recipes)do
    if r.itemID and r.profession and r.name then recipes[#recipes+1]=r end
  end
  if #recipes>3000 then ns.RecipeCatalogStatus="Catalogue supérieur à 3 000 recettes : partage non envoyé.";return end
  table.sort(recipes,function(a,b)if a.profession~=b.profession then return a.profession<b.profession end;if a.itemID~=b.itemID then return a.itemID<b.itemID end;return(a.spellID or 0)<(b.spellID or 0)end)
  local signature={}
  for _,r in ipairs(recipes)do signature[#signature+1]=table.concat({r.itemID,r.spellID or 0,enc(r.profession),enc(r.name),reagentWire(r.reagents)},"|")end
  local fingerprint=table.concat(signature,";")
  if not force and revision==fingerprint then return end
  local wire=ns.EncodeGuildRecipes(ns.PlayerName,recipes,GetServerTime())
  local total=math.ceil(#wire/180);if #wire>350000 or #queue+total>2200 then ns.RecipeCatalogStatus="Catalogue trop volumineux ; réessaie après la synchronisation.";return end
  if lastReply and GetServerTime()-lastReply<20 then return end
  lastReply=GetServerTime();revision=fingerprint
  local snapshot=ns.DecodeGuildRecipes(wire);if snapshot then store()[canonical(ns.PlayerName)]=snapshot end
  local transfer=string.format("%x%08x",GetServerTime(),math.random(0,2147483647))
  for i=1,total do send(table.concat({"C1",transfer,i,total,wire:sub((i-1)*180+1,i*180)},"|"))end
  changed();return true
end
function ns.RequestGuildRecipes()
  reset();if not key()then return nil,"Rejoins une guilde pour consulter ses artisans."end
  if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return nil,"Canal de guilde indisponible."end
  enabled=true
  if not lastRequest or GetServerTime()-lastRequest>=30 then lastRequest=GetServerTime();send("R1");ns.ShareGuildRecipes(true)end
  ns.RecipeCatalogStatus="Recettes relevées des membres équipés de la nouvelle version. Synchronisation auprès des connectés…";return true
end
function ns.ReceiveGuildRecipes(prefix,message,channel,sender)
  reset()
  if prefix~=PREFIX or channel~="GUILD"or not key()or type(message)~="string"or #message>255 or type(sender)~="string"then return end
  if message=="R1"then
    if canonical(sender)==canonical(ns.PlayerName)then return end
    enabled=true;local k=key();C_Timer.After(1+math.random()*4,function()if key()==k then ns.ShareGuildRecipes(true)end end);return
  end
  local transfer,index,total,chunk=message:match("^C1|(%x+)|(%d+)|(%d+)|(.*)$");index,total=tonumber(index),tonumber(total)
  if not transfer or #transfer>32 or not total or total<1 or total>1945 or not index or index<1 or index>total or #chunk>180 then return end
  local n=0;for k,p in pairs(assemblies)do if GetServerTime()-p.at>600 then assemblies[k]=nil else n=n+1 end end
  local k=sender..":"..transfer;if not assemblies[k]and n>=16 then return end
  local p=assemblies[k]or{at=GetServerTime(),total=total,parts={},count=0};assemblies[k]=p
  if p.total~=total then assemblies[k]=nil;return end
  if not p.parts[index]then p.parts[index]=chunk;p.count=p.count+1;p.at=GetServerTime()end
  if p.count~=total then return end;assemblies[k]=nil
  local snapshot=ns.DecodeGuildRecipes(table.concat(p.parts))
  if not snapshot or canonical(snapshot.actor)~=canonical(sender)or not ns.GuildShareVisible(snapshot.actor)then return end
  local previous=store()[canonical(sender)];if previous and previous.at>snapshot.at then return end
  store()[canonical(sender)]=snapshot;changed()
end
function ns.GuildRecipeCatalog(search,profession,materials)
  local rows={};local query=tostring(search or ""):lower()
  local function add(actor,r)
    if profession and r.profession~=profession then return end
    if materials then
      for _,m in ipairs(r.reagents or{})do
        if m.id and m.name and(ns.Text(m.name).." "..r.profession):lower():find(query,1,true)then
          local k=r.profession..":"..m.id;local row=rows[k]
          if not row then row={itemID=m.id,name=m.name,profession=r.profession,artisans={},seen={},material=true,uses={}};rows[k]=row end
          row.uses[r.itemID]=true
        end
      end
      return
    end
    if not(ns.Text(r.name).." "..actor.." "..r.profession):lower():find(query,1,true)then return end
    local k=r.profession..":"..r.itemID;local row=rows[k]
    if not row then row={itemID=r.itemID,name=r.name,profession=r.profession,artisans={},seen={}};rows[k]=row end
    if not row.seen[canonical(actor)]then row.seen[canonical(actor)]=true;row.artisans[#row.artisans+1]=actor end
  end
  if key()then
    for _,snapshot in pairs(store())do if canonical(snapshot.actor)~=canonical(ns.PlayerName)and ns.GuildShareVisible(snapshot.actor)then for _,r in ipairs(snapshot.recipes)do add(snapshot.actor,r)end end end
    if ns.CraftStore then for _,r in pairs(ns.CraftStore().recipes)do if r.itemID then add(ns.PlayerName,r)end end end
  end
  local list={};for _,r in pairs(rows)do table.sort(r.artisans);list[#list+1]=r end
  table.sort(list,function(a,b)if a.profession~=b.profession then return a.profession<b.profession end;if a.name~=b.name then return a.name<b.name end;return a.itemID<b.itemID end)
  return list
end
local events=CreateFrame("Frame");events:RegisterEvent("CHAT_MSG_ADDON");events:RegisterEvent("PLAYER_LOGIN")
local function register()if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX)end end
register();events:SetScript("OnEvent",function(_,event,...)if event=="PLAYER_LOGIN"then register()else ns.ReceiveGuildRecipes(...)end end)
