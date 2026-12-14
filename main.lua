-- SoloRaidTargetIcons (community-extended build)
-- Original addon: https://github.com/refaim/SoloRaidTargetIcons (MIT, refaim)
--
-- Enables placing raid target icons through the default Blizzard UI while
-- playing solo (and locally as a non-lead member in a party or raid) using
-- whichever compatible client DLL mod is available:
--
--   nampower (brues-code fork, v4.6.1+)  https://github.com/brues-code/nampower
--       Client-local raid marker table (SetLocalRaidTargetIndex / GetRaidTargets).
--       Works solo AND as a non-lead member in party/raid.
--   SuperWoW                             https://github.com/balakethelock/SuperWoW/wiki
--       SetRaidTarget(unit, index, true) client-local flag + mark1..mark8 tokens.
--       Works solo AND as a non-lead member in party/raid.
--   ClassicAPI (v1.24.2+)                https://github.com/brues-code/ClassicAPI
--       Backports solo client-local SetRaidTarget(unit, index), CanBeRaidTarget(unit),
--       and mark1..mark8 unit tokens. Works solo (auto-clears on group join/leave).
--   UnitXP_SP3                           https://codeberg.org/konaka/UnitXP_SP3/wiki
--       Optional. Powers /srti next [order] and /srti prev [order] via
--       UnitXP("target", "nextMarkedEnemyInCycle" / "previousMarkedEnemyInCycle").

SoloRaidTargetIcons = SoloRaidTargetIcons or {}
local SRTI = SoloRaidTargetIcons

SRTI.traceEnabled = SRTI.traceEnabled or false

-- Key binding labels (used by Bindings.xml)
BINDING_HEADER_SOLORAIDTARGETICONS = "SoloRaidTargetIcons"
BINDING_NAME_SRTI_NEXT_MARK = "Target Next Marked Enemy"
BINDING_NAME_SRTI_PREV_MARK = "Target Previous Marked Enemy"
BINDING_NAME_SRTI_MARK_NEXT = "Mark Mouseover/Target (Next Free Icon)"
BINDING_NAME_SRTI_CLEAR_MARKS = "Clear All Local Marks"

local MARK_NAMES = {
	[1] = "Star",
	[2] = "Circle",
	[3] = "Diamond",
	[4] = "Triangle",
	[5] = "Moon",
	[6] = "Square",
	[7] = "Cross",
	[8] = "Skull",
}

local DEFAULT_CYCLE_ORDER = "87654321"
local RAID_TARGET_SHEET = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local function GetMarkIconMarkup(markIdx)
	if not CLASSIC_API_VERSION or not markIdx or markIdx < 1 or markIdx > 8 then
		return ""
	end
	local idx = markIdx - 1
	local left = math.mod(idx, 4) * 64
	local top = math.floor(idx / 4) * 64
	return "|T" .. RAID_TARGET_SHEET .. ":14:14:0:0:256:256:" .. left .. ":" .. (left + 64) .. ":" .. top .. ":" .. (top + 64) .. "|t "
end

-- ---------------------------------------------------------------------
-- Chat & debug trace helpers
-- ---------------------------------------------------------------------

local function Print(msg)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff40c0ffSoloRaidTargetIcons|r: " .. tostring(msg))
	end
end

local function Trace(msg)
	if SRTI.traceEnabled and DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff88ddff[SRTI Trace]|r " .. tostring(msg))
	end
end

local function Trim(s)
	if type(s) ~= "string" then
		return ""
	end
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

-- ---------------------------------------------------------------------
-- Client DLL mod detection (refreshed at PLAYER_LOGIN)
-- ---------------------------------------------------------------------

local modState = {
	nampower = false,
	superwow = false,
	classicapi = false,
	unitxp = false,
}

local function RefreshModDetection()
	modState.nampower = (type(SetLocalRaidTargetIndex) == "function") and (type(GetRaidTargets) == "function")
	modState.superwow = (SUPERWOW_VERSION ~= nil)
	modState.classicapi = (CLASSIC_API_VERSION ~= nil)
	if type(UnitXP) == "function" then
		local ok = pcall(UnitXP, "nop", "nop")
		modState.unitxp = (ok == true)
	else
		modState.unitxp = false
	end
