import fs from 'node:fs/promises';
const repo='foreverfraddons/forever-db';
const commit=await (await fetch(`https://api.github.com/repos/${repo}/commits/main`)).json();
if(!commit.sha)throw Error('Révision source introuvable');
const base=`https://raw.githubusercontent.com/${repo}/${commit.sha}/`;
const cloth=new Set([2589,2592,4306,4338,14047,14256,3182,4337,10285]);
const npc=new Map();const found=new Set();
for(let i=1;i<=7;i++){
 const file=`ForeverDB_Full/ForeverDB_Full${i===1?'':'_'+i}.lua`;
 const response=await fetch(base+file);if(!response.ok)throw Error(file);
 let section='';
 for(const line of (await response.text()).split('\n')){
  const head=line.match(/local t = D\.(\w+)/);if(head)section=head[1];
  if(section!=='drop')continue;
  const row=line.match(/^t\[(\d+)\]=\{([\d,]+)\}/);if(!row||!cloth.has(+row[1]))continue;
  const item=+row[1],values=row[2].split(',').map(Number);found.add(item);
  for(let n=0;n<values.length;n+=2){const id=values[n],rate=values[n+1];if(!id||!Number.isFinite(rate))throw Error('Donnée invalide');if(!npc.has(id))npc.set(id,new Map());npc.get(id).set(item,rate);}
 }
}
if(found.size!==cloth.size||npc.size<100)throw Error('Base incomplète');
const lines=[`-- Données dérivées de ${repo}, révision ${commit.sha}.`,`-- GPL-3.0 : voir licenses/ et CLOTH-DATA-SOURCES.md.`,`local _, ns = ...`,`ns = ns or DeliriumBankAPI`,`ns.ClothData = {`];
for(const [id,items] of [...npc].sort((a,b)=>a[0]-b[0]))lines.push(`[${id}]={${[...items].sort((a,b)=>b[1]-a[1]||a[0]-b[0]).map(([item,rate])=>`{${item},${rate}}`).join(',')}},`);
lines.push('}');await fs.writeFile('addon/DeliriumBank/ClothData.lua',lines.join('\n')+'\n');
await fs.mkdir('addon/DeliriumBank/licenses',{recursive:true});
for(const file of ['LICENSE-DATA.txt','LICENSE-GPL.txt','LICENSE-pfQuest.txt','LICENSE-DropTables.txt','LICENSE-AllTheThings.txt']){
 const response=await fetch(base+'ForeverDB/'+file);if(!response.ok)throw Error(file);await fs.writeFile('addon/DeliriumBank/licenses/'+file,await response.text());
}
await fs.writeFile('addon/DeliriumBank/CLOTH-DATA-SOURCES.md',`# Données de tissu\n\nSource : https://github.com/${repo}/tree/${commit.sha}\n\nExtraction de la table drop de ForeverDB Full, pour les objets ${[...cloth].join(', ')}. ${npc.size} types de créatures. Les probabilités sont conservées sur 10 000. Le jeu peut différer des bases historiques fusionnées ; une icône indique un butin possible, pas garanti.\n\nDonnées dérivées sous GPL-3.0, notices intégrales dans licenses/. Certaines observations Forever proviennent des contributeurs Drop Tables (https://github.com/valcheffnet/DropTables), Efficient Games (https://efficient.games), Everloot (https://everloot.app) et Blackthornes Farmer ; détails et licences dans LICENSE-DATA.txt. Aucun code de ces addons n’est repris.\n\nRégénération : node tools/update-cloth-data.mjs (nécessite Internet ; relire la provenance et les licences si la source change). Le script du projet et le fichier Lua constituent la forme source de cette extraction.\n`);
console.log(`${npc.size} créatures, ${found.size} tissus, révision ${commit.sha}`);
