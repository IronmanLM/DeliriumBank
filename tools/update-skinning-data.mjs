import fs from 'node:fs/promises';
const repo='foreverfraddons/forever-db';
// Même révision et mêmes licences que l'extraction des tissus.
const revision='de3fb251c973356283d329585dca3a4c47e48cc1';
const response=await fetch(`https://raw.githubusercontent.com/${repo}/${revision}/ForeverDB_Full/ForeverDB_Full_6.lua`);
if(!response.ok)throw Error('Source de dépeçage inaccessible');
let section='';const creatures=new Map(),items=new Set();
for(const line of (await response.text()).split('\n')){
 const head=line.match(/local t = D\.(\w+)/);if(head)section=head[1];
 if(section!=='skin')continue;
 const row=line.match(/^t\[(\d+)\]=\{([\d,]+)\}/);if(!row)continue;
 const item=+row[1],values=row[2].split(',').map(Number);items.add(item);
 if(values.length%2)throw Error('Paires incomplètes');
 for(let i=0;i<values.length;i+=2){
  const [npc,rate]=values.slice(i,i+2);
  if(!Number.isInteger(npc)||npc<=0||!Number.isInteger(rate)||rate<0||rate>10000)throw Error('Probabilité invalide');
  if(!creatures.has(npc))creatures.set(npc,new Map());creatures.get(npc).set(item,rate);
 }
}
if(items.size!==28||creatures.size<100)throw Error('Extraction incomplète');
const lines=[`-- Dépeçage uniquement (D.skin), ${repo}, révision ${revision}.`,'-- GPL-3.0 : voir licenses/ et CLOTH-DATA-SOURCES.md.','local _, ns = ...','ns = ns or DeliriumBankAPI','ns.SkinningData = {'];
for(const [npc,loot]of [...creatures].sort((a,b)=>a[0]-b[0]))lines.push(`[${npc}]={${[...loot].sort((a,b)=>b[1]-a[1]||a[0]-b[0]).map(([item,rate])=>`{${item},${rate}}`).join(',')}},`);
lines.push('}');await fs.writeFile('addon/DeliriumBank/SkinningData.lua',lines.join('\n')+'\n');
console.log(`${creatures.size} créatures, ${items.size} objets de dépeçage ; ${revision}`);
