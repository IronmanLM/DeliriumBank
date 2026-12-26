const fs=require('fs');const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(s){if(lauxlib.luaL_dostring(L,to_luastring(s))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
run(`
DeliriumBankAPI={};prefs={petLearningIcons=true};DeliriumBankAPI.Preferences=function()return prefs end
class='HUNTER';function UnitClass()return 'Chasseur',class end
frames={}
function CreateFrame()
 local f={RegisterEvent=function(_,name)if name=="CRAFT_CLOSE"or name=="LEARNED_SPELL_IN_TAB"then error("Unknown event")end end,SetScript=function(s,script,fn)if script=="OnEvent"then event=fn elseif script=="OnUpdate"then tick=fn else s[script]=fn end end,
 Hide=function(s)s.shown=false end,SetShown=function(s,v)s.shown=v end,SetSize=function()end,ClearAllPoints=function()end,SetPoint=function(s,...)s.point={...}end,
 CreateTexture=function()return {SetAllPoints=function()end,SetTexCoord=function()end,SetTexture=function(s,t)s.texture=t end}end}
 frames[#frames+1]=f;return f
end
C_Timer={After=function(_,fn)fn()end};function UnitIsPlayer()return false end;function UnitIsDeadOrGhost()return dead end
function UnitGUID()return 'Creature-0-1-2-3-99-0001' end
plate={UnitFrame={name={}},CreateTexture=function()return {Hide=function(s)s.shown=false end,Show=function(s)s.shown=true end,ClearAllPoints=function()end,SetPoint=function(s,...)s.point={...}end,SetSize=function()end,SetTexture=function(s,t)s.texture=t end,SetTexCoord=function()end}end}
C_NamePlate={GetNamePlateForUnit=function()return plate end,GetNamePlates=function()return {}end}
C_Spell={GetSpellInfo=function(id)return {iconID=id+1000}end}
`);
run(fs.readFileSync('addon/DeliriumBank/PetLearning.lua','utf8'));
run(`
local ns=DeliriumBankAPI
assert(not ns.PetLearningStatus());assert(#ns.MissingPetAbilities(99)==0)
TrainerSpellsHunterBeasts={teacherSource='petopia',abilities={bite={ranks={{spell=1,rank=1},{spell=2,rank=2}}},trainer={ranks={{spell=3,rank=1}}}},beasts={{id=99,spells={1,2,2,3}}}}
TrainerSpellsBuiltin_HunterPet={[10]={[3]={}}}
assert(not ns.PetLearningStatus())
TrainerSpells_Character={beastKnownExactRanks=true,beastKnown={craft={[1]=true},['pet:old']={[2]=true}}}
assert(ns.PetLearningStatus());assert(#ns.MissingPetAbilities(99)==1);assert(ns.MissingPetAbilities(99)[1].spell==2)
event(nil,'NAME_PLATE_UNIT_ADDED','nameplate1');assert(plate.deliriumPetLearning[1].shown);assert(plate.deliriumPetLearning[1].point[1]=='RIGHT'and plate.deliriumPetLearning[1].point[3]=='LEFT');assert(plate.deliriumPetLearning[1].texture==1002)
TrainerSpells_Character.beastKnown.learned={[2]=true};event(nil,'SPELLS_CHANGED');assert(not plate.deliriumPetLearning[1].shown)
TrainerSpells_Character.beastKnown.learned={};ns.SetPetLearningIcons(false);assert(not plate.deliriumPetLearning[1].shown)
ns.SetPetLearningIcons(true);assert(plate.deliriumPetLearning[1].shown)
dead=true;event(nil,'UNIT_FLAGS','nameplate1');assert(not plate.deliriumPetLearning[1].shown)
dead=false;class='WARLOCK';assert(#ns.MissingPetAbilities(99)==0)
class='HUNTER';event(nil,'NAME_PLATE_UNIT_ADDED','nameplate1');event(nil,'NAME_PLATE_UNIT_REMOVED','nameplate1');assert(not plate.deliriumPetLearning[1].shown)
assert(TrainerSpells_Character.beastKnown['pet:old'][2],'source jamais modifiée')
local queue={};C_Timer.After=function(_,fn)queue[#queue+1]=fn end
local ready=false
C_NamePlate.GetNamePlateForUnit=function()return ready and plate or nil end
C_NamePlate.GetNamePlates=function()return ready and {plate}or {}end
plate.namePlateUnitToken='nameplate2'
event(nil,'NAME_PLATE_UNIT_ADDED','nameplate2');assert(not plate.deliriumPetLearning[1].shown)
ready=true;for _,fn in ipairs(queue)do fn()end
assert(plate.deliriumPetLearning[1].shown,'plaque disponible après événement : affichage différé requis')
event(nil,'NAME_PLATE_UNIT_REMOVED','nameplate2');assert(not plate.deliriumPetLearning[1].shown)
ready=false;event(nil,'NAME_PLATE_UNIT_ADDED','nameplate2')
queue[1]();assert(not plate.deliriumPetLearning[1].shown)
ready=true;tick(nil,.5);assert(plate.deliriumPetLearning[1].shown,'initialisation tardive du client après rappel différé')
ns.SetPetLearningIcons(false);tick(nil,1);assert(not plate.deliriumPetLearning[1].shown)
-- Read the actual current pet's spellbook, not the former wild creature GUID.
UnitExists=function()return petPresent end;petPresent=true
PetFrame={IsShown=function()return portraitVisible end};portraitVisible=true
Enum={SpellBookSpellBank={Pet=1}}
petSpells={2,3,2,98765}
C_SpellBook={HasPetSpells=function()return #petSpells end,GetSpellBookItemInfo=function(i)return {spellID=petSpells[i]}end}
assert(#ns.CurrentPetLearningAbilities()==1,'only unlearned beast rank, no trainer or duplicates')
ns.SetPetLearningIcons(true)
local icon=frames[#frames];assert(icon.shown and icon.spell==2 and icon.rank==2)
assert(icon.point[2]==PetFrame and icon.point[3]=='RIGHT','beside current pet portrait')
assert(icon.point[4]==32,'reserve space for happiness when its region is not exposed')
PetFrameHappiness={};ns.RefreshPetLearning()
assert(icon.point[2]==PetFrameHappiness and icon.point[4]==6,'after happiness, never underneath')
PetFrameHappiness=nil
assert(icon.texture.texture==1002)
TrainerSpells_Character.beastKnown.learned[2]=true;event(nil,'CHAT_MSG_SYSTEM');queue[#queue]();assert(not icon.shown,'confirmed learning hides portrait icon')
TrainerSpells_Character.beastKnown.learned={};tick(nil,.5);assert(icon.shown)
petSpells={1,3};event(nil,'PET_BAR_UPDATE');queue[#queue]();assert(not icon.shown,'pet replaced by one with no new ability')
petSpells={2};tick(nil,.5);assert(icon.shown)
petPresent=false;tick(nil,.5);assert(not icon.shown,'dismissed pet')
petPresent=true;portraitVisible=false;tick(nil,.5);assert(not icon.shown,'hidden pet portrait')
portraitVisible=true;ns.SetPetLearningIcons(false);assert(not icon.shown)
ns.SetPetLearningIcons(true);assert(icon.shown)
class='WARLOCK';ns.RefreshPetLearning();assert(not icon.shown)
class='HUNTER';C_SpellBook=nil;HasPetSpells=function()return 1 end;GetSpellBookItemInfo=function()return 'SPELL',2 end
assert(#ns.CurrentPetLearningAbilities()==1,'legacy pet book fallback')
`);
console.log('Compétences chasseur : dépendance absente, rangs exacts, exclusion dresseur, source pet ignorée, apprentissage, position gauche, désactivation, mort et recyclage validés.');
