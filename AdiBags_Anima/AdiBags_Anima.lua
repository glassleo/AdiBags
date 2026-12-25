local AdiBags = LibStub("AceAddon-3.0"):GetAddon("AdiBags")
local animaFilter = AdiBags:RegisterFilter("Anima", 94)
animaFilter.uiName = "Anima";
animaFilter.uiDesc = "Puts Anima Items in their own section."

function animaFilter:Filter(slotData)
	local itemLink = C_Container.GetContainerItemLink(slotData.bag, slotData.slot)
	if itemLink and C_Item.IsAnimaItemByID(itemLink) then
		return "9199. Anima", "Sanctum"
	end
end