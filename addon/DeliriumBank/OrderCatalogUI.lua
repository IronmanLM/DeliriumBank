local _,ns=...
ns=ns or DeliriumBankAPI
local function fontSize(text,size)
  if text.GetFont and text.SetFont then local file,_,flags=text:GetFont();if file then text:SetFont(file,size,flags)end end
  if text.SetWordWrap then text:SetWordWrap(false)end
end
function ns.CreateOrderCatalog(parent,h,choose)
  local p=CreateFrame("Frame",nil,parent);p.rows={}
  p.search=h.edit(p,6,0,350,100)
  p.profession=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");p.profession:SetSize(210,26)
  p.profession:SetText("Tous les métiers  v")
  local menu=CreateFrame("Frame",nil,p.profession,"BackdropTemplate");p.profession.menu=menu;menu.rows={}
  menu:SetPoint("TOPRIGHT",p.profession,"BOTTOMRIGHT",0,-2);menu:SetFrameStrata("DIALOG")
  menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});menu:SetBackdropColor(.06,.07,.10,1);menu:Hide()
  p.profession:SetScript("OnClick",function()
    if menu:IsShown()then menu:Hide();return end
    local options={{label="Tous les métiers"}};local seen={}
    for _,r in ipairs(ns.GuildRecipeCatalog("",nil,p.materials))do if not seen[r.profession]then seen[r.profession]=true;options[#options+1]={label=r.profession,value=r.profession}end end
    menu:SetSize(230,#options*28+8)
    for i,entry in ipairs(options)do
      local row=menu.rows[i]
      if not row then row=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate");row:SetScript("OnClick",function(self)p.selectedProfession=self.value;p.profession:SetText(ns.Text(self.label).."  v");menu:Hide();p.list:SetVerticalScroll(0);p.render()end);menu.rows[i]=row end
      row.value=entry.value;row.label=entry.label;row:SetText(ns.Text(entry.label));row:ClearAllPoints();row:SetPoint("TOPLEFT",4,-4-(i-1)*28);row:SetSize(222,26);row:Show()
    end
    for i=#options+1,#menu.rows do menu.rows[i]:Hide()end;menu:Show()
  end)
  p.hint=h.label(p,"",0,-34,500,"GameFontHighlight");fontSize(p.hint,13)
  p.info=CreateFrame("Button",nil,p);p.info:SetPoint("TOPLEFT",0,-30);p.info:SetSize(500,24)
  p.info:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine("Catalogue de la guilde",1,.82,.35);GameTooltip:AddLine(ns.RecipeCatalogStatus or "Ouvre tes métiers puis clique sur Synchroniser.",1,1,1,true);GameTooltip:AddLine("Les relevés reçus restent en mémoire. Ils ne garantissent pas la disponibilité des artisans.",.75,.8,.9,true);GameTooltip:Show()end end)
  p.info:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  p.objectHeading=h.label(p,"Objet à commander",44,-62,350,"GameFontNormal");fontSize(p.objectHeading,14)
  p.artisanHeading=h.label(p,"Artisans",350,-62,200,"GameFontNormal");fontSize(p.artisanHeading,14)
  p.list=h.scroll(p,"DeliriumBankRecipeCatalog",-86,300)
  p.empty=h.label(p,"Aucun objet trouvé. Modifie la recherche ou synchronise les recettes de la guilde.",10,-102,450,"GameFontHighlight")
  local rendering=false
  function p.render()
    if not p:IsShown()or rendering then return end;rendering=true
    local recipes=ns.GuildRecipeCatalog(p.search:GetText(),p.selectedProfession,p.materials);local entries={};local profession;local total=0;local artisans={}
    p.objectHeading:SetText(p.materials and "Composant à demander"or "Objet à commander");p.artisanHeading:SetText(p.materials and "Utilisation"or "Artisans")
    for _,r in ipairs(recipes)do
      if r.profession~=profession then profession=r.profession;entries[#entries+1]={heading=profession,top=total,height=30};total=total+30 end
      entries[#entries+1]={recipe=r,top=total,height=52};total=total+52
      for _,name in ipairs(r.artisans)do artisans[name]=true end
    end
    local count=0;for _ in pairs(artisans)do count=count+1 end
    p.hint:SetText(#recipes..(p.materials and " composant(s) par métier · Recettes relevées"or(" objet(s) · "..count.." artisan(s) · Survoler pour le détail")))
    p.empty:SetShown(#recipes==0);p.list.content:SetHeight(math.max(40,total))
    local maximum=math.max(0,total-p.list:GetHeight());local offset=math.min(p.list:GetVerticalScroll(),maximum)
    if offset~=p.list:GetVerticalScroll()then p.list:SetVerticalScroll(offset)end
    local used=0;local w=p.list.content:GetWidth();local divider=math.floor(w*.59)
    p.artisanHeading:ClearAllPoints();p.artisanHeading:SetPoint("TOPLEFT",divider+10,-62);p.artisanHeading:SetWidth(w-divider-14)
    p.objectHeading:SetWidth(divider-48)
    for index,entry in ipairs(entries)do
      if entry.top+entry.height>offset and entry.top<offset+p.list:GetHeight()then
        used=used+1;local row=p.rows[used]
        if not row then
          row=CreateFrame("Button",nil,p.list.content);row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
          row.background=row:CreateTexture(nil,"BACKGROUND");row.background:SetAllPoints()
          row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("TOPLEFT",6,-9);row.icon:SetSize(32,32)
          row.name=h.label(row,"",46,-8,350,"GameFontHighlight");fontSize(row.name,14)
          row.artisans=h.label(row,"",350,-8,200,"GameFontHighlight");fontSize(row.artisans,13)
          row:SetScript("OnClick",function(self)if self.recipe and not self.recipe.heading then choose(self.recipe)end end)
          row:SetScript("OnEnter",function(self)
            if self.recipe and self.recipe.itemID and GameTooltip then
              GameTooltip:SetOwner(self,"ANCHOR_RIGHT");pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..self.recipe.itemID)
              GameTooltip:AddLine(" ");GameTooltip:AddLine((self.recipe.material and "Composant · "or "Artisans · ")..ns.Text(self.recipe.profession),1,.82,.35)
              for _,name in ipairs(self.recipe.artisans)do GameTooltip:AddLine(ns.Text(name),1,1,1)end
              GameTooltip:AddLine(self.recipe.material and "Cliquer pour préparer une demande de composants"or "Cliquer pour préparer une commande",.35,.85,1);GameTooltip:Show()
            end
          end)
          row:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end);p.rows[used]=row
        end
        local r=entry.recipe or entry;row.recipe=r;row:SetSize(w,entry.height-2);row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-entry.top)
        row.name:ClearAllPoints();row.name:SetPoint("TOPLEFT",r.heading and 10 or 46,r.heading and -6 or -8);row.name:SetWidth(r.heading and w-20 or divider-50);row.name:SetHeight(r.heading and 20 or 36)
        row.artisans:ClearAllPoints();row.artisans:SetPoint("TOPLEFT",divider+10,-8);row.artisans:SetWidth(w-divider-16);row.artisans:SetHeight(36)
        row.icon:SetShown(not r.heading);row.artisans:SetShown(not r.heading)
        if r.heading then
          row.background:SetColorTexture(.16,.18,.23,1);row.name:SetText("— "..ns.Text(r.heading));row.name:SetTextColor(1,.82,.35)
        else
          local shade=index%2==0 and .09 or .055;row.background:SetColorTexture(shade,shade+.015,shade+.025,.95)
          local fn=C_Item and C_Item.GetItemIconByID or GetItemIcon;local ok,texture;if fn then ok,texture=pcall(fn,r.itemID)end
          row.icon:SetTexture(ok and texture or 134400);row.name:SetText(ns.Text(r.name));row.name:SetTextColor(1,1,1)
          local uses=0;for _ in pairs(r.uses or{})do uses=uses+1 end
          row.artisans:SetText(r.material and(uses.." recette(s)")or(ns.Text(r.artisans[1]or "")..(#r.artisans>1 and "  (+"..(#r.artisans-1)..")"or "")));row.artisans:SetTextColor(.75,.88,1)
        end
        row:Show()
      end
    end
    for i=used+1,#p.rows do p.rows[i]:Hide()end;rendering=false
  end
  p.search:SetScript("OnTextChanged",function()p.list:SetVerticalScroll(0);p.render()end)
  ns.SearchClear(p.search)
  p.list:EnableMouseWheel(true);p.list:SetScript("OnMouseWheel",function(self,delta)local max=math.max(0,self.content:GetHeight()-self:GetHeight());self:SetVerticalScroll(math.max(0,math.min(max,self:GetVerticalScroll()-delta*52)));p.render()end)
  p.list:HookScript("OnVerticalScroll",p.render)
  p:SetScript("OnHide",function()menu:Hide()end)
  function p.layout(width,height)
    p:SetSize(width,height);local filterW=math.min(230,math.floor(width*.40));p.search:SetWidth(width-filterW-30)
    p.profession:ClearAllPoints();p.profession:SetPoint("TOPLEFT",width-filterW-6,0);p.profession:SetWidth(filterW)
    p.hint:SetWidth(width);p.info:SetWidth(width);p.empty:SetWidth(width-32)
    p.list:SetSize(width-24,math.max(40,height-92));p.list.content:SetWidth(width-30);p.render()
  end
  p:Hide();ns.RefreshRecipeCatalog=p.render;return p
end