end

RefreshModDetection()

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
	RefreshModDetection()
	Trace("PLAYER_LOGIN mod refresh complete")
end)

function SRTI.IsSuperWoWLoaded()
	return SUPERWOW_VERSION ~= nil
end

function SRTI.IsBruesNampowerLoaded()
	return type(SetLocalRaidTargetIndex) == "function" and type(GetRaidTargets) == "function"
end

function SRTI.IsNampowerLocalMarkingEnabled()
	-- SetLocalRaidTargetIndex works directly regardless of NP_EnableLocalSetRaidTarget
	-- (that CVar only controls whether stock SetRaidTarget falls back to local solo).
	return SRTI.IsBruesNampowerLoaded()
end

function SRTI.IsClassicAPILoaded()
	return CLASSIC_API_VERSION ~= nil
end

function SRTI.IsUnitXPLoaded()
	if type(UnitXP) ~= "function" then
		return false
	end
	local ok = pcall(UnitXP, "nop", "nop")
	return ok == true
end

function SRTI.HasMarkUnitTokens()
	return SRTI.IsBruesNampowerLoaded() or SRTI.IsSuperWoWLoaded() or SRTI.IsClassicAPILoaded()
end

-- ---------------------------------------------------------------------
-- Group / permission / backend helpers
-- ---------------------------------------------------------------------

local function IsPlayerInPartyOrRaid()
	return (GetNumPartyMembers() > 0) or (GetNumRaidMembers() > 0)
end

local function CanSetServerMarks()
	if GetNumRaidMembers() > 0 then
		return (IsRaidLeader() == 1) or (IsRaidOfficer() == 1)
	elseif GetNumPartyMembers() > 0 then
		return (IsPartyLeader() == 1)
	end
	return false
end

