-- ElixirStack
-- Which WoW Forever flasks and elixirs stack with each other.
--
-- Forever's rules (as far as anyone knows, Nov 2026):
--   * One flask at a time (confirmed). Flasks last through death.
--   * Flasks DO stack with elixirs, and there are no Battle/Guardian elixir slots (confirmed).
--   * Elixirs for DIFFERENT stats stack with each other (confirmed).
--   * Two elixirs for the SAME stat (Mongoose + Greater Agility) - classic rule says only one
--     counts. Not confirmed for Forever yet, so it's shown as "expected".
-- The addon also watches your own buffs: if drinking one elixir knocks another off, or two are
-- seen active together, it remembers that and shows "seen in your game" from then on.
--
-- Hover any flask/elixir for its stacking info, or /stack for the planner.

local ADDON_NAME = ...
local db
local IsSecret = issecretvalue or function() return false end

local function Print(msg) print("|cff66e0a0ElixirStack|r: " .. msg) end

------------------------------------------------------------------------
-- Data. tags = what it raises; two elixirs sharing a tag are expected not to stack.
-- group = buffs that are literally the same effect (confirmed to replace each other).
------------------------------------------------------------------------

local STAT_LABEL = {
	str = "Strength", agi = "Agility", int = "Intellect", spi = "Spirit", sta = "Stamina",
	sp = "spell damage (all schools)", shadow = "Shadow damage", nature = "Nature damage",
	holy = "Holy damage", frost = "Frost damage", fire = "Fire damage",
	heal = "healing", mp5 = "mana regen", hp5 = "health regen", maxhp = "max health",
	armor = "armor", ap = "attack power", shadowres = "Shadow resistance",
}

