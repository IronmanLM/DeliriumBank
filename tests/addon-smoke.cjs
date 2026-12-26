const fs=require('node:fs');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(text){if(lauxlib.luaL_dostring(L,to_luastring(text))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
run(`
clock=1796488000; first='Grandgourou'; last='Skippy'; bankItem=true; failRead=false
events={}; timers={}; bankSlots=2
function CreateFrame() return {RegisterEvent=function(self,event) events[event]=true end, SetScript=function(self,event,fn) handler=fn end} end
function UnitName() return first,last end
function GetRealmName() return '' end
function GetCurrentRegion() return 3 end
function GetServerTime() return clock end
function GetGuildInfo() return 'Délirium' end
function date() return 'test' end
SlashCmdList={}; C_Timer={After=function(delay,fn) timers[#timers+1]=fn end}
Enum={BagIndex={Bank=6,Keyring=-1},PlayerInteractionType={GuildBanker=10,Banker=8}}
C_Container={
GetContainerNumSlots=function(bag) if bag==0 then return 2 elseif bag==6 then return bankSlots else return 0 end end,
GetContainerItemInfo=function(bag,slot)
 if failRead then error('API indisponible') end
 if slot==1 and (bag==0 or bankItem) then return {itemID=2589,stackCount=bag==0 and 20 or 30,hyperlink='|Hitem:2589|h[Étoffe]|h',isBound=false} end
end}
function flush() local pending=timers;timers={};for _,fn in ipairs(pending) do fn() end end
function fire(event,kind) handler(nil,event,kind) end
`);
run(fs.readFileSync('addon/DeliriumBank/LocalModel.lua','utf8'));
run(fs.readFileSync('addon/DeliriumBank/DeliriumBank.lua','utf8'));
run(`
fire('PLAYER_ENTERING_WORLD');flush()
assert(DeliriumBankDB.character=='Grandgourou Skippy-EU@forever')
assert(#DeliriumBankDB.bags.items==1 and DeliriumBankDB.bags.items[1].count==20)
assert(DeliriumBankDB.bank==nil and DeliriumBankDB.guildApi==false)
assert(DeliriumBankDB.addonVersion=='2.1.3' and DeliriumBankDB.diagnostics.api.GetGuildBankItemLink=='nil')
fire('BANKFRAME_OPENED');flush()
assert(DeliriumBankDB.bank.items[1].count==30, 'conteneur banque compté deux fois')
assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].bank.containers[6].items[1].count==30,'cache détaillé par onglet pour le partage sélectif')
clock=clock+10;bankItem=false;fire('BAG_UPDATE_DELAYED');flush()
assert(#DeliriumBankDB.bank.items==0,'banque vide doit effacer les anciens objets')
assert(DeliriumBankDB.bank.observedAt==clock)
fire('BANKFRAME_CLOSED');clock=clock+10;fire('BAG_UPDATE_DELAYED');flush()
assert(DeliriumBankDB.bank.observedAt==clock-10,'banque fermée ne doit pas rajeunir le cache')
local saved=DeliriumBankDB.bags;failRead=true;fire('BAG_UPDATE_DELAYED');flush()
assert(DeliriumBankDB.bags==saved,'une erreur de lecture ne doit pas vider les sacs');failRead=false
GetNumGuildBankTabs=function() return 1 end
GetGuildBankTabInfo=function() return 'Composants',nil,true end
GetCurrentGuildBankTab=function() return 1 end
GetGuildBankItemLink=function(tab,slot) if slot==1 then return '|Hitem:2589|h[Étoffe]|h' end end
GetGuildBankItemInfo=function(tab,slot) return nil,slot==1 and 10 or 0 end
fire('PLAYER_ENTERING_WORLD');flush();fire('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',Enum.PlayerInteractionType.Banker)
fire('GUILDBANKBAGSLOTS_CHANGED');assert(next(DeliriumBankDB.guildTabs)==nil,'une banque personnelle ne déclenche pas le coffre')
fire('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',Enum.PlayerInteractionType.GuildBanker)
assert(DeliriumBankDB.guildApi==true and DeliriumBankDB.guildTabCount==1,'API officielle GetNumGuildBankTabs détectée')
assert(DeliriumBankDB.diagnostics.api.GetGuildBankItemLink=='function')
assert(next(DeliriumBankDB.guildTabs)==nil,'pas de lecture avant réponse serveur')
fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1].items[1].count==10)
local guildClosed=DeliriumBankDB.guildTabs[1]
fire('PLAYER_INTERACTION_MANAGER_FRAME_HIDE',Enum.PlayerInteractionType.GuildBanker)
fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1]==guildClosed,'un coffre fermé ne rafraîchit pas le cache')
GuildBankFrame={IsShown=function() return true end}
fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1]~=guildClosed,'coffre déjà ouvert au reload détecté')
GuildBankFrame=nil
local guildBefore=DeliriumBankDB.guildTabs[1]
local originalGuildLink=GetGuildBankItemLink
GetGuildBankItemLink=function() error('API indisponible') end
fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1]==guildBefore,'une erreur API ne doit pas vider le coffre')
GetGuildBankItemLink=originalGuildLink
local previous=DeliriumBankDB;local previousBags=DeliriumBankDB.bags
first='UnAutre';last='Personnage';fire('PLAYER_ENTERING_WORLD');flush();clock=clock+10;fire('PLAYER_LOGOUT')
assert(DeliriumBankDB==previous and DeliriumBankDB.bags==previousBags,'inventaire personnel autre personnage ignoré')
assert(DeliriumBankPrivate.characters['UnAutre Personnage-EU@forever'].bags.items[1].count==20,'cache privé du deuxième personnage')
fire('GUILDBANKFRAME_OPENED');fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1].capturedBy=='UnAutre Personnage','tout membre de Délirium contribue au coffre')
local saved=DeliriumBankDB.savedAt
GetGuildInfo=function() return 'Autre guilde' end
fire('PLAYER_GUILD_UPDATE');clock=clock+10;fire('PLAYER_LOGOUT')
assert(DeliriumBankDB.guild=='Autre guilde' and next(DeliriumBankDB.guildTabs)==nil,'une autre guilde a son propre coffre')
fire('GUILDBANKFRAME_OPENED');fire('GUILDBANKBAGSLOTS_CHANGED')
assert(DeliriumBankDB.guildTabs[1].items[1].count==10,'une autre guilde peut contribuer')
GetGuildInfo=function()return 'Délirium'end;fire('PLAYER_GUILD_UPDATE')
assert(DeliriumBankDB.guildTabs[1].capturedBy=='UnAutre Personnage','retour à la guilde restaure son coffre')
`);
console.log('Addon Lua : identité, sacs, banque vide, cache, erreurs API, onglets de guilde et exclusion des autres personnages validés.');
