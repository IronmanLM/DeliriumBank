local _,ns=...
ns=ns or DeliriumBankAPI
function ns.SearchClear(edit)
  if edit.clearButton then return edit.clearButton end
  local b=CreateFrame("Button",nil,edit)
  b:SetSize(22,22);b:SetPoint("RIGHT",edit,"RIGHT",-2,0)
  b.text=b:CreateFontString(nil,"OVERLAY","GameFontNormalLarge");b.text:SetPoint("CENTER");b.text:SetText("×")
  if edit.SetTextInsets then edit:SetTextInsets(0,26,0,0)end
  b:SetScript("OnClick",function()edit:SetText("");edit:SetFocus()end)
  b:SetScript("OnEnter",function(self)if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:AddLine("Effacer la recherche");GameTooltip:Show()end end)
  b:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  edit:HookScript("OnTextChanged",function()b:SetShown(edit:GetText()~="")end)
  b:SetShown(edit:GetText()~="");edit.clearButton=b;return b
end