local ITEMS = {
	-- Flasks (2 hours, through death)
	{ "Flask of the Titans", "flask", "+1200 max health" },
	{ "Flask of Supreme Power", "flask", "+150 spell damage" },
	{ "Flask of Distilled Wisdom", "flask", "+2000 max mana" },
	{ "Flask of Chromatic Resistance", "flask", "+25 all resistances" },
	{ "Flask of Petrification", "flask", "Immune to damage, can't move or attack" },
	{ "Flask of Natural Accuracy", "flask", "+Stamina; +hit in Hyjal / Barrow Deeps" },
	{ "Flask of Natural Aggression", "flask", "+Stamina; +crit in Hyjal / Barrow Deeps" },
	{ "Flask of Natural Precision", "flask", "+Stamina; less dodge/parry in Hyjal / Barrow Deeps" },
	{ "Flask of Natural Swiftness", "flask", "+Stamina; +haste in Hyjal / Barrow Deeps" },
	-- Strength
	{ "Elixir of the Grizzly", "elixir", "+25 Strength, +2% crit", { "str" } },
	{ "Elixir of Greater Strength", "elixir", "+25 Strength", { "str" } },
	{ "Elixir of the Giants", "elixir", "+25 Strength", { "str" } },
	{ "Elixir of Ogre's Strength", "elixir", "+Strength", { "str" } },
	{ "Elixir of Lion's Strength", "elixir", "+Strength", { "str" } },
	{ "Elixir of Brute Force", "elixir", "+18 Strength, +18 Stamina", { "str", "sta" } },
	{ "Elixir of Ferocity", "elixir", "+18 Strength, +18 Agility", { "str", "agi" } },
	{ "Juju Power", "elixir", "+30 Strength", { "str" } },
	{ "R.O.I.D.S.", "elixir", "+25 Strength", { "str" } },
	-- Agility
	{ "Elixir of the Mongoose", "elixir", "+25 Agility, +2% crit", { "agi" } },
	{ "Elixir of Greater Agility", "elixir", "+25 Agility", { "agi" } },
	{ "Elixir of Agility", "elixir", "+Agility", { "agi" } },
	{ "Elixir of Lesser Agility", "elixir", "+Agility", { "agi" } },
	{ "Elixir of Minor Agility", "elixir", "+Agility", { "agi" } },
	{ "Elixir of Cunning", "elixir", "+25 Agility, +25 Intellect", { "agi", "int" } },
	{ "Ground Scorpok Assay", "elixir", "+25 Agility", { "agi" } },
	-- Intellect / Spirit
	{ "Elixir of the Owl", "elixir", "+25 Intellect, +2% crit", { "int" } },
	{ "Elixir of Greater Intellect", "elixir", "+25 Intellect", { "int" } },
	{ "Elixir of Wisdom", "elixir", "+Intellect", { "int" } },
	{ "Elixir of the Sages", "elixir", "+18 Intellect, +18 Spirit", { "int", "spi" } },
	{ "Juju Guile", "elixir", "+30 Intellect", { "int" } },
	{ "Cerebral Cortex Compound", "elixir", "+25 Intellect", { "int" } },
	{ "Elixir of Sages", "elixir", "+25 Spirit, +2% crit", { "spi" } },
	{ "Elixir of the Whale", "elixir", "+25 Spirit, +2% crit", { "spi" } },
	{ "Elixir of Greater Spirit", "elixir", "+18 Spirit", { "spi" } },
	{ "Gizzard Gum", "elixir", "+25 Spirit", { "spi" } },
	{ "Lung Juice Cocktail", "elixir", "+25 Stamina", { "sta" } },
	-- Spell damage / healing
	{ "Greater Arcane Elixir", "elixir", "+35 spell damage", { "sp" } },
	{ "Lesser Arcane Elixir", "elixir", "+15 spell damage", { "sp" } },
	{ "Arcane Elixir", "elixir", "+spell damage", { "sp" } },
	{ "Elixir of Shadow Power", "elixir", "+40 Shadow damage", { "shadow" } },
	{ "Elixir of Nature Power", "elixir", "+40 Nature damage", { "nature" } },
	{ "Elixir of Holy Power", "elixir", "+40 Holy damage", { "holy" } },
	{ "Elixir of Frost Power", "elixir", "+15 Frost damage", { "frost" } },
	{ "Elixir of Fire Power", "elixir", "+10 Fire damage", { "fire" } },
	{ "Elixir of Firepower", "elixir", "+Fire damage", { "fire" } },
	{ "Elixir of Greater Firepower", "elixir", "+Fire damage", { "fire" } },
	{ "Greater Cleric's Elixir", "elixir", "+40 healing", { "heal" } },
	-- Regen / defense
	{ "Greater Mageblood Elixir", "elixir", "20 mana / 5 sec", { "mp5" } },
	{ "Mageblood Elixir", "elixir", "12 mana / 5 sec", { "mp5" } },
	{ "Elixir of Wicked Regeneration", "elixir", "9 health + 10 mana / 5 sec", { "hp5", "mp5" } },
	{ "Major Troll's Blood Elixir", "elixir", "20 health / 5 sec", { "hp5" } },
	{ "Mighty Troll's Blood Elixir", "elixir", "+health regen", { "hp5" } },
	{ "Strong Troll's Blood Elixir", "elixir", "+health regen", { "hp5" } },
	{ "Elixir of the Phalanx", "elixir", "+400 max health, +500 armor", { "maxhp", "armor" } },
	{ "Elixir of Greater Fortitude", "elixir", "+400 max health", { "maxhp" } },
	{ "Elixir of Fortitude", "elixir", "+max health", { "maxhp" } },
	{ "Elixir of Minor Fortitude", "elixir", "+max health", { "maxhp" } },
	{ "Elixir of Greater Defense", "elixir", "+450 armor", { "armor" } },
	{ "Elixir of Superior Defense", "elixir", "+armor", { "armor" } },
	{ "Elixir of Defense", "elixir", "+armor", { "armor" } },
	{ "Elixir of Minor Defense", "elixir", "+armor", { "armor" } },
	{ "Gift of Arthas", "elixir", "+10 Shadow resistance, proc", { "shadowres" } },
	-- Attack power
	{ "Winterfall Firewater", "elixir", "+35 attack power", { "ap" }, "firewater" },
	{ "Distilled Firewater", "elixir", "+35 attack power", { "ap" }, "firewater" },
	{ "Juju Might", "elixir", "+40 attack power", { "ap" } },
	-- Utility (no stats - stack with everything)
	{ "Draught of Predatory Senses", "elixir", "Stealth detection", {} },
	{ "Elixir of Water Breathing", "elixir", "Water breathing", {} },
	{ "Elixir of Greater Water Breathing", "elixir", "Water breathing", {} },
	{ "Elixir of Detect Undead", "elixir", "Detect undead", {} },
	{ "Elixir of Detect Demon", "elixir", "Detect demons", {} },
	{ "Elixir of Demonslaying", "elixir", "+attack power vs demons", {} },
}

