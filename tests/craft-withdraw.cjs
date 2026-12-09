const fs=require('node:fs');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(text){if(lauxlib.luaL_dostring(L,to_luastring(text))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
run(`
ns={};DeliriumBankAPI=ns;timers={};frames={};stock={};bagSlots=8;job={};plan={withdrawals={{kind='bank',items={[1]=7}}}}
function CreateFrame()local f={};function f:RegisterEvent()end;function f:SetScript(_,fn)self.fire=fn end;frames[#frames+1]=f;return f end
function event(e,...)for _,f in ipairs(frames)do f.fire(f,e,...)end end
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
function flush()local n=0;while #timers>0 do n=n+1;assert(n<100);table.remove(timers,1)()end end
function InCombatLockdown()return combat end
function GetCursorInfo()if held then return 'item',held.itemID end end
ns.CraftIsPending=function()return false end;ns.CraftStore=function()return{job=job}end;ns.CurrentCraftPlan=function()return plan end
function info(b,s)return stock[b] and stock[b][s] end
function pick(b,s,n)
 stock[b]=stock[b] or {}
 local i=stock[b][s]
 if held then assert(not i,'aucun échange');stock[b][s]=held;held=nil
 elseif i then
  local take=n or i.stackCount;held={itemID=i.itemID,stackCount=take}
  if take==i.stackCount then stock[b][s]=nil else i.stackCount=i.stackCount-take end
 end
end
C_Container={GetContainerNumSlots=function(b)return b==0 and bagSlots or b==-1 and 4 or 0 end,
 GetContainerItemInfo=info,GetContainerNumFreeSlots=function(b)local free=0;for s=1,(b==0 and bagSlots or 0)do if not info(b,s)then free=free+1 end end;return free,0 end,
 PickupContainerItem=pick,SplitContainerItem=pick}
function GetCurrentGuildBankTab()return 1 end
function GetGuildBankTabInfo()return 'Tab',nil,true,true,10,permission or 0 end
function GetGuildBankItemLink(_,s)local i=info(100,s);return i and 'item:'..i.itemID end
function GetGuildBankItemInfo(_,s)local i=info(100,s);if i then return 1,i.stackCount,i.isLocked end end
function PickupGuildBankItem(_,s)pick(100,s)end
function SplitGuildBankItem(_,s,n)pick(100,s,n)end
`);
run(fs.readFileSync('addon/DeliriumBank/CraftWithdraw.lua','utf8'));
run(`
assert(not ns.CraftCanWithdraw());assert(not ns.WithdrawCraftComponents())
stock[-1]={{itemID=1,stackCount=20},{itemID=2,stackCount=10}}
event('BANKFRAME_OPENED');assert(ns.CraftCanWithdraw());assert(ns.WithdrawCraftComponents());flush()
assert(info(0,1).stackCount==7 and info(-1,1).stackCount==13 and info(-1,2).stackCount==10,'quantité exacte, autre composant conservé')
-- Real planner removes stock already in bags; emulate that refreshed plan.
plan.withdrawals={};assert(not ns.WithdrawCraftComponents(),'aucun besoin restant')
plan.withdrawals={{kind='bank',items={[1]=3}}};bagSlots=1
assert(ns.WithdrawCraftComponents());flush();assert(info(-1,1).stackCount==13 and not held,'sacs pleins sans toucher au curseur')
bagSlots=8;combat=true;assert(not ns.CraftCanWithdraw());combat=false
held={itemID=999,stackCount=1};assert(not ns.WithdrawCraftComponents());held=nil
assert(ns.WithdrawCraftComponents());event('BANKFRAME_CLOSED');flush();assert(not ns.CraftWithdrawalPending())
-- Guild permissions and displayed tab, no other member inventory.
plan.withdrawals={{kind='guild',items={[3]=4}},{kind='member',items={[4]=99}}}
stock[100]={{itemID=3,stackCount=10},{itemID=4,stackCount=99}}
event('GUILDBANKFRAME_OPENED');assert(ns.WithdrawCraftComponents());flush();assert(info(100,1).stackCount==10,'droits nuls respectés')
permission=-1;assert(ns.WithdrawCraftComponents());flush()
assert(info(100,1).stackCount==6 and info(100,2).stackCount==99,'retrait guilde exact et membres exclus')
event('GUILDBANKFRAME_CLOSED');assert(not ns.CraftCanWithdraw())
Enum={PlayerInteractionType={GuildBanker=10}}
event('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',8);assert(not ns.CraftCanWithdraw(),'autre interaction ignorée')
event('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',10);assert(ns.CraftCanWithdraw(),'coffre Forever via interaction moderne')
event('PLAYER_INTERACTION_MANAGER_FRAME_HIDE',10);assert(not ns.CraftCanWithdraw())
-- A rejected API does not advance or repeat.
event('BANKFRAME_OPENED');plan.withdrawals={{kind='bank',items={[1]=2}}}
C_Container.SplitContainerItem=function()error('blocked')end
local before=info(-1,1).stackCount;assert(ns.WithdrawCraftComponents());flush();assert(info(-1,1).stackCount==before and not ns.CraftWithdrawalPending())
`);
console.log('Retraits craft : quantités exactes, coffre ouvert, droits, sacs pleins, curseur, fermeture et refus API validés.');
