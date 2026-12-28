const fs=require('node:fs');
const assert=require('node:assert/strict');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
function client(name,rejectCraftEvent=false) {
  const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
  function run(text){lua.lua_settop(L,0);if(lauxlib.luaL_dostring(L,to_luastring(text))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
  function result(text){run('return '+text);return to_jsstring(lua.lua_tostring(L,-1));}
  run(`
playerName=${JSON.stringify(name)}; rejectCraftEvent=${rejectCraftEvent}; guildName='Délirium'; clock=1796488000; timers={}; outbox={}; frames={}; UISpecialFrames={}; hooks={}; nativeOpen=false; mockCombat=false
function UnitName() return playerName end
function UnitGUID(unit)if mockUnits and mockUnits[unit]then return mockUnits[unit].guid end return 'Player-'..playerName:gsub('%W','') end
function UnitCanAttack(_,unit)return mockUnits and mockUnits[unit] and mockUnits[unit].hostile end
function UnitIsPlayer(unit)return mockUnits and mockUnits[unit] and mockUnits[unit].player end
function UnitIsDeadOrGhost(unit)return mockUnits and mockUnits[unit] and mockUnits[unit].dead end
function GetGuildInfo() return guildName end
function GetRealmName() return '' end
function GetCurrentRegion() return 3 end
function GetInboxNumItems()return #(mockMailRows or {}),mockMailTotal or #(mockMailRows or {})end
function GetInboxHeaderInfo(index)
 if mockMailFail then error('Erreur courrier')end
 local m=mockMailRows[index];return nil,nil,m.sender,m.subject,m.money or 0,m.cod or 0,10,m.attachments,m.read
end
function CheckInbox()assert(mailIsOpen,'interrogation serveur hors boîte interdite');mailChecks=(mailChecks or 0)+1 end
function HasNewMail()return mockNewMail end
function GetLatestThreeSenders()return table.unpack(mockMailSenders or {})end
function GetInboxText(index)assert(mailPlayerReading,'le relevé ne doit pas lire le corps des lettres');mockMailRows[index].read=true;nativeHooks('GetInboxText',index)end
function TakeInboxMoney()error('récupération non autorisée dans les tests')end
function AutoLootMailItem()error('récupération non autorisée dans les tests')end
function GetMoney()return mockMoney or 150889 end
function GetServerTime() return math.floor(clock) end
function date() return '05/12 18:00' end
function print() end
nativeErrorCalls={};local errorHandler=function(message,...)nativeErrorCalls[#nativeErrorCalls+1]=message;return 'native' end
function geterrorhandler()return errorHandler end
function seterrorhandler(handler)errorHandler=handler end
function SendChatMessage() error('Publication de chat interdite dans ce test') end
SlashCmdList={}; C_Timer={After=function(delay,fn) timers[#timers+1]={at=clock+delay,fn=fn} end}
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,SendAddonMessage=function(prefix,message,channel) assert(#message<=255);outbox[#outbox+1]=message;assert(channel=='GUILD') end}
function flush()
 local iterations=0
 while #timers>0 do
  table.sort(timers,function(a,b)return a.at<b.at end);local timer=table.remove(timers,1);clock=timer.at;timer.fn()
  iterations=iterations+1;assert(iterations<10000,'boucle de timers')
 end
end
bindings={TOGGLEBACKPACK={'B','I'},OPENALLBAGS={'SHIFT-B'}};overrides={};nativeToggles=0
function GetBindingKey(action)return table.unpack(bindings[action]or{})end
function ClearOverrideBindings(owner)assert(not mockCombat);for key,value in pairs(overrides)do if value.owner==owner then overrides[key]=nil end end end
function SetOverrideBindingClick(owner,priority,key,name,mouse)assert(not mockCombat);overrides[key]={owner=owner,name=name,mouse=mouse}end
function RegisterStateDriver(owner,state,rule)owner.driver=state;owner.rule=rule end
function press(key)
 local override=overrides[key]
 if override then local b=_G[override.name];b.scripts.OnClick(b,override.mouse)
 else for action,keys in pairs(bindings)do for _,bound in ipairs(keys)do if bound==key then ToggleAllBags();return end end end end
end
newItems={}
C_NewItems={IsNewItem=function(bag,slot)return newItems[bag..':'..slot] end,RemoveNewItem=function(bag,slot)newItems[bag..':'..slot]=nil end}
local base={}
for _,name in ipairs({'SetPoint','ClearAllPoints','SetFrameStrata','SetClampedToScreen','SetBackdrop','SetBackdropColor','SetBackdropBorderColor','EnableMouse','SetMovable','RegisterForDrag','StartMoving','StopMovingOrSizing','SetHighlightTexture','SetJustifyH','SetTextColor','SetAutoFocus','SetMaxLetters','SetNumeric','SetFontObject','SetTexCoord','SetResizable','SetResizeBounds','StartSizing','SetNormalTexture','SetPushedTexture','SetColorTexture','RegisterForClicks','SetAtlas','SetBlendMode'}) do base[name]=function()end end
function base:SetTexture(value)self.texture=value end
function base:SetMultiLine(value)self.multiline=value end
function base:HighlightText()self.selected=true end
function base:SetPoint(point,a,b,c,d)self.point={point,a,b,c,d}end
function base:SetAttribute(name,value)self.attributes=self.attributes or {};self.attributes[name]=value end
function base:ClearBindings()for key,value in pairs(overrides)do if value.owner==self then overrides[key]=nil end end end
function base:SetID(id)self.id=id end
function base:GetID()return self.id end
function base:GetBagID()return self.bagID end
function base:IsProtected()return false end
function base:SetVertexColor(...)self.vertexColor={...}end
function base:SetAlpha(value)self.alpha=value end
function base:Initialize(parent,bag,slot)self.containerFrame=parent;self.bagID=bag;self.id=slot end
function base:UpdateNewItem(quality)
 self.NewItemTexture:Show();self.BattlepayItemTexture:Hide();self.newitemglowAnim.playing=true
end
function base:SetHasItem(value)self.nativeHasItem=value end
function base:SetItemButtonTexture(value)self.nativeTexture=value end
function base:SyncAppearanceWithHasItem()end
function base:SetReadable(value)self.readable=value end
function base:UpdateCooldown(value)self.cooldownItem=value end
function SetItemButtonCount(item,count)item.nativeCount=count end
function SetItemButtonQuality()end
function SetItemButtonDesaturated()end
ContainerFrameItemButtonMixin={Initialize=base.Initialize}
function InCombatLockdown()return mockCombat end
function hooksecurefunc(name,fn,callback)
 if type(name)=='table'then
  local original=name[fn];name[fn]=function(...)local result=original(...);callback(...);return result end
 else hooks[name]=hooks[name]or{};table.insert(hooks[name],fn)end
end
function nativeHooks(name,arg)for _,fn in ipairs(hooks[name]or{})do fn(arg)end end
function ToggleAllBags()nativeToggles=nativeToggles+1;nativeOpen=not nativeOpen;nativeHooks('ToggleAllBags')end
function ToggleBackpack()nativeOpen=not nativeOpen;nativeHooks('ToggleBackpack')end
function OpenAllBags()nativeOpen=true;nativeHooks('OpenAllBags')end
function CloseAllBags()nativeOpen=false;nativeHooks('CloseAllBags')end
function ToggleBag(bag)ToggleBackpack();nativeHooks('ToggleBag',bag)end
function base:SetSize(w,h)self.width=w;self.height=h end
function base:GetWidth()return self.width end
function base:GetHeight()return self.height end
function base:GetLeft()return self.mockLeft or 0 end
function base:GetTop()return self.mockTop or UIParent.height end
function base:SetHeight(h)self.height=h end
function base:SetWidth(w)self.width=w end
function base:GetStringHeight()return 40 end
function base:SetText(text)self.text=tostring(text or '');if self.scripts and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function base:GetText()return self.text or '' end
function base:Show()self.shown=true end
function base:Hide()self.shown=false end
function base:SetShown(value)self.shown=value end
function base:IsShown()return self.shown and (not self.parent or self.parent:IsShown()) end
function base:SetEnabled(value)self.enabled=value end
function base:SetChecked(value)self.checked=value end
function base:GetChecked()return self.checked end
function base:ClearFocus()self.focus=false end
function base:SetFocus()self.focus=true end
function base:HasFocus()return self.focus end
local font={};for _,name in ipairs({'SetPoint','SetWidth','SetHeight','SetJustifyH','SetText','GetText','SetTextColor','GetStringHeight','ClearAllPoints','Show','Hide','SetShown'})do font[name]=base[name]end
function base:CreateFontString()local f=setmetatable({shown=true},{__index=font});self.fonts=self.fonts or {};table.insert(self.fonts,f);return f end
function base:CreateTexture()return setmetatable({shown=true},{__index=base})end
function base:RegisterEvent(event)
 if rejectCraftEvent and event=='CRAFT_SHOW'then error('Unknown event CRAFT_SHOW')end
 self.events[event]=true
end
function base:SetScript(event,fn)self.scripts[event]=fn end
function base:HookScript(event,fn)
 local original=self:GetScript(event)
 self:SetScript(event,function(...)if original then original(...)end;fn(...)end)
end
function base:SetScrollChild(child)self.child=child end
function base:SetAllPoints()end
function base:SetFrameLevel(value)self.frameLevel=value end
function base:EnableMouseWheel()end
function base:GetVerticalScroll()return self.scrollOffset or 0 end
function base:SetVerticalScroll(value)
 local old=self.scrollOffset or 0;self.scrollOffset=value
 if old~=value and self.scripts.OnVerticalScroll then self.scripts.OnVerticalScroll(self,value)end
end
function CreateFrame(kind,name,parent,template)
 local frame=setmetatable({kind=kind,name=name,parent=parent,events={},scripts={},shown=true,enabled=true},{__index=base});frames[#frames+1]=frame
 if mockSecureTemplate and template and template:find('SecureActionButtonTemplate',1,true)then
  frame.scripts.OnClick=function(self)self.secureClicks=(self.secureClicks or 0)+1 end
 end
 if kind=='ItemButton'then
 frame.NewItemTexture=setmetatable({shown=true},{__index=base});frame.BattlepayItemTexture=setmetatable({shown=true},{__index=base});frame.flash=setmetatable({alpha=1},{__index=base})
 frame.flashAnim={playing=true,Stop=function(self)self.playing=false end};frame.newitemglowAnim={playing=true,Stop=function(self)self.playing=false end}
 frame.scripts.OnEnter=function(self)C_NewItems.RemoveNewItem(self:GetBagID(),self:GetID());self.NewItemTexture:Hide();self.BattlepayItemTexture:Hide();self.flashAnim:Stop();self.newitemglowAnim:Stop()end
 frame.scripts.OnClick=function()nativeItemClicked=true end;frame.scripts.OnDragStart=function()nativeItemDragged=true end end
 if name then _G[name]=frame end
 return frame
end
UIParent=CreateFrame('Frame');UIParent:SetSize(3440,1440)
Minimap=CreateFrame('Frame',nil,UIParent);Minimap:SetSize(160,160)
function base:GetParent()return self.parent end
function base:GetName()return self.name end
function base:GetScript(event)return self.scripts[event]end
function base:SetPassThroughButtons(...)self.passThrough={...}end
function base:GetCenter()return 200,200 end
function base:GetEffectiveScale()return 1 end
function GetCursorPosition()return cursorX or 288,cursorY or 200 end
function GetMinimapShape()return minimapShape or 'ROUND' end
function fire(event,...)
 if event=='PLAYER_REGEN_DISABLED' then
  for _,frame in ipairs(frames)do if frame.driver=='combat' then
   assert(load('return function(self,newstate)'..frame.attributes['_onstate-combat']..' end'))()(frame,'combat')
  end end
 end
 for _,frame in ipairs(frames)do if frame.events[event]and frame.scripts.OnEvent then frame.scripts.OnEvent(frame,event,...)end end
end
function click(text)
 for _,frame in ipairs(frames)do if frame:GetText()==text and frame:IsShown()and frame.enabled and frame.scripts.OnClick then frame.scripts.OnClick(frame);return end end
 error('Bouton introuvable : '..text)
end
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn)assert(kind==2);clothTooltipCallback=fn end}
Enum={TooltipDataType={Unit=2},BagIndex={Bank=6,Keyring=-1},PlayerInteractionType={GuildBanker=10}}
C_Container={GetContainerNumSlots=function(bag)return bag==0 and (mockCapacity or 12) or bag==1 and 3 or bag==5 and mockReagent and 8 or bag==-1 and mockKeys and 32 or 0 end,GetContainerItemInfo=function(bag,slot)if bag==-1 and mockKeys and slot==17 then return{itemID=123,stackCount=1,hyperlink='Clé',isBound=true}end;if bag==0 and slot==1 then return{itemID=2318,stackCount=7,hyperlink='|Hitem:2318|h[Cuir léger]|h',isBound=false}end end}
C_Container.SortBags=function()sortCalls=(sortCalls or 0)+1 end
C_Item={GetItemIconByID=function()return 134400 end,GetItemInfo=function()return 'Cuir léger',nil,2 end}
GameTooltip={lines={},values={},SetOwner=function(self,owner)self.owner=owner;self.lines={};self.values={}end,SetHyperlink=function(self,link)self.link=link end,ClearLines=function(self)self.lines={}end,AddLine=function(self,text)table.insert(self.lines,text)end,AddDoubleLine=function(self,key,value)self.values[key]=value end,Show=function(self)self.shown=true end,Hide=function(self)self.shown=false end}
GameTooltip.IsShown=function(self)return self.shown end
GameTooltip.GetUnit=function(self)return 'Ennemi',self.unit end
GameTooltip.HookScript=function(self,event,fn)self.hooks=self.hooks or {};self.hooks[event]=fn end
local clearTooltip=GameTooltip.ClearLines
GameTooltip.ClearLines=function(self)clearTooltip(self);self.values={};if self.hooks and self.hooks.OnTooltipCleared then self.hooks.OnTooltipCleared(self)end end
`);
  for(const file of ['LocalModel.lua','CraftModel.lua','Settings.lua','DeliriumBank.lua','BugReport.lua','SearchUI.lua','Orders.lua','GuildRecipes.lua','OrderNeeds.lua','Bags.lua','Sharing.lua','ClothData.lua','SkinningData.lua','Cloth.lua','PetLearning.lua','MailActions.lua','MailRules.lua','MailRulesUI.lua','MailWorkspace.lua','Mail.lua','Crafts.lua','CraftWithdraw.lua','CraftBatch.lua','CraftUI.lua','OrderCatalogUI.lua','UI.lua','Minimap.lua'])run(fs.readFileSync('addon/DeliriumBank/'+file,'utf8'));
  run(`fire('PLAYER_ENTERING_WORLD');flush()`);
  const initial=result('table.concat(outbox,"\\n")');run('outbox={}');
  const initialMessages=initial?initial.split('\n'):[];
  return{run,result,initialMessages,messages:()=>{const text=result('table.concat(outbox,"\\n")');run('outbox={}');return text?text.split('\n'):[];},receiveInventory:(messages,sender)=>{for(const message of messages)run(`DeliriumBankAPI.ReceiveInventory('DELIBANK_INV1',${JSON.stringify(message)},'GUILD',${JSON.stringify(sender)})`);},receive:(messages,sender)=>{for(const message of messages)run(`DeliriumBankAPI.ReceiveOrders('DELIBANK_ORD1',${JSON.stringify(message)},'GUILD',${JSON.stringify(sender)})`);}};
}
const alice=client('Grandgourou Skippy');
const profiles=client('Profils Test');
profiles.run(`
local ns=DeliriumBankAPI;local p=ns.Private()
p.preferences={replaceBags=false,replaceCrafts=false,clothIcons=true,clothMinimum=30,windowPosition={x=120,y=-90},minimapAngle=42}
p.preferenceDefaults=nil;p.characterPreferences=nil
local initial=ns.PlayerKey;local key=ns.PreferenceKey()
local a=ns.Preferences();assert(a.replaceBags==false and a.clothIcons and a.clothMinimum==30 and a.windowPosition.x==120,'ancien réglage migré')
a.replaceBags=true;a.clothMinimum=75;a.windowPosition.x=999;a.replaceMail=true
assert(p.preferences.clothMinimum==30 and p.preferenceDefaults.windowPosition.x==120,'migration copie profondément et fige les réglages initiaux')
ns.PlayerKey='Deuxième personnage-EU@forever'
local b=ns.Preferences();assert(b~=a and b.replaceBags==false and b.clothMinimum==30 and b.windowPosition.x==120 and not b.replaceMail,'un personnage découvert plus tard hérite des anciens réglages, pas des modifications du premier')
b.replaceCrafts=true;b.clothIcons=false;b.bagMode='separate';b.skinningMinimum=65;b.keepOpenInCombat=true
ns.PlayerKey=initial;assert(ns.Preferences()==a and not a.replaceCrafts and a.clothIcons and a.bagMode==nil and not a.keepOpenInCombat,'retour au premier personnage restaure son profil')
ns.SetClothMinimum(25);assert(a.clothMinimum==25 and b.clothMinimum==30,'les fonctions des options utilisent le profil courant')
local oldRealm=GetRealmName;GetRealmName=function()return 'Autre royaume'end
assert(ns.PreferenceKey()~=key and ns.Preferences()~=a,'personnages homonymes de royaumes différents séparés');GetRealmName=oldRealm
local saved=DeliriumBankPrivate;local savedKey=ns.PlayerKey
ns.PlayerKey=nil;local oldName=UnitName;UnitName=function()return nil end
DeliriumBankPrivate={preferences={clothMinimum=15}}
ns.Preferences().clothMinimum=99
assert(not DeliriumBankPrivate.characterPreferences and not DeliriumBankPrivate.preferenceDefaults,'identité absente ne crée ni profil temporaire persistant ni migration prématurée')
DeliriumBankPrivate=saved;ns.PlayerKey=savedKey;UnitName=oldName
local before=ns.PreferenceKey();ns.PlayerKey=nil;assert(ns.PreferenceKey()==before,'identité avant PLAYER_ENTERING_WORLD cohérente');ns.PlayerKey=savedKey
`);
console.log('Configuration : migration des anciens réglages, copie profonde, profils par personnage/royaume et absence d’identité validées.');
alice.run(`
local private=DeliriumBankPrivate;local shared=DeliriumBankDB;local seen=shared.bags.observedAt
SlashCmdList.DELIRIUMBANK('');assert(DeliriumBankWindow:IsShown());flush();assert(#outbox==0,'le résumé ne publie rien')
assert(DeliriumBankAPI.IsBagWindowShown(),'Sacs est le nouvel onglet principal')
local snapshot=DeliriumBankAPI.BagSnapshot();assert(snapshot.capacity==15 and snapshot.free==14,'les cases vides réelles restent dans les sacs')
assert(DeliriumLiveBag0Slot1.nativeCount==7 and DeliriumLiveBag0Slot2.nativeCount==0,'quantités et cases vides')
assert(DeliriumLiveBag0Slot10.point[2]==364 and DeliriumLiveBag0Slot11.point[2]==4,'les sacs ont dix colonnes')
assert(DeliriumBankWindow.height==410,'hauteur ajustée aux sacs courts')
assert(not DeliriumLiveBag0Slot1.NewItemTexture.shown and not DeliriumLiveBag0Slot2.BattlepayItemTexture.shown,'anciens objets et cases vides sans surbrillance')
newItems['0:1']=true;DeliriumBankAPI.RenderBags()
assert(DeliriumLiveBag0Slot1.NewItemTexture.shown and DeliriumLiveBag0Slot1.newitemglowAnim.playing,'nouvel objet en surbrillance')
local nativeEnter=DeliriumLiveBag0Slot1.scripts.OnEnter
nativeEnter(DeliriumLiveBag0Slot1);DeliriumBankAPI.RenderBags()
assert(not DeliriumLiveBag0Slot1.NewItemTexture.shown and not DeliriumLiveBag0Slot1.newitemglowAnim.playing,'survol acquitté sans réactivation au rafraîchissement')
assert(DeliriumLiveBag0Slot1.scripts.OnEnter==nativeEnter,'survol natif conservé')
local original=DeliriumLiveBag1Slot1
assert(DeliriumLiveBag0Slot1.width==36 and DeliriumLiveBag1Slot1.point[2]==84,'cases compactes et continuité entre sacs')
DeliriumBankAPI.SetBagMode('separate');assert(DeliriumBankAPI.Preferences().bagMode=='separate' and DeliriumLiveBag1Slot1.point[2]==4)
DeliriumBankAPI.SetBagMode('combined');assert(DeliriumBankAPI.Preferences().bagMode=='combined' and DeliriumLiveBag1Slot1==original,'identité native préservée')
local syntheticBags={bags={{name='Normal',capacity=1,free=1,slots={{bag=0,slot=1}}},{name='Autre',capacity=1,free=1,slots={{bag=1,slot=1}}},{name='Réactifs',reagent=true,capacity=1,free=1,slots={{bag=5,slot=1}}}}}
local combined=DeliriumBankAPI.BagLayout(syntheticBags,'combined');local separate=DeliriumBankAPI.BagLayout(syntheticBags,'separate')
assert(combined.cells[3].x==424 and combined.cells[3].y==42,'composants à droite dès la première ligne')
assert(combined.reagentHeight==94 and separate.reagentHeight==94,'fond des composants limité à sa propre grille')
assert(#combined.sections==2 and combined.sections[2].reagent and #separate.sections==3 and separate.sections[3].reagent,'composants toujours séparés')
mockReagent=true;DeliriumBankAPI.RenderBags()
assert(DeliriumBankLiveBagsScroll.content~=nil)
assert(DeliriumLiveBag5Slot1.point[2]==424 and DeliriumLiveBag5Slot4.point[2]==544,'quatre colonnes à droite')
assert(DeliriumLiveBag5Slot5.point[2]==424 and DeliriumLiveBag5Slot5.point[3]==-82,'cinquième composant sur la deuxième ligne')
mockKeys=true;DeliriumBankAPI.RenderBags()
assert(DeliriumLiveBagminus1==nil)
local key=_G['DeliriumLiveBag-1Slot17']
assert(key and key:IsShown() and key:GetBagID()==-1 and key:GetID()==17,'clé native à son adresse réelle malgré les trous')
assert(key.point[2]==424 and key.point[3]==-176,'trousseau sous les composants')
local money
for _,f in ipairs(DeliriumBankLiveBagsScroll.content.fonts)do if f:GetText():find('UI%-GoldIcon')then money=f end end
assert(money and money.point[3]==-232 and money:GetText():find('15 ') and money:GetText():find('89 '),'monnaie sous le trousseau')
mockMoney=0;fire('PLAYER_MONEY');assert(money:GetText()==DeliriumBankAPI.CoinText(0),'monnaie actualisée à réception de l’événement')
assert((sortCalls or 0)==0,'aucun tri automatique à l’ouverture')
DeliriumBankSortBags.scripts.OnClick();assert(sortCalls==1,'un clic utilise le tri natif')
mockCombat=true;DeliriumBankSortBags.scripts.OnClick();mockCombat=false;assert(sortCalls==1,'tri ignoré en combat')
local nativeSort=C_Container.SortBags;C_Container.SortBags=nil;DeliriumBankAPI.RenderBags();assert(not DeliriumBankSortBags.enabled,'tri absent désactivé');C_Container.SortBags=nativeSort
mockKeys=false;mockReagent=false;DeliriumBankAPI.RenderBags();assert(not key:IsShown(),'clés retirées masquées')
assert(not DeliriumLiveBag5:IsShown(),'sac retiré masqué')
local nav
for _,frame in ipairs(frames)do if frame.icon and frame.icon.texture==133784 then nav=frame end end
assert(nav and nav.width==44,'menu compact par icônes')
nav.scripts.OnEnter(nav);assert(GameTooltip.lines[1]=='Banques','infobulle de navigation');nav.scripts.OnLeave()
nav.scripts.OnClick();assert(not DeliriumBankAPI.IsBagWindowShown());SlashCmdList.DELIRIUMBANK('')
local tall={bags={{name='Grand sac',capacity=70,free=70,slots={}}}}
for i=1,70 do tall.bags[1].slots[i]={bag=0,slot=i}end
local tallLayout=DeliriumBankAPI.BagLayout(tall,'combined')
mockCapacity=67;DeliriumBankAPI.RenderBags();assert(DeliriumBankWindow.height==430,'pas de vide sous sept lignes de sacs')
mockCapacity=nil;DeliriumBankAPI.RenderBags()
local sent=#outbox
for _,size in ipairs({{720,540},{1600,1200},{820,640}})do
 DeliriumBankWindow:SetSize(size[1],size[2]);DeliriumBankWindow.scripts.OnSizeChanged();flush()
 assert(DeliriumBankLiveBagsScroll.width==size[1]-132 and DeliriumBankLiveBagsScroll.height==size[2]-96,'vue redimensionnée')
 DeliriumBankResizeGrip.scripts.OnMouseDown(nil,'LeftButton');DeliriumBankResizeGrip.scripts.OnMouseUp()
 assert(DeliriumBankAPI.Preferences().windowWidth==size[1] and DeliriumBankAPI.Preferences().windowHeight==size[2],'dimensions mémorisées')
end
assert(#outbox==sent,'redimensionner ne publie rien')
assert(not DeliriumBankWindow.header and not DeliriumBankWindow.title and DeliriumBankLiveBagsScroll.point[5]==-58,'sans bandeau de titre')
assert(not DeliriumBankWindow.status.shown and DeliriumBankSortBags.point[1]=='TOPRIGHT','sans pied de page et icône du mode en haut à droite')
DeliriumLiveBag0Slot1.scripts.OnClick();DeliriumLiveBag0Slot1.scripts.OnDragStart();assert(nativeItemClicked and nativeItemDragged,'les scripts natifs ne sont pas remplacés')
ToggleAllBags();flush();assert(not DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'B ferme les deux affichages de sacs')
ToggleAllBags();flush();assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'B remplace l’ouverture des sacs natifs')
mockCombat=true;fire('PLAYER_REGEN_DISABLED');ToggleAllBags();flush();assert(nativeOpen and not DeliriumBankAPI.IsBagWindowShown(),'en combat, les sacs natifs restent accessibles')
mockCombat=false
DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].bank={observedAt=clock,items={{id=2318,count=7,name='Cuir léger',bound=false}}}
SlashCmdList.DELIRIUMBANK('coffres')
assert(shared.bags.observedAt==seen,'ouvrir la fenêtre ne rafraîchit pas artificiellement les relevés')
local summary=DeliriumBankAPI.Summary(private,shared,'cuir','all');assert(summary.references==1 and summary.units==7,'les anciens sacs publics ne sont plus ajoutés')
assert(summary.sources[#summary.sources].heading=='Banque personnelle','banque du personnage courant')
local layout=DeliriumBankAPI.IconLayout(summary,true)
assert(#layout.groups==2 and #layout.cells==1 and layout.cells[1].item.count==7)
assert(DeliriumBankSummaryScroll.rows[1].icon.texture==134400,'icône de l’objet affichée')
assert(DeliriumBankSummaryScroll.rows[1].quantity:GetText()=='7','quantité superposée à l’icône')
local cell=DeliriumBankSummaryScroll.rows[1]
cell.scripts.OnEnter(cell)
assert(GameTooltip.shown and GameTooltip.link=='item:2318' and GameTooltip.values['Quantité cumulée']=='7','infobulle objet et quantité')
assert(GameTooltip.values['Dernier relevé']~=nil,'date du cache dans l’infobulle')
cell.scripts.OnLeave();assert(not GameTooltip.shown,'infobulle masquée en quittant la case')
local synthetic={rows={},sources={{label='Coffre',section={observedAt=clock}},{label='Inconnu'}}}
for i=1,15 do synthetic.rows[i]={id=i,name='Objet',count=1,location='Coffre'}end
local grid=DeliriumBankAPI.IconLayout(synthetic,false)
assert(grid.cells[14].x+36<=582 and grid.cells[15].x==4 and grid.cells[15].y>grid.cells[14].y,'retour à la ligne après 14 cases')
assert(#grid.groups==2 and grid.groups[2].missing,'coffre non relevé signalé')
assert(grid.groups[2].y>grid.cells[15].y+36,'les sections ne se chevauchent pas')
local oldKey=DeliriumBankAPI.PlayerKey;DeliriumBankAPI.PlayerKey='Joueur-EU@forever'
local oldName=DeliriumBankAPI.PlayerName;DeliriumBankAPI.PlayerName='Joueur'
local section=function(count)return {observedAt=clock,items={{id=2318,name='Cuir léger',count=count,bound=false}}}end
local cache={characters={['Grandgourou Skippy-EU@forever']={bank=section(10),bags=section(4)},['Joueur-EU@forever']={name='Mon personnage',bank=section(3)}}}
cache.guildShares={['Délirium']={skippy={actor='Grandgourou Skippy',sections={[0]=section(4),[6]=section(10)}}}}
local sharedFixture={character='Grandgourou Skippy-EU@forever',guild='Délirium',bank=section(10),bags=section(4),guildTabs={[2]=section(2),[1]=section(1)}}
for _,part in ipairs({'bank','bags'})do
 table.insert(cache.characters['Grandgourou Skippy-EU@forever'][part].items,{id=6948,name='Pierre de foyer',count=1,bound=false})
 table.insert(cache.characters['Grandgourou Skippy-EU@forever'][part].items,{id=999,name='Équipement lié',count=1,bound=true})
end
local bankView=DeliriumBankAPI.Summary(cache,sharedFixture,'','all')
assert(#bankView.sources==5 and bankView.sources[1].label:find('Onglet 1') and bankView.sources[2].label:find('Onglet 2'),'ordre numérique des onglets de guilde')
assert(bankView.sources[3].heading=='Partages des membres · Délirium' and bankView.sources[5].heading=='Banque personnelle','guilde puis membres puis banque personnelle')
for _,row in ipairs(bankView.rows)do assert(row.id~=6948 and row.id~=999,'pierre de foyer et objets liés exclus de Skippy')end
assert(bankView.units==20,'fusion privée/publique sans doublon : 1+2+14+3')
local personalView=DeliriumBankAPI.Summary(cache,sharedFixture,'','personal');assert(personalView.units==17 and #personalView.sources==3)
local guildView=DeliriumBankAPI.Summary(cache,sharedFixture,'','guild');assert(guildView.units==3 and #guildView.sources==2)
cache.characters['Grandgourou Skippy-EU@forever'].bank=nil;sharedFixture.bank=nil
cache.guildShares['Délirium'].skippy.sections[6]=nil
local partial=DeliriumBankAPI.Summary(cache,sharedFixture,'','personal');assert(partial.missing==0 and partial.units==7,'seuls les emplacements explicitement partagés sont ajoutés')
table.insert(cache.characters['Joueur-EU@forever'].bank.items,{id=999,name='Équipement lié',count=1,bound=true})
local own=DeliriumBankAPI.Summary(cache,sharedFixture,'','personal');assert(own.units==8,'la banque personnelle conserve ses objets liés')
DeliriumBankAPI.PlayerKey=oldKey
DeliriumBankAPI.PlayerName=oldName
assert(DeliriumBankAPI.AddLine({items={}},'Cuir léger',0)==nil)
local draft={items={{name='Sac en cuir',count=2}},note='Pour les rerolls'}
assert(DeliriumBankAPI.SaveDraft(DeliriumBankAPI.PlayerKey,draft));assert(#outbox==0,'enregistrer un brouillon reste privé')
SlashCmdList.DELIRIUMBANK('commandes');click('Objet à crafter');click('Enregistrer le brouillon')
`);
const sharing=client('Membre Partage');
sharing.run(`
SlashCmdList.DELIRIUMBANK('config');flush();assert(#outbox==0,'ouvrir Configuration ne publie pas un inventaire')
local function toggle(text)
 for _,row in ipairs(frames)do if row.label and row.label:GetText()==text and row:IsShown() and row.toggle and row.toggle.enabled then row.toggle.scripts.OnClick(row.toggle);return end end
 error('Réglage introuvable : '..text)
end
assert(not DeliriumBankAPI.SharingPrefs().enabled,'partage désactivé par défaut pour un membre')
local clothRow
for _,row in ipairs(frames)do
 if row.label and row.label:GetText()=='Icônes de tissu sur les ennemis' and row:IsShown() then clothRow=row end
 assert(not (row.label and row.label:GetText():find('^|cffffd36bPartage interne aux addons')),'paragraphes retirés')
end
assert(clothRow and clothRow.parent~=DeliriumBankConfigScroll.content,'réglage tissu fixé au-dessus du défilement')
toggle('Icônes de tissu sur les ennemis');assert(DeliriumBankAPI.Preferences().clothIcons and clothRow.toggle:GetText()=='Activées','vrai bouton active et indique son état')
clothRow.scripts.OnClick(clothRow);assert(not DeliriumBankAPI.Preferences().clothIcons and clothRow.toggle:GetText()=='Désactivées','toute la ligne permet aussi de désactiver')
clothRow.help.scripts.OnEnter(clothRow.help);assert(GameTooltip.lines[2]:find('ForeverDB'),'informations en infobulle seulement');clothRow.help.scripts.OnLeave()
local minimumRow
for _,row in ipairs(frames)do if row.label and row.label:GetText()=='Taux minimum de tissu (%)' and row:IsShown() then minimumRow=row end end
assert(minimumRow and minimumRow.input:GetText()=='0','seuil par défaut à zéro')
minimumRow.input:SetText('30');minimumRow.input.scripts.OnEnterPressed(minimumRow.input);assert(DeliriumBankAPI.Preferences().clothMinimum==30,'saisie du seuil avec Entrée')
minimumRow.input:SetText('101');minimumRow.toggle.scripts.OnClick(minimumRow.toggle);assert(DeliriumBankAPI.Preferences().clothMinimum==30 and minimumRow.input:GetText()=='30','valeur hors limite refusée et ancien seuil conservé')
assert(DeliriumBankAPI.SetClothMinimum('30,5') and DeliriumBankAPI.ClothMinimum()==30.5,'décimale française acceptée')
assert(not DeliriumBankAPI.SetClothMinimum('-1') and not DeliriumBankAPI.SetClothMinimum('texte'),'valeurs invalides refusées')
assert(#outbox==0,'réglage tissu sans publication d’inventaire')
toggle('Présentation des sacs');assert(DeliriumBankAPI.Preferences().bagMode=='separate')
toggle('Remplacer les sacs Blizzard');assert(not overrides.B);toggle('Remplacer les sacs Blizzard');assert(overrides.B)
local prefs=DeliriumBankAPI.SharingPrefs()
local character=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey]
character.bags.containers[1]={observedAt=clock,items={{id=999,name='SECRET',count=1,bound=false}}}
character.bank={observedAt=clock,items={},containers={[6]={observedAt=clock,items={{id=2589,name='Étoffe | test',count=5,bound=false},{id=100,name='Lié',count=1,bound=true},{id=6948,name='Pierre',count=1,bound=false}}}}}
for i=1,20 do table.insert(character.bank.containers[6].items,{id=4000+i,name='Objet long | ; avec accents é '..i,count=1,bound=false})end
toggle('Partager les emplacements sélectionnés');toggle('Sac à dos');toggle('Banque · onglet 1');flush()
local selected=DeliriumBankAPI.SelectedInventory();assert(selected[0] and selected[6] and not selected[1] and #selected[6].items==21,'seuls les emplacements cochés et objets libres sont sélectionnés')
`);
const sharedMessages=sharing.messages();assert.ok(sharedMessages.length>1,'partage fragmenté sur plusieurs messages');assert.ok(sharedMessages.every(m=>!m.includes('SECRET')),'sac exclu absent du transport');
const sharingPeer=client('Lecteur Partage');sharingPeer.receiveInventory([...sharedMessages].reverse(),'Membre Partage');
sharingPeer.run(`
local record=DeliriumBankPrivate.guildShares['Délirium']['membre partage']
assert(record and record.sections[0] and record.sections[6] and not record.sections[1],'partage reçu et filtré')
assert(record.sections[6].items[1].name=='Étoffe | test' and record.sections[6].items[1].bound==false,'transport Unicode et délimiteurs')
local summary=DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all');assert(summary.units==5,'partage visible dans Banques')
guildName='Autre guilde';fire('PLAYER_GUILD_UPDATE')
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==0,'changement de guilde masque les anciens partages')
for _,source in ipairs(DeliriumBankAPI.CraftSources(3))do assert(source.actor~='Membre Partage','anciens sacs exclus du calcul des crafts')end
assert(next(DeliriumBankAPI.GuildShareStore())==nil,'stock de la nouvelle guilde indépendant')
guildName=nil;fire('PLAYER_GUILD_UPDATE')
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==0,'sans guilde aucun partage visible')
guildName='Délirium';fire('PLAYER_GUILD_UPDATE')
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==5,'retour à la guilde retrouve son cache')
GetRealmName=function()return 'Autre royaume'end
assert(next(DeliriumBankAPI.GuildShareStore())==nil,'guildes homonymes sur des royaumes différents isolées')
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==0,'pas de partage importé depuis un royaume différent')
GetRealmName=function()return ''end
GetNumGuildMembers=function()return 1 end
GetGuildRosterInfo=function()return 'Autre membre'end
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==0,'un ancien membre ne figure plus dans le résumé')
GetGuildRosterInfo=function()return 'Membre Partage'end
assert(DeliriumBankAPI.Summary(DeliriumBankPrivate,DeliriumBankDB,'Étoffe','all').units==5,'membre actuel visible')
GetNumGuildMembers=nil;GetGuildRosterInfo=nil
`);
const spoofPeer=client('Lecteur Usurpation');spoofPeer.receiveInventory(sharedMessages,'Faux Membre');assert.equal(spoofPeer.result("DeliriumBankPrivate.guildShares and next(DeliriumBankPrivate.guildShares['Délirium']) or 'vide'"),'vide');
sharing.run('DeliriumBankAPI.SharingPrefs().enabled=false;DeliriumBankAPI.ConfigChanged();flush()');
sharingPeer.receiveInventory(sharing.messages(),'Membre Partage');
sharingPeer.run("assert(next(DeliriumBankPrivate.guildShares['Délirium']['membre partage'].sections)==nil,'désactivation retire le partage distant')");
sharingPeer.receiveInventory(sharedMessages,'Membre Partage');sharingPeer.run("assert(next(DeliriumBankPrivate.guildShares['Délirium']['membre partage'].sections)==nil,'un ancien partage ne rétablit pas un retrait')");
sharing.run("clock=clock+30;DeliriumBankAPI.ReceiveInventory('DELIBANK_INV1','Q1','GUILD','Membre Tardif');flush()")
assert.ok(sharing.messages().length>0,'un ancien partage désactivé répond par un retrait aux connexions tardives');
const busyMember=client('Relevé Occupé');
busyMember.run(`
local prefs=DeliriumBankAPI.SharingPrefs();prefs.enabled=true;prefs.containers[0]=true
local section=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].bags.containers[0]
for i=1,30 do section.items[#section.items+1]={id=5000+i,name='Objet long '..i,count=1,bound=false}end
DeliriumBankAPI.ConfigChanged()
C_Timer.After(1,function()DeliriumBankAPI.ReceiveInventory('DELIBANK_INV1','Q1','GUILD','Membre arrivant')end)
flush()
`);
const busyMessages=busyMember.messages();const transfers=new Map();
for(const message of busyMessages){const m=message.match(/^(\d+)\|(\d+)\|(\d+)\|/);if(!m)continue;const state=transfers.get(m[1])||{total:+m[3],parts:new Set()};state.parts.add(+m[2]);transfers.set(m[1],state);}
assert.ok(transfers.size>=2,'une réponse complète est réémise pour le membre arrivé pendant la transmission');
for(const transfer of transfers.values())assert.equal(transfer.parts.size,transfer.total,'une demande de synchronisation ne coupe pas un relevé fragmenté');
const firstMember=client('Premier Membre');
firstMember.run(`
local prefs=DeliriumBankAPI.SharingPrefs();prefs.enabled=true;prefs.containers[0]=true
DeliriumBankAPI.ConfigChanged();flush()
`);
firstMember.messages(); // Son premier envoi est passé avant l’arrivée de la seconde cliente.
const lateMember=client('Seconde Membre');
assert.ok(lateMember.initialMessages.includes('Q1'),'connexion : recherche automatique des relevés des membres déjà présents');
firstMember.receiveInventory(lateMember.initialMessages,'Seconde Membre');firstMember.run('flush()');
lateMember.receiveInventory(firstMember.messages(),'Premier Membre');
lateMember.run("assert(DeliriumBankPrivate.guildShares['Délirium']['premier membre'].sections[0].items[1].count==7,'la nouvelle connexion reçoit le partage émis avant son arrivée')");
lateMember.run('local p=DeliriumBankAPI.SharingPrefs();p.enabled=true;p.containers[0]=true;DeliriumBankAPI.ConfigChanged();flush()');
firstMember.receiveInventory(lateMember.messages(),'Seconde Membre');
firstMember.run("assert(DeliriumBankPrivate.guildShares['Délirium']['seconde membre'].sections[0].items[1].count==7,'partage réciproque sans clic Synchroniser')");
const legacy=client('Grandgourou Skippy');
legacy.run(`
local prefs=DeliriumBankAPI.SharingPrefs();assert(not prefs.enabled,'aucun partage spécial Skippy par défaut')
prefs.enabled=true;for id=0,14 do prefs.containers[id]=true end
assert(DeliriumBankAPI.SharingPrefs()==prefs,'choix de partage existants préservés')
local bank={observedAt=GetServerTime()-100,items={{id=2318,name='Cuir',count=4,bound=false}}}
DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].bank=bank
DeliriumBankAPI.RefreshSharing(true);assert(DeliriumBankDB.bank.items[1].count==4,'ancien cache complet conservé avant première visite')
prefs.containers[6]=false;DeliriumBankAPI.ConfigChanged();assert(#DeliriumBankDB.bank.items==0,'cache agrégé non divulgué quand on ne peut pas isoler un onglet')
prefs.enabled=false;DeliriumBankAPI.ConfigChanged();assert(#DeliriumBankDB.bags.items==0 and #DeliriumBankDB.bank.items==0,'désactivation Skippy retire aussi le relevé Discord')
flush()
`);
const clothClient=client('Lecteur Tissu');
clothClient.run(`
mockUnits={nameplate1={guid='Creature-0-1-2-3-38-000001',hostile=true}}
local plate=CreateFrame('Frame',nil,UIParent);plate.UnitFrame={name=plate:CreateFontString()};plate.namePlateUnitToken='nameplate1'
C_NamePlate={GetNamePlateForUnit=function(unit)if unit=='nameplate1'then return plate end end,GetNamePlates=function()return {plate}end}
fire('NAME_PLATE_UNIT_ADDED','nameplate1');assert(not plate.deliriumCloth,'icônes désactivées par défaut')
DeliriumBankAPI.Preferences().clothIcons=true
C_Item.GetItemIconByID=function(id)return id+10000 end
local cv='0';C_CVar={GetCVar=function()return cv end,SetCVar=function(_,value)cv=value end}
local state,hidden=DeliriumBankAPI.ClothStatus();assert(hidden and state:find('masquées'),'activation distincte des barres masquées')
DeliriumBankAPI.ShowEnemyNameplates();assert(cv=='1' and not select(2,DeliriumBankAPI.ClothStatus()),'affichage des barres à la demande')
mockUnits.target=mockUnits.nameplate1;assert(DeliriumBankAPI.ClothTargetStatus():find('1 tissu'),'diagnostic de la cible connue')
local publicGuid=mockUnits.target.guid
local oldSecret=issecretvalue
issecretvalue=function(value)return value==publicGuid end
assert(DeliriumBankAPI.ClothTargetStatus():find('Ciblez'),'GUID secret ignoré dans le diagnostic de configuration')
DeliriumBankAPI.RefreshClothIcons()
assert(not plate.deliriumCloth[1].shown and not DeliriumBankAPI.ClothError,'GUID secret masque les icônes sans erreur')
issecretvalue=oldSecret
DeliriumBankAPI.RefreshClothIcons();assert(plate.deliriumCloth[1].texture==12589 and plate.deliriumCloth[1].shown,'lin de la base externe sur PNJ hostile connu')
assert(DeliriumBankAPI.SetClothMinimum(30));assert(plate.deliriumCloth[1].shown,'30,85 % atteint un seuil de 30 %')
assert(DeliriumBankAPI.SetClothMinimum(31));assert(not plate.deliriumCloth[1].shown,'30,85 % est masqué avec un seuil de 31 %')
mockUnits.nameplate1.guid='Creature-0-1-2-3-3-000001';DeliriumBankAPI.SetClothMinimum(8.5)
assert(plate.deliriumCloth[1].shown and plate.deliriumCloth[2].shown and (not plate.deliriumCloth[3] or not plate.deliriumCloth[3].shown),'comparaison inclusive et icônes filtrées compactées')
DeliriumBankAPI.SetClothMinimum(0);assert(plate.deliriumCloth[3].shown,'zéro rétablit toutes les icônes')
mockUnits.nameplate1.guid='Creature-0-1-2-3-99999999-000001';fire('NAME_PLATE_UNIT_ADDED','nameplate1');assert(not plate.deliriumCloth[1].shown,'aucune estimation pour un PNJ absent de la base')
mockUnits.nameplate1.guid='Creature-0-1-2-3-38-000001';mockUnits.nameplate1.hostile=false;fire('UNIT_FACTION','nameplate1');assert(not plate.deliriumCloth[1].shown,'PNJ amical exclu')
mockUnits.nameplate1.hostile=true;mockUnits.nameplate1.dead=true;fire('UNIT_FLAGS','nameplate1');assert(not plate.deliriumCloth[1].shown,'PNJ mort exclu')
mockUnits.nameplate1.dead=false;fire('NAME_PLATE_UNIT_ADDED','nameplate1');assert(plate.deliriumCloth[1].shown)
DeliriumBankAPI.Preferences().clothIcons=false;DeliriumBankAPI.RefreshClothIcons();assert(not plate.deliriumCloth[1].shown,'désactivation immédiate')
fire('NAME_PLATE_UNIT_REMOVED','nameplate1')
DeliriumBankAPI.Preferences().clothIcons=true
mockUnits.nameplate1.guid='Creature-0-1-2-3-3-000001';GameTooltip.unit='nameplate1';GameTooltip:ClearLines();GameTooltip:Show()
GameTooltip:AddLine('Nom et niveau de l’ennemi');GameTooltip:AddDoubleLine('Réputation','Hostile')
DeliriumBankAPI.SetClothMinimum(30)
clothTooltipCallback(GameTooltip,{dataInstanceID=1})
GameTooltip:AddLine('Progression de quête ajoutée par un autre addon')
assert(#GameTooltip.lines==2,'ajout différé après construction de l’infobulle native')
flush()
assert(GameTooltip.lines[1]=='Nom et niveau de l’ennemi' and GameTooltip.lines[2]=='Progression de quête ajoutée par un autre addon' and GameTooltip.values['Réputation']=='Hostile','informations natives et des autres addons conservées')
local details=DeliriumClothDetails
assert(details and details.shown and details.parent==UIParent and details.point[2]==GameTooltip,'bloc séparé attaché à l’infobulle sans la modifier')
assert(details.rows[1].name:GetText():find('Étoffe de laine',1,true) and details.rows[1].rate:GetText()=='25,51 %')
assert(details.rows[2].rate:GetText()=='8,50 %' and details.rows[3].rate:GetText()=='4,25 %','chaque tissu a son taux dans le bloc indépendant')
local minimum=DeliriumBankAPI.ClothMinimum()
DeliriumBankAPI.SetClothTooltip(false);assert(not details.shown,'désactivation masque immédiatement le bloc')
clothTooltipCallback(GameTooltip,{dataInstanceID=1});flush();assert(not details.shown and DeliriumBankAPI.ClothMinimum()==minimum,'option ne change pas le seuil et bloque le bloc')
DeliriumBankAPI.SetClothTooltip(true);clothTooltipCallback(GameTooltip,{dataInstanceID=1});flush();assert(details.shown,'réactivation du bloc')
assert(#GameTooltip.lines==2 and GameTooltip.values['Réputation']=='Hostile','aucune ligne native ajoutée, vidée ou remplacée')
local nativeShow=GameTooltip.Show;GameTooltip.Show=function()error('interdiction de reconstruire l’infobulle du jeu')end
clothTooltipCallback(GameTooltip,{dataInstanceID=1});flush();assert(details.shown and #details.rows==3 and #GameTooltip.lines==2,'pas de doublon et aucun Show sur l’infobulle native')
GameTooltip.Show=nativeShow
GameTooltip:ClearLines();assert(not details.shown,'bloc masqué au changement du contenu natif')
GameTooltip:AddLine('Nom et niveau de l’ennemi');GameTooltip:AddLine('Progression de quête ajoutée par un autre addon');clothTooltipCallback(GameTooltip,{dataInstanceID=1});flush();assert(details.shown and #GameTooltip.lines==2,'bloc réaffiché sans toucher au nouveau contenu natif')
assert(DeliriumBankAPI.ClothDropRate(0)=='Taux inconnu' and DeliriumBankAPI.ClothDropRate(1)=='0,01 %','zéro signifie taux inconnu, sans arrondir les taux rares à zéro')
GameTooltip:ClearLines();mockUnits.nameplate1.hostile=false;clothTooltipCallback(GameTooltip,{});flush();assert(#GameTooltip.lines==0,'alliés exclus des taux de tissu')
mockUnits.nameplate1.hostile=true;DeliriumBankAPI.Preferences().clothIcons=false;clothTooltipCallback(GameTooltip,{});flush();assert(#GameTooltip.lines==0,'option désactivée respecte aussi les infobulles')
DeliriumBankAPI.Preferences().clothIcons=true;GameTooltip:ClearLines();clothTooltipCallback(GameTooltip,{dataInstanceID=2});GameTooltip:Hide();flush();assert(#GameTooltip.lines==0,'un ajout en attente ne réaffiche pas une infobulle fermée')
GameTooltip:Show();clothTooltipCallback(GameTooltip,{dataInstanceID=3});mockUnits.nameplate1.guid='Creature-0-1-2-3-38-000001';flush();assert(#GameTooltip.lines==0,'aucun ajout différé sur une autre cible')
C_NamePlate.GetNamePlates=function()error('Erreur simulée de plaque')end
DeliriumBankAPI.SetClothIcons(true);assert(DeliriumBankAPI.Preferences().clothIcons and DeliriumBankAPI.ClothError,'une erreur de plaque ne bloque pas le bouton et reste disponible en infobulle')
`);
const keyboard=client('Raccourci Délirium');
keyboard.run(`
assert(overrides.B and overrides['SHIFT-B'] and overrides.I,'raccourcis existants capturés temporairement')
for i=1,8 do
 press('B');flush();assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'B ouvre uniquement Délirium')
 press('B');flush();assert(not DeliriumBankAPI.WindowShown() and not nativeOpen,'B ferme Délirium')
end
assert(nativeToggles==0,'le raccourci direct ne déclenche pas les sacs natifs')
press('SHIFT-B');flush();assert(DeliriumBankAPI.IsBagWindowShown());click('Sacs Blizzard');flush()
assert(nativeOpen and not DeliriumBankAPI.WindowShown(),'accès Blizzard explicite conservé')
press('B');flush();assert(not nativeOpen and DeliriumBankAPI.IsBagWindowShown(),'B revient à Délirium seul')
mockCombat=true;fire('PLAYER_REGEN_DISABLED');assert(not overrides.B,'le pilote sécurisé retire le remplacement en combat')
press('B');flush();assert(nativeOpen and not DeliriumBankAPI.IsBagWindowShown(),'B natif en combat')
mockCombat=false;fire('PLAYER_REGEN_ENABLED');assert(overrides.B,'raccourci restauré après combat')
press('B');flush();assert(not nativeOpen and DeliriumBankAPI.IsBagWindowShown())
DeliriumBankAPI.Preferences().replaceBags=false
DeliriumBankAPI.UpdateBagBindings();assert(not overrides.B,'désactivation rend le raccourci original')
DeliriumBankAPI.Preferences().replaceBags=true;bindings.TOGGLEBACKPACK={'V'};fire('UPDATE_BINDINGS')
assert(not overrides.B and overrides.V,'une modification utilisateur est respectée')
assert(bindings.OPENALLBAGS[1]=='SHIFT-B','aucun raccourci enregistré modifié')
`);
const mailClient=client('Lecteur Courrier');
mailClient.run(`
DeliriumBankAPI.OpenMailWindow();assert(DeliriumBankMailWindow:IsShown() and not DeliriumBankWindow:IsShown())
local panel=DeliriumBankMailScroll.parent
assert(not mailChecks,'aucune requête serveur hors boîte')
DeliriumBankAPI.CloseMailWindow();SlashCmdList.DELIRIUMBANK('')
mockNewMail=true;mockMailSenders={'Alice','Hôtel des ventes'};fire('UPDATE_PENDING_MAIL');flush()
assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail==nil,'notification ne devient pas un faux relevé vide')
local badge;for _,frame in ipairs(frames)do if frame.icon and frame.icon.texture==133469 then badge=frame.badge end end
assert(badge and badge:GetText():find('!',1,true),'indicateur de courrier en attente')
local mailNav;for _,frame in ipairs(frames)do if frame.badge==badge then mailNav=frame end end
assert(mailNav.mailGlow.shown and mailNav.icon.vertexColor[3]==0.30,'icône mise en surbrillance à la notification')
DeliriumBankAPI.OpenMailWindow()
assert(not mailNav.mailGlow.shown and badge:GetText()=='','ouvrir Courrier acquitte la nouvelle arrivée')
assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mailNotice.pending,'les lettres restent non lues après consultation de l’onglet')
assert(DeliriumBankMailScroll.rows[1].money:GetText()=='Montant inconnu' and DeliriumBankMailScroll.rows[2].sender:GetText()=='Hôtel des ventes','expéditeurs annoncés visibles sans visiter la boîte')
DeliriumBankAPI.CloseMailWindow();SlashCmdList.DELIRIUMBANK('');DeliriumBankAPI.ReadMailNotice();assert(not mailNav.mailGlow.shown,'une simple actualisation de courrier non lu ne réactive pas la couleur')
clock=clock+5;fire('UPDATE_PENDING_MAIL');flush();assert(mailNav.mailGlow.shown,'une nouvelle notification du même expéditeur réactive la couleur')
DeliriumBankAPI.OpenMailWindow()

mockNewMail=false;mockMailRows={{sender='Alice',subject='Vente de cuir',money=50809,read=nil},{sender='Bob',subject='Commande',cod=20000,read=1,attachments=1}}
fire('MAIL_INBOX_UPDATE');flush()
local saved=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail
assert(not mailNav.mailGlow.shown and badge:GetText()=='','signal retiré quand le jeu ne signale plus de courrier')
assert(saved.remote and #saved.messages==2 and not saved.messages[1].read and saved.messages[2].read,'en-têtes locaux exploités à distance avec statut lu/non lu')
assert(panel.count:GetText():find(DeliriumBankAPI.CoinText(50809),1,true),'somme jointe sans additionner le contre-remboursement')
assert(DeliriumBankMailScroll.rows[2].money:GetText():find('CR :'),'contre-remboursement distinct de l’argent reçu')
panel.filter.scripts.OnClick(panel.filter);assert(not DeliriumBankMailScroll.rows[2]:IsShown(),'filtre Non lus')
panel.filter.scripts.OnClick(panel.filter)
local before=#outbox;mailIsOpen=true;fire('MAIL_SHOW');assert(mailChecks==1 and #outbox==before,'actualisation boîte privée')
fire('MAIL_INBOX_UPDATE');flush();assert(not DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail.remote)
mailPlayerReading=true;GetInboxText(1);mailPlayerReading=false;flush()
assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail.messages[1].read,'lecture manuelle du joueur répercutée')
saved=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail
mockMailFail=true;fire('MAIL_INBOX_UPDATE');flush();assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail==saved,'erreur de lecture préserve le relevé précédent');mockMailFail=false
mockMailTotal=5;fire('MAIL_INBOX_UPDATE');flush();assert(panel.date:GetText():find('2 / 5'),'relevé partiel signalé')
fire('MAIL_CLOSED');mailIsOpen=false
saved=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail
mockMailRows={};mockMailTotal=0;panel.refresh.scripts.OnClick();assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail==saved,'cache vide hors boîte ne supprime pas un relevé connu')
mailIsOpen=true;fire('MAIL_SHOW');fire('MAIL_INBOX_UPDATE');flush()
assert(#DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail.messages==0,'boîte réellement vide efface les anciennes lettres')
fire('MAIL_CLOSED');mailIsOpen=false
local emptySnapshot=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail
DeliriumBankAPI.OpenMailWindow()
local stamp=emptySnapshot.observedAt;clock=clock+10
mockNewMail=true;mockMailSenders={'Nouveau membre'};fire('UPDATE_PENDING_MAIL');flush()
assert(DeliriumBankMailScroll.rows[1]:IsShown() and DeliriumBankMailScroll.rows[1].sender:GetText()=='Nouveau membre','notification affichée même après un relevé de boîte vide')
assert(DeliriumBankMailScroll.rows[1].money:GetText()=='Montant inconnu','aucun montant inventé pour le nouveau courrier')
assert(emptySnapshot.observedAt==stamp,'notification ne rajeunit pas le relevé précédent')
mockMailTotal=nil;mockMailRows={{sender='Ancien membre',subject='Ancien courrier',money=123,read=true}};mockNewMail=false;fire('MAIL_INBOX_UPDATE');flush()
local fullSnapshot=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail
stamp=fullSnapshot.observedAt;clock=clock+10;mockNewMail=true;mockMailSenders={'Dernier membre'};fire('UPDATE_PENDING_MAIL');flush()
assert(DeliriumBankMailScroll.rows[1].sender:GetText()=='Dernier membre' and DeliriumBankMailScroll.rows[2].subject:GetText()=='Ancien courrier','notification au-dessus du relevé conservé')
assert(DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail.observedAt==stamp,'les mêmes en-têtes locaux ne deviennent pas un nouveau relevé')
assert(DeliriumBankDB.mail==nil and #outbox==before,'courrier jamais publié à la guilde ou au bot')
`);
const activeMail=client('Expéditeur Test');
activeMail.run(`
local d=DeliriumBankAPI.MailDraft();d.recipient='Destinataire Test';d.subject='Essai';d.body='Texte de test';d.amount='1,2345'
assert(DeliriumBankAPI.MailCopper('1,2345')==12345 and not DeliriumBankAPI.MailCopper('-1') and not DeliriumBankAPI.MailCopper('1.23456'))
local coins=DeliriumBankAPI.MailMoneyFields()
assert(coins.gold=='1'and coins.silver=='23'and coins.copper=='45','ancien montant converti sans perte en trois champs')
assert(DeliriumBankAPI.SetMailMoneyFields('2','3','4')==20304 and DeliriumBankAPI.MailCopper(d.amount)==20304,'trois unités converties exactement en cuivre')
assert(DeliriumBankAPI.MailCurrency('','0','')==0 and DeliriumBankAPI.MailCurrency('0','99','99')==9999)
assert(not DeliriumBankAPI.MailCurrency('1','100','0')and not DeliriumBankAPI.MailCurrency('1','0','100')and not DeliriumBankAPI.MailCurrency('-1','0','0')and not DeliriumBankAPI.MailCurrency('1.5','0','0'),'argent et cuivre bornés, pas de valeur négative ou décimale')
DeliriumBankAPI.SetMailMoneyFields('1','100','0');assert(d.amount=='invalide'and DeliriumBankAPI.MailMoneyFields().silver=='100','une saisie invalide n’est pas transformée silencieusement en un montant différent')
d.amount='1,2345'
assert(not DeliriumBankAPI.MailReview(),'aucun envoi hors boîte')
mailIsOpen=true;mockMailRows={{sender='A',subject='Lettre A',money=100,attachments=0},{sender='B',subject='Lettre B',money=200,attachments=0},{sender='C',subject='CR',cod=500,attachments=1}}
mailPlayerReading=true
GetInboxText=function(index)mockMailRows[index].read=true;return 'Contenu '..index end
GetInboxItem=function()end
GetSendMailItem=function(slot)if slot==1 and mockAttachment then return 'Cuir',2318,134400,7 end end
GetSendMailItemLink=function(slot)if slot==1 and mockAttachment then return 'item:2318' end end
GetSendMailPrice=function()return 30 end
GetSendMailMoney=function()return nativeMoney or 0 end
GetSendMailCOD=function()return nativeCOD or 0 end
SetSendMailMoney=function(value)nativeMoney=value end;SetSendMailCOD=function(value)nativeCOD=value end
SendMail=function(recipient,subject,body)sent={recipient=recipient,subject=subject,body=body,money=nativeMoney,cod=nativeCOD}end
ClickSendMailItemButton=function(slot,remove)attached={slot=slot,remove=remove}end
CursorHasItem=function()return cursorItem==true end
fire('MAIL_SHOW');assert(not DeliriumBankAPI.MailReview(),'attendre le chargement serveur')
fire('MAIL_INBOX_UPDATE');flush()
local review=assert(DeliriumBankAPI.MailReview());assert(not sent and review.amount==12345 and review.price==30,'prévisualiser ne transmet rien')
d.recipient='Autre';assert(not DeliriumBankAPI.MailSend(review),'destinataire modifié exige une nouvelle vérification');d.recipient='Destinataire Test'
mockAttachment=true;assert(not DeliriumBankAPI.MailSend(review),'pièces jointes modifiées invalident le récapitulatif')
review=assert(DeliriumBankAPI.MailReview());assert(DeliriumBankAPI.MailSend(review))
assert(sent.money==12345 and sent.cod==0 and sent.recipient=='Destinataire Test','montant et destinataire exacts')
assert(not DeliriumBankAPI.MailSend(review),'aucun double envoi tant que le serveur ne répond pas')
fire('MAIL_FAILED');assert(d.body=='Texte de test' and d.amount=='1,2345','échec conserve le brouillon')
d.cod=true;d.amount='5';review=assert(DeliriumBankAPI.MailReview());assert(DeliriumBankAPI.MailSend(review));assert(sent.cod==50000 and sent.money==0,'CR distinct de l’argent joint')
fire('MAIL_SEND_SUCCESS');assert(d.amount=='0' and d.body=='' and DeliriumBankAPI.MailContacts('Récents')[1]=='Destinataire Test','succès seul enregistre le destinataire et nettoie le brouillon')
TSM_API={IsUIVisible=function(kind)assert(kind=='MAILING');return true end}
assert(not DeliriumBankAPI.MailReview(),'TSM actif ne partage pas les commandes courrier');TSM_API=nil
cursorItem=true;assert(DeliriumBankAPI.MailAttach(2,false) and attached.slot==2);cursorItem=false
assert(not DeliriumBankAPI.MailAttach(2,false),'dépôt sans objet au curseur refusé')
local a=DeliriumBankAPI.MailLiveHeader(1);mockMailRows[1].subject='Changement';assert(not DeliriumBankAPI.MailRead(1,a.key),'index réattribué ne lit pas une autre lettre');mockMailRows[1].subject='Lettre A'
assert(DeliriumBankAPI.MailRead(1,a.key).body=='Contenu 1','lecture uniquement au clic explicite')
local cod=DeliriumBankAPI.MailLiveHeader(3);assert(not DeliriumBankAPI.MailCollect(3,cod.key),'CR ne déclenche aucun paiement automatique')
AutoLootMailItem=function(index)
 collected=collected or {};collected[#collected+1]=index
 table.remove(mockMailRows,index);C_Timer.After(.1,function()fire('MAIL_INBOX_UPDATE')end)
end
local rows=DeliriumBankPrivate.characters[DeliriumBankAPI.PlayerKey].mail.messages
assert(DeliriumBankAPI.MailCollectMany(rows));flush()
assert(#collected==2 and collected[1]==2 and collected[2]==1 and mockMailRows[1].subject=='CR','collecte descendante séquencée, CR exclu')
mockMailRows={{sender='A',subject='Plein',money=200,attachments=0}};fire('MAIL_INBOX_UPDATE');flush()
AutoLootMailItem=function()end
a=DeliriumBankAPI.MailLiveHeader(1);assert(DeliriumBankAPI.MailCollect(1,a.key));flush();assert(not DeliriumBankAPI.MailBusy(),'absence de confirmation arrête la récupération sans boucle')
mockCombat=true;assert(not DeliriumBankAPI.MailReview());mockCombat=false
fire('MAIL_CLOSED');mailIsOpen=false;assert(not DeliriumBankAPI.MailRead(1,a.key)and not DeliriumBankAPI.MailAttach(1,true),'fermeture invalide toutes les actions')
`);
console.log('Courrier interactif : session réelle obligatoire, validation immuable, CR, échecs serveur, exclusivité TSM, lecture explicite, collecte séquencée et délai limite.');
const mailReplacement=client('Remplacement Courrier');
const mailRules=client('Règles Courrier');
mailRules.run(`
local ns=DeliriumBankAPI
local source={kind='gold',recipient='Banquier Test',subject='Réserve',body='Excédent',reserve='10',rankMode='any',rank=0,qualityMin=0,qualityMax=4,profession=165,materials=true,recipes=true}
local gold=assert(ns.SaveMailRule(source));assert(gold.id==1 and #ns.MailRules()==1)
source.id=gold.id;source.reserve='12';assert(ns.SaveMailRule(source)==gold and #ns.MailRules()==1)
source.recipient='';assert(not ns.SaveMailRule(source));source.recipient='Banquier Test'
source.reserve='-2';assert(not ns.SaveMailRule(source));source.reserve='12'
source.kind='profession';source.rankMode='min';source.rank='65';source.profession=186
local ore={class=7,subclass=7,quality=1}
assert(ns.MailRuleMatches(source,2771,ore,{})and not ns.MailRuleMatches(source,2770,ore,{}),'minimum inclusif du minerai')
source.rankMode='max';assert(ns.MailRuleMatches(source,2771,ore,{})and not ns.MailRuleMatches(source,2772,ore,{}),'maximum inclusif du minerai')
assert(not ns.MailRuleMatches(source,9999,ore,{}),'niveau inconnu exclu du filtre')
source.rankMode='any';source.profession=165
assert(ns.MailRuleMatches(source,2318,{class=7,subclass=6,quality=1},{}),'cuir reconnu sans connaître le métier')
assert(ns.MailRuleMatches(source,9999,{class=7,subclass=10,quality=1},{[9999]={}}),'composant relevé dans les recettes du métier')
assert(not ns.MailRuleMatches(source,8888,{class=7,subclass=7,quality=1},{}),'minerai non assimilé au cuir')
source.materials=false;assert(not ns.MailRuleMatches(source,2318,{class=7,subclass=6,quality=1},{}))
assert(ns.MailRuleMatches(source,1234,{class=9,subclass=1,quality=2},{}),'patron cuir reconnu')
source.recipes=false;assert(not ns.SaveMailRule(source),'aucune catégorie refusée')
source.materials=true;source.qualityMin=3;source.qualityMax=2;assert(not ns.SaveMailRule(source),'qualités inversées refusées')
source.qualityMin=0;source.qualityMax=4;source.id=nil
local leather=assert(ns.SaveMailRule(source));assert(#ns.MailRules()==2)
local originalKey=ns.PlayerKey;ns.PlayerKey='Autre personnage';assert(#ns.MailRules()==0,'règles propres à chaque personnage');ns.PlayerKey=originalKey;assert(#ns.MailRules()==2)
local bags,attachments={},{}
ns.BagSnapshot=function()local slots={};for i=1,20 do slots[i]={slot=i}end;return{bags={{bag=0,slots=slots}}}end
ns.BagPins=function()return{['0:3']=true}end
C_Container.GetContainerItemInfo=function(bag,slot)return bags[slot]end
C_Container.GetContainerItemQuestInfo=function(bag,slot)return slot==4 and {isQuestItem=true}or nil end
C_Item.GetItemInfo=function(id)return 'Cuir',nil,1,nil,nil,nil,nil,nil,'',nil,1,7,6 end
GetSendMailItem=function(slot)local a=attachments[slot];if a then return 'Cuir',a.itemID,134400,a.stackCount end end
GetSendMailItemLink=function(slot)local a=attachments[slot];if a then return 'item:'..a.itemID end end
CursorHasItem=function()return ruleCursor~=nil end
ClearCursor=function()if ruleCursor then bags[ruleCursor.slot]=ruleCursor.item;ruleCursor=nil end end
C_Container.PickupContainerItem=function(bag,slot)assert(not ruleCursor);ruleCursor={slot=slot,item=bags[slot]};bags[slot]=nil end
ClickSendMailItemButton=function()if not failAttach then attachments[#attachments+1]=ruleCursor.item;ruleCursor=nil end end
ClearSendMail=function()attachments={};cleared=(cleared or 0)+1 end
GetSendMailPrice=function()return 30 end
SendMail=function()error('une règle ne doit jamais envoyer un courrier')end
mockMoney=200000;mailIsOpen=true;mockMailRows={};fire('MAIL_SHOW');fire('MAIL_INBOX_UPDATE');flush()
local plan=assert(ns.MailRulePlan(gold));assert(plan.amount==79970,'réserve et frais soustraits sans arrondi')
assert(ns.PrepareMailRule(gold));assert(ns.MailDraft().recipient=='Banquier Test'and ns.MailCopper(ns.MailDraft().amount)==79970)
local ok,why,confirm=ns.PrepareMailRule(gold);assert(not ok and confirm and not cleared,'brouillon protégé avant confirmation')
assert(ns.MailClearDraft())
for i=1,17 do bags[i]={itemID=2318,stackCount=7,isBound=false}end
bags[1].isBound=true;bags[2].isLocked=true;bags[5].isBound=nil
plan=assert(ns.MailRulePlan(leather));assert(#plan.items==12 and plan.total==12 and plan.items[1].slot==6,'liés, inconnus, verrouillés, réservés et quêtes exclus')
bags[18]={itemID=2318,stackCount=7,isBound=false};plan=assert(ns.MailRulePlan(leather));assert(#plan.items==12 and plan.total==13,'douze pièces jointes au maximum')
assert(ns.PrepareMailRule(leather));assert(ns.MailRulePreparing()and not ns.MailReview()and not ns.MailClearDraft(),'pas de récapitulatif ni de reset pendant les pièces jointes')
flush();assert(not ns.MailRulePreparing()and #attachments==12 and not ruleCursor,'préparation séquencée terminée sans envoi')
assert(ns.MailClearDraft());bags={[6]={itemID=2318,stackCount=7,isBound=false}};failAttach=true
assert(ns.PrepareMailRule(leather));flush();assert(not ns.MailRulePreparing()and bags[6]and not ruleCursor and #attachments==0,'échec rend l’objet au sac et arrête')
failAttach=false;assert(ns.MailClearDraft());bags={[6]={itemID=2318,stackCount=7,isBound=false},[7]={itemID=2318,stackCount=7,isBound=false}}
assert(ns.PrepareMailRule(leather));fire('MAIL_CLOSED');mailIsOpen=false;flush();assert(#attachments==1 and bags[7]and not ns.MailRulePreparing(),'fermeture arrête les pièces jointes restantes')
mockCombat=true;assert(not ns.PrepareMailRule(gold));mockCombat=false
ns.OpenMailWindow();click('Outils');click('Ajouter une règle')
local ui=ns.MailRulesUI;assert(ui.editor:IsShown()and ui.editing.kind=='gold')
local draftRecipient=ns.MailDraft().recipient
ns.Private().characters['alt-rule']={name='Contact règle'}
ui.contacts.scripts.OnClick();click('Rerolls')
click('Contact règle')
assert(ui.recipient:GetText()=='Contact règle'and ns.MailDraft().recipient==draftRecipient,'le contact remplit la règle sans modifier le brouillon')
ui.recipient:SetText('Banquier Interface');ui.subject:SetText('Sujet Interface');ui.reserve:SetText('50');ui.save.scripts.OnClick()
assert(not ui.editing and #ns.MailRules()==3 and ns.MailRules()[3].recipient=='Banquier Interface','formulaire enregistre une règle persistante')
assert(ns.DeleteMailRule(leather.id)and #ns.MailRules()==2,'suppression cible la bonne règle')
assert(DeliriumBankDB.mailRules==nil,'les règles ne sont jamais publiées')
`);
console.log('Règles courrier : sauvegarde privée, filtres inclusifs, réserve et frais, protection du brouillon, limites, préparation séquencée, échec et fermeture validés.');
mailReplacement.run(`
MailFrame=CreateFrame('Frame',nil,UIParent);MailFrame.alpha=.7;MailFrame.mouse=true
function MailFrame:GetAlpha()return self.alpha end
function MailFrame:IsMouseEnabled()return self.mouse end
function MailFrame:EnableMouse(value)self.mouse=value end
CloseMail=function()error('fermer la session courrier est interdit pour masquer le panneau')end
mailIsOpen=true;mockMailRows={};fire('MAIL_SHOW');fire('MAIL_INBOX_UPDATE');flush()
DeliriumBankAPI.OpenBagWindow()
DeliriumBankAPI.SetMailReplacement(true)
assert(DeliriumBankAPI.IsBagWindowShown()and DeliriumBankMailWindow:IsShown(),'courrier indépendant et sacs ouverts simultanément')
assert(DeliriumBankMailWindow.parent==UIParent and DeliriumBankMailScroll.parent.parent==DeliriumBankMailWindow,'aucun parent commun masqué par les onglets')
DeliriumBankAPI.ToggleUI(4);assert(DeliriumBankMailWindow:IsShown(),'changer de rubrique ne masque pas le courrier')
DeliriumBankAPI.CloseUI(false);assert(DeliriumBankMailWindow:IsShown(),'fermer la fenêtre principale conserve le courrier')
DeliriumBankAPI.OpenBagWindow()
DeliriumBankMailWindow.mockLeft=90;DeliriumBankMailWindow.mockTop=600
DeliriumBankMailWindow.scripts.OnDragStop(DeliriumBankMailWindow)
assert(DeliriumBankAPI.Preferences().mailWindowPosition.x==90,'position propre au courrier')
DeliriumBankMailWindow:SetSize(800,720);DeliriumBankMailResizeGrip.scripts.OnMouseDown(nil,'LeftButton');DeliriumBankMailResizeGrip.scripts.OnMouseUp()
assert(DeliriumBankAPI.Preferences().mailWindowWidth==800 and DeliriumBankAPI.Preferences().mailWindowHeight==720,'taille courrier mémorisée séparément')
assert(MailFrame:IsShown()and MailFrame.alpha==0 and MailFrame.mouse==false,'masque l’affichage sans fermer la session native')
assert(DeliriumBankAPI.MailSessionReady(),'actions disponibles après remplacement')
local checks=mailChecks
fire('MAIL_INBOX_UPDATE');flush();fire('MAIL_SEND_INFO_UPDATE');flush()
assert(mailChecks==checks,'actualisations ne réouvrent pas l’onglet et ne bouclent pas sur CheckInbox')
local panel=DeliriumBankMailScroll.parent
panel.native.scripts.OnClick()
assert(MailFrame.alpha==.7 and MailFrame.mouse==true,'bouton natif restitue alpha et souris')
assert(not DeliriumBankMailWindow:IsShown(),'retour natif ferme uniquement le courrier')
assert(DeliriumBankAPI.IsBagWindowShown(),'retour natif laisse les sacs ouverts')
fire('MAIL_INBOX_UPDATE');flush();assert(MailFrame.alpha==.7,'accès natif conservé jusqu’à fermeture de la boîte')
fire('MAIL_CLOSED');mailIsOpen=false
DeliriumBankAPI.SetMailReplacement(false)
assert(not DeliriumBankAPI.MailSessionReady(),'fermeture serveur définitive détectée')
mailIsOpen=true;fire('MAIL_SHOW');fire('MAIL_INBOX_UPDATE');flush()
DeliriumBankNativeMailSwitch.scripts.OnClick()
assert(MailFrame.alpha==0 and DeliriumBankAPI.MailSessionReady(),'bouton Délirium natif bascule sans fermer la boîte')
assert(not DeliriumBankAPI.Preferences().replaceMail,'bascule manuelle ne modifie pas le choix automatique')
click('Envoyer')
DeliriumBankMailgoldAmount:SetText('2');DeliriumBankMailsilverAmount:SetText('3');DeliriumBankMailcopperAmount:SetText('4')
assert(DeliriumBankAPI.MailCopper(DeliriumBankAPI.MailDraft().amount)==20304,'les trois cases mettent à jour le montant réel du brouillon')
local scroll=DeliriumBankMailComposerScroll
scroll.scripts.OnMouseWheel(scroll,-100)
assert(scroll:GetVerticalScroll()==math.max(0,scroll.content:GetHeight()-scroll:GetHeight()),'molette bornée au bas du formulaire')
scroll.scripts.OnMouseWheel(scroll,100);assert(scroll:GetVerticalScroll()==0,'molette bornée au début du formulaire')
panel.native.scripts.OnClick();assert(MailFrame.alpha==.7,'retour natif après bascule manuelle')
fire('MAIL_CLOSED');mailIsOpen=false
assert(not DeliriumBankMailWindow:IsShown()and DeliriumBankAPI.IsBagWindowShown(),'fermeture serveur ferme seulement le courrier')
`);
const combatWindow=client('Combat Persistance');
combatWindow.run(`
SlashCmdList.DELIRIUMBANK('config')
for _,row in ipairs(frames)do
 if row.label and row.label:GetText()=='Garder la fenêtre ouverte en combat' and row:IsShown() then row.toggle.scripts.OnClick(row.toggle)end
end
assert(DeliriumBankAPI.Preferences().keepOpenInCombat,'option configurable et mémorisée')
SlashCmdList.DELIRIUMBANK('');assert(DeliriumBankAPI.IsBagWindowShown())
local originalClose=DeliriumBankAPI.CloseBagWindow;local closes=0
DeliriumBankAPI.CloseBagWindow=function(...)closes=closes+1;return originalClose(...)end
mockCombat=true;fire('PLAYER_REGEN_DISABLED');assert(DeliriumBankAPI.IsBagWindowShown() and closes==0,'aucune tentative de masquage si la conservation est activée')
local originalInfo=C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo=function(bag,slot)local info=originalInfo(bag,slot);if info then info.stackCount=9 end;return info end
fire('BAG_UPDATE_COOLDOWN');assert(DeliriumLiveBag0Slot1.nativeCount==7,'affichage figé en combat')
mockCombat=false;fire('PLAYER_REGEN_ENABLED');flush();assert(DeliriumBankAPI.IsBagWindowShown() and DeliriumLiveBag0Slot1.nativeCount==9,'fenêtre conservée et actualisée après combat')
DeliriumBankAPI.Preferences().keepOpenInCombat=false
mockCombat=true;fire('PLAYER_REGEN_DISABLED');assert(not DeliriumBankAPI.IsBagWindowShown(),'désactivation rétablit la fermeture automatique')
mockCombat=false
`);
const positionClient=client('Position Fenêtre');
positionClient.run(`
DeliriumBankPrivate.characterPreferences[DeliriumBankAPI.PreferenceKey()]={windowPosition={x=110,y=-90}}
SlashCmdList.DELIRIUMBANK('')
assert(DeliriumBankWindow.point[1]=='TOPLEFT' and DeliriumBankWindow.point[4]==110 and DeliriumBankWindow.point[5]==-90,'position enregistrée restaurée à la création')
DeliriumBankWindow.mockLeft=420;DeliriumBankWindow.mockTop=1240
DeliriumBankWindow.scripts.OnDragStop(DeliriumBankWindow)
assert(DeliriumBankAPI.Preferences().windowPosition.x==420 and DeliriumBankAPI.Preferences().windowPosition.y==-200,'position mémorisée à la fin du déplacement')
DeliriumBankWindow.mockLeft=430;DeliriumBankWindow.mockTop=1230
DeliriumBankResizeGrip.scripts.OnMouseDown(nil,'LeftButton');DeliriumBankResizeGrip.scripts.OnMouseUp()
assert(DeliriumBankAPI.Preferences().windowPosition.x==430 and DeliriumBankAPI.Preferences().windowPosition.y==-210,'position aussi mémorisée après redimensionnement')
`);
const combatMotion=client('Déplacement interrompu par combat');
combatMotion.run(`
local ns=DeliriumBankAPI;ns.OpenBagWindow();ns.ToggleUI(5)
ns.Preferences().keepOpenInCombat=true
local main,mail=DeliriumBankWindow,DeliriumBankMailWindow
local stopped={};local started=0
for _,frame in ipairs({main,mail})do
 frame.StopMovingOrSizing=function(self)assert(not mockCombat,'StopMovingOrSizing interdit en combat');stopped[self]=(stopped[self]or 0)+1 end
 frame.StartMoving=function()assert(not mockCombat);started=started+1 end
 frame.StartSizing=function()assert(not mockCombat);started=started+1 end
 -- Simulate a client that reports no protection here but still blocks the call.
 frame.IsProtected=function()return false end
end
for _,case in ipairs({{main,DeliriumBankResizeGrip,'windowPosition','windowWidth'},{mail,DeliriumBankMailResizeGrip,'mailWindowPosition','mailWindowWidth'}})do
 local frame,grip,posKey,sizeKey=table.unpack(case)
 for _,resize in ipairs({false,true})do
  mockCombat=false;frame.mockLeft=100;frame.mockTop=1200
  frame.scripts.OnDragStop(frame)
  local before=stopped[frame];local previous=ns.Copy(ns.Preferences()[posKey]);local previousSize=ns.Preferences()[sizeKey]
  if resize then grip.scripts.OnMouseDown(nil,'LeftButton')else frame.scripts.OnDragStart(frame)end
  frame.mockLeft=250;frame.mockTop=1100
  mockCombat=true;fire('PLAYER_REGEN_DISABLED')
  if resize then grip.scripts.OnMouseUp()else frame.scripts.OnDragStop(frame)end
  frame.scripts.OnDragStop(frame)
  assert(stopped[frame]==before,'aucun arrêt protégé malgré IsProtected=false')
  assert(ns.Preferences()[posKey].x==previous.x and ns.Preferences()[sizeKey]==previousSize,'pas de sauvegarde partielle en combat')
  local beforeStart=started;frame.scripts.OnDragStart(frame);grip.scripts.OnMouseDown(nil,'LeftButton')
  assert(started==beforeStart,'aucun démarrage de déplacement ou taille en combat')
  mockCombat=false;fire('PLAYER_REGEN_ENABLED');flush()
  assert(stopped[frame]==before+1 and not frame.resizing,'un seul arrêt différé à la sortie du combat')
  assert(ns.Preferences()[posKey].x==250 and ns.Preferences()[posKey].y==-340,'position finale sauvegardée après combat')
  if resize then assert(ns.Preferences()[sizeKey]==math.floor(frame:GetWidth()),'taille finale sauvegardée après combat')end
  fire('PLAYER_REGEN_ENABLED');flush();assert(stopped[frame]==before+1,'aucune répétition de l’arrêt')
 end
end
`);
console.log('Déplacement et taille : arrêt et sauvegarde différés hors combat pour les fenêtres principale et courrier, indépendamment de IsProtected.');
const fallback=client('Joueur Secours');
fallback.run(`
ContainerFrameItemButtonMixin=nil
press('B');flush()
assert(nativeOpen and DeliriumBankAPI.BagRenderError,'si le composant natif manque, les sacs Blizzard ne sont pas fermés')
`);
alice.messages(); // UI de commandes : une requête de synchronisation, sans publication de bordereau.
alice.run(`orderId=assert(DeliriumBankAPI.PublishDraft({items={{name='Sac en cuir',count=2}},note='Été | 20%; test'}));flush()`);
const create=alice.messages();assert.ok(create.length>0);
const forged=client('Membre Usurpé');forged.receive(create,'Un Autre Membre');
assert.equal(forged.result('DeliriumBankPrivate.guildEvents and #DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents) or 0'),'0');
const bob=client('Fabricant Délirium');
bob.receive([...create].reverse(),'Grandgourou Skippy');
assert.equal(bob.result('#DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)'), '1');
const orderId=alice.result('orderId');
bob.run(`assert(DeliriumBankAPI.OrderAction(${JSON.stringify(orderId)},'TAKE'));flush()`);
alice.receive(bob.messages(),'Fabricant Délirium');
assert.equal(alice.result('DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)[1].status'),'TAKEN');
alice.run(`assert(DeliriumBankAPI.OrderAction(orderId,'DEPOSIT')==nil,'le demandeur ne déclare pas le dépôt du fabricant')`);
bob.run(`assert(DeliriumBankAPI.OrderAction(${JSON.stringify(orderId)},'DEPOSIT'));flush()`);
alice.receive(bob.messages(),'Fabricant Délirium');
assert.equal(alice.result('DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)[1].status'),'DEPOSITED');
alice.run(`assert(DeliriumBankAPI.OrderAction(orderId,'CLOSE'));flush()`);
bob.receive(alice.messages(),'Grandgourou Skippy');
assert.equal(bob.result('DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)[1].status'),'CLOSED');
const late=client('Nouveau Membre');
late.run('assert(DeliriumBankAPI.RequestOrders());flush()');
bob.receive(late.messages(),'Nouveau Membre');bob.run('flush()');
late.receive(bob.messages(),'Fabricant Délirium');
assert.equal(late.result('DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)[1].status'),'CLOSED');
assert.equal(late.result('DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents)[1].note'),'Été | 20%; test');
alice.run(`
local api=DeliriumBankAPI
local base={id='create-1',orderId='create-1',kind='CREATE',at=1796488000,actor='Demandeur',guild='Délirium',items={{name='Sac',count=1}}}
local a={id='take-a',orderId='create-1',kind='TAKE',at=1796488001,actor='Alpha',guild='Délirium'}
local b={id='take-b',orderId='create-1',kind='TAKE',at=1796488001,actor='Beta',guild='Délirium'}
assert(api.OrderList({base,a,b})[1].claimedBy==api.OrderList({b,a,base})[1].claimedBy,'deux prises simultanées convergent')
`);
const stranger=client('Autre Joueur');stranger.run(`guildName='Autre guilde'`);stranger.receive(create,'Grandgourou Skippy');
assert.equal(stranger.result('DeliriumBankPrivate.guildEvents and #DeliriumBankAPI.OrderList(DeliriumBankPrivate.guildEvents) or 0'),'0');
const denied=client('Fabricant Bloqué');
denied.run(`
assert(DeliriumBankAPI.SaveDraft(DeliriumBankAPI.PlayerKey,{items={{name='Sac',count=2}},note=''}))
SlashCmdList.DELIRIUMBANK('commandes');click('Objet à crafter');click('Publier dans la guilde')
C_ChatInfo.SendAddonMessage=function()return 7 end
flush();assert(DeliriumBankAPI.CommError==true,'un refus du jeu est signalé, sans publication de chat')
`);
console.log('Interface et commandes : résumé sans émission, brouillon privé, échanges multi-clients, prise en charge, dépôt déclaré, validation, synchronisation tardive et filtrage de guilde validés.');

const minimapClient=client('Accès Minicarte');
minimapClient.run(`
local b=DeliriumBankMinimapButton
assert(b and b:GetParent()==Minimap)
b.scripts.OnClick(b,'LeftButton');assert(DeliriumBankAPI.WindowShown())
DeliriumBankAPI.ToggleUI(2)
b.scripts.OnClick(b,'LeftButton');assert(not DeliriumBankAPI.WindowShown())
b.scripts.OnClick(b,'LeftButton');assert(DeliriumBankWindow.tab==2 and DeliriumBankAPI.WindowShown())
b.scripts.OnClick(b,'RightButton');assert(DeliriumBankWindow.tab==4)
b.scripts.OnDragStart(b);assert(DeliriumBankAPI.Preferences().minimapAngle==0)
assert(math.abs(b.point[4]-88)<0.001)
cursorX=288;cursorY=288;minimapShape='SQUARE';b.scripts.OnUpdate(b)
assert(math.abs(b.point[4]-88)<0.001 and math.abs(b.point[5]-88)<0.001)
b.scripts.OnDragStop(b);assert(not b.scripts.OnUpdate)
local shown=DeliriumBankAPI.WindowShown();b.scripts.OnClick(b,'LeftButton');assert(DeliriumBankAPI.WindowShown()==shown)
flush();fire('PLAYER_ENTERING_WORLD');assert(math.abs(DeliriumBankAPI.Preferences().minimapAngle-45)<0.001)
local oldPoint=b.point;b.parent=UIParent;fire('UI_SCALE_CHANGED');assert(b.point==oldPoint)
mockCombat=true;b.scripts.OnClick(b,'LeftButton');assert(DeliriumBankAPI.WindowShown()==shown)
`);
console.log('Minicarte : ouverture, configuration, déplacement et position persistante vérifiés.');
const autoBags=client('Ouvertures automatiques');
autoBags.run(`
DeliriumBankAPI.OpenBagWindow()
-- Les appels internes arrivent avant le hook de l'ouverture globale.
function OpenAllBags()
 CloseAllBags();ToggleBackpack();ToggleBag(1);nativeOpen=true;nativeHooks('OpenAllBags')
end
for i=1,8 do
 OpenAllBags();flush()
 assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'les métiers conservent Délirium seul')
end
CloseAllBags();flush();assert(DeliriumBankAPI.IsBagWindowShown(),'Échap ferme les sacs natifs sans fermer Délirium')
for _,name in ipairs(UISpecialFrames)do assert(name~='DeliriumBankWindow','fenêtre exclue des fermetures Échap')end
press('B');flush();assert(not DeliriumBankAPI.WindowShown(),'B ferme toujours explicitement Délirium')
fire('MERCHANT_SHOW')
OpenAllBags();flush();assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'ouverture automatique depuis une fenêtre fermée')
ToggleAllBags();flush();assert(not DeliriumBankAPI.IsBagWindowShown(),'bascule explicite conservée')
fire('MERCHANT_SHOW')
ContainerFrame1=CreateFrame('Frame',nil,UIParent);ContainerFrame1:SetID(0)
function ContainerFrame1:HookScript(event,fn)self.scripts[event]=fn end
DeliriumBankAPI.InstallBagHooks()
nativeOpen=true;ContainerFrame1.scripts.OnShow(ContainerFrame1);flush()
assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'ouverture directe du conteneur remplacée')
DeliriumBankAPI.SetBagReplacement(false);CloseAllBags();OpenAllBags();flush()
assert(nativeOpen,'option désactivée respectée')
DeliriumBankAPI.SetBagReplacement(true);mockCombat=true;OpenAllBags();flush()
assert(nativeOpen,'chemin natif préservé en combat')
`);
console.log('Sacs automatiques : appels imbriqués des métiers, conteneurs directs et désactivation vérifiés.');
const skinClient=client('Lecteur Dépeçage');
skinClient.run(`
mockUnits={nameplate1={guid='Creature-0-1-2-3-213-000001',hostile=true}}
local plate=CreateFrame('Frame',nil,UIParent);plate.UnitFrame={name=plate:CreateFontString()};plate.namePlateUnitToken='nameplate1'
C_NamePlate={GetNamePlateForUnit=function()return plate end,GetNamePlates=function()return{plate}end}
C_Item.GetItemIconByID=function(id)return id end
local p=DeliriumBankAPI.Preferences()
assert(not p.skinningIcons and DeliriumBankAPI.SkinningData[213][1][1]==2318,'données réelles distinctes du loot normal')
DeliriumBankAPI.SetSkinningIcons(true)
assert(plate.deliriumCloth[1].shown and plate.deliriumCloth[1].texture==2318,'cuir léger sur créature connue sans activer les tissus')
assert(DeliriumBankAPI.SetSkinningMinimum('66,35'));assert(plate.deliriumCloth[1].shown,'seuil inclusif à 66,35 %')
assert(DeliriumBankAPI.SetSkinningMinimum(67));assert(not plate.deliriumCloth[1].shown,'taux inférieur masqué')
assert(not DeliriumBankAPI.SetSkinningMinimum(101) and DeliriumBankAPI.SkinningMinimum()==67,'valeur invalide refusée')
GameTooltip.unit='nameplate1';GameTooltip:ClearLines();GameTooltip:AddLine('Nom, niveau et dépeçable');GameTooltip:Show()
clothTooltipCallback(GameTooltip,{});flush()
assert(DeliriumClothDetails.shown and DeliriumClothDetails.title:GetText():find('Dépeçage'))
assert(DeliriumClothDetails.rows[1].name:GetText():find('Cuir léger') and DeliriumClothDetails.rows[1].rate:GetText()=='66,35 %','taux de la source dans le détail, indépendant du seuil')
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]=='Nom, niveau et dépeçable','infobulle native conservée')
DeliriumBankAPI.SetSkinningTooltip(false);clothTooltipCallback(GameTooltip,{});flush();assert(not DeliriumClothDetails.shown)
DeliriumBankAPI.SetSkinningTooltip(true);DeliriumBankAPI.SetSkinningMinimum(0)
-- Une créature ayant les deux catégories garde les réglages indépendants.
DeliriumBankAPI.ClothData[213]={{2589,5000}};DeliriumBankAPI.SetClothIcons(true)
assert(plate.deliriumCloth[1].texture==2589 and plate.deliriumCloth[2].texture==2318)
DeliriumBankAPI.SetClothTooltip(false);clothTooltipCallback(GameTooltip,{});flush()
assert(DeliriumClothDetails.title:GetText():find('Dépeçage') and not DeliriumClothDetails.rows[1].name:GetText():find('Étoffe'))
DeliriumBankAPI.SetSkinningIcons(false)
assert(plate.deliriumCloth[1].shown and plate.deliriumCloth[1].texture==2589 and not plate.deliriumCloth[2].shown,'désactiver les cuirs conserve les tissus')
DeliriumBankAPI.ToggleUI(4)
local skinRow
for _,row in ipairs(DeliriumBankConfigScroll.rows or {})do if row.label and row.label:GetText()=='Taux minimum de dépeçage (%)'then skinRow=row end end
-- Les lignes sont stockées sur le panneau de configuration.
for _,row in ipairs(frames)do if row.label and row.label:GetText()=='Taux minimum de dépeçage (%)'then skinRow=row end end
assert(skinRow and skinRow.input:IsShown(),'réglage accessible dans la configuration')
skinRow.input:SetText('30');skinRow.toggle.scripts.OnClick(skinRow.toggle)
assert(DeliriumBankAPI.SkinningMinimum()==30 and DeliriumBankAPI.ClothMinimum()==0,'champ de dépeçage indépendant du seuil tissu')
`);
console.log('Dépeçage : base dédiée, seuil inclusif, options indépendantes et infobulle native conservée.');
const recipes=client('Recettes sécurisées');
recipes.run(`
local original=C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo=function(bag,slot)
 if bag==0 and slot==2 then return{itemID=2406,stackCount=1,hyperlink='Patron'}end
 return original(bag,slot)
end
C_Item.GetItemInfoInstant=function(id)return id,nil,nil,nil,nil,id==2406 and 9 or 7 end
DeliriumBankAPI.OpenBagWindow()
local slot=DeliriumLiveBag0Slot2;local action=slot.useAction
assert(action and action.shown and action.attributes.type2=='item' and action.attributes.item2=='0 2','recette ciblée par la case via action sécurisée')
assert(action.passThrough[1]=='LeftButton' and slot.scripts.OnClick and slot.scripts.OnDragStart,'clic gauche et déplacement natifs conservés')
assert(not action.scripts.OnClick and action.attributes['shift-type2']=='','aucune utilisation Lua ni apprentissage avec modificateur')
MerchantFrame=CreateFrame('Frame',nil,UIParent);fire('MERCHANT_SHOW')
assert(not action.shown,'chez le marchand le clic natif reste disponible pour vendre')
MerchantFrame:Hide();fire('MERCHANT_CLOSED');assert(action.shown,'apprentissage rétabli après le marchand')
mockCombat=true;C_Container.GetContainerItemInfo=original;fire('BAG_UPDATE_DELAYED')
assert(action.shown,'aucune modification de bouton sécurisé en combat')
mockCombat=false;fire('PLAYER_REGEN_ENABLED');assert(not action.shown,'recette retirée : action masquée après combat')
`);
console.log('Recettes : action sécurisée par emplacement, clic gauche natif et vente conservés.');
const guildBags=client('Sacs au coffre de guilde');
guildBags.run(`
GuildBankFrame=CreateFrame('Frame',nil,UIParent)
local owner
function CloseAllBags(caller)
 if owner and caller~=owner then return end
 owner=nil;nativeOpen=false;nativeHooks('CloseAllBags',caller)
end
C_Container.OpenAllBags=function(caller)owner=caller;nativeOpen=true end
C_Container.ToggleBackpack=function()nativeOpen=not nativeOpen end
fire('ADDON_LOADED','Blizzard_GuildBankUI')
DeliriumBankAPI.OpenBagWindow()
C_Container.OpenAllBags(GuildBankFrame);flush()
assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'sacs réservés au coffre refermés avec le bon appelant')
-- Le coffre appelle parfois une bascule, malgré Délirium déjà ouvert.
fire('GUILDBANKFRAME_OPENED');C_Container.ToggleBackpack();flush()
assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen and GuildBankFrame:IsShown(),'ouverture du coffre garde Délirium et le coffre')
DeliriumBankAPI.CloseBagWindow();fire('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',10);flush()
assert(DeliriumBankAPI.IsBagWindowShown(),'interaction moderne prise en charge')
fire('GUILDBANKFRAME_OPENED');fire('GUILDBANKFRAME_CLOSED');flush()
assert(not DeliriumBankAPI.IsBagWindowShown(),'fermeture immédiate annule la demande en attente')
DeliriumBankAPI.SetBagReplacement(false);fire('GUILDBANKFRAME_OPENED');C_Container.OpenAllBags(GuildBankFrame);flush()
assert(nativeOpen and not DeliriumBankAPI.IsBagWindowShown(),'remplacement désactivé respecté')
`);
console.log('Coffre de guilde : API conteneurs, propriétaire des sacs, bascules et fermeture immédiate vérifiés.');
const exclusive=client('Exclusivité des sacs');
exclusive.run(`
ContainerFrameCombinedBags=CreateFrame('Frame',nil,UIParent);ContainerFrameCombinedBags:Hide()
ContainerFrame8=CreateFrame('Frame',nil,UIParent);ContainerFrame8:SetID(8)
local closeCalls=0
function CloseAllBags()closeCalls=closeCalls+1;nativeOpen=false;nativeHooks('CloseAllBags')end
-- Retour réussi, mais le cadre montré directement par un autre addon subsiste.
DeliriumBankAPI.OpenBagWindow()
assert(closeCalls==0,'aucun appel natif inutile quand les sacs sont déjà masqués')
ContainerFrameCombinedBags:Show();nativeOpen=true;nativeHooks('ToggleAllBags');flush()
assert(DeliriumBankAPI.IsBagWindowShown() and not ContainerFrameCombinedBags:IsShown(),'bouton de sac : ouverture native convertie sans fermer Délirium')
assert(ContainerFrame8:IsShown(),'la banque personnelle reste affichée')
DeliriumBankWindow.selectTab(4)
ContainerFrameCombinedBags:Show();nativeHooks('OpenAllBags');flush()
assert(DeliriumBankWindow.tab==4 and not ContainerFrameCombinedBags:IsShown(),'une restauration native ne quitte pas Configuration')
local function tick(dt)
 for _,frame in ipairs(frames)do if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,dt)end end
end
-- Restauration tardive sans appel de fonction ni OnShow observable.
ContainerFrameCombinedBags.shown=true;tick(0.21)
assert(not ContainerFrameCombinedBags:IsShown(),'cadre tardif masqué par la vérification visuelle')
mockCombat=true;ContainerFrameCombinedBags.shown=true;tick(0.21)
assert(ContainerFrameCombinedBags:IsShown(),'aucune modification native en combat')
mockCombat=false;tick(0.21);assert(not ContainerFrameCombinedBags:IsShown())
DeliriumBankWindow.selectTab(1);DeliriumBankAPI.OpenNativeBags();ContainerFrameCombinedBags.shown=true
nativeHooks('OpenAllBags');flush();tick(0.21)
assert(ContainerFrameCombinedBags:IsShown() and not DeliriumBankAPI.WindowShown(),'accès Blizzard explicite conservé même après une ouverture différée')
press('B');flush();assert(DeliriumBankAPI.IsBagWindowShown() and not ContainerFrameCombinedBags:IsShown(),'B reprend le contrôle après accès Blizzard explicite')
DeliriumBankAPI.SetBagReplacement(false);ContainerFrameCombinedBags.shown=true;tick(0.21)
assert(ContainerFrameCombinedBags:IsShown(),'désactivation respectée par la surveillance')
`);
console.log('Exclusivité : boutons de sacs, fermetures inefficaces, restauration tardive, onglet conservé et accès natif explicite.');
const bagIcons=client('Clics sur icônes de sacs');
bagIcons.run(`
local base=getmetatable(UIParent).__index
function base:GetAttribute(key)return self.attributes and self.attributes[key]end
function base:CallMethod(method,...)return self[method](self,...)end
function CursorHasItem()return cursorItem end
function IsShiftKeyDown()return shiftDown end
function IsControlKeyDown()return false end
function IsAltKeyDown()return false end
local hookCount=0
function base:HookScript(event,fn)
 if self.name and (self.name=='MainMenuBarBackpackButton' or self.name:find('^Character.*Slot$')) then hookCount=hookCount+1 end
 local original=self:GetScript(event)
 self:SetScript(event,function(...)if original then original(...)end;fn(...)end)
end
-- Les boutons réels sont non protégés : aucun pré-script sécurisé possible.
function SecureHandlerWrapScript()error('Ne pas dépendre du wrapper sécurisé des icônes')end
local nativeClicks=0
for _,name in ipairs({'MainMenuBarBackpackButton','CharacterBag0Slot','CharacterBag1Slot','CharacterBag2Slot','CharacterBag3Slot','CharacterReagentBag0Slot'})do
 local b=CreateFrame('Button',name,UIParent);b:SetScript('OnClick',function()nativeClicks=nativeClicks+1;ToggleBackpack()end)
end
fire('ADDON_LOADED','Blizzard_BagsBar');assert(hookCount==12)
function mouseClick(b,mouse)
 mouse=mouse or 'LeftButton'
 b.scripts.OnMouseDown(b,mouse)
 b.scripts.OnClick(b,mouse,false)
end
for _,b in ipairs({MainMenuBarBackpackButton,CharacterBag0Slot,CharacterReagentBag0Slot})do
 mouseClick(b);assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen)
 flush();assert(DeliriumBankAPI.IsBagWindowShown())
 mouseClick(b);assert(not DeliriumBankAPI.WindowShown() and not nativeOpen)
 flush();assert(not DeliriumBankAPI.WindowShown())
end
assert(nativeClicks==6,'scripts natifs conservés, résultat final exclusif')
mouseClick(MainMenuBarBackpackButton,'RightButton');assert(nativeClicks==7,'options natives au clic droit');flush()
cursorItem=true;fire('CURSOR_CHANGED');mouseClick(CharacterBag0Slot);assert(nativeClicks==8,'dépôt natif conservé');flush()
cursorItem=false;fire('CURSOR_CHANGED');shiftDown=true;mouseClick(CharacterBag0Slot);assert(nativeClicks==9,'clic modifié conservé');flush();shiftDown=false
mockCombat=true;mouseClick(MainMenuBarBackpackButton);assert(nativeClicks==10,'script natif en combat');flush()
mockCombat=false;fire('PLAYER_REGEN_ENABLED')
DeliriumBankAPI.SetBagReplacement(false)
mouseClick(CharacterBag0Slot);assert(nativeClicks==11,'désactivation rend le clic original');flush()
fire('UPDATE_BINDINGS');assert(hookCount==12,'pas de hooks empilés')
`);
console.log('Icônes de sacs : vrais événements souris, exclusivité finale, combat, dépôt et clics modifiés.');
const organized=client('Organisation des sacs');
organized.run(`
local function entry(bag,slot,id,quality)return{bag=bag,slot=slot,info=id and{itemID=id,quality=quality,hyperlink='Objet '..id}or nil}end
local snap={bags={{bag=0,name='Sac',capacity=6,free=2,slots={entry(0,1,1,1),entry(0,2,2,0),entry(0,3,3,0),entry(0,4,4,2),entry(0,5),entry(0,6)}},{bag=5,name='Réactifs',capacity=1,free=0,reagent=true,slots={entry(5,1,5,1)}}}}
C_Container.GetContainerItemQuestInfo=function(bag,slot)return bag==0 and slot==3 and{isQuestItem=true}or nil end
C_Item.GetItemInfo=function(id)return ({[1]='Potion',[2]='Déchet',[3]='Quête',[4]='Butin'})[id]end
DeliriumBankAPI.ToggleBagPin(0,1);DeliriumBankAPI.ToggleBagPin(0,5)
DeliriumBankAPI.SetBagCategories(true)
local layout=DeliriumBankAPI.BagLayout(snap,'separate')
assert(layout.sections[1].name:find('Épinglés') and layout.sections[1].capacity==2 and layout.sections[1].free==1,'cases épinglées conservées même vides')
assert(layout.sections[2].name=='Quêtes' and layout.cells[3].slot.info.itemID==3,'objet de quête gris classé en quête')
assert(layout.sections[3].name=='Butin' and layout.sections[4].name=='Mauvaise qualité' and layout.sections[5].name=='Places libres')
assert(layout.cells[1].slot.bag==0 and layout.cells[1].slot.slot==1 and layout.cells[2].slot.slot==5,'identités et ordre des emplacements réservés')
assert(layout.sections[6].reagent and layout.cells[7].x==424,'composants toujours à droite')
snap.bags[1].slots[1].info.isBound=true;snap.bags[1].slots[3].info.isBound=true;snap.bags[1].slots[4].info.isBound=true
local linked=DeliriumBankAPI.BagLayout(snap,'separate');local categories={};local seen={}
for _,section in ipairs(linked.sections)do categories[section.name]=section end
assert(categories['Objets liés'].capacity==1 and categories['Quêtes'].capacity==1 and categories['Épinglés · emplacements réservés'].capacity==2,'lié après réservation et quête')
for _,cell in ipairs(linked.cells)do local key=cell.slot.bag..':'..cell.slot.slot;assert(not seen[key],'aucune case dupliquée');seen[key]=true end
assert(linked.cells[1].y==26 and linked.sections[1].category,'en-tête catégorie compact')
snap.bags[1].slots[4].info.isBound=nil;assert(not(function()for _,s in ipairs(DeliriumBankAPI.BagLayout(snap,'separate').sections)do if s.name=='Objets liés'then return true end end end)(),'liaison inconnue laissée dans le butin')
DeliriumBankAPI.OpenBagWindow();local nativeSorts=sortCalls or 0
assert(DeliriumBankPinSlots:GetWidth()==44 and DeliriumBankPinSlots:GetHeight()==38,'cadenas agrandi')
for _,header in ipairs(DeliriumBankWindow.bags.headers)do if header.shown then assert(not header:GetText():find('\\n',1,true),'compteur catégorie sur la même ligne')end end
DeliriumBankSortBags.scripts.OnClick();assert((sortCalls or 0)==nativeSorts,'aucun rangement physique avec des emplacements épinglés')
DeliriumBankPinSlots.scripts.OnClick();assert(DeliriumLiveBag0Slot1.pinAction:IsShown())
DeliriumLiveBag0Slot1.pinAction.scripts.OnClick();assert(not DeliriumBankAPI.BagPins()['0:1'],'mode épinglage retire une réservation')
DeliriumBankPinSlots.scripts.OnClick();assert(not DeliriumLiveBag0Slot1.pinAction:IsShown() and DeliriumLiveBag0Slot1.scripts.OnClick,'usage normal rétabli')
local pins=DeliriumBankAPI.BagPins();local key=DeliriumBankAPI.PlayerKey
DeliriumBankAPI.PlayerKey='Autre personnage';assert(not DeliriumBankAPI.HasBagPins(),'réservations privées par personnage');DeliriumBankAPI.PlayerKey=key;assert(DeliriumBankAPI.BagPins()==pins)
mockCombat=true;DeliriumBankAPI.ToggleBagPin(0,6);assert(not pins['0:6']);mockCombat=false
DeliriumBankAPI.CycleBagLootOrder();assert(DeliriumBankAPI.Preferences().bagLootOrder=='quality')
fire('PLAYER_LOGOUT');assert(DeliriumBankPrivate.bagDebug.version=='2.1.6','diagnostic enregistré au reload')
fire('ADDON_ACTION_BLOCKED','DeliriumBank','UseContainerItem');assert(DeliriumBankPrivate.bagSecurityError.action=='UseContainerItem')
local firstError=DeliriumBankPrivate.bagSecurityError
assert(firstError.version==DeliriumBankAPI.Version and firstError.combat==false,'version et combat enregistrés au moment du blocage')
assert(type(firstError.panels)=='table' and type(firstError.nativeRequests)=='table','contexte natif conservé')
fire('ADDON_ACTION_FORBIDDEN','AutreAddon','ShowUIPanel');assert(DeliriumBankPrivate.bagSecurityError==firstError,'les erreurs d’un autre addon ne remplacent pas le diagnostic')
mockCombat=true;fire('ADDON_ACTION_FORBIDDEN','DeliriumBank','ShowUIPanel');mockCombat=false
assert(DeliriumBankPrivate.bagSecurityError.combat and firstError.combat==false,'chaque événement conserve son état propre')
for i=1,12 do fire('ADDON_ACTION_BLOCKED','DeliriumBank','Test'..i)end
assert(#DeliriumBankPrivate.bagSecurityHistory==10 and DeliriumBankPrivate.bagSecurityHistory[10].action=='Test12','historique borné aux dix derniers blocages')
SlashCmdList.DELIRIUMBAGDEBUG()
`);
console.log('Organisation : réservations par personnage, catégories, quête prioritaire, protection du tri et diagnostic local.');
const bugReports=client('Personnage Secret');
bugReports.run(`
local p=DeliriumBankPrivate
p.characters['alt']={name='Autre Secret',bags={items={{name='Inventaire Secret',count=500}}}}
mockCombat=true
BankFrame=CreateFrame('Frame',nil,UIParent)
fire('ADDON_ACTION_BLOCKED','DeliriumBank','ShowUIPanel');flush()
assert(not DeliriumBankBugReport,'aucune fenêtre créée en combat')
assert(p.lastBugReport.combat and p.bugReportPending,'rapport conservé en attendant la fin du combat')
mockCombat=false;fire('PLAYER_REGEN_ENABLED');flush()
assert(DeliriumBankBugReport:IsShown() and not DeliriumBankBugURL:IsShown(),'proposition sans envoi et avant préparation')
assert(#outbox==0,'aucune transmission de diagnostic par le canal guilde')
DeliriumBankBugPrepare.scripts.OnClick()
assert(DeliriumBankBugURL:IsShown() and DeliriumBankBugURL:HasFocus() and DeliriumBankBugURL.selected,'lien prérempli sélectionné pour copie manuelle')
assert(DeliriumBankBugURL:GetText():find('https://github.com/IronmanLM/DeliriumBank/issues/new?',1,true)==1,'destination fixe du rapport')
assert(DeliriumBankBugText:GetText():find('ShowUIPanel',1,true) and DeliriumBankBugText:GetText():find('BankFrame',1,true),'action et panneau présents dans le rapport')
DeliriumBankBugCopy.scripts.OnClick();assert(DeliriumBankBugText.selected and DeliriumBankBugText:HasFocus(),'rapport complet sélectionnable')
DeliriumBankBugLater.scripts.OnClick();assert(not DeliriumBankBugReport:IsShown(),'reporter la publication ferme seulement la proposition')
fire('ADDON_ACTION_BLOCKED','DeliriumBank','ShowUIPanel');flush()
assert(not DeliriumBankBugReport:IsShown(),'pas de nouvelle proposition pour le même blocage')
assert(geterrorhandler()('Interface/AddOns/UnAutreAddon/Test.lua: erreur')=='native' and #nativeErrorCalls==1,'gestionnaire d’erreur précédent conservé')
flush();assert(not DeliriumBankBugReport:IsShown(),'erreur d’un autre addon ignorée')
geterrorhandler()('Interface/AddOns/DeliriumBank/Bags.lua: Personnage Secret Autre Secret Délirium Player-123-ABC')
flush();assert(DeliriumBankBugReport:IsShown() and #nativeErrorCalls==2,'erreur Lua propre à l’addon proposée sans supprimer la sortie native')
local report=DeliriumBankAPI.BugReportText(p.lastBugReport)
assert(not p.lastBugReport.message:find('Délirium',1,true),'nom de guilde masqué dans le message')
for _,secret in ipairs({'Personnage Secret','Autre Secret','Player-123-ABC','Inventaire Secret'})do
 assert(not report:find(secret,1,true),'information privée absente : '..secret)
end
DeliriumBankBugLater.scripts.OnClick()
SlashCmdList.DELIRIUMBUG();assert(DeliriumBankBugReport:IsShown(),'dernier rapport récupérable par commande')
local panels={};for i=1,12 do panels[i]=string.rep('é',40)end
DeliriumBankAPI.RecordBug({event='Test UTF8',action=string.rep('é',80),message=string.rep('é',2000),stack=string.rep('é',2000),panels=panels})
`);
const reportUrl=new URL(bugReports.result('DeliriumBankAPI.BugReportURL(DeliriumBankPrivate.lastBugReport)'));
assert.ok(reportUrl.href.length<=6000,'URL bornée pour un rapport long');
assert.equal(reportUrl.origin,'https://github.com');
assert.ok(reportUrl.searchParams.get('body').includes('Diagnostic Délirium Bank'));
assert.ok(!reportUrl.searchParams.get('body').includes('\uFFFD'),'aucun caractère UTF8 coupé');
console.log('Rapports de bug : détection ciblée, sortie Lua native, report après combat, déduplication, copie GitHub, confidentialité et taille URL vérifiés.');
const unknownCraftEvent=client('Client sans CRAFT_SHOW',true);
unknownCraftEvent.run(`
local lateContext=false
for _,frame in ipairs(frames)do
 if frame.events.PLAYER_INTERACTION_MANAGER_FRAME_HIDE and frame.events.MAIL_SHOW then lateContext=true end
end
assert(lateContext,'les événements de transfert après CRAFT_SHOW sont encore installés')
fire('ADDON_ACTION_BLOCKED','DeliriumBank','UseContainerItem')
assert(DeliriumBankPrivate.bagSecurityError and DeliriumBankPrivate.bagSecurityError.action=='UseContainerItem','le diagnostic des actions protégées reste installé sans CRAFT_SHOW')
`);
console.log('Compatibilité événements : absence de CRAFT_SHOW tolérée, transferts et diagnostic des blocages encore actifs.');
const specializedBags=client('Sacs spécialisés');
specializedBags.run(`
local ns=DeliriumBankAPI
local families={[0]=4,[1]=4,[2]=1,[3]=2,[4]=32,[5]=4}
local capacities={[0]=1,[1]=5,[2]=3,[3]=6,[4]=4,[5]=8,[-1]=32}
C_Container.GetContainerNumSlots=function(bag)return capacities[bag]or 0 end
C_Container.GetContainerNumFreeSlots=function(bag)return 0,families[bag]end
C_Container.GetContainerItemInfo=function(bag,slot)
 if (bag==-1 and slot==17)or(bag~=-1 and slot==1)then return{itemID=9000+bag,stackCount=1,hyperlink='Objet'}end
end
local snapshot=ns.BagSnapshot()
assert(snapshot.capacity==27 and snapshot.free==21,'capacités spécialisées comptées une seule fois ; clés exclues')
assert(not snapshot.bags[1].specialty and snapshot.bags[2].specialty=='soul' and snapshot.bags[3].specialty=='quiver' and snapshot.bags[4].specialty=='ammo','familles du sac équipé, sans classifier le sac à dos')
assert(not snapshot.bags[5].specialty and snapshot.bags[6].reagent and not snapshot.bags[6].specialty,'sac de métier inchangé et emplacement composants prioritaire')
for _,mode in ipairs({'combined','separate'})do
 for _,categories in ipairs({false,true})do
  ns.Preferences().bagCategories=categories
  local layout=ns.BagLayout(snapshot,mode);local rightY=0;local seen={};local names={}
  for _,section in ipairs(layout.sections)do
   if section.reagent or section.specialty or section.keyring then
    assert(section.x==424 and section.width==156 and section.y==rightY,'colonne de droite à quatre cases, sans chevauchement')
    rightY=section.y+42+math.ceil(section.capacity/4)*40+12
    names[#names+1]=section.name
   end
  end
  assert(names[1]:find('Composants',1,true)and names[2]=='Sac d’âmes'and names[3]=='Carquois'and names[4]=='Giberne'and names[5]=='Trousseau','ordre composants, sacs spécialisés puis trousseau')
  assert(layout.moneyY>rightY and layout.height>=layout.moneyY+26,'monnaie sous toute la colonne')
  for _,cell in ipairs(layout.cells)do
   local key=cell.slot.bag..':'..cell.slot.slot;assert(not seen[key],'aucune case dupliquée');seen[key]=true
   if cell.slot.bag>=1 and cell.slot.bag<=3 then assert(cell.x>=424 and cell.x<=544,'spécialisés exclus du regroupement et des catégories')end
  end
  local count=0;for _ in pairs(seen)do count=count+1 end;assert(count==28,'toutes les cases, même vides, et la clé sont conservées')
 end
end
ns.Preferences().bagCategories=false;ns.OpenBagWindow()
local soul=DeliriumLiveBag1Slot1
assert(soul:GetBagID()==1 and soul:GetID()==1 and soul.scripts.OnClick and soul.scripts.OnDragStart,'adresses et gestionnaires natifs conservés')
assert(soul.point[2]==424 and DeliriumLiveBag1Slot5.point[2]==424 and DeliriumLiveBag1Slot5.point[3]==soul.point[3]-40,'cinquième case du sac d’âmes sur la deuxième ligne')
families[1]=0;fire('BAG_UPDATE_DELAYED');flush()
assert(DeliriumLiveBag1Slot1==soul and soul.point[2]<424,'remplacement par un sac ordinaire sans recréer les boutons')
families[1]=4;capacities[5]=0;fire('BAG_UPDATE_DELAYED');flush()
assert(soul.point[2]==424 and soul.point[3]==-42,'sans sac de composants, premier spécialisé en haut à droite')
C_Container.GetContainerItemInfo=function()return nil end
assert(ns.BagSnapshot().bags[2].specialty=='soul','sac spécialisé reconnu même entièrement vide')
C_Container.GetContainerNumFreeSlots=function()error('API momentanément indisponible')end
assert(not ns.BagSnapshot().bags[2].specialty,'absence de classification tolérée sans bloquer les sacs')
C_Container.GetContainerNumFreeSlots=nil
assert(not ns.BagSnapshot().bags[2].specialty,'API absente tolérée')
`);
console.log('Sacs spécialisés : âmes, carquois, gibernes à droite en quatre colonnes, catégories, cases vides, remplacement et adresses natifs vérifiés.');
const protectedUse=client('Commissions et caisses');
protectedUse.run(`
local originals={}
C_Container.GetContainerItemInfo=function(bag,slot)
 if bag~=0 or slot>7 then return end
 return{itemID=9000+slot,quality=1,stackCount=1,hasLoot=slot==3,hyperlink='Objet '..slot}
end
C_Item.GetItemInfoInstant=function(id)
 local class=({12,15,7,0,9,4,7})[id-9000]
 return id,nil,nil,nil,nil,class
end
C_Container.UseContainerItem=function()error('Utilisation Lua interdite')end
DeliriumBankAPI.OpenBagWindow()
for slot=1,5 do
 local button=_G['DeliriumLiveBag0Slot'..slot];local action=button.useAction
 assert(action and action:IsShown() and action.attributes.type2=='item' and action.attributes.item2=='0 '..slot,'quête, caisse, conteneur, consommable et recette utilisent une action sécurisée ciblée')
 assert(not action.scripts.OnClick and button.scripts.OnClick and button.scripts.OnDragStart,'action sécurisée séparée du clic et déplacement natifs')
end
assert(not DeliriumLiveBag0Slot6.useAction and not DeliriumLiveBag0Slot7.useAction,'équipement et composant ordinaires conservent leurs clics')
for _,context in ipairs({{'MerchantFrame','MERCHANT_SHOW','MERCHANT_CLOSED'},{'BankFrame','BANKFRAME_OPENED','BANKFRAME_CLOSED'},{'GuildBankFrame','GUILDBANKFRAME_OPENED','GUILDBANKFRAME_CLOSED'},{'MailFrame','MAIL_SHOW','MAIL_CLOSED'},{'TradeFrame','TRADE_SHOW','TRADE_CLOSED'},{'AuctionHouseFrame','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED'}})do
 local panel=CreateFrame('Frame',context[1],UIParent);fire(context[2]);flush()
 assert(not DeliriumLiveBag0Slot1.useAction:IsShown(),'transfert natif conservé : '..context[1])
 panel:Hide();fire(context[3]);flush();DeliriumBankAPI.OpenBagWindow()
 assert(DeliriumLiveBag0Slot1.useAction:IsShown(),'usage sécurisé rétabli après fermeture du panneau')
end
local action=DeliriumLiveBag0Slot2.useAction
-- WoW IsShown is not recursive: an open child inside a hidden mail frame
-- must not leave the secure item action disabled after leaving the mailbox.
local hiddenMail=CreateFrame('Frame',nil,UIParent);hiddenMail:Hide()
SendMailFrame=CreateFrame('Frame',nil,hiddenMail)
SendMailFrame.IsShown=function()return true end
SendMailFrame.GetParent=function()return hiddenMail end
DeliriumBankAPI.RenderBags()
assert(action:IsShown(),'un sous-panneau courrier dans un parent fermé ne bloque pas l’utilisation')
hiddenMail:Show();DeliriumBankAPI.RenderBags()
assert(not action:IsShown(),'un sous-panneau réellement affiché conserve les transferts natifs')
hiddenMail:Hide();DeliriumBankAPI.RenderBags()
assert(action:IsShown(),'l’utilisation revient après fermeture du parent')
SendMailFrame=nil
local splitButton=DeliriumLiveBag0Slot2;local splitCalls=0;local splitOpen=0
local splitInfo={itemID=9002,stackCount=20}
C_Container.GetContainerItemInfo=function()return splitInfo end
IsModifiedClick=function(kind)return kind=='SPLITSTACK'end
CursorHasItem=function()return false end
StackSplitFrame=CreateFrame('Frame');StackSplitFrame:Hide()
function StackSplitFrame:OpenStackSplitFrame(count,owner)assert(count==20);self.owner=owner;self:Show();splitOpen=splitOpen+1 end
C_Container.SplitContainerItem=function(bag,slot,count)assert(bag==0 and slot==2 and count==7);splitCalls=splitCalls+1 end
splitButton.scripts.OnClick(splitButton,'LeftButton')
assert(splitOpen==1,'Maj clic ouvre la division native')
assert(DeliriumBankAPI.CaptureBagDebug().split.result=='ouverture demandée','diagnostic local de la demande d’ouverture')
ChatEdit_GetActiveWindow=function()return {HasFocus=function()return false end}end
StackSplitFrame:Hide();splitButton:OnModifiedClick('LeftButton');assert(splitOpen==2,'Maj-clic traité avant le clic natif même avec ancien chat sans focus')
ChatEdit_GetActiveWindow=function()return {HasFocus=function()return true end}end
StackSplitFrame:Hide();splitButton:OnModifiedClick('LeftButton');assert(splitOpen==2,'saisie du chat conserve le clic lien')
ChatEdit_GetActiveWindow=nil;StackSplitFrame:Show();splitOpen=1
action.scripts.OnMouseUp(action,'LeftButton');assert(splitOpen==1,'pas de double ouverture avec le calque sécurisé')
splitButton:SplitStack(7);assert(splitCalls==1,'division du bon emplacement et de la quantité choisie')
C_Container.SplitContainerItem=function(bag,slot,count)assert(bag==0 and slot==2 and count==20);splitCalls=splitCalls+1 end
-- The native OK button hides the popup, then invokes owner:SplitStack(split).
StackSplitFrame:Hide();StackSplitFrame.owner:SplitStack(20)
assert(splitCalls==2,'validation de la quantité maximale : pile entière placée au curseur')
splitButton:SplitStack(21);splitButton:SplitStack(0);splitButton:SplitStack(1.5)
assert(splitCalls==2,'quantités hors limites ou fractionnaires ignorées')
splitInfo.itemID=9010;splitButton:SplitStack(20)
assert(splitCalls==2,'un objet remplacé dans la case ne doit pas être scindé')
splitInfo.itemID=9002;splitInfo.stackCount=5;splitButton:SplitStack(20)
assert(splitCalls==2,'une pile réduite pendant la saisie ne doit pas être divisée au-delà de son stock')
splitInfo.stackCount=20
CursorHasItem=function()return true end;splitButton:SplitStack(20)
assert(splitCalls==2,'un curseur déjà occupé conserve son objet')
CursorHasItem=function()return false end
C_Container.SplitContainerItem=function(bag,slot,count)assert(bag==0 and slot==2 and count==7);splitCalls=splitCalls+1 end
splitCalls=1
splitInfo.isLocked=true;splitButton:SplitStack(7);assert(splitCalls==1,'pile verrouillée protégée')
StackSplitFrame:Hide();splitButton.scripts.OnClick(splitButton,'LeftButton');assert(splitOpen==1,'pile verrouillée sans dialogue')
assert(DeliriumBankAPI.CaptureBagDebug().split.result=='pile verrouillée','diagnostic du refus avant ouverture')
splitInfo.isLocked=false;mockCombat=true;DeliriumBankAPI.TryBagSplit(splitButton,'LeftButton');assert(splitOpen==1,'pas de division ajoutée en combat');mockCombat=false
IsModifiedClick=function()return false end;DeliriumBankAPI.TryBagSplit(splitButton,'LeftButton');assert(splitOpen==1,'clic simple conservé')
mockCombat=true;C_Container.GetContainerItemInfo=function()return nil end;fire('BAG_UPDATE_DELAYED');flush()
assert(action.shown,'attributs et affichage sécurisés figés en combat')
mockCombat=false;fire('PLAYER_REGEN_ENABLED');assert(not action.shown,'case vidée désactivée après combat')
`);
console.log('Objets utilisables : commissions/caisses, conteneurs, consommables et recettes sécurisés ; transferts natifs conservés.');
const firestoneClient=client('Pierres de feu Forever');
firestoneClient.run(`
local stones={1254,13699,13700,13701}
C_Container.GetContainerItemInfo=function(bag,slot)
 if bag==0 and stones[slot]then return{itemID=stones[slot],quality=1,stackCount=1,hyperlink='Pierre de feu'}end
end
-- Exercise inherited armor/equipment data, even before spell data is cached.
C_Item.GetItemInfoInstant=function(id)return id,nil,nil,nil,nil,4 end
C_Item.IsEquippableItem=function()return true end
C_Item.GetItemSpell=function()return nil end
C_Container.UseContainerItem=function()error('Utilisation Lua interdite')end
DeliriumBankAPI.OpenBagWindow()
for slot=1,4 do
 local action=_G['DeliriumLiveBag0Slot'..slot].useAction
 assert(action and action:IsShown() and action.attributes.type2=='item' and action.attributes.item2=='0 '..slot,'chaque rang de pierre de feu passe par le bouton sécurisé malgré son classement armure')
 assert(not action.scripts.OnClick and not action.attributes['target-slot2'],'le moteur sécurisé utilise la pierre ; aucun ciblage forcé de l’arme')
end
local mail=CreateFrame('Frame','MailFrame',UIParent)
fire('MAIL_SHOW');flush()
assert(not DeliriumLiveBag0Slot1.useAction:IsShown(),'une pierre reste joignable au courrier par le chemin natif de transfert')
mail:Hide();fire('MAIL_CLOSED');flush();DeliriumBankAPI.OpenBagWindow()
assert(DeliriumLiveBag0Slot1.useAction:IsShown(),'retour de l’usage sécurisé après fermeture du courrier')
`);
console.log('Pierres de feu Forever : quatre rangs sécurisés malgré les données d’armure et un cache de sort absent ; transferts conservés. Application réelle sur une arme restant à valider en jeu.');
const essenceClient=client('Conversion des essences');
essenceClient.run(`
local essences={10938,10939,10998,11082,11134,11135,11174,11175,16202,16203}
C_Container.GetContainerNumSlots=function(bag)return bag==0 and 12 or 0 end
C_Container.GetContainerItemInfo=function(bag,slot)
 if bag==0 and slot<=11 then return{itemID=essences[slot]or 10940,quality=2,stackCount=3,hyperlink='Composant'}end
end
C_Item.GetItemInfoInstant=function(id)return id,nil,nil,nil,nil,7 end
C_Item.IsEquippableItem=function()return false end
C_Item.GetItemSpell=function()return nil end
C_Container.UseContainerItem=function()error('Utilisation Lua interdite')end
DeliriumBankAPI.OpenBagWindow()
for slot=1,10 do
 local action=_G['DeliriumLiveBag0Slot'..slot].useAction
 assert(action and action:IsShown() and action.attributes.type2=='item' and action.attributes.item2=='0 '..slot,'essence convertible sécurisée sans cache de sort : '..essences[slot])
 assert(not action.scripts.OnClick and action.attributes['shift-type2']=='','pas d’utilisation Lua ajoutée ni de détournement du clic modifié')
end
assert(not DeliriumLiveBag0Slot11.useAction,'la poussière non convertible conserve le gestionnaire natif')
local bank=CreateFrame('Frame','BankFrame',UIParent)
fire('BANKFRAME_OPENED');flush()
assert(not DeliriumLiveBag0Slot2.useAction:IsShown(),'dépôt de l’essence en banque conservé')
bank:Hide();fire('BANKFRAME_CLOSED');flush();DeliriumBankAPI.OpenBagWindow()
assert(DeliriumLiveBag0Slot2.useAction:IsShown(),'conversion sécurisée rétablie après fermeture de la banque')
C_Item.GetItemInfoInstant=nil;C_Item.IsEquippableItem=nil;C_Item.GetItemSpell=nil
DeliriumBankAPI.OpenBagWindow()
assert(DeliriumLiveBag0Slot2.useAction:IsShown(),'conversion indépendante des API de classification et de sort manquantes')
`);
console.log('Essences : dix conversions sécurisées sans cache de sort, poussière ordinaire et transfert bancaire conservés.');
const offhandClient=client('Compatibilité Offhand');
offhandClient.run(`
local nativeRestores=0;local otherAddon=false
local original=function()return otherAddon end
Offhand={HasCustomBagAddon=original,HUDCompatibility={HasCustomBagAddon=original}}
local saved={x=120,y=340};Offhand.db={savedWorkspacePositions={ContainerFrameCombinedBags=saved},nativeBackpackWorkspaceOpen=true}
fire('ADDON_LOADED','Offhand')
assert(Offhand.HasCustomBagAddon() and Offhand.HUDCompatibility.HasCustomBagAddon(),'Offhand reconnaît Délirium comme gestionnaire actif')
local installed=Offhand.HasCustomBagAddon;fire('UPDATE_BINDINGS');assert(Offhand.HasCustomBagAddon==installed,'pas de wrappers empilés')
local function restoreNative()
 if not Offhand.HasCustomBagAddon()then nativeRestores=nativeRestores+1;OpenAllBags()end
end
press('B');flush();OpenAllBags();flush()
for i=1,20 do restoreNative();flush()end
assert(nativeRestores==0 and DeliriumBankAPI.IsBagWindowShown() and not nativeOpen,'aucune boucle de restauration native pendant Délirium')
assert(Offhand.db.savedWorkspacePositions.ContainerFrameCombinedBags==saved and saved.x==120 and Offhand.db.nativeBackpackWorkspaceOpen,'positions et préférences Offhand inchangées')
DeliriumBankAPI.OpenNativeBags();flush();assert(not Offhand.HasCustomBagAddon(),'accès Blizzard explicite rend la main à Offhand')
press('B');flush();assert(Offhand.HasCustomBagAddon(),'B reprend la propriété Délirium')
mockCombat=true;assert(not Offhand.HasCustomBagAddon(),'gestion native en combat');mockCombat=false
DeliriumBankAPI.SetBagReplacement(false);assert(not Offhand.HasCustomBagAddon() and not Offhand.HUDCompatibility.HasCustomBagAddon(),'désactivation rend la détection initiale')
otherAddon=true;assert(Offhand.HasCustomBagAddon(),'les autres addons restent reconnus')
DeliriumBankAPI.SetBagReplacement(true);DeliriumBankAPI.BagRenderError='indisponible';otherAddon=false
assert(not Offhand.HasCustomBagAddon(),'repli natif en cas d’erreur d’affichage')
DeliriumBankAPI.BagRenderError=nil
assert(DeliriumBankAPI.CaptureBagDebug().offhandCompatibility and DeliriumBankPrivate.bagDebug.offhandCustomBags,'compatibilité visible dans le diagnostic')
`);
console.log('Offhand : propriété Délirium reconnue, vingt restaurations empêchées, repli natif et positions conservés.');
bagIcons.run(`
DeliriumBankAPI.SetBagReplacement(true)
local button=MainMenuBarBackpackButton
local function icon()mouseClick(button)end
if DeliriumBankAPI.WindowShown()then DeliriumBankAPI.CloseUI()end
for _,delay in ipairs({0.01,2,10})do
 icon();assert(DeliriumBankAPI.IsBagWindowShown(),'clic ouvre sans délai')
 -- Une ancienne demande existe déjà lorsque le joueur décide de fermer.
 OpenAllBags()
 icon();assert(not DeliriumBankAPI.WindowShown(),'le second clic ferme immédiatement')
 C_Timer.After(delay,function()OpenAllBags()end)
 flush();assert(not DeliriumBankAPI.WindowShown() and not nativeOpen,'une ouverture différée ne révoque pas la fermeture')
 icon();assert(DeliriumBankAPI.IsBagWindowShown(),'réouverture immédiate au prochain clic')
 clock=clock+delay;icon();assert(not DeliriumBankAPI.WindowShown(),'fermeture après plusieurs secondes')
end
-- Un ancien callback ne doit pas consommer une nouvelle demande valide.
icon();OpenAllBags();icon();icon();OpenAllBags();flush()
assert(DeliriumBankAPI.IsBagWindowShown() and not nativeOpen)
DeliriumBankAPI.CloseUI();fire('MERCHANT_SHOW');OpenAllBags();flush()
assert(DeliriumBankAPI.IsBagWindowShown(),'une nouvelle interaction permet l’ouverture automatique normale')
`);
console.log('Priorité utilisateur sans Offhand : clics rapides ou espacés, annulation des réouvertures tardives et nouvelle interaction.');
const crafting=client('Mitsuki Ishibani');
crafting.run(`
mockSecureTemplate=true
local ns=DeliriumBankAPI
local function recipe(key,id,name,mats,yield)
 return{key=key,spellID=tonumber(key:match('%d+')),mode='modern',itemID=id,name=name,profession='Ingénierie',reagents=mats,outputMin=yield or 1,outputMax=yield or 1,observedAt=clock}
end
local bar=recipe('modern:1',10,'Barre',{{id=1,count=2,name='Minerai'}},1)
local powder=recipe('modern:2',20,'Poudre',{{id=2,count=1,name='Pierre'}},2)
local ammo=recipe('modern:3',30,'Balles en mithril',{{id=10,count=1},{id=20,count=1}},200)
local book={[bar.key]=bar,[powder.key]=powder,[ammo.key]=ammo}
local source={{label='Sacs',kind='bags',items={[1]=24,[2]=6}}}
assert(ns.CraftCapacity(ammo,book,source,true)==12,'12 lots, pas 2400 exécutions')
assert(ns.CraftCapacity(ammo,book,source,false)==0,'sans intermédiaires : aucune barre en sac')
local p=assert(ns.PlanCraft(ammo,5,book,source,true))
assert(p.feasible and p.output==1000 and #p.steps==3,'5 lots produisent 1000 balles')
assert(p.steps[1].recipe.key==bar.key and p.steps[1].batches==5 and p.steps[2].batches==3 and p.steps[3].root,'ordre et arrondi des lots')
assert(p.surplus[20]==1 and source[1].items[1]==24,'surplus réutilisable et stock source non muté')
local sharedRaw=recipe('modern:4',40,'Composé',{{id=1,count=3}},1)
book[sharedRaw.key]=sharedRaw
local common=recipe('modern:5',50,'Commun',{{id=10,count=1},{id=40,count=1}},1)
assert(ns.CraftCapacity(common,book,{{kind='bags',items={[1]=24}}},true)==4,'un même minerai ne peut financer deux branches')
local existing=assert(ns.PlanCraft(ammo,5,book,{{kind='bags',items={[10]=2,[1]=6,[2]=3,[20]=1}}},true))
assert(existing.feasible and existing.steps[1].batches==3 and existing.steps[2].batches==2,'intermédiaires existants consommés avant fabrication')
local cycleA=recipe('modern:6',60,'Cycle A',{{id=70,count=1}},1)
local cycleB=recipe('modern:7',70,'Cycle B',{{id=60,count=1}},1)
local cycleBook={[cycleA.key]=cycleA,[cycleB.key]=cycleB}
assert(not ns.PlanCraft(cycleA,1,cycleBook,{},true).feasible,'cycle sans ressources ne crée rien')
assert(ns.CraftCapacity(cycleA,cycleBook,{},true)==0)
assert(ns.PlanCraft(ammo,0,book,source,true)==nil and ns.PlanCraft(ammo,1.5,book,source,true)==nil)
-- Sacs actuels, banque privée, guilde unique, sacs des membres uniquement.
ns.BagSnapshot=function()return{bags={{slots={{info={itemID=1,stackCount=2,hyperlink='|Hitem:1|h[Minerai]|h'}}}}}}end
local own=ns.Private().characters[ns.PlayerKey];own.bank={observedAt=100,items={{id=1,count=3,name='Minerai'}}}
DeliriumBankDB.guild='Délirium';DeliriumBankDB.guildTabs={[1]={observedAt=90,name='Ressources',items={{id=1,count=4}}}}
ns.Private().guildShares={['Délirium']={
 me={actor='Mitsuki Ishibani',sections={[0]={items={{id=1,count=1000}}}}},
 friend={actor='Amie',sections={[0]={observedAt=80,items={{id=1,count=5}}},[6]={items={{id=1,count=2000}}}}}
}}
local function total(scope)local n=0;for _,s in ipairs(ns.CraftSources(scope))do n=n+(s.items[1]or 0)end;return n end
assert(total(1)==2 and total(2)==9 and total(3)==14,'colonnes cumulatives sans banque de membre ni propre partage doublé')
DeliriumBankDB.guild='Autre';assert(total(2)==5,'coffre d’une autre guilde exclu');DeliriumBankDB.guild='Délirium'
-- Adaptateur moderne Forever : uniquement recettes apprises et notre métier.
Enum.CraftingReagentType={Basic=0,Optional=1}
local nativeCalls=0;local linked=false;local learned=true
C_Item.GetItemNameByID=function(id)return 'Composant '..id end
C_TradeSkillUI={
 GetBaseProfessionInfo=function()return{professionName='Ingénierie'}end,
 GetAllRecipeIDs=function()return{101,102,103,104}end,
 GetRecipeInfo=function(id)return{name='Recette '..id,learned=id~=102 and learned,relativeDifficulty=(id-101)%4}end,
 GetRecipeItemLink=function(id)return '|Hitem:'..id..'|h[Produit]|h' end,
 GetRecipeSchematic=function(id)
  if id==103 then return{quantityMin=1,quantityMax=1,reagentSlotSchematics={{reagentType=0,quantityRequired=1,reagents={{itemID=1},{itemID=2}}}}}end
  return{quantityMin=200,quantityMax=200,reagentSlotSchematics={{reagentType=0,quantityRequired=1,reagents={{itemID=1}}},{reagentType=1,required=false,quantityRequired=1,reagents={{itemID=999}}}}}
 end,
 IsTradeSkillLinked=function()return linked end,
 GetRecipeRequirements=function()return{{name='Enclume',met=true}}end,
 CraftRecipe=function(id,quantity)assert(id==101 and quantity==1);nativeCalls=nativeCalls+1 end
}
fire('TRADE_SKILL_SHOW');flush()
assert(ns.CraftStore().recipes['modern:101'].outputMin==200)
assert(ns.CraftStore().recipes['modern:101'].tools[1]=='Enclume','matériel capturé avec la recette')
assert(ns.CraftStore().recipes['modern:101'].difficulty=='optimal' and ns.CraftStore().recipes['modern:104'].difficulty=='trivial','difficulté capturée depuis le métier')
assert(ns.CraftDifficultyText({difficulty='optimal'}):find('ffff8040',1,true) and ns.CraftDifficultyText({difficulty='trivial'}):find('909090',1,true),'marqueurs orange et gris')
local symbols={}
for _,kind in ipairs({'optimal','medium','easy','trivial'})do local s=ns.CraftDifficultyText({difficulty=kind}):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','');assert(not symbols[s],'symboles distincts sans dépendre de la couleur');symbols[s]=true end
local unknown,explanation=ns.CraftDifficultyText({});assert(unknown:find('?',1,true) and explanation:find('actualise',1,true),'difficulté inconnue sans gain inventé')
assert(not ns.CraftStore().recipes['modern:102'],'non appris exclu')
assert(ns.CraftStore().recipes['modern:103'].unsupported,'choix multiples signalés sans inventer une quantité')
assert(#ns.CraftStore().recipes['modern:101'].reagents==1,'optionnel exclu')
local oldIDs=C_TradeSkillUI.GetAllRecipeIDs
C_TradeSkillUI.GetAllRecipeIDs=function()return{101,102,103,104,105}end
fire('NEW_RECIPE_LEARNED',105);flush()
assert(ns.CraftStore().recipes['modern:105'],'apprentissage met à jour le métier ouvert sans fenêtre Blizzard')
fire('TRADE_SKILL_CLOSE');C_TradeSkillUI.GetAllRecipeIDs=oldIDs
ns.CraftStore().recipes['modern:105']=nil
fire('TRADE_SKILL_SHOW');flush()
local saved=ns.CraftStore().scans['Ingénierie'].observedAt
linked=true;clock=clock+1;assert(not ns.CaptureCrafts() and ns.CraftStore().scans['Ingénierie'].observedAt==saved,'métier lié ne remplace pas mes recettes');linked=false
assert(ns.NewCraftJob('modern:101',2,1,true))
local outgoing=#outbox
ns.OpenCraftWindow();flush();assert(DeliriumBankWindow.tab==6 and #outbox==outgoing,'consulter les crafts ne publie rien')
assert(ns.CraftNextBatch());assert(nativeCalls==1 and ns.CraftIsPending())
assert(not ns.CraftNextBatch(),'pas de double lancement pendant une fabrication')
fire('UNIT_SPELLCAST_SUCCEEDED','target','wrong',101);assert(ns.CraftStore().job.completed==0)
fire('UNIT_SPELLCAST_SUCCEEDED','player','one',101);assert(ns.CraftStore().job.completed==1)
fire('UNIT_SPELLCAST_SUCCEEDED','player','one',101);assert(ns.CraftStore().job.completed==1,'succès dupliqué non recompté');flush()
assert(ns.CraftNextBatch());fire('UNIT_SPELLCAST_FAILED','player','two',101);assert(ns.CraftStore().job.completed==1,'échec ne valide rien');flush()
mockCombat=true;assert(not ns.CraftNextBatch() and nativeCalls==2,'pas de lancement en combat');mockCombat=false
assert(ns.CraftNextBatch());fire('UNIT_SPELLCAST_SUCCEEDED','player','three',101);flush()
assert(ns.CurrentCraftPlan().done and nativeCalls==3,'objectif atteint après deux vrais succès')
-- Plusieurs lots : un clic natif, un succès par lot, doublons et arrêt partiel.
C_TradeSkillUI.CraftRecipe=function(id,quantity)assert(id==101 and quantity==2);nativeCalls=nativeCalls+1 end
assert(ns.NewCraftJob('modern:101',2,1,true))
assert(ns.CraftNextBatch(15) and ns.CraftIsPending(),'quantité plafonnée au besoin et au stock')
fire('UNIT_SPELLCAST_SUCCEEDED','player','batch1',101)
assert(ns.CraftIsPending() and ns.CraftStore().job.completed==1,'reste en cours après le premier lot')
fire('UNIT_SPELLCAST_SUCCEEDED','player','batch1',101)
assert(ns.CraftStore().job.completed==1,'doublon ignoré au milieu de la série')
fire('UNIT_SPELLCAST_SUCCEEDED','player','batch2',101);flush()
assert(not ns.CraftIsPending() and ns.CurrentCraftPlan().done,'série terminée seulement après deux succès')
-- Même suivi sur le nouveau plan multiple, avec interruption partielle.
ns.CraftStore().draft={['modern:101']=400}
assert(ns.NewCraftSelection(true));local eventJob=ns.CraftStore().job
assert(ns.CraftNextBatch(2))
fire('UNIT_SPELLCAST_SUCCEEDED','player','selection1',101)
fire('UNIT_SPELLCAST_SUCCEEDED','player','selection1',101)
assert(eventJob.steps[1].completed==1 and eventJob.completed==1,'un seul lot réel après doublon')
fire('UNIT_SPELLCAST_INTERRUPTED','player','selectionInterrupted',101);flush()
assert(eventJob.steps[1].completed==1 and not ns.CraftIsPending(),'interruption conserve le lot terminé')
C_TradeSkillUI.CraftRecipe=function(id,quantity)assert(id==101 and quantity==1);nativeCalls=nativeCalls+1 end
assert(ns.CraftNextBatch(2))
fire('UNIT_SPELLCAST_SUCCEEDED','player','selection2',101);flush()
assert(ns.CurrentCraftPlan().done and eventJob.steps[1].completed==2,'reprise limitée au lot restant')
-- Liste et plan, configuration toujours après Mes crafts.
local craftPanel=DeliriumBankWindow.crafts
local selections={{key=ammo.key,batches=5},{key=bar.key,batches=2}}
local joint=assert(ns.PlanCraftSelection(selections,book,source,true))
assert(joint.feasible and joint.used[1]==14 and joint.used[2]==3,'ressources partagées entre plusieurs sélections')
local remaining=ns.CraftUnreservedSources(selections,bar.key,book,source,true)
assert(ns.CraftCapacity(bar,book,remaining,true)==7,'maximum après réservation des autres produits')
ns.CraftStore().recipes=book;ns.CraftStore().draft={[ammo.key]=1000,[bar.key]=2}
local live={[1]=14,[2]=3}
ns.CraftSources=function(scope)return{{kind='bags',label='Mes sacs',items=live}},{} end
ns.RenderCrafts()
local ammoRow
for _,row in ipairs(craftPanel.list.rows)do if row.recipe and row.recipe.key==ammo.key then ammoRow=row end end
assert(ammoRow and ammoRow.quantity:GetText()=='5','1000 balles affichent cinq lots de 200')
ammoRow.quantity:SetText('2');ammoRow.quantity.scripts.OnEnterPressed(ammoRow.quantity)
assert(ns.CraftDraft()[ammo.key]==400 and ns.CraftSelections()[1].batches==2,'saisie de deux lots réserve 400 balles')
ammoRow.icon.hit.scripts.OnEnter(ammoRow.icon.hit)
assert(GameTooltip.shown and GameTooltip.link=='item:'..ammo.itemID,'miniature recette : infobulle du produit')
ammoRow.icon.hit.scripts.OnLeave();assert(not GameTooltip.shown,'infobulle masquée en quittant la miniature')
ammoRow.maximum.scripts.OnClick()
assert(ns.CraftDraft()[ammo.key]==1000 and ammoRow.quantity:GetText()=='5','maximum en lots après réservation commune')
assert(not craftPanel.quantity and not craftPanel.maximum,'aucun contrôle global Lots / Max')
GetProfessions=function()return 11,12,nil,14,15,16 end
GetProfessionInfo=function(index)local names={[11]='Travail du cuir',[12]='Dépeçage',[14]='Pêche',[15]='Cuisine',[16]='Secourisme'};return names[index],nil,index,75 end
ns.RenderCrafts()
assert(not craftPanel.count and craftPanel.professionLevels[1]:GetText()=='Travail du cuir (11/75)' and craftPanel.professionLevels[2]:GetText()=='Dépeçage (12/75)','deux métiers principaux dans la première colonne')
assert(craftPanel.professionLevels[3]:GetText()=='Cuisine (15/75)' and craftPanel.professionLevels[4]:GetText()=='Pêche (14/75)' and craftPanel.professionLevels[5]:GetText()=='Secourisme (16/75)','métiers secondaires malgré le trou archéologie')
GetProfessions=function()return 12,13 end
GetProfessionInfo=function(index)return index==12 and 'Dépeçage' or 'Minage',nil,40,75 end
ns.RenderCrafts();assert(craftPanel.professionLevels[2]:GetText()=='Minage (40/75)','deux récoltes acceptées')
GetProfessions=nil;GetProfessionInfo=nil
C_SkillInfo={GetSkillLineInfoByID=function(id)assert(id==129);return {rank=225,maxRank=300}end}
ns.RenderCrafts();assert(craftPanel.professionLevels[5]:GetText()=='Secourisme (225/300)','Secourisme Forever absent de GetProfessions')
C_SkillInfo.GetSkillLineInfoByID=function()return {rank=0,maxRank=0}end
ns.RenderCrafts();assert(craftPanel.professionLevels[5]:GetText()=='Secourisme : —','aucun niveau inventé pour un métier non appris')
C_SkillInfo=nil
assert(craftPanel.scan:GetText()=='Actualiser les recettes','libellé du bouton actualisé')
assert(not craftPanel.previous and not craftPanel.next,'aucune pagination de recettes')
local firstRecipe=craftPanel.list.rows[1].recipe.key
craftPanel.list:SetHeight(48);ns.RenderCrafts()
craftPanel.list.scripts.OnMouseWheel(craftPanel.list,-1)
assert(craftPanel.list:GetVerticalScroll()==48 and craftPanel.list.rows[1].recipe.key~=firstRecipe,'la molette affiche la recette suivante')
assert(ns.CraftDraft()[ammo.key]==1000 and ns.CraftDraft()[bar.key]==2,'le défilement conserve la sélection')
craftPanel.list.scripts.OnMouseWheel(craftPanel.list,-1000)
assert(craftPanel.list:GetVerticalScroll()==craftPanel.list.content:GetHeight()-48,'défilement borné à la fin')
craftPanel.list:SetVerticalScroll(0);craftPanel.list:SetHeight(210);ns.RenderCrafts()
craftPanel.profession.scripts.OnClick(craftPanel.profession)
assert(craftPanel.profession.menu:IsShown() and #craftPanel.profession.menu.rows>=2,'véritable choix déroulant de métier')
local professionChoice=craftPanel.profession.menu.rows[2]
professionChoice.scripts.PreClick(professionChoice)
assert(professionChoice.attributes.type=='spell' and professionChoice.attributes.spell==professionChoice.value,'choisir le métier initialise sa session sans désactiver le remplacement')
craftPanel.profession.menu:Hide()
craftPanel.scan.scripts.PreClick(craftPanel.scan)
assert(craftPanel.scan.attributes.type=='spell' and craftPanel.scan.attributes.spell=='Ingénierie','Actualiser initialise le métier courant')
local scansBefore=craftPanel.scan.secureClicks or 0
craftPanel.scan.scripts.OnClick(craftPanel.scan,'LeftButton',true)
assert(craftPanel.scan.secureClicks==scansBefore+1,'Actualiser conserve le gestionnaire sécurisé natif')
craftPanel.recursive.scripts.OnClick(craftPanel.recursive)
assert(craftPanel.recursive.menu:IsShown() and #craftPanel.recursive.menu.rows==2,'choix des composants déroulant')
craftPanel.recursive.menu:Hide()
assert(ns.NewCraftSelection(true));local batch=ns.CraftStore().job
assert(batch.scope==2 and #batch.selections==2 and #batch.steps==4,'plan multiple par défaut sans sacs des membres')
craftPanel.SetView('materials');assert(DeliriumBankCraftPlan:IsShown() and not DeliriumBankCraftRecipes:IsShown())
assert(not craftPanel.plan:IsShown() and craftPanel.stepsButton:IsShown() and craftPanel.stepsButton:GetText()=='Fabriquer','composants : seulement Fabriquer pour continuer')
craftPanel.detailScroll.rows[1].icon.hit.scripts.OnEnter(craftPanel.detailScroll.rows[1].icon.hit)
assert(GameTooltip.link=='item:'..craftPanel.detailScroll.rows[1].icon.hit.itemID,'infobulle produit dans le récapitulatif')
assert(ns.CurrentCraftPlan().ready and craftPanel.stepsButton.enabled,'toutes les matières réunies')
live[1]=13;ns.RenderCrafts();assert(not craftPanel.stepsButton.enabled,'une matière manquante bloque les étapes');live[1]=14
C_TradeSkillUI.GetRecipeRequirements=function()return{{name='Enclume',met=false}}end
assert(not ns.CraftStepReadiness(1),'enclume absente : grisé')
C_TradeSkillUI.GetRecipeRequirements=function()return{}end
assert(ns.CraftStepReadiness(1) and not ns.CraftStepReadiness(2),'ordre strict')
craftPanel.SetView('steps')
assert(not craftPanel.plan:IsShown() and not craftPanel.stepsButton:IsShown(),'fabrication : boutons de navigation avant masqués')
local action=craftPanel.detailScroll.rows[1].action
action.scripts.OnClick(action,'LeftButton',true)
assert(action.secureClicks==1,'le gestionnaire natif sécurisé reste intact avant le traitement Délirium')
local first=batch.steps[1]
for i=1,first.batches do ns.CraftRecordBatchSuccess(batch,1)end
local bp=ns.CurrentCraftPlan();assert(bp.completedSteps[1]==first and bp.steps[1].index==2,'étape terminée en fin de liste sans changer les numéros')
craftPanel.SetView('steps');assert(craftPanel.detailScroll.rows[1].stepIndex==2,'prochaine étape en tête')
ProfessionsFrame=CreateFrame('Frame');ProfessionsFrame.alpha=.8
function ProfessionsFrame:GetAlpha()return self.alpha end
function ProfessionsFrame:GetScale()return self.scale or 1 end
function ProfessionsFrame:SetScale(n)self.scale=n end
local nativeChild=CreateFrame('Button');nativeChild.mouse=true;ProfessionsFrame.mouse=true
function nativeChild:IsMouseEnabled()return self.mouse end
function nativeChild:EnableMouse(value)self.mouse=value end
function ProfessionsFrame:IsMouseEnabled()return self.mouse end
function ProfessionsFrame:EnableMouse(value)self.mouse=value end
function ProfessionsFrame:GetChildren()return nativeChild end
ProfessionsFrame:SetScale(.85)
ns.CraftConcealProfession(true);assert(ProfessionsFrame.alpha==0 and ProfessionsFrame.scale==.85 and ProfessionsFrame:IsShown() and not nativeChild.mouse and not ProfessionsFrame.mouse,'masquage sans changer l’échelle et sans clics invisibles')
ns.SetCraftReplacement(false);assert(ProfessionsFrame.alpha==.8 and ProfessionsFrame.scale==.85 and nativeChild.mouse and ProfessionsFrame.mouse,'restauration native avec échelle et souris conservées')
ns.SetCraftReplacement(true)
local window=DeliriumBankWindow;window:SetSize(720,540);window.applyLayout();flush()
assert(window.crafts.width==612 and DeliriumBankCraftPlan.width>0,'petite fenêtre ajustée')
assert(136+craftPanel.list:GetHeight()<=-craftPanel.plan.point[3],'la liste défilante réserve la place du bouton en bas')
assert(not window.crafts.withdraw.enabled,'retrait grisé hors banque')
window:SetSize(1100,700);window.applyLayout();flush()
assert(DeliriumBankCraftPlan:IsShown() and not DeliriumBankCraftRecipes:IsShown(),'pages distinctes en fenêtre large')
window:SetSize(720,540);window.applyLayout();flush()
assert(not DeliriumBankCraftRecipes:IsShown(),'retour petite fenêtre sans chevauchement')
local craftY,configY
for _,frame in ipairs(frames)do
 if frame.Select and frame.scripts.OnEnter then
  frame.scripts.OnEnter(frame)
  if GameTooltip.lines[1]=='Mes crafts' then craftY=frame.point[3]end
  if GameTooltip.lines[1]=='Configuration' then configY=frame.point[3]end
 end
end
assert(craftY and configY and configY<craftY,'configuration sous les crafts')
-- Navigation et remplacement explicite d’un plan inachevé.
assert(not craftPanel.prepare and craftPanel.plan:GetText()=='Liste des composants','une seule action pour calculer la liste')
craftPanel.SetView('recipes');craftPanel.plan.scripts.OnClick()
assert(ns.CraftStore().job==batch and not craftPanel.confirm:IsShown(),'même sélection : conserver la progression')
craftPanel.SetView('recipes');ns.CraftDraft()[ammo.key]=1200
craftPanel.plan.scripts.OnClick()
assert(craftPanel.confirm:IsShown() and ns.CraftStore().job==batch,'remplacement en attente de confirmation')
craftPanel.confirm.cancel.scripts.OnClick()
assert(ns.CraftStore().job==batch and batch.steps[1].completed==first.batches,'annulation sans perte du plan')
craftPanel.plan.scripts.OnClick();craftPanel.confirm.accept.scripts.OnClick()
local replacement=ns.CraftStore().job
assert(replacement~=batch and replacement.selections[3]==nil and replacement.steps[1].completed==0,'confirmation remplace les anciennes étapes')
assert(ns.CraftSelectionMatches(replacement,true),'nouvelle sélection et quantités reprises')
craftPanel.scripts.OnHide()
assert(ns.CraftStore().job==replacement and ns.CraftDraft()[ammo.key]==1200,'fermer un plan inachevé conserve les données')
craftPanel.scripts.OnShow()
craftPanel.reset.scripts.OnClick();assert(craftPanel.confirm:IsShown())
craftPanel.confirm.cancel.scripts.OnClick();assert(ns.CraftStore().job==replacement,'Reset annulé conserve le plan')
craftPanel.reset.scripts.OnClick();craftPanel.confirm.accept.scripts.OnClick()
assert(not ns.CraftStore().job and next(ns.CraftDraft())==nil,'Reset confirmé vide plan et sélection')
ns.CraftStore().draft={[bar.key]=1};assert(ns.NewCraftSelection(true))
local finished=ns.CraftStore().job;ns.CraftRecordBatchSuccess(finished,1)
assert(ns.CraftJobFinished(finished) and next(ns.CraftDraft())==nil,'la sélection terminée est décochée')
craftPanel.scripts.OnHide();assert(not ns.CraftStore().job,'fermer supprime le plan terminé')
craftPanel.scripts.OnShow();assert(not ns.CraftStore().job and next(ns.CraftDraft())==nil,'réouvrir reste vide')
ns.CraftStore().draft={[bar.key]=1};assert(ns.NewCraftSelection(true))
local changed=ns.CraftStore().job;ns.CraftStore().draft={[ammo.key]=200}
ns.CraftRecordBatchSuccess(changed,1);ns.CraftCleanupFinished()
assert(ns.CraftDraft()[ammo.key]==200,'terminer un ancien plan ne supprime pas une nouvelle sélection')
-- Préférence des métiers indépendante des sacs et des fenêtres natives.
local bagPreference=ns.Preferences().replaceBags
local oldOpen=ns.OpenCraftWindow;local openings=0;ns.OpenCraftWindow=function()openings=openings+1 end
ns.SetCraftReplacement(false);ns.CraftConcealProfession(true)
assert(ProfessionsFrame.alpha==.8 and not ns.CraftReplacementEnabled(),'mode natif ne masque pas Blizzard')
fire('TRADE_SKILL_SHOW');assert(openings==0,'mode natif ne redirige pas le métier')
ns.SetCraftReplacement(true);fire('TRADE_SKILL_SHOW')
assert(openings==1 and ProfessionsFrame.alpha==0,'remplacement activé ouvre Délirium et masque Blizzard')
craftPanel.scripts.OnHide();fire('BAG_UPDATE_DELAYED')
assert(ProfessionsFrame.alpha==0,'quitter Mes crafts ne fait pas réapparaître Blizzard')
ns.SetCraftReplacement(false);assert(ProfessionsFrame.alpha==.8,'désactiver restaure la fenêtre native même hors onglet craft')
ns.SetCraftReplacement(true);craftPanel.scripts.OnShow()
linked=true;fire('TRADE_SKILL_SHOW');linked=false;assert(openings==1,'métier lié ne redirige pas')
assert(ns.Preferences().replaceBags==bagPreference,'option des sacs conservée')
ns.OpenCraftWindow=oldOpen;ns.CraftConcealProfession(false)
window.selectTab(4);ns.RenderConfig()
local craftOption,bagOption
for i,row in pairs(window.config.fixedRows)do
 if row.label:GetText()=='Remplacer l’interface des métiers Blizzard'then craftOption=i end
 if row.label:GetText()=='Remplacer les sacs Blizzard'then bagOption=i end
end
assert(craftOption and bagOption and craftOption>bagOption,'réglage métier placé sous les options de sacs')
-- Cas signalé : un sac exige quatre rouleaux, dont deux acquis après préparation.
local roll=recipe('modern:9001',14048,'Rouleau runique',{{id=14047,count=5}},1)
local pouch=recipe('modern:9002',21341,'Sac runique',{{id=14048,count=4},{id=8170,count=2},{id=14341,count=1},{id=2605,count=1}},1)
ns.CraftStore().recipes={[roll.key]=roll,[pouch.key]=pouch}
ns.CraftStore().draft={[pouch.key]=1};ns.CraftStore().job=nil
local clothStock={[14341]=2}
ns.CraftSources=function()return {{kind='bags',items=clothStock}},{} end
ns.CraftIsPending=function()return false end;ns.CraftWithdrawalPending=function()return false end
assert(ns.NewCraftSelection(true));local clothJob=ns.CraftStore().job
assert(clothJob.raw[14047]==20,'avant acquisition : vingt étoffes')
clothStock[14048]=2
local clothPlan=ns.CurrentCraftPlan()
assert(clothJob.raw[14047]==10 and clothJob.raw[14048]==2 and clothJob.steps[1].batches==2,'deux rouleaux acquis réduisent le besoin à dix étoffes')
clothStock[14048]=4;ns.CurrentCraftPlan()
assert(not clothJob.raw[14047] and #clothJob.steps==1,'quatre rouleaux existants suppriment la sous-recette')
clothStock[14048]=2;ns.CurrentCraftPlan();ns.CraftRecordBatchSuccess(clothJob,1)
local firstStep=clothJob.steps[1];ns.CurrentCraftPlan()
assert(clothJob.steps[1]==firstStep and firstStep.completed==1,'la mise à jour conserve une fabrication commencée')
ns.CraftStore().job=nil
assert(ns.NewCraftSelection(true) and ns.CraftStore().job.raw[14047]==10,'deux rouleaux présents dès la sélection : dix étoffes seulement')
-- Mixed existing intermediates + newly crafted ones: execute the entire chain.
clothStock={[14048]=2,[14047]=10,[8170]=2,[14341]=1,[2605]=1}
ns.CraftStore().job=nil;assert(ns.NewCraftSelection(true))
local mixedJob=ns.CraftStore().job
assert(ns.CurrentCraftPlan().ready and mixedJob.steps[1].batches==2)
for i=1,2 do
 clothStock[14047]=clothStock[14047]-5;clothStock[14048]=clothStock[14048]+1
 ns.CraftRecordBatchSuccess(mixedJob,1)
 assert(ns.CurrentCraftPlan().ready,'les étoffes consommées ne bloquent pas le plan mixte')
end
local mixedPlan=ns.CurrentCraftPlan()
assert(mixedPlan.steps[1].recipe.key==pouch.key and #mixedPlan.completedSteps==1,'la recette finale suit les sous-recettes terminées')
assert(ns.CraftStepReadiness(mixedPlan.steps[1].index),'deux rouleaux existants et deux fabriqués autorisent le produit final')
clothStock[14048]=0;clothStock[8170]=0;clothStock[14341]=0;clothStock[2605]=0
ns.CraftRecordBatchSuccess(mixedJob,mixedPlan.steps[1].index)
assert(ns.CurrentCraftPlan().done and ns.CurrentCraftPlan().ready,'plus de ressources réclamées après consommation finale')
-- Reported leather conversion: 45 scraps, five final crafts, then manual
-- conversion during an already-started job must not leave the old scrap bill.
local leather=recipe('modern:2881',2318,'Cuir léger',{{id=2934,count=3}},1)
local patch=recipe('modern:2152',2304,'Renfort léger',{{id=2318,count=1}},1)
ns.CraftStore().recipes={[leather.key]=leather,[patch.key]=patch};ns.CraftStore().draft={[patch.key]=5};ns.CraftStore().job=nil
local leatherStock={[2934]=45}
ns.CraftSources=function()return {{kind='bags',items=leatherStock}},{} end
assert(ns.NewCraftSelection(true));local leatherJob=ns.CraftStore().job
assert(leatherJob.steps[1].batches==5 and leatherJob.raw[2934]==15,'45 lanières financent les cinq cuirs, sans cuir prêt exigé')
leatherStock[2934]=42;leatherStock[2318]=1;ns.CraftRecordBatchSuccess(leatherJob,1)
local firstLeatherStep=leatherJob.steps[1];assert(ns.CurrentCraftPlan().ready)
leatherStock[2934]=0;leatherStock[2318]=15 -- player converted the rest manually
local busy=true;ns.CraftIsPending=function()return busy end
ns.CurrentCraftPlan();assert(leatherJob.steps[1]==firstLeatherStep and firstLeatherStep.batches==5,'aucune réécriture durant une fabrication active')
busy=false;local leatherPlan=ns.CurrentCraftPlan()
assert(leatherPlan.ready and not leatherPlan.missing[2318]and not leatherJob.raw[2934],'cuirs fabriqués remplacent les lanières devenues inutiles sans relancer le plan')
assert(leatherPlan.steps[1].recipe.key==patch.key and leatherPlan.steps[1].batches==5,'accès immédiat aux cinq fabrications finales')
assert(firstLeatherStep.completed==1 and firstLeatherStep.batches==1 and #leatherPlan.completedSteps==1,'historique du cuir confirmé conservé sans inventer des succès manuels')
local finalIndex=leatherPlan.steps[1].index
for i=1,5 do
 leatherStock[2318]=leatherStock[2318]-1;ns.CraftRecordBatchSuccess(leatherJob,finalIndex)
 local live=ns.CurrentCraftPlan();assert(live.ready)
 if i<5 then assert(live.steps[1].batches==5-i,'seuls les lots finaux restants sont planifiés')end
end
assert(ns.CurrentCraftPlan().done and leatherJob.completed==5,'objectif final conservé après recalcul')
-- Fully automated conversion with the same initial stock.
leatherStock={[2934]=45};ns.CraftStore().job=nil;ns.CraftStore().draft={[patch.key]=5};assert(ns.NewCraftSelection(true));leatherJob=ns.CraftStore().job
for i=1,5 do
 local step=ns.CurrentCraftPlan().steps[1]
 leatherStock[2934]=leatherStock[2934]-3;leatherStock[2318]=(leatherStock[2318]or 0)+1
 ns.CraftRecordBatchSuccess(leatherJob,step.index)
end
leatherPlan=ns.CurrentCraftPlan();assert(leatherPlan.steps[1].recipe.key==patch.key and ns.CraftStepReadiness(leatherPlan.steps[1].index),'cinq cuirs automatiquement fabriqués utilisables par la recette finale')
-- Le filtre ne change ni les sélections ni les stocks réservés.
local copper=recipe('modern:2657',2840,'Fonte du cuivre',{{id=2770,count=1}},1)
local tin=recipe('modern:3304',3576,'Fonte de l’étain',{{id=2771,count=1}},1)
local bronze=recipe('modern:2659',2841,'Fonte du bronze',{{id=2840,count=1},{id=3576,count=1}},2)
local bronzeBook={[copper.key]=copper,[tin.key]=tin,[bronze.key]=bronze}
local bronzeStock={[2840]=3,[2770]=85,[2771]=15}
ns.CraftStore().recipes=bronzeBook;ns.CraftStore().draft={[bronze.key]=30};ns.CraftStore().job=nil
ns.CraftSources=function(scope)return scope==1 and {{kind='bags',items=bronzeStock}} or {{kind='bags',items=bronzeStock},{kind='bank',items={[2840]=100}}},{} end
assert(ns.NewCraftSelection(true));local bronzeJob=ns.CraftStore().job
local bronzePlan=ns.CurrentCraftPlan()
assert(bronzePlan.ready and bronzeJob.raw[2840]==3 and bronzeJob.raw[2770]==12 and bronzeJob.raw[2771]==15,'bronze : trois barres existantes et douze minerais préférés aux barres en banque')
assert(#bronzePlan.withdrawals==1 and bronzePlan.withdrawals[1].kind=='bags','aucun retrait inutile si les sacs suffisent')
local copperStep=bronzePlan.steps[1]
assert(copperStep.recipe.key==copper.key and copperStep.batches==12)
bronzeStock[2770]=84;bronzeStock[2840]=4;ns.CraftRecordBatchSuccess(bronzeJob,copperStep.index)
assert(ns.CurrentCraftPlan().ready and ns.CurrentCraftPlan().steps[1].batches==11,'mélange actualisé après première fonte')
bronzeStock[2770]=0
bronzePlan=ns.CurrentCraftPlan()
assert(not bronzePlan.ready and not bronzePlan.missing[2840],'repli sur la banque lorsque les minerais des sacs ne suffisent plus')
local direct=ns.PlanCraftSelection({{key=bronze.key,batches=15}},bronzeBook,{{kind='bags',items=bronzeStock},{kind='bank',items={[2840]=100,[3576]=100}}},false)
assert(direct.feasible and #direct.steps==1,'mode sans sous-recettes conservé')
ns.CraftStore().recipes={};ns.CraftStore().draft={};ns.CraftStore().job=nil
for i,kind in ipairs({'optimal','medium','easy','trivial','unknown'})do local r=recipe('filter:'..i,20000+i,'Filtre '..i,{{id=1,count=1}},1);r.difficulty=kind~='unknown' and kind or nil;ns.CraftStore().recipes[r.key]=r end
ns.CraftStore().draft['filter:1']=1;ns.OpenCraftWindow();craftPanel.SetView('recipes');craftPanel.search:SetText('')
for i,kind in ipairs({'optimal','medium','easy','trivial','unknown'})do
 craftPanel.difficultyFilter.scripts.OnClick(craftPanel.difficultyFilter)
 local choice=craftPanel.difficultyFilter.menu.rows[i+1];choice.scripts.OnClick(choice,'LeftButton',false)
 assert(craftPanel.list.content:GetHeight()==48 and craftPanel.list.rows[1].recipe.key=='filter:'..i,'filtre exact '..kind)
 assert(ns.CraftStore().draft['filter:1']==1,'sélection masquée conservée')
end
craftPanel.difficultyFilter.scripts.OnClick(craftPanel.difficultyFilter)
local all=craftPanel.difficultyFilter.menu.rows[1];all.scripts.OnClick(all,'LeftButton',false)
assert(craftPanel.list.content:GetHeight()==240,'retour à toutes les difficultés')
local row=craftPanel.list.rows[1]
row.recipe.reagents={{id=1,count=4,name='Étoffe de lin'}};row.recipe.tools={'Métier à tisser','Kit de couture'}
row.nameHit.scripts.OnEnter(row.nameHit)
local text=table.concat(GameTooltip.lines,'\\n')
assert(text:find('4 × Étoffe de lin',1,true)and text:find('Métier à tisser',1,true)and text:find('Kit de couture',1,true),'infobulle nom : composants et matériel requis')
assert(text:find('Pour 1 lot',1,true),'quantités explicitement par lot')
row.nameHit.scripts.OnLeave();assert(not GameTooltip.shown,'infobulle masquée en quittant le nom')
row.recipe.tools=nil;row.nameHit.scripts.OnEnter(row.nameHit)
assert(table.concat(GameTooltip.lines,'\\n'):find('Matériel non relevé',1,true),'ancien relevé ne prétend pas ne nécessiter aucun outil')
row.recipe.tools={};row.nameHit.scripts.OnEnter(row.nameHit)
assert(table.concat(GameTooltip.lines,'\\n'):find('Aucun matériel supplémentaire indiqué',1,true),'recette sans matériel distinguée du matériel inconnu')
`);
console.log('Crafts : lots, chaînes, surplus, ressources communes, cycles, sources sans doublons, relevé Forever privé, étapes manuelles et succès réels.');

const needsAuthor=client('Demandeuse Guilde');
const needsReader=client('Artisan Guilde');
needsAuthor.run(`
local ns=DeliriumBankAPI
local draft={items={},requestType='materials',note='Pour mes crafts'}
assert(ns.AddLine(draft,'|Hitem:8170|h[Cuir robuste]|h',7))
assert(draft.items[1].id==8170 and draft.items[1].name=='Cuir robuste')
assert(ns.SaveDraft(ns.PlayerKey,draft));local saved=ns.Draft(ns.Private(),ns.PlayerKey)
assert(saved.requestType=='materials' and saved.items[1].id==8170,'type et identifiant persistants')
needId=assert(ns.PublishDraft(saved));flush()
`);
const needsMessages=needsAuthor.messages();needsReader.receive([...needsMessages].reverse(),'Demandeuse Guilde');
needsReader.run(`
local ns=DeliriumBankAPI
assert(ns.ItemNeeds(8170,'Autre langue')[1].count==7,'identifiant partagé indépendant du nom')
assert(#ns.ItemNeeds(8171,'Cuir robuste')==0,'identifiant différent jamais associé par le nom')
assert(ns.OrderList(ns.OrderEvents())[1].requestType=='materials')
local tooltip={lines={'Information native'}}
function tooltip:GetItem()return 'Cuir robuste','|Hitem:8170|h[Cuir robuste]|h'end
function tooltip:AddLine(line)self.lines[#self.lines+1]=line end
function tooltip:NumLines()return #self.lines end
ns.AppendItemNeeds(tooltip);ns.AppendItemNeeds(tooltip)
assert(#tooltip.lines==2 and tooltip.lines[1]=='Information native' and tooltip.lines[2]:find('Need par Demandeuse Guilde : 7',1,true),'ajout sans remplacer ni dupliquer l’infobulle')
local originalSecret=issecretvalue;issecretvalue=function(v)return v=='secret'end
tooltip.GetItem=function()return 'secret','secret'end;ns.AppendItemNeeds(tooltip);assert(#tooltip.lines==2,'valeurs secrètes ignorées');issecretvalue=originalSecret
assert(ns.OrderAction(ns.OrderList(ns.OrderEvents())[1].id,'TAKE'));flush()
assert(ns.ItemNeeds(8170,'Cuir robuste')[1].count==7,'besoin actif pendant la prise en charge')
assert(ns.OrderAction(ns.OrderList(ns.OrderEvents())[1].id,'DEPOSIT'));flush()
assert(#ns.ItemNeeds(8170,'Cuir robuste')==0,'dépôt déclaré retire le besoin')
guildName='Une autre guilde';assert(#ns.OrderList(ns.OrderEvents())==0 and #ns.ItemNeeds(8170,'Cuir robuste')==0,'changement de guilde isolé')
guildName='Délirium'
local legacy='E1|old|old|CREATE|'..GetServerTime()..'|Ancien|D%C3%A9lirium||Cuir,2'
assert(ns.DecodeOrder(legacy).requestType==nil,'ancien protocole conservé comme craft')
local bad=ns.EncodeOrder({id='bad',orderId='bad',kind='CREATE',at=GetServerTime(),actor='Test',guild='Délirium',items={{name='Cuir',count=1}},requestType='inconnu'})
assert(not ns.DecodeOrder(bad),'type inconnu refusé')
`);
needsAuthor.run(`
local ns=DeliriumBankAPI
assert(ns.OrderAction(needId,'CANCEL'));flush();assert(#ns.ItemNeeds(8170,'Cuir robuste')==0,'annulation retire le besoin')
assert(ns.PublishDraft({items={{name='Cuir robuste',id=8170,count=5}},requestType='craft'}));flush()
assert(#ns.ItemNeeds(8170,'Cuir robuste')==0,'une commande de craft ne crée pas un besoin de composants')
SlashCmdList.DELIRIUMBANK('commandes');local ui=DeliriumBankWindow;click('Composants')
ui.item:SetText('|Hitem:2589|h[Étoffe de lin]|h');ui.quantity:SetText('12');click('Ajouter')
assert(ui.draftHeading:GetText():find('Besoin de composants',1,true),'formulaire distinct pour les composants')
ui.selectTab(2)
ui.search:SetText('cuir');assert(ui.search.clearButton:IsShown());ui.search.clearButton.scripts.OnClick()
assert(ui.search:GetText()=='' and not ui.search.clearButton:IsShown(),'croix efface et se masque')
`);
const catalogA=client('Tanneuse Guilde');const catalogB=client('Client Guilde');
catalogA.run(`
local ns=DeliriumBankAPI
ns.CraftStore().recipes={a={itemID=8170,spellID=123,name='Cuir robuste',profession='Travail du cuir',observedAt=GetServerTime()},b={itemID=2581,name='Bandage',profession='Secourisme',observedAt=GetServerTime()}}
assert(ns.RequestGuildRecipes());flush()
`);
function deliverCatalog(target,messages,sender){for(const message of messages)target.run(`DeliriumBankAPI.ReceiveGuildRecipes('DELIBANK_REC1',${JSON.stringify(message)},'GUILD',${JSON.stringify(sender)})`);}
const catalogMessages=catalogA.messages();deliverCatalog(catalogB,[...catalogMessages].reverse(),'Tanneuse Guilde');
catalogB.run(`
local ns=DeliriumBankAPI
local rows=ns.GuildRecipeCatalog('cuir');assert(#rows==1 and rows[1].artisans[1]=='Tanneuse Guilde','catalogue multi-client par objet et artisan')
assert(#ns.GuildRecipeCatalog('', 'Secourisme')==1,'filtre métier')
assert(#ns.GuildRecipeCatalog('tanneuse')==2,'recherche artisan')
ns.CraftStore().recipes={a={itemID=8170,name='Cuir robuste',profession='Travail du cuir'}}
rows=ns.GuildRecipeCatalog('Cuir');assert(#rows==1 and #rows[1].artisans==2,'objet commun regroupé sans perdre les artisans')
SlashCmdList.DELIRIUMBANK('commandes');click('Artisans')
local ui=DeliriumBankWindow;assert(ui.catalog:IsShown())
local catalog=ui.catalog
catalog.profession.scripts.OnClick(catalog.profession)
local filter;for _,option in ipairs(catalog.profession.menu.rows)do if option.value=='Secourisme'then filter=option end end
assert(filter,'choix des métiers présents');filter.scripts.OnClick(filter)
assert(catalog.selectedProfession=='Secourisme' and catalog.hint:GetText():find('1 objet',1,true),'filtre visible appliqué')
catalog.profession.scripts.OnClick(catalog.profession);catalog.profession.menu.rows[1].scripts.OnClick(catalog.profession.menu.rows[1])
assert(not catalog.selectedProfession,'retour à tous les métiers')
catalog.layout(530,250)
for _,row in ipairs(catalog.rows)do if row:IsShown()then assert(row:GetWidth()==500 and row:GetHeight()<=50,'lignes compactes adaptées à la largeur')end end
catalog.search:SetText('aucun-resultat');assert(catalog.empty.shown,'état vide lisible')
ui.catalog.search:SetText('robuste');assert(ui.catalog.search.clearButton:IsShown())
local selected;for _,row in ipairs(ui.catalog.rows)do if row.recipe and row.recipe.itemID==8170 then selected=row end end
assert(selected,'recette visible dans le catalogue');selected.scripts.OnClick(selected)
assert(ui.mode=='draft' and ui.item:GetText()=='Cuir robuste' and ui.itemID==8170,'clic prépare le brouillon, sans publier')
ui.quantity:SetText('2');click('Ajouter');assert(ui.draftScroll.rows[1].name:GetText()=='Cuir robuste')
guildName='Autre guilde';local isolated=ns.GuildRecipeCatalog('');assert(#isolated==1 and #isolated[1].artisans==1 and isolated[1].artisans[1]==ns.PlayerName,'seules mes recettes suivent mon personnage dans une autre guilde');guildName='Délirium'
local bad=ns.EncodeGuildRecipes('Usurpée',{{itemID=1,profession='Test',name='Test'}},GetServerTime())
assert(ns.DecodeGuildRecipes(bad),'codage de catalogue valide')
assert(not ns.DecodeGuildRecipes('C1|D%C3%A9lirium|Test|0'),'instantané invalide rejeté')
`);
catalogA.run(`
local ns=DeliriumBankAPI;clock=clock+31
ns.CraftStore().recipes={
 a={itemID=100,profession='Ingénierie',name='Produit A',reagents={{id=2318,count=2,name='Cuir léger'},{id=2840,count=1,name='Barre de cuivre'}}},
 b={itemID=101,profession='Travail du cuir',name='Produit B',reagents={{id=2318,count=3,name='Cuir léger'}}},
 c={itemID=102,profession='Travail du cuir',name='Produit C',reagents={{id=2318,count=1,name='Cuir léger'}}}}
assert(ns.ShareGuildRecipes(true));flush()
`);
const materialClient=client('Lecteur Composants');deliverCatalog(materialClient,catalogA.messages(),'Tanneuse Guilde');
materialClient.run(`
local ns=DeliriumBankAPI;local rows=ns.GuildRecipeCatalog('cuir léger',nil,true)
assert(#rows==2 and rows[1].profession~=rows[2].profession,'composant présent dans chaque métier sans doublon interne')
local leather=ns.GuildRecipeCatalog('', 'Travail du cuir',true);assert(#leather==1)
local count=0;for _ in pairs(leather[1].uses)do count=count+1 end;assert(count==2,'recettes utilisatrices regroupées')
assert(#ns.GuildRecipeCatalog('cuivre',nil,true)==1,'recherche de composants')
SlashCmdList.DELIRIUMBANK('commandes');click('Composants');click('Catalogue composants')
local ui=DeliriumBankWindow;assert(ui.catalog.materials and ui.catalog:IsShown())
ui.catalog.search:SetText('cuir léger');local found
for _,row in ipairs(ui.catalog.rows)do if row:IsShown()and row.recipe.itemID==2318 then found=row;break end end
assert(found);found.scripts.OnClick(found)
assert(ui.mode=='draft'and ui.itemID==2318 and ui.draftHeading:GetText():find('Composants',1,true),'sélection vers demande de composants')
assert(ns.DecodeGuildRecipes('C1|'..ns.CurrentGuildKey()..'|Test|'..GetServerTime()..';1|0|Test|Produit|'..GetServerTime()),'anciens catalogues C1 encore lisibles')
local invalid=ns.EncodeGuildRecipes('Test',{{itemID=1,profession='Test',name='Test',reagents={{id=2,count=-1,name='Erreur'}}}},GetServerTime())
assert(not ns.DecodeGuildRecipes(invalid),'quantité de composant invalide rejetée')
`);
const forgedCatalog=client('Vérification Usurpation');deliverCatalog(forgedCatalog,catalogMessages.filter(m=>m!=='R1'),'Un autre membre');
assert.equal(forgedCatalog.result('#DeliriumBankAPI.GuildRecipeCatalog("")'),'0');
catalogA.run(`DeliriumBankAPI.CraftStore().recipes={};clock=clock+31;assert(DeliriumBankAPI.ShareGuildRecipes(true));flush()`);
deliverCatalog(catalogB,catalogA.messages(),'Tanneuse Guilde');
catalogB.run(`DeliriumBankAPI.CraftStore().recipes={};assert(#DeliriumBankAPI.GuildRecipeCatalog('')==0,'instantané vide remplace les anciennes recettes')`);
console.log('Demandes : types, liens et IDs persistants, E1/E2, besoin en infobulle non destructif, dépôt/annulation, guilde isolée, catalogue multi-client et croix de recherche validés.');
const catalogThrottle=client('Débit Catalogue');
catalogThrottle.run(`
local ns=DeliriumBankAPI;local original=C_ChatInfo.SendAddonMessage;local calls=0
C_ChatInfo.SendAddonMessage=function(...)calls=calls+1;if calls<=2 then return 3 end;return original(...)end
assert(ns.RequestGuildRecipes());flush()
assert(calls==4 and #outbox==2,'limitation temporaire : requête et instantané conservés, deux reprises bornées')
clock=clock+31;outbox={};calls=0;C_ChatInfo.SendAddonMessage=function()calls=calls+1;return 7 end
ns.RequestGuildRecipes();flush();assert(calls==1 and ns.RecipeCatalogStatus:find('refusé',1,true),'refus définitif sans boucle de tentatives')
`);

const orderCraft=client('Artisan Commande');
orderCraft.run(`
local ns=DeliriumBankAPI;local cache=ns.CraftStore()
local bar={key='bar',itemID=10,name='Barre',profession='Fonte',outputMin=2,reagents={{id=11,count=3,name='Minerai'}}}
local ammo={key='ammo',itemID=20,name='Balles',profession='Ingénierie',outputMin=200,reagents={{id=10,count=2,name='Barre'}}}
cache.recipes={bar=bar,ammo=ammo}
ns.CraftSources=function()return{{kind='bags',label='Sacs',items={[10]=2,[11]=6}}},{}end
local id=assert(ns.PublishDraft({requestType='craft',items={{id=20,name='Balles',count=400},{id=20,name='Balles',count=200}},note=''}))
local selected=assert(ns.OrderCraftSelection(id));assert(selected.ammo==600,'lignes cumulées en objets')
assert(ns.NewOrderCraftJob(id));local job=cache.job
assert(job.orderId==id and job.orderCreator==ns.PlayerName and job.scope==2 and job.recursive,'liaison et sources par défaut')
assert(job.selections[1].quantity==600 and job.selections[1].batches==3,'600 balles deviennent trois lots de 200')
assert(job.raw[10]==2 and job.raw[11]==6 and #job.steps==2,'mélange des intermédiaires existants et à produire')
assert(ns.OrderList(ns.OrderEvents())[1].status=='TAKEN','préparer prend en charge la commande libre')
job.steps[1].completed=1;assert(ns.NewOrderCraftJob(id)and cache.job==job and job.steps[1].completed==1,'reprise sans perdre la progression')
local second=assert(ns.PublishDraft({requestType='craft',items={{id=20,name='Balles',count=201}},note=''}))
local ok,message,reason=ns.NewOrderCraftJob(second);assert(not ok and reason=='confirm'and cache.job==job,'confirmation avant remplacement')
ns.OpenBagWindow();assert(ns.OpenOrderCraft(second));local panel=DeliriumBankWindow.crafts
assert(panel.confirm:IsShown()and cache.job==job,'avertissement visible sans remplacer')
assert(ns.NewOrderCraftJob(second,true));assert(cache.job.selections[1].batches==2,'arrondi au lot supérieur')
local original,originalDraft=cache.job,cache.draft
local unknown=assert(ns.PublishDraft({requestType='craft',items={{id=999,name='Inconnue',count=1}},note=''}))
assert(not ns.NewOrderCraftJob(unknown,true)and cache.job==original and cache.draft==originalDraft,'recette manquante : aucune modification partielle')
local materials=assert(ns.PublishDraft({requestType='materials',items={{id=20,name='Balles',count=1}},note=''}))
assert(not ns.NewOrderCraftJob(materials,true),'demande de composants exclue')
cache.recipes.other={key='other',itemID=20,name='Autres balles',reagents={{id=11,count=1}}}
assert(not ns.OrderCraftSelection(second),'recette ambiguë rejetée');cache.recipes.other=nil
local oldAction=ns.OrderAction;ns.OrderAction=function()return nil,'Canal indisponible'end
local free=assert(ns.PublishDraft({requestType='craft',items={{id=20,name='Balles',count=10}},note=''}))
assert(not ns.NewOrderCraftJob(free,true)and cache.job==original and cache.draft==originalDraft,'échec de prise en charge : restauration du plan')
ns.OrderAction=oldAction
mockCombat=true;assert(not ns.NewOrderCraftJob(second,true));mockCombat=false
local oldPending=ns.CraftIsPending;ns.CraftIsPending=function()return true end
assert(not ns.NewOrderCraftJob(second,true));ns.CraftIsPending=oldPending
assert(cache.job==original,'combat ou action en cours préservent le plan')
local delegated=assert(ns.PublishDraft({requestType='craft',items={{id=20,name='Balles',count=10}},note=''}))
playerName='Autre artisan';ns.PlayerName=playerName;assert(ns.OrderAction(delegated,'TAKE'));ns.PlayerName='Artisan Commande';playerName=ns.PlayerName
assert(not ns.OrderCraftSelection(delegated),'commande prise par un autre artisan refusée')
`);
console.log('Bordereaux vers craft : quantités objets/lots, sous-recettes, stocks mixtes, prise en charge, reprise, confirmation et restauration en échec validés.');
const combatBagUse=client('Clics de sacs en combat');
combatBagUse.run(`
local ns=DeliriumBankAPI;ns.Preferences().keepOpenInCombat=true
C_Item.GetItemInfoInstant=nil;C_Item.GetItemSpell=nil
C_Container.GetContainerItemInfo=function(bag,slot)if bag==0 and slot==1 then return{itemID=9001,stackCount=1,quality=1}end end
ns.OpenBagWindow();ns.SetBagPinMode(true)
local slot,empty=DeliriumLiveBag0Slot1,DeliriumLiveBag0Slot2
local action=slot.combatUseAction
assert(action and empty.combatUseAction,'toutes les cases, même vides et sans cache, préparées hors combat')
assert(action.attributes.type2=='item'and action.attributes.item2=='0 1'and empty.combatUseAction.attributes.item2=='0 2','adresses réelles des cases, sans dépendance au contenu')
assert(action.driver=='visibility'and action.rule=='[combat]show;hide','visibilité combat gérée par pilote sécurisé')
assert(slot.pinAction.rule=='[combat]hide;show','épinglage masqué en combat')
assert(not action.scripts.OnClick and slot.scripts.OnClick and slot.scripts.OnDragStart,'clic droit sécurisé et gestes natifs conservés')
local function applyDrivers()
 for _,frame in ipairs(frames)do if frame.driver=='visibility'then
  local show=frame.rule=='[combat]show;hide'and mockCombat or frame.rule=='[combat]hide;show'and not mockCombat
  frame:SetShown(show==true)
 end end
end
mockCombat=true;applyDrivers();fire('PLAYER_REGEN_DISABLED')
assert(action:IsShown()and empty.combatUseAction:IsShown()and not slot.pinAction:IsShown(),'clics utilisables même si le cadenas était actif')
local attributes=action.attributes;action.SetAttribute=function()error('attribut protégé modifié en combat')end
ns.RenderBags();assert(action.attributes==attributes,'rendu combat sans modification protégée')
action.scripts.OnMouseUp(action,'RightButton');assert(ns.Private().bagLastCombatClick.bag==0 and ns.Private().bagLastCombatClick.slot==1,'diagnostic du clic sans utilisation Lua')
mockCombat=false;applyDrivers();assert(not action:IsShown()and slot.pinAction:IsShown(),'retour hors combat au mode cadenas précédent')
ns.SetBagPinMode(false);assert(slot.pinAction.rule=='hide'and not slot.pinAction:IsShown(),'désactivation persistante du cadenas')
`);
console.log('Sacs en combat : cases vides/cache absent, adresses sécurisées fixes, pilote combat, cadenas masqué et gestes natifs conservés.');