local BY_NAME = {} -- lowercase name / buff alias -> entry
local ENTRIES = {}
local function Alias(entry, s) if s and s ~= "" then BY_NAME[s:lower()] = BY_NAME[s:lower()] or entry end end
for _, row in ipairs(ITEMS) do
	local e = { name = row[1], kind = row[2], effect = row[3], tags = row[4] or {}, group = row[5] }
	ENTRIES[#ENTRIES + 1] = e
	Alias(e, e.name)
	-- buff names are often a shortened item name
	Alias(e, e.name:gsub("^Elixir of the ", ""):gsub("^Elixir of ", ""))
	Alias(e, e.name:gsub(" Elixir$", ""))
	Alias(e, e.name:gsub("^Flask of the ", ""):gsub("^Flask of ", ""))
end

local function Key(a, b)
	if a.name < b.name then return a.name .. "|" .. b.name end
	return b.name .. "|" .. a.name
end

local function SharedTags(a, b)
	local out = {}
	for _, t in ipairs(a.tags) do
		for _, u in ipairs(b.tags) do
			if t == u then out[#out + 1] = STAT_LABEL[t] or t end
		end
	end
	return out
end

-- Verdict for two items: stacks (bool), why (string), how sure ("confirmed"/"seen"/"expected")
local function Verdict(a, b)
	if a == b then return false, "same item - drinking it again just refreshes it", "confirmed" end
	local k = Key(a, b)
	if db and db.learned.conflict[k] then return false, "seen replacing each other in your game", "seen" end
	if db and db.learned.stack[k] then return true, "seen active together in your game", "seen" end
	if a.kind == "flask" and b.kind == "flask" then return false, "only one flask at a time", "confirmed" end
	if a.kind == "flask" or b.kind == "flask" then return true, "flasks stack with elixirs in Forever", "confirmed" end
	if a.group and a.group == b.group then return false, "same buff - one replaces the other", "confirmed" end
	local shared = SharedTags(a, b)
	if #shared > 0 then
		return false, "both raise " .. table.concat(shared, " and ") .. " - only one should count", "expected"
	end
	return true, "different stats", "confirmed"
end

local SURE_TEXT = {
	confirmed = "|cff888888(confirmed)|r",
	seen = "|cff66ccff(seen in your game)|r",
	expected = "|cffcc9944(expected - classic rule, not confirmed in Forever)|r",
}

------------------------------------------------------------------------
-- Bags
------------------------------------------------------------------------

local function BagCounts()
	local counts = {}
	local maxBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
	for bag = 0, maxBag do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.hyperlink then
				local name = info.hyperlink:match("%[(.-)%]")
				local e = name and BY_NAME[name:lower()]
				if e and e.name == name then counts[e] = (counts[e] or 0) + (info.stackCount or 1) end
			end
		end
	end
	return counts
end

------------------------------------------------------------------------
-- Watching your buffs (learning the real rules)
------------------------------------------------------------------------

local active = {}       -- entry -> expirationTime (0 = no expiry known)
local pendingItem       -- entry you just used, waiting for its buff to show up
local pendingAt = 0

local function ReadAuras()
	local now = {}
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return nil end
	for i = 1, 60 do
		local ok, a = pcall(get, "player", i, "HELPFUL")
		if not ok or not a then break end
		if IsSecret(a.name) then return nil end -- restricted right now; try later
		local e = a.name and (BY_NAME[a.name:lower()] or (db.learned.buffMap[a.name] and BY_NAME[db.learned.buffMap[a.name]:lower()]))
		if not e and pendingItem and GetTime() - pendingAt < 3 and not active[pendingItem] and a.name then
			-- A buff we don't recognize showed up right after you used a known item: that's its buff.
			local fresh = a.expirationTime and a.duration and a.duration > 0 and (a.expirationTime - GetTime()) > a.duration - 3
			if fresh then
				db.learned.buffMap[a.name] = pendingItem.name
				e = pendingItem
			end
		end
		if e then now[e] = a.expirationTime or 0 end
	end
	return now
end

local function UpdateAuras()
	if not db then return end
	local now = ReadAuras()
	if not now then return end
	local t = GetTime()
	local added, removed = {}, {}
	for e in pairs(now) do if not active[e] then added[#added + 1] = e end end
	for e, exp in pairs(active) do
		-- only count it as "knocked off" if it had more than 10 seconds left
		if not now[e] and (exp == 0 or exp - t > 10) then removed[#removed + 1] = e end
	end
	if #added > 0 and #removed > 0 then
		for _, a in ipairs(added) do
			for _, r in ipairs(removed) do
				if a ~= r then
					local k = Key(a, r)
					if not db.learned.conflict[k] then
						db.learned.conflict[k] = true
						db.learned.stack[k] = nil
						Print(("noted: %s replaced %s - they don't stack."):format(a.name, r.name))
					end
				end
			end
		end
	end
	-- Everything active at the same time obviously stacks.
	local list = {}
	for e in pairs(now) do list[#list + 1] = e end
	for i = 1, #list do
		for j = i + 1, #list do
			local k = Key(list[i], list[j])
			if not db.learned.stack[k] then
				db.learned.stack[k] = true
				db.learned.conflict[k] = nil
			end
		end
	end
	active = now
	if #added > 0 then pendingItem = nil end
end

-- Notice when you use a known consumable, so its buff name can be learned.
local function NoteUse(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local name = info and info.hyperlink and info.hyperlink:match("%[(.-)%]")
	local e = name and BY_NAME[name:lower()]
	if e and e.name == name then pendingItem, pendingAt = e, GetTime() end
end
if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", NoteUse) end

------------------------------------------------------------------------
-- Tooltips
------------------------------------------------------------------------

local expandTip, expandName -- the tooltip (and item) whose clash list Shift can expand

local function AddTooltipLines(tt, name)
	if not name or not db or db.noTooltip then return end
	local e = BY_NAME[name:lower()]
	if not e or e.name ~= name then return end
	tt:AddLine(" ")
	if e.kind == "flask" then
		tt:AddLine("ElixirStack: Flask", 0.4, 0.88, 0.63)
		tt:AddLine("Stacks with all elixirs and food. Only one flask at a time.", 1, 1, 1, true)
	else
		tt:AddLine("ElixirStack: Elixir" .. (#e.tags > 0 and (" (" .. table.concat((function()
			local o = {} for _, t in ipairs(e.tags) do o[#o + 1] = STAT_LABEL[t] or t end return o end)(), ", ") .. ")") or ""), 0.4, 0.88, 0.63)
		tt:AddLine("Stacks with your flask, food and elixirs for other stats.", 1, 1, 1, true)
		local clashes = {}
		for _, o in ipairs(ENTRIES) do
			if o ~= e and o.kind ~= "flask" then
				local ok, _, sure = Verdict(e, o)
				if not ok then clashes[#clashes + 1] = o.name .. (sure == "seen" and " *" or "") end
			end
		end
		if #clashes > 0 then
			local LIMIT = 6
			-- Remember that this tooltip has a list Shift can expand (see MODIFIER_STATE_CHANGED).
			if #clashes > LIMIT then expandTip, expandName = tt, name end
			if IsShiftKeyDown() or #clashes <= LIMIT then
				tt:AddLine("Doesn't stack with: " .. table.concat(clashes, ", "), 1, 0.45, 0.45, true)
			else
				local shown = {}
				for i = 1, LIMIT do shown[i] = clashes[i] end
				tt:AddLine("Doesn't stack with: " .. table.concat(shown, ", ") .. " +" .. (#clashes - LIMIT) .. " more", 1, 0.45, 0.45, true)
				tt:AddLine("Hold Shift to see all " .. #clashes, 0.6, 0.6, 0.6)
			end
		end
	end
	-- What's on you right now
	for o in pairs(active) do
		if o ~= e then
			local ok, why, sure = Verdict(e, o)
			if not ok then
				tt:AddLine(("Would replace your %s (%s)"):format(o.name, why), 1, 0.3, 0.3, true)
			end
		end
	end
	tt:Show()
end

local function HookTooltips()
	-- Forget the expandable tooltip as soon as it's cleared or hidden.
	for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tt and tt.HookScript then
			local function forget(self) if expandTip == self then expandTip, expandName = nil, nil end end
			pcall(tt.HookScript, tt, "OnTooltipCleared", forget)
			pcall(tt.HookScript, tt, "OnHide", forget)
		end
	end
	if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
			if tt ~= GameTooltip and tt ~= ItemRefTooltip and tt ~= ShoppingTooltip1 then return end
			local name = data and data.id and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(data.id)
			if not name and tt.GetItem then name = tt:GetItem() end
			if IsSecret(name) then return end
			AddTooltipLines(tt, name)
		end)
	elseif GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetItem", function(tt)
			local name = tt:GetItem()
			AddTooltipLines(tt, name)
		end)
	end
end

------------------------------------------------------------------------
-- Planner window
------------------------------------------------------------------------

local SECTIONS = {
	{ "Flasks", function(e) return e.kind == "flask" end },
	{ "Strength / Agility / Stamina", function(e) for _, t in ipairs(e.tags) do if t == "str" or t == "agi" or t == "sta" then return true end end end },
	{ "Intellect / Spirit", function(e) for _, t in ipairs(e.tags) do if t == "int" or t == "spi" then return true end end end },
	{ "Spell damage / healing", function(e) for _, t in ipairs(e.tags) do if t == "sp" or t == "shadow" or t == "nature" or t == "holy" or t == "frost" or t == "fire" or t == "heal" then return true end end end },
	{ "Regen / health / armor", function(e) for _, t in ipairs(e.tags) do if t == "mp5" or t == "hp5" or t == "maxhp" or t == "armor" or t == "shadowres" then return true end end end },
	{ "Attack power / other", function() return true end },
}

local win, listChild, rows = nil, nil, {}
local plan = {}           -- entry -> true
local onlyMine = false

local function PlanList()
	local out = {}
	for _, e in ipairs(ENTRIES) do if plan[e] then out[#out + 1] = e end end
	return out
end

local RefreshPlanner

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, listChild)
	r:SetSize(300, 20)
	r.check = r:CreateTexture(nil, "ARTWORK")
	r.check:SetSize(14, 14)
	r.check:SetPoint("LEFT", 4, 0)
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", r.check, "RIGHT", 6, 0)
	r.text:SetPoint("RIGHT", -40, 0)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(false)
	r.count = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	r.count:SetPoint("RIGHT", -4, 0)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r:SetScript("OnClick", function(self)
		if not self.entry then return end
		plan[self.entry] = not plan[self.entry] or nil
		RefreshPlanner()
	end)
	r:SetScript("OnEnter", function(self)
		if not self.entry then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.entry.name, 1, 0.82, 0)
		GameTooltip:AddLine(self.entry.effect, 1, 1, 1)
		GameTooltip:AddLine("Click to add to / remove from your plan", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", GameTooltip_Hide)
	rows[i] = r
	return r
end

RefreshPlanner = function()
	if not win or not win:IsShown() then return end
	local counts = BagCounts()
	-- conflict marks for planned items
	local planned = PlanList()
	local bad = {}
	for i = 1, #planned do
		for j = i + 1, #planned do
			local ok = Verdict(planned[i], planned[j])
			if not ok then bad[planned[i]] = true; bad[planned[j]] = true end
		end
	end

	local i, y = 0, 0
	local placed = {}
	for _, sec in ipairs(SECTIONS) do
		local any = false
		for _, e in ipairs(ENTRIES) do
			if not placed[e] and sec[2](e) and (not onlyMine or counts[e] or plan[e]) then
				if not any then
					any = true
					i = i + 1
					local r = Row(i)
					r.entry = nil
					r.check:Hide()
					r.text:SetFontObject("GameFontNormalSmall")
					r.text:SetText(sec[1])
					r.count:SetText("")
					r:EnableMouse(false)
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", 0, -y)
					r:Show()
					y = y + 20
				end
				placed[e] = true
				i = i + 1
				local r = Row(i)
				r.entry = e
				r.check:Show()
				r.check:SetTexture(plan[e] and "Interface\\Buttons\\UI-CheckBox-Check" or "Interface\\Buttons\\UI-CheckBox-Up")
				r.text:SetFontObject("GameFontHighlightSmall")
				local color = plan[e] and (bad[e] and "|cffff5050" or "|cff60ff60") or (active[e] and "|cff66ccff" or "")
				r.text:SetText(color .. e.name .. (active[e] and " (active)" or "") .. "|r")
				r.count:SetText(counts[e] and ("x" .. counts[e]) or "")
				r:EnableMouse(true)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -y)
				r:Show()
				y = y + 20
			else
				placed[e] = placed[e] or (sec[2](e) and onlyMine and not counts[e] and not plan[e]) or nil
			end
		end
	end
	for k = i + 1, #rows do rows[k]:Hide() end
	listChild:SetHeight(math.max(1, y))

	-- Verdict text
	local lines = {}
	if #planned == 0 then
		lines[1] = "|cff888888Tick flasks and elixirs on the left to check if they stack. \"Use my buffs\" fills in what you have active.|r"
	else
		local conflicts = 0
		for a = 1, #planned do
			for b = a + 1, #planned do
				local ok, why, sure = Verdict(planned[a], planned[b])
				if not ok then
					conflicts = conflicts + 1
					lines[#lines + 1] = ("|cffff5050X|r %s + %s: %s %s"):format(planned[a].name, planned[b].name, why, SURE_TEXT[sure])
				end
			end
		end
		table.insert(lines, 1, conflicts == 0
			and (#planned == 1 and "|cff888888Tick another one to compare.|r" or ("|cff60ff60All %d stack together.|r"):format(#planned))
			or ("|cffff5050%d conflict%s:|r"):format(conflicts, conflicts == 1 and "" or "s"))
		if conflicts == 0 and #planned > 1 then
			lines[#lines + 1] = "|cff888888Two elixirs for the same stat are the only thing to avoid - flasks always stack with elixirs.|r"
		end
	end
	win.result:SetText(table.concat(lines, "\n"))
	win.mine:SetText(onlyMine and "Show all" or "Only my bags")
end

local function CreateWindow()
	win = CreateFrame("Frame", "ElixirStackFrame", UIParent, "BasicFrameTemplateWithInset")
	win:SetSize(640, 460)
	win:SetPoint("CENTER")
	win:SetFrameStrata("HIGH")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	if win.TitleText then win.TitleText:SetText("ElixirStack - what stacks in Forever") end
	tinsert(UISpecialFrames, "ElixirStackFrame")

	local sf = CreateFrame("ScrollFrame", "ElixirStackScroll", win, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 12, -30)
	sf:SetSize(306, 382)
	listChild = CreateFrame("Frame", nil, sf)
	listChild:SetSize(300, 1)
	sf:SetScrollChild(listChild)

	local function Btn(text, w, fn)
		local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
		b:SetSize(w, 22); b:SetText(text); b:SetScript("OnClick", fn)
		return b
	end
	local useBuffs = Btn("Use my buffs", 100, function()
		wipe(plan)
		for e in pairs(active) do plan[e] = true end
		RefreshPlanner()
	end)
	useBuffs:SetPoint("BOTTOMLEFT", 12, 12)
	win.mine = Btn("Only my bags", 100, function() onlyMine = not onlyMine; RefreshPlanner() end)
	win.mine:SetPoint("LEFT", useBuffs, "RIGHT", 4, 0)
	local clear = Btn("Clear", 60, function() wipe(plan); RefreshPlanner() end)
	clear:SetPoint("LEFT", win.mine, "RIGHT", 4, 0)

	local head = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head:SetPoint("TOPLEFT", 346, -34)
	head:SetText("Your plan")
	win.result = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	win.result:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -8)
	win.result:SetPoint("RIGHT", -16, 0)
	win.result:SetJustifyH("LEFT")
	win.result:SetJustifyV("TOP")
	win.result:SetSpacing(3)

	local rules = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	rules:SetPoint("BOTTOMLEFT", 346, 44)
	rules:SetPoint("RIGHT", -16, 0)
	rules:SetJustifyH("LEFT")
	rules:SetSpacing(2)
	rules:SetText("Forever rules: one flask at a time; flasks stack with elixirs; no Battle/Guardian slots; elixirs for different stats stack. "
		.. "Two elixirs for the same stat: classic says only one counts - not yet confirmed. "
		.. "|cff66ccffBlue|r = learned from your own buffs.")

	win:SetScript("OnShow", RefreshPlanner)
	win:Hide()
end

------------------------------------------------------------------------
-- Events & slash
------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterUnitEvent("UNIT_AURA", "player")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("MODIFIER_STATE_CHANGED")
ev:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON_NAME then return end
		ElixirStackDB = ElixirStackDB or {}
		db = ElixirStackDB
		db.learned = db.learned or {}
		for _, k in ipairs({ "conflict", "stack", "buffMap" }) do db.learned[k] = db.learned[k] or {} end
		HookTooltips()
		return
	end
	if not db then return end
	if event == "MODIFIER_STATE_CHANGED" then
		-- Shift pressed/released: redraw the tooltip so the full list shows or hides right away -
		-- but ONLY when it's one of our elixir/flask tooltips with a "+N more" list. Redrawing any
		-- other tooltip (units, map pins) from addon code makes the game throw secret-value errors.
		if (arg1 == "LSHIFT" or arg1 == "RSHIFT") and expandTip == GameTooltip and GameTooltip:IsShown() and GameTooltip.RefreshData then
			local current = GameTooltip.GetItem and GameTooltip:GetItem()
			if current and not IsSecret(current) and current == expandName then
				pcall(GameTooltip.RefreshData, GameTooltip)
			else
				expandTip, expandName = nil, nil
			end
		end
		return
	end
	if event == "UNIT_AURA" or event == "PLAYER_ENTERING_WORLD" then
		UpdateAuras()
	end
	if win and win:IsShown() then RefreshPlanner() end
end)

SLASH_ELIXIRSTACK1 = "/stack"
SLASH_ELIXIRSTACK2 = "/elixirstack"
SlashCmdList.ELIXIRSTACK = function(msg)
	msg = strtrim(msg or "")
	local lower = msg:lower()
	if lower == "" then
		if not win then CreateWindow() end
		win:SetShown(not win:IsShown())
	elseif lower == "tooltip" then
		db.noTooltip = not db.noTooltip
		Print("tooltip lines " .. (db.noTooltip and "off." or "on."))
	elseif lower == "learned" then
		local n = 0
		for k in pairs(db.learned.conflict) do n = n + 1; Print("|cffff5050don't stack|r: " .. k:gsub("|", " + ")) end
		if n == 0 then Print("nothing learned yet that goes against the normal rules. Keep drinking!") end
	elseif lower == "forget" then
		db.learned = { conflict = {}, stack = {}, buffMap = {} }
		Print("forgot everything learned from your buffs.")
	elseif msg:find("%+") then
		-- /stack Elixir of the Mongoose + Elixir of Greater Agility
		local a, b = msg:match("^(.-)%s*%+%s*(.-)$")
		local ea, eb = a and BY_NAME[a:lower()], b and BY_NAME[b:lower()]
		if not ea or not eb then Print("I don't know " .. (not ea and ("\"" .. (a or "") .. "\"") or ("\"" .. (b or "") .. "\"")) .. ". Use the full item name.") return end
		local ok, why, sure = Verdict(ea, eb)
		Print(("%s + %s: %s - %s %s"):format(ea.name, eb.name, ok and "|cff60ff60stack|r" or "|cffff5050don't stack|r", why, SURE_TEXT[sure]))
	else
		Print("/stack - open the planner   /stack <item> + <item> - check two   /stack learned   /stack forget   /stack tooltip")
	end
end