-- Returns the active local-marking backend name for the current group state:
--   Solo:              "nampower" -> "superwow" -> "classicapi"
--   Non-lead in group: "nampower" -> "superwow"
-- (ClassicAPI's SetRaidTarget is server-side when in a party/raid.)
local function GetLocalBackend(inGroup)
	if SRTI.IsBruesNampowerLoaded() then
		return "nampower"
	end
	if SRTI.IsSuperWoWLoaded() then
		return "superwow"
	end
	if (not inGroup) and SRTI.IsClassicAPILoaded() then
		return "classicapi"
	end
	return nil
end

function SRTI.GetActiveBackend()
	if CanSetServerMarks() then
		return "server"
	end
	return GetLocalBackend(IsPlayerInPartyOrRaid())
end

local function CanMarkUnit(unit)
	if not unit or not UnitExists(unit) then
		return false
	end
	if type(CanBeRaidTarget) == "function" then
		return CanBeRaidTarget(unit) and true or false
	end
	-- Cross-faction safe fallback: only disallow hostile enemy players.
	if UnitIsPlayer(unit) and UnitIsEnemy("player", unit) then
		return false
	end
	return true
end

local function ResolveUnitGUID(unit)
	if not unit then
		return nil
	end
	if type(GetUnitGUID) == "function" then
		return GetUnitGUID(unit)
	end
	if type(UnitGUID) == "function" then
		return UnitGUID(unit)
	end
	if type(UnitExists) == "function" then
		local exists, guid = UnitExists(unit)
		if exists then
			return guid
		end
	end
	return nil
end

local function GetLocalMarkIndex(unit)
	local guid = ResolveUnitGUID(unit)
	if not guid then
		return nil
	end
	if type(GetRaidTargets) ~= "function" then
		return nil
	end
	local marks = GetRaidTargets()
	if type(marks) ~= "table" then
		return nil
	end
	for i = 1, 8 do
		if marks[i] == guid then
			return i
		end
	end
	return nil
end

local function GetCurrentMarkIndex(unit, backend)
	if backend == "nampower" then
		return GetLocalMarkIndex(unit)
	end
	return GetRaidTargetIndex(unit)
end

-- ---------------------------------------------------------------------
-- Core hooks: UnitPopup_HideButtons + SetRaidTargetIcon
-- ---------------------------------------------------------------------

-- Show all RAID_TARGET_* entries (both the "RAID_TARGET_ICON" submenu on
-- self/player/party/raid/pet/focus menus and the direct "RAID_TARGET_1..8" /
-- "RAID_TARGET_NONE" list on NPC menus) without monkey-patching
-- GetNumPartyMembers or IsPartyLeader.
-- Supports both Turtle WoW's per-level UnitPopupShown[UIDROPDOWNMENU_MENU_LEVEL]
-- layout and stock 1.12.1's flat UnitPopupShown layout.
local function OnUnitPopupHideButtons()
	if CanSetServerMarks() then
		return
	end
	local backend = GetLocalBackend(IsPlayerInPartyOrRaid())
	if not backend then
		return
	end
	if not UnitPopupShown or not UnitPopupMenus then
		return
	end
	local shownFlags = UnitPopupShown[UIDROPDOWNMENU_MENU_LEVEL]
	if type(shownFlags) ~= "table" then
		shownFlags = UnitPopupShown
	end
	local dropdown = UIDROPDOWNMENU_INIT_MENU and getglobal(UIDROPDOWNMENU_INIT_MENU)
	if not dropdown or not dropdown.which then
		return
	end
	local unit = dropdown.unit or ((dropdown.which == "SELF") and "player" or "target")
	if not CanMarkUnit(unit) then
		return
	end
	local menu = UnitPopupMenus[dropdown.which]
	if not menu then
		return
	end
	local unhidden = 0
	for index = 1, table.getn(menu) do
		local value = menu[index]
		if type(value) == "string" and string.sub(value, 1, 12) == "RAID_TARGET_" then
			shownFlags[index] = 1
			unhidden = unhidden + 1
		end
	end
	if unhidden > 0 then
		Trace("UnitPopup enabled " .. unhidden .. " RAID_TARGET_* entries for unit=" .. tostring(unit) .. " menu=" .. tostring(dropdown.which) .. " backend=" .. backend)
	end
end

if type(hooksecurefunc) == "function" then
	hooksecurefunc("UnitPopup_HideButtons", OnUnitPopupHideButtons)
else
	local Blizzard_UnitPopup_HideButtons = UnitPopup_HideButtons
	UnitPopup_HideButtons = function()
		Blizzard_UnitPopup_HideButtons()
		OnUnitPopupHideButtons()
	end
end

local Blizzard_SetRaidTargetIcon = SetRaidTargetIcon
SetRaidTargetIcon = function(unit, index)
	if not unit then
		return
	end
	local idx = tonumber(index)
	if not idx or idx < 0 or idx > 8 then
		return
	end
	idx = math.floor(idx)

	if CanSetServerMarks() then
		Trace("SetRaidTargetIcon unit=" .. tostring(unit) .. " idx=" .. idx .. " backend=server")
		if type(Blizzard_SetRaidTargetIcon) == "function" then
			Blizzard_SetRaidTargetIcon(unit, idx)
		else
			local cur = GetRaidTargetIndex(unit)
			SetRaidTarget(unit, (idx > 0 and cur == idx) and 0 or idx)
		end
		return
	end

	local backend = GetLocalBackend(IsPlayerInPartyOrRaid())
	if not backend then
		Trace("SetRaidTargetIcon unit=" .. tostring(unit) .. " idx=" .. idx .. " backend=none")
		if type(Blizzard_SetRaidTargetIcon) == "function" then
			Blizzard_SetRaidTargetIcon(unit, idx)
		end
		return
	end

	local cur_index = GetCurrentMarkIndex(unit, backend)
	local new_index = idx
	if idx > 0 and cur_index and cur_index == idx then
		new_index = 0
	end

	Trace("SetRaidTargetIcon unit=" .. tostring(unit) .. " req=" .. idx .. " cur=" .. tostring(cur_index) .. " new=" .. new_index .. " backend=" .. backend)

	if backend == "nampower" then
		SetLocalRaidTargetIndex(unit, new_index)
	elseif backend == "superwow" then
		SetRaidTarget(unit, new_index, true)
	elseif backend == "classicapi" then
		SetRaidTarget(unit, new_index)
	end
end

-- ---------------------------------------------------------------------
-- Utility actions: cycle, quick-mark, target, clear, list
-- ---------------------------------------------------------------------

local function SanitizeOrder(order)
	if type(order) ~= "string" or order == "" then
		return nil
	end
	local cleaned = string.gsub(order, "[^1-8]", "")
	if cleaned == "" then
		return nil
	end
	return cleaned
end

local function CycleMarkedTargetFallback(direction, orderStr)
	if not SRTI.HasMarkUnitTokens() then
		return false
	end
	local seq = SanitizeOrder(orderStr) or DEFAULT_CYCLE_ORDER
	local len = string.len(seq)
	if len == 0 then
		return false
	end

	local backend = GetLocalBackend(IsPlayerInPartyOrRaid())
	local curMark = nil
	if UnitExists("target") then
		if CanSetServerMarks() then
			curMark = GetRaidTargetIndex("target")
		else
			curMark = GetCurrentMarkIndex("target", backend)
		end
	end

	local startPos = 0
	if curMark then
		local curChar = tostring(curMark)
		for i = 1, len do
			if string.sub(seq, i, i) == curChar then
				startPos = i
				break
			end
		end
	end

	local step = (direction == "prev") and -1 or 1
	for offset = 1, len do
		local pos
		if startPos == 0 then
			pos = (direction == "prev") and (len - offset + 1) or offset
		else
			pos = math.mod(startPos - 1 + (offset * step) + len * 2, len) + 1
		end
		local markIdx = tonumber(string.sub(seq, pos, pos))
		if markIdx then
			local tok = "mark" .. markIdx
			if UnitExists(tok) and (not UnitIsDead(tok)) and UnitCanAttack("player", tok) then
				TargetUnit(tok)
				Trace("Cycle fallback targeted " .. tok .. " (" .. tostring(UnitName(tok)) .. ")")
				return true
			end
		end
	end
	return false
end

function SRTI.CycleMarkedTarget(direction, order)
	local cleanOrder = SanitizeOrder(order)
	if SRTI.IsUnitXPLoaded() then
		local mode = (direction == "prev") and "previousMarkedEnemyInCycle" or "nextMarkedEnemyInCycle"
		local found
		if cleanOrder then
			found = UnitXP("target", mode, cleanOrder)
		else
			found = UnitXP("target", mode)
		end
		Trace("UnitXP " .. mode .. " order=" .. tostring(cleanOrder or "default") .. " found=" .. tostring(found))
		if not found then
			Print("No marked enemies in range.")
		end
		return found and true or false
	end

	if SRTI.HasMarkUnitTokens() then
		local found = CycleMarkedTargetFallback(direction, cleanOrder)
		if not found then
			Print("No marked enemies found.")
		end
		return found
	end

	Print("Mark cycling requires UnitXP_SP3, nampower, SuperWoW, or ClassicAPI.")
	return false
end

local function IsMarkOccupiedByAliveUnit(markIdx)
	if SRTI.IsBruesNampowerLoaded() and (not CanSetServerMarks()) then
		local marks = GetRaidTargets()
		if type(marks) == "table" and marks[markIdx] then
			local guid = marks[markIdx]
			if UnitExists(guid) and (not UnitIsDead(guid)) then
				return true
			end
		end
		return false
	end
	if SRTI.HasMarkUnitTokens() then
		local tok = "mark" .. markIdx
		if UnitExists(tok) and (not UnitIsDead(tok)) then
			return true
		end
	end
	return false
end

function SRTI.FindNextFreeMark()
	for i = 8, 1, -1 do
		if not IsMarkOccupiedByAliveUnit(i) then
			return i
		end
	end
	return 8
end

function SRTI.MarkUnit(unit, indexOrMode)
	local targetUnit = unit
	if not targetUnit then
		if UnitExists("mouseover") then
			targetUnit = "mouseover"
		elseif UnitExists("target") then
			targetUnit = "target"
		elseif SRTI.IsClassicAPILoaded() and UnitExists("softenemy") then
			targetUnit = "softenemy"
		end
	end
	if not targetUnit or not UnitExists(targetUnit) then
		Print("No valid mouseover, target, or soft-enemy unit to mark.")
		return false
	end
	if not CanMarkUnit(targetUnit) then
		Print("Cannot place a raid target icon on this unit.")
		return false
	end

	local chosen
	if indexOrMode == nil or indexOrMode == "" or indexOrMode == "next" then
		chosen = SRTI.FindNextFreeMark()
	else
		chosen = tonumber(indexOrMode)
		if not chosen or chosen < 0 or chosen > 8 then
			Print("Mark index must be 0-8 or 'next'.")
			return false
		end
		chosen = math.floor(chosen)
	end

	SetRaidTargetIcon(targetUnit, chosen)
	return true
end

function SRTI.TargetMark(index)
	local idx = tonumber(index)
	if not idx or idx < 1 or idx > 8 then
		Print("Usage: /srti target <1-8>")
		return false
	end
	idx = math.floor(idx)
	if not SRTI.HasMarkUnitTokens() then
		Print("Direct mark targeting requires nampower, SuperWoW, or ClassicAPI.")
		return false
	end
	local tok = "mark" .. idx
	if UnitExists(tok) then
		TargetUnit(tok)
		Trace("Targeted " .. tok .. " (" .. tostring(UnitName(tok)) .. ")")
		return true
	end
	Print("No unit found with mark " .. idx .. " (" .. MARK_NAMES[idx] .. ").")
	return false
end

function SRTI.ClearAllLocalMarks()
	local cleared = 0
	if CanSetServerMarks() then
		if SRTI.HasMarkUnitTokens() then
			for i = 1, 8 do
				local tok = "mark" .. i
				if UnitExists(tok) then
					SetRaidTarget(tok, 0)
					cleared = cleared + 1
				end
			end
			Print("Cleared " .. cleared .. " server mark(s).")
		else
			Print("Clearing all marks requires nampower, SuperWoW, or ClassicAPI.")
		end
		return cleared
	end

	local backend = GetLocalBackend(IsPlayerInPartyOrRaid())
	if not backend then
		Print("No local-marking backend detected.")
		return 0
	end

	if backend == "nampower" then
		local marks = GetRaidTargets()
		if type(marks) == "table" then
			for i = 1, 8 do
				if marks[i] then
					SetLocalRaidTargetIndex(marks[i], 0)
					cleared = cleared + 1
				end
			end
		end
	elseif backend == "superwow" then
		for i = 1, 8 do
			local tok = "mark" .. i
			if UnitExists(tok) then
				SetRaidTarget(tok, 0, true)
				cleared = cleared + 1
			end
		end
	elseif backend == "classicapi" then
		for i = 1, 8 do
			local tok = "mark" .. i
			if UnitExists(tok) then
				SetRaidTarget(tok, 0)
				cleared = cleared + 1
			end
		end
	end

	Trace("Cleared " .. cleared .. " local mark(s) via " .. backend)
	Print("Cleared " .. cleared .. " local mark(s).")
	return cleared
end

function SRTI.ListMarks()
	local foundAny = false
	local useNpTable = SRTI.IsBruesNampowerLoaded() and (not CanSetServerMarks())
	local npMarks = useNpTable and GetRaidTargets() or nil

	for i = 8, 1, -1 do
		local unitTok = nil
		if useNpTable and type(npMarks) == "table" and npMarks[i] then
			unitTok = npMarks[i]
		elseif SRTI.HasMarkUnitTokens() and UnitExists("mark" .. i) then
			unitTok = "mark" .. i
		end
		if unitTok then
			local name = UnitName(unitTok) or tostring(unitTok)
			local status = (UnitExists(unitTok) and UnitIsDead(unitTok)) and " |cff888888(dead)|r" or ""
			Print(GetMarkIconMarkup(i) .. i .. " (" .. MARK_NAMES[i] .. "): " .. name .. status)
			foundAny = true
		end
	end

	if not foundAny then
		Print("No active marks found.")
	end
end

function SRTI.ToggleTrace()
	SRTI.traceEnabled = not SRTI.traceEnabled
	Print("Debug trace: " .. (SRTI.traceEnabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
end

-- ---------------------------------------------------------------------
-- Status & slash commands
-- ---------------------------------------------------------------------

local function StatusLine(name, loaded, extra)
	local state = loaded and "|cff00ff00loaded|r" or "|cffff0000not loaded|r"
	Print(name .. ": " .. state .. (extra and (" " .. extra) or ""))
end

local function FormatClassicAPIVersion()
	if not CLASSIC_API_VERSION then
		return ""
	end
	local v = tonumber(CLASSIC_API_VERSION)
	if not v then
		return "(" .. tostring(CLASSIC_API_VERSION) .. ")"
	end
	if v == 99999999 then
		return "(dev build)"
	end
	local major = math.floor(v / 10000)
	local minor = math.floor(math.mod(v, 10000) / 100)
	local patch = math.mod(v, 100)
	return "(v" .. major .. "." .. minor .. "." .. patch .. ")"
end

local function PrintStatus()
	local npLoaded = SRTI.IsBruesNampowerLoaded()
	local swLoaded = SRTI.IsSuperWoWLoaded()
	local capiLoaded = SRTI.IsClassicAPILoaded()
	local xpLoaded = SRTI.IsUnitXPLoaded()

	local active = SRTI.GetActiveBackend()
	local activeLabel
	if active == "server" then
		activeLabel = "|cff00ff00server (party/raid lead/assist)|r"
	elseif active then
		activeLabel = "|cff00ff00" .. active .. " (local)|r"
	else
		activeLabel = "|cffff0000none|r"
	end
	Print("Active backend: " .. activeLabel)

	local npExtra = "(priority #1; solo & non-lead)"
	if npLoaded and type(GetNampowerVersion) == "function" then
		local maj, min, pat = GetNampowerVersion()
		npExtra = "(v" .. tostring(maj) .. "." .. tostring(min) .. "." .. tostring(pat) .. "; priority #1; solo & non-lead)"
	end
	if npLoaded and type(GetCVar) == "function" and GetCVar("NP_EnableLocalSetRaidTarget") == "0" then
		npExtra = npExtra .. " |cffffaa00[NP_EnableLocalSetRaidTarget=0; SetLocalRaidTargetIndex still active]|r"
	end
	StatusLine("nampower (brues-code)", npLoaded, npExtra)

	local swExtra = swLoaded and ("(v" .. tostring(SUPERWOW_VERSION) .. "; priority #2; solo & non-lead)") or "(priority #2; solo & non-lead)"
	StatusLine("SuperWoW", swLoaded, swExtra)

	local capiExtra = capiLoaded and (FormatClassicAPIVersion() .. " (priority #3; solo local + CanBeRaidTarget)") or "(priority #3; solo local + CanBeRaidTarget)"
	StatusLine("ClassicAPI", capiLoaded, capiExtra)

	StatusLine("UnitXP_SP3", xpLoaded, xpLoaded and "(powers /srti next|prev [order])" or "(optional; fallback uses mark8..1)")

	if not active then
		Print("|cffff0000No local-marking backend detected.|r Install brues-code nampower (v4.6.1+), SuperWoW, or ClassicAPI.")
	end
	Print("Commands: /srti [status | next [order] | prev [order] | mark [0-8|next] | target <1-8> | clear | list | trace]")
end

SLASH_SOLORAIDTARGETICONS1 = "/srti"
SlashCmdList["SOLORAIDTARGETICONS"] = function(msg)
	local trimmed = Trim(msg)
	local _, _, cmd, rest = string.find(trimmed, "^(%S+)%s*(.*)$")
	cmd = string.lower(cmd or "")
	rest = Trim(rest)

	if cmd == "next" then
		SRTI.CycleMarkedTarget("next", rest)
	elseif cmd == "prev" or cmd == "previous" then
		SRTI.CycleMarkedTarget("prev", rest)
	elseif cmd == "mark" then
		SRTI.MarkUnit(nil, rest)
	elseif cmd == "target" then
		SRTI.TargetMark(rest)
	elseif cmd == "clear" then
		SRTI.ClearAllLocalMarks()
	elseif cmd == "list" then
		SRTI.ListMarks()
	elseif cmd == "trace" then
		SRTI.ToggleTrace()
	else
		PrintStatus()
	end
end
