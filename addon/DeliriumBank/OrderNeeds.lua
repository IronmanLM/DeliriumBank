local _,ns=...
ns=ns or DeliriumBankAPI
local function secret(v)return type(issecretvalue)=="function"and issecretvalue(v)end
function ns.ItemNeeds(id,name)
  if secret(id)or secret(name)then return{}end
  local totals={}
  for _,order in ipairs(ns.OrderList(ns.OrderEvents()))do
    if order.requestType=="materials"and(order.status=="OPEN"or order.status=="TAKEN")then
      for _,item in ipairs(order.items)do
        if(item.id and item.id==id)or(not item.id and type(name)=="string"and item.name:lower()==name:lower())then totals[order.creator]=(totals[order.creator]or 0)+item.count end
      end
    end
  end
  local rows={};for actor,count in pairs(totals)do rows[#rows+1]={actor=actor,count=count}end
  table.sort(rows,function(a,b)return a.actor<b.actor end);return rows
end
local marks=setmetatable({},{__mode="k"})
function ns.AppendItemNeeds(tooltip,data)
  if not tooltip or not tooltip.AddLine or not tooltip.GetItem then return end
  local ok,name,link=pcall(tooltip.GetItem,tooltip)
  if not ok or secret(link)or secret(name)or type(link)~="string"then return end
  local id=tonumber(link:match("item:(%d+)"));if not id then return end
  local count=tooltip.NumLines and tooltip:NumLines()or nil
  if marks[tooltip]and marks[tooltip].link==link and marks[tooltip].count==count then return end
  for _,need in ipairs(ns.ItemNeeds(id,name))do tooltip:AddLine("Need par "..ns.Text(need.actor).." : "..need.count,.35,.85,1,true)end
  marks[tooltip]={link=link,count=tooltip.NumLines and tooltip:NumLines()or nil}
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,ns.AppendItemNeeds)
elseif GameTooltip and GameTooltip.HookScript then
  GameTooltip:HookScript("OnTooltipSetItem",ns.AppendItemNeeds)
end
if GameTooltip and GameTooltip.HookScript then GameTooltip:HookScript("OnTooltipCleared",function(t)marks[t]=nil end)end
