-- Adapted from Parallelism, copyright (c) 2026 Imsvale, MIT.
-- Upstream 7099a0122e26e87651ea72679b27c7a4936c39d7; see content/licenses/parallelism.txt.
local construction_react_util = ug_require "::/gui/construction/construction_react_util.tl"
local builtin = ug_require "::/gui/main/builtin.lua"
local shared = require "mrnickert_ultimate_metro::/gui/ulr_builder/shared.lua"
local geometry = require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local planner = require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"

local patch = {}

-- dev aid: tooltip calls about the same drag that count as holding it still (about a
-- second), see where the refused plan is logged
local HOLD_STILL_CALLS = 60

-- how often (ms) a tooltip call checks that the existing edges and nodes the preview
-- names are still there
local REFS_CHECK_MS = 250
-- A nearby building/track may change without removing any referenced entity.
-- Refresh visual plans periodically; runtime independently judges every build.
local PREVIEW_MAX_AGE_MS = 1000

-- dev experiment: a Selector in the road builder, to see the build click (it disables
-- the builder, see where it is added)


--------------------------------------------------------------------------------
-- preview

-- Planned proposals for the extra tracks of the drag in progress. Written when the
-- builder reports a new live proposal, read by the preview components.
local preview = {
	version = 0,
	count = 1,
	side = shared.SIDE_LEFT,
	spacing = nil,
	reverse = false,
	builder = shared.TRACK_BUILDER,
	signature = nil,
	proposals = {},
	-- per track, filled in by the preview components once the game has evaluated them
	costs = {},
	failed = {},
	-- town buildings the game reported in the way during this drag ({ construction,
	-- building }); the plan names those it still passes for removal, as the builder does
	-- for its own track. bulldozeVersion counts additions, to plan again after one.
	bulldoze = {},
	bulldozeKnown = {},
	bulldozeVersion = 0,
	plannedBulldozeVersion = 0,
	bulldozeList = {},
}

local function clearPreview()
	preview.signature, preview.plannedAt, preview.cacheHits = nil, nil, 0
	-- the drag is over: buildings it ran into are not in the way of the next one
	if #preview.bulldoze > 0 then
		preview.bulldoze = {}
		preview.bulldozeKnown = {}
		preview.bulldozeVersion = preview.bulldozeVersion + 1
		preview.bulldozeList = {}
	end
	if preview.wireframeEdges then
		preview.wireframeEdges = nil
		preview.version = preview.version + 1
	end
	if preview.refused then
		preview.refused = nil
		preview.version = preview.version + 1
	end
	if #preview.proposals > 0 then
		preview.proposals = {}
		preview.costs = {}
		preview.failed = {}
		preview.warning = nil
		preview.gameMessage = nil
		preview.signature = nil
		preview.version = preview.version + 1
	end
end

-- identifies a drawn proposal, to plan again only when the drag changed
local function signatureOf(streetProposal)
	return planner.proposalSignatureOf(streetProposal, preview.count, preview.side, preview.spacing, preview.reverse, preview.resName)
end

local previewDebounce = planner.newDebounce(planner.PLAN_EVERY, planner.CHEAP_PLAN_MS)

-- A refused plan, to show instead of nothing: its edges, those at a problem the planner
-- located marked red (the nearest ones to each spot, both where it is at a node); all
-- red when it located none.
local function refusedLines(stats)
	local lines = {}
	for __, e in ipairs(stats.plan or {}) do
		lines[#lines + 1] = { edge = e.edge }
	end
	-- a parallel the planner could not place at all: red
	for __, e in ipairs(stats.unplaced or {}) do
		lines[#lines + 1] = { edge = e, red = true }
	end
	local points = stats.problemPoints or {}
	for __, p in ipairs(points) do
		local distances, best = {}, math.huge
		for i, l in ipairs(lines) do
			distances[i] = geometry.distanceToEdge(p, l.edge)
			best = math.min(best, distances[i])
		end
		for i, l in ipairs(lines) do
			if distances[i] <= best + 0.5 then
				l.red = true
			end
		end
	end
	if #points == 0 then
		for __, l in ipairs(lines) do
			l.red = true
		end
	end
	return #lines > 0 and lines or nil
end

-- dev aid: what the preview costs, logged every 100 tooltip calls (countPreviewCall)
-- (idleMs: the calls that changed nothing; draws: the builder's action drawn; lineBuilds,
-- lineMs: the plan's lines built for it, the rest of the draws reused them)
local function newPreviewPerf()
	return { calls = 0, changes = 0, ms = 0, idleMs = 0, judged = 0, judgeMs = 0, paced = 0, rendered = 0, lagMs = 0, maxLagMs = 0,
		draws = 0, lineBuilds = 0, lineMs = 0 }
end
local previewPerf = newPreviewPerf()

local function updatePreview(proposal)
	local drawn = planner.collectDrawnSegments(proposal.proposal, shared.roadTypeOf(preview.builder))
	if #drawn == 0 then
		clearPreview()
		return
	end
	local signature = signatureOf(proposal.proposal)
	local now = planner.clockMs()
	local refresh = false
	if signature == preview.signature and preview.bulldozeVersion == preview.plannedBulldozeVersion then
		preview.cacheHits = (preview.cacheHits or 0) + 1
		refresh = now and (not preview.plannedAt or now < preview.plannedAt or now - preview.plannedAt >= PREVIEW_MAX_AGE_MS)
			or (not now and preview.cacheHits >= 60)
		if not refresh then return end
	end
	-- while the drag moves the preview follows every few changes, and settles where it
	-- stops; a building newly found in the way is planned again right away
	local planKey = signature .. "|" .. preview.bulldozeVersion
	if not refresh and preview.signature ~= nil and not previewDebounce.shouldPlan(planKey) then
		previewPerf.paced = previewPerf.paced + 1
		return
	end
	previewDebounce.planned(planKey)
	preview.plannedAt, preview.cacheHits = now, 0
	preview.plannedBulldozeVersion = preview.bulldozeVersion
	-- segments of the live proposal can come without a track type, the one selected in
	-- the menu is what is being built
	for __, d in ipairs(drawn) do
		d.template = preview.resName
	end
	-- all extra tracks in one proposal: an action takes only one proposal viewer
	local proposals = {}
	local distance = planner.parallelDistance(preview.resName, preview.spacing)
	local started = planner.clockMs()
	-- the node configs the builder made for the drawn nodes, which ours copy (while
	-- dragging the drawn nodes are not in the world yet)
	local nodeConfigs = {}
	-- the comps are references into the proposal: kept alive while planning (planner.pinned)
	local pins = { proposal }
	pcall(function()
		for __, nc in ipairs(planner.pinned(proposal.proposal.nodeConfigsToAdd, pins)) do
			nodeConfigs[nc.entity] = nc.comp
		end
	end)
	local planned, stats = planner.makeProposal(drawn, geometry.offsets(preview.count, preview.side, distance), nil, false,
		{ reverse = preview.reverse, nodeConfigs = nodeConfigs, wireframe = preview.wireframe, overlay = proposal.proposal })
	pins = nil
	preview.wireframeEdges = preview.wireframe and stats.wireframe or nil
	-- the cost decides whether the next changes are all planned; slow ones are logged
	if started then
		local took = planner.clockMs() - started
		previewDebounce.planned(planKey, took)
		if took > 20 and shared.LOG_PLANS then
			shared.log(string.format("perf [" .. shared.nounOf(preview.builder) .. " " .. preview.count .. (shared.SHOW_PREVIEW and "" or ", preview hidden") .. "]: preview plan took %.0f ms (%d drawn, %d edges, %d crossings; %s)", took, #drawn, stats.edges, stats.crossings,
				tostring(stats.timing)))
		end
	end
	-- a plan with problems is not shown: the game can crash drawing it
	if stats.edges > 0 and #stats.problems == 0 then
		preview.bulldozeList = planner.buildingsInTheWay(planned, preview.bulldoze)
		if #preview.bulldozeList > 0 then
			planned.constructionsToRemove = preview.bulldozeList
		end
		-- planned against the world after the drawn road: shown and judged together with it
		-- (the builder's part is then drawn twice, the same geometry)
		local ok, joined, refs = pcall(planner.joinWithBuilder, proposal.proposal, planned, preview.resName)
		preview.refs = ok and refs or nil
		if ok then
			-- shown only if the game can judge it: the drag check's judgement of a proposal
			-- threw, then showing the same one crashed the game (StreetShapeFactory, 2026-10-03)
			local judgeStarted = planner.clockMs()
			local judged, err = pcall(function()
				local context = api.type.Context.new()
				context.player = api.engine.util.getPlayer()
				api.engine.util.proposal.makeProposalData(joined, context)
			end)
			if judgeStarted then
				previewPerf.judged = previewPerf.judged + 1
				previewPerf.judgeMs = previewPerf.judgeMs + planner.clockMs() - judgeStarted
			end
			if not judged then
				ok = false
				joined = "the game could not judge it: " .. tostring(err)
			end
		end
		if ok then
			proposals[1] = joined
		else
			shared.log("preview: joining with the builder's proposal failed: " .. tostring(joined))
		end
	else
		preview.bulldozeList = {}
	end
	preview.problems = #stats.problems
	-- (also a plan of no problems of ours the game could not judge: shown all red)
	preview.refused = ((stats.edges > 0 or #(stats.unplaced or {}) > 0) and (#stats.problems > 0 or proposals[1] == nil))
		and refusedLines(stats) or nil
	preview.tooTight = stats.tooTight and stats.minAllowedRadius or nil
	-- dev aid: what the preview planned, next to what the game says about it
	local planned = shared.LOG_PLANS and string.format("%d drawn, %d edges, %d anchored, %d crossings, %d too shallow, %d moved, %d dropped, %d problems%s",
		#drawn, stats.edges, stats.anchored, stats.crossings, stats.shallow, stats.moved, stats.dropped, #stats.problems,
		#stats.problems > 0 and (" (" .. stats.problems[1] .. ")") or "")
	if planned and planned ~= preview.loggedPlan then
		preview.loggedPlan = planned
		shared.log("preview planned: " .. planned)
		-- dev aid: a plan with crossings in full, the game's crashes so far came with those
		if (stats.crossings > 0 or stats.anchored > 0 or stats.moved > 0 or stats.reused > 0) and #stats.problems == 0 then
			shared.log("  preview plan: " .. planner.planToString(stats.plan))
			for __, e in ipairs(stats.removedEdges or {}) do
				shared.log("  preview removes edge " .. planner.describeEntity(e))
			end
			for __, n in ipairs(stats.removedNodes or {}) do
				shared.log("  preview removes node " .. planner.describeEntity(n))
			end
		end
	end
	preview.selfCrossing = stats.selfCrossing
	-- the plan the viewer shows, logged when the game objects to it
	preview.plan = stats.plan
	preview.firstProblem = stats.problems[1]
	preview.notes = stats.notes
	preview.problemAt = stats.problemPoints and stats.problemPoints[1] or nil
	preview.stillCalls = 0
	preview.stillLogged = false
	preview.shortPiece = stats.shortPiece ~= nil
	preview.existingBend = stats.existingBend ~= nil
	preview.junctions = stats.junctions > 0
	preview.roadJunctions = preview.builder == shared.STREET_BUILDER and (stats.crossings + stats.anchored) > 0
	-- the crossing angle, for the refusal's text (Better Construction Tooltip's option)
	preview.spacingAngle = stats.spacingAngle
	preview.shallow = stats.shallow
	preview.tooClose = stats.junctionsTooClose
	preview.nearBend = stats.nearBend
	preview.signature = signature
	preview.proposals = proposals
	preview.costs = {}
	preview.failed = {}
	preview.warning = nil
	preview.gameMessage = nil
	preview.version = preview.version + 1
	-- dev aid: when this plan was made, to measure how long it takes to be drawn
	preview.plannedAt = planner.clockMs()
	preview.plannedVersion = preview.version
end

-- Tooltip line with the tightest curve of the drawn track: by its ends (as an arc) and
-- at its tightest point (what the game checks against the type's minimum radius; the
-- builder's cubic edges bend about 0.8 % tighter mid-edge). nil for a straight drag.
local function radiusLine(proposal, builder)
	if not shared.SHOW_RADIUS then
		return nil
	end
	local drawn = planner.collectDrawnSegments(proposal.proposal, shared.roadTypeOf(builder))
	local byEnds, along = math.huge, math.huge
	for __, d in ipairs(drawn) do
		local e = d.edge
		byEnds = math.min(byEnds, geometry.radius(e.p0, e.p1, e.t0, e.t1))
		along = math.min(along, geometry.minRadiusAlong(e))
	end
	if #drawn == 0 then
		return nil
	end
	if byEnds == math.huge then
		return "Radius: straight"
	end
	return string.format("Radius: %.1f m (tightest %.1f m)", byEnds, along)
end

-- tooltip line for the extra tracks, with their costs once known
local function previewSummary()
	local total, known, failed = 0, 0, 0
	for i = 1, #preview.proposals do
		if preview.costs[i] then
			total = total + preview.costs[i]
			known = known + 1
		end
		if preview.failed[i] then
			failed = failed + 1
		end
	end
	local text = "Parallel " .. shared.nounOf(preview.builder) .. ": " .. (preview.count - 1) .. " more"
	if known == #preview.proposals and known > 0 then
		text = text .. ", " .. api.util.formatMoney(total)
	end
	if preview.junctions then
		text = text .. " (would make a junction, not supported yet)"
	elseif preview.selfCrossing then
		text = text .. " (would cross each other)"
	elseif preview.existingBend then
		text = text .. " (would cross a track where it bends too tightly)"
	elseif preview.shortPiece then
		text = text .. " (would leave a piece too short to build)"
	elseif (preview.shallow or 0) > 0 then
		-- the game script refuses the drag for this, see checkPlayerProposal
		text = text .. " (angle is too shallow)"
	elseif preview.nearBend then
		text = text .. " (too close to a bend)"
	elseif preview.tooClose then
		text = text .. " (too close to another junction)"
	elseif preview.tooTight then
		text = text .. " (too much curvature on inner parallel " .. (preview.builder == shared.STREET_BUILDER and "road" or "track") .. ")"
	elseif (preview.problems or 0) > 0 then
		text = text .. " (cannot be laid out here)"
	elseif failed > 0 then
		text = text .. " (cannot be built" .. (preview.gameMessage and (": " .. preview.gameMessage) or "") .. ")"
		-- roads crossing or joining roads need room between their junctions, depending on
		-- the angle (seen 2026-10-02: near 90 degrees the road builder's own spacing is
		-- too little); no single number decides it, the player adjusts
		if preview.roadJunctions then
			text = text .. "\n" .. _("Junctions too close together? Try more spacing.")
		end
	elseif preview.warning then
		text = text .. " (game notes: " .. preview.warning .. ")"
	end
	return text
end

-- dev aid (shared.DEBUG_WIREFRAME): the whole plan as lines, drawn by the game without
-- judging it, so also for plans that are refused. Colors by kind of edge.
local WIREFRAME_COLORS = {
	drawn = { 1, 1, 1, 0.9 },        -- the drawn track, as the planner collected it
	ours = { 0, 0.9, 1, 0.9 },       -- new track of the mod
	existing = { 1, 0.85, 0, 0.9 },  -- existing track cut or reshaped, added again
	removed = { 1, 0.1, 0.1, 0.6 },  -- existing track the plan removes
}
local function makeViewer(index)
	local version = preview.version
	-- what this viewer shows, for its verdict even if the preview has moved on by the
	-- time the game has judged it (the builder can alternate between two drags, and a
	-- verdict only for the current one never arrived, 2026-10-03)
	local shown = {
		signature = preview.signature,
		roadJunctions = preview.roadJunctions and true or false,
		spacingAngle = preview.spacingAngle,
		bulldozeConstructions = {},
		bulldozeBuildings = {},
	}
	do
		local inList = {}
		for __, c in ipairs(preview.bulldozeList) do
			inList[c] = true
		end
		for __, c in ipairs(preview.bulldoze) do
			if inList[c.construction] then
				shown.bulldozeConstructions[#shown.bulldozeConstructions + 1] = c.construction
				shown.bulldozeBuildings[#shown.bulldozeBuildings + 1] = c.building
			end
		end
	end
	local function sendVerdict(errorState)
		pcall(function()
			api.gui.fireGuiScriptEvent(shared.EVENT_ID, shared.EVENT_PREVIEW_VERDICT, {
				signature = shown.signature,
				critical = errorState.critical and true or false,
				message = #errorState.messages > 0 and tostring(errorState.messages[1]) or nil,
				-- roads making junctions: the refusal suggests more spacing
				roadJunctions = shown.roadJunctions,
				spacingAngle = shown.spacingAngle,
				-- the buildings the preview bulldozes, for the build
				bulldozeConstructions = shown.bulldozeConstructions,
				bulldozeBuildings = shown.bulldozeBuildings,
			})
		end)
	end
	return builtin.ProposalViewer{
		simpleProposal = preview.proposals[index],
		onCreateProposalData = function(proposalData)
			if version ~= preview.version then
				-- the preview has moved on: the verdict still counts for the drag shown
				sendVerdict(proposalData.errorState)
				return
			end
			do
				local errorState = proposalData.errorState
				preview.costs[index] = proposalData.costs
				-- town buildings in the way: plan again with them bulldozed, as the builder
				-- does for its own track (it reports them for removal, ours come back as
				-- collisions); the verdict waits for that plan
				local foundBuildings = false
				pcall(function()
					for __, e in ipairs(proposalData.collisionInfo.collisionEntities) do
						local candidate = planner.townBuildingCandidate(e.entity)
						if candidate and not preview.bulldozeKnown[candidate.construction] then
							preview.bulldozeKnown[candidate.construction] = true
							preview.bulldoze[#preview.bulldoze + 1] = candidate
							foundBuildings = true
						end
					end
				end)
				if foundBuildings then
					preview.bulldozeVersion = preview.bulldozeVersion + 1
					return
				end
				-- Any message stops the build, critical or not (seen in game: a single track
				-- with "Too Much Curvature" did not build). The one exception: Collision for
				-- roads, which the preview reports next to a road end the drawn road is about to
				-- continue (judged before the drawn road exists) and which builds. Same rule as
				-- the drag check in the game script.
				local message = #errorState.messages > 0 and tostring(errorState.messages[1]) or nil
				-- (not with junctions in the plan: there the collision was real, and the build
				-- failed after the drawn road was built, 2026-10-02)
				local roadEndArtifact = message == "Collision" and preview.builder == shared.STREET_BUILDER
					and not preview.roadJunctions
				preview.failed[index] = errorState.critical or (message ~= nil and not roadEndArtifact)
				-- the drag check (game script) refuses a drag the game would not build; the
				-- build bulldozes what the preview does
				sendVerdict(errorState)
				preview.warning = (not preview.failed[index] and message) or nil
				preview.gameMessage = message
				-- dev aid: what the game says about the preview, when that changes
				if not shared.LOG_PLANS then
					return
				end
				local messages = {}
				for __, m in ipairs(errorState.messages) do
					messages[#messages + 1] = tostring(m)
				end
				for __, w in ipairs(errorState.warnings) do
					messages[#messages + 1] = "warning: " .. tostring(w)
				end
				local verdict = "critical " .. tostring(errorState.critical) .. (#messages > 0 and (", " .. table.concat(messages, "; ")) or "")
				if verdict ~= preview.loggedVerdict then
					preview.loggedVerdict = verdict
					shared.log("preview verdict: " .. verdict)
					-- dev aid: the plan the game objects to, for tests/analyze_plan.lua
					if #messages > 0 and preview.plan then
						shared.log("  judged plan: " .. planner.planToString(preview.plan))
					end
					-- dev aid: what the preview collides with
					pcall(function()
						local collision = proposalData.collisionInfo
						for __, e in ipairs(collision.collisionEntities) do
							shared.log("  preview collides with " .. planner.describeEntity(e.entity))
						end
						for entity in pairs(collision.autoRemovalEntity2models) do
							shared.log("  preview would auto-remove " .. planner.describeEntity(entity))
						end
						for __, entity in ipairs(collision.buildingEntities) do
							shared.log("  preview building entity " .. planner.describeEntity(entity))
						end
					end)
				end
			end
		end,
		entityForRefundableContext = api.engine.util.getPlayer(),
		-- the version must be in the id: with one id for the whole drag the viewer does
		-- not pick up a changed proposal (tried in game)
		proposalId = "ulr_parallelism_preview," .. index .. "," .. version,
	}
end

-- The toolbar params of the builder being rendered. Changing a param redraws the
-- construction menu's action, which is how a new preview gets into it.
-- getActionParams gets two of them (main and sub list), the base game finds the
-- toolbar params in the second, so both are tried
local paramRefs = {}

local function paramsApi(ref)
	if ref == nil or ref:hasExpired() then
		return nil
	end
	local wrap = ref:get()
	if wrap == nil or wrap:getIdentity() == nil then
		return nil
	end
	return wrap:getApi()
end

local lastLoggedRedraw = nil

-- dev aid: how often the builder asks for its tooltip lines, how often that changes the
-- preview (each change redraws the menu and has the game evaluate the preview), and the
-- lua time spent, logged every 100 calls

local function countPreviewCall(changed, started)
	if not shared.LOG_PLANS then
		return
	end
	previewPerf.calls = previewPerf.calls + 1
	if changed then
		previewPerf.changes = previewPerf.changes + 1
	end
	local now = planner.clockMs()
	if started and now then
		previewPerf.ms = previewPerf.ms + (now - started)
		if not changed then
			previewPerf.idleMs = previewPerf.idleMs + (now - started)
		end
	end
	if previewPerf.calls >= 100 then
		shared.log(string.format("perf [" .. shared.nounOf(preview.builder) .. " " .. preview.count .. (shared.SHOW_PREVIEW and "" or ", preview hidden") .. "]: %d tooltip calls, %d preview changes (each a menu redraw), %.0f ms preview lua (%.0f ms in calls that changed nothing; %d judged by the game in %.0f ms); %d changes held back by pacing, %d plans drawn, %.0f ms on average from plan to drawn (most %.0f ms); %d draws of the builder, %d line builds in %.0f ms",
			previewPerf.calls, previewPerf.changes, previewPerf.ms, previewPerf.idleMs, previewPerf.judged, previewPerf.judgeMs,
			previewPerf.paced, previewPerf.rendered, previewPerf.rendered > 0 and previewPerf.lagMs / previewPerf.rendered or 0, previewPerf.maxLagMs,
			previewPerf.draws, previewPerf.lineBuilds, previewPerf.lineMs))
		previewPerf = newPreviewPerf()
	end
end

-- bumps the hidden redraw param to the preview version
local function requestRedraw()
	local ok, err = pcall(function()
		for __, ref in ipairs(paramRefs) do
			local api_ = paramsApi(ref)
			local info = api_ and api_.getParamByKey(shared.KEY_REDRAW)
			if info then
				if info.value ~= preview.version then
					api_.changeParam(info.index, preview.version)
				end
				return
			end
		end
		shared.log("preview redraw: redraw param not found")
	end)
	if not ok then
		shared.log("preview redraw failed: " .. tostring(err))
	end
end

-- set while the track builder with extra tracks is being rendered, so the action
-- descriptor rendered right after it gets the preview components
local injectPreview = false


local function stripExtras(definition)
 local kept={}
 for _,p in ipairs(definition.params or{})do
  local k=p.key or ""
  if k~="ulrRailNetwork"then
   if k:find("^parallelTracks")or k:find("^parallelism")then
    -- Keep native indices and the other mod's presence markers stable.
    local hidden={};for key,value in pairs(p)do hidden[key]=value end
    hidden.checkEnabledFn=function()return "Hidden"end;hidden.onChangeFn=nil
    kept[#kept+1]=hidden
   else kept[#kept+1]=p end
  end
 end
 definition.params=kept
end
local function makeParams()
 local enum=api.type.enum
 local function param(key,name,values,numbers,default)
  return {group="ulrRail",key=key,name=name,values=values,numbers=numbers,
   defaultIndex=default,uiType=enum.ScriptParamType.Button,location=enum.ScriptParamLocation.Toolbar,
   yearFrom=0,yearTo=0,resetOnDefinitionChange=true,resetOnCategoryChange=true,resetOnMenuClose=true}
 end
 local count=param(shared.KEY_COUNT,_("ULR_NATIVE_TRACKS"),{_("ULR_NATIVE_DOUBLE"),_("ULR_NATIVE_SINGLE")},{2,1},1)
 local redraw=param(shared.KEY_REDRAW,"",{""},{0},1)
 redraw.checkEnabledFn=function()return "Hidden"end
 return {count,redraw}
end
local core="mrnickert_ultimate_metro::/"
local thirdRailTemplate=core.."ulr_third_rail.street_template"
local mirrorTemplate=core.."ulr_third_rail_mirror.street_template"
local profiles={thirdRailTemplate,mirrorTemplate,core.."ulr_third_rail_gap.street_template",
 core.."ulr_third_rail_hybrid.street_template",core.."ulr_third_rail_single.street_template"}
local sideProbe=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_side.lua"
local sideKey="ulrThirdRailSide"
local activeProbe
-- TF3 omits Hidden values from getCurrentValues(false) but keeps the live
-- toolbar index and value in getParamByKey when it refreshes the action.
local function sideInfo(ref)
 local toolbar=paramsApi(ref)
 local info=toolbar and toolbar.getParamByKey(sideKey)
 if info and info.index and info.index>=1 and (not info.param or info.param.key==sideKey)then
  return info,toolbar
 end
end
local function activeSide(sublist,main)
 local ok,info=pcall(sideInfo,sublist)
 if not ok or not info then ok,info=pcall(sideInfo,main)end
 if ok and info then return info.value end
end
local function sameVector(a,b)
 return a and b and a.x~=nil and a.y~=nil and a.z~=nil and a.x==b.x and a.y==b.y and a.z==b.z
end
-- Unchanged neighbouring profiles sometimes accompany a replacement. Match
-- each to a unique removed segment and require the exact ordered geometry.
local function unchangedProfile(c,removed,used)
 if not c.node0 or not c.node1 or not c.roadStyle then return false end
 local match
 for i,edge in ipairs(removed)do
  local old=edge.comp
  if old and old.node0==c.node0 and old.node1==c.node1 and old.roadTemplate==c.roadTemplate
   and old.roadStyle==c.roadStyle and sameVector(old.position0,c.position0) and sameVector(old.position1,c.position1)
   and sameVector(old.tangent0,c.tangent0) and sameVector(old.tangent1,c.tangent1)then
   if match or used[i] then return false end
   match=i
  end
 end
 if not match then return false end
 used[match]=true
 return true
end
-- A toolbar refresh can still deliver a proposal for the previous profile.
-- Older callbacks omit the target or repeat the source light rail template.
local function currentPreview(street,actual)
 local added=street.addedSegments
 if not added then return true end
 if #added>48 or #street.removedSegments>48 then return false end
 local matched,bystander,used=false,false,{}
 for _,edge in ipairs(added)do
  local name=edge.comp and edge.comp.roadTemplate
  if name==actual then matched=true
  elseif name==profiles[1] or name==profiles[2] or name==profiles[3] or name==profiles[5] then
   if not unchangedProfile(edge.comp,street.removedSegments,used)then return false end
   bystander=true
  elseif name and name~=shared.RAIL then bystander=true end
 end
 return matched or not bystander
end
local function watchSide(action,actual,sublist,main)
 local previous=action.getProposalStringsFn
 local token={}
 activeProbe=token
 local function observe(proposal,result)
  if activeProbe~=token then return end
  -- A matching replacement can produce an empty preview. Redrawing that as
  -- a single track would repeatedly switch the same hover back and forth.
  local street=proposal and proposal.proposal
  local removed=street and street.removedSegments
  if not removed or #removed==0 then return end
  if actual==profiles[5] and (not street.addedSegments or #street.addedSegments==0) then return end
  local side,_,_,_,_,_,variant=sideProbe.choose(street)
  local desired=variant or side
  -- TF3 may reuse the price lines. Preserve its values and avoid accumulating
  -- notices across redraws. An isolated gap never incurs a second command.
  if desired~=3 and type(result[1])=="table" then
   local lines={}
   for k,v in pairs(result[1])do lines[k]=v end
   lines[#lines+1]="Third Rail: one extra paid correction may follow. Undo separately."
   result[1]=lines
  end
  if not currentPreview(street,actual)then return end
  local function update(ref)
   local info,toolbar=sideInfo(ref)
   if not info then return false end
   if info.value~=desired then
    toolbar.changeParam(info.index,desired)
   end
   return true
  end
  if not update(sublist)then update(main)end
 end
 action.getProposalStringsFn=function(...)
  local result=table.pack(previous(...))
  pcall(observe,(...),result)
  return table.unpack(result,1,result.n)
 end
end
local function isThirdRail(definition)
 return definition and definition.resName==thirdRailTemplate
  and definition.action=="ACTION_TRACK_BUILDER_UPGRADER"
end
local function addParams(list)
 for _,definition in ipairs(list)do
  if isThirdRail(definition)then
   definition.ulrThirdRailModifier=true
  elseif shared.isRail(definition)then
   stripExtras(definition)
   local has=false
   for _,p in ipairs(definition.params or{})do if p.key==shared.KEY_COUNT then has=true end end
   if not has then
    definition.params=definition.params or{}
    for _,p in ipairs(makeParams())do definition.params[#definition.params+1]=p end
   end
  end
 end
 return list
end
function patch.install()
 if construction_react_util.ulrParallelismPatched then return true end
 construction_react_util.ulrParallelismPatched=true
 local getTrackDefinitions=construction_react_util.getTrackDefinitions
 local getStreetDefinitions=construction_react_util.getStreetDefinitions
 construction_react_util.getTrackDefinitions=function(...)return addParams(getTrackDefinitions(...))end
 local getActionParams=construction_react_util.getActionParams
 construction_react_util.getActionParams=function(definition,params,...)
  activeProbe=nil
  local target=definition and definition.ulrModifierTarget
  local modifier=isThirdRail(definition) or (definition and definition.action=="ACTION_TRACK_BUILDER_UPGRADER" and
   ((target==thirdRailTemplate and definition.resName==core.."ui/ulr_third_rail.tga")
    or (target==shared.RAIL and definition.resName==core.."ui/ulr_overhead.tga")))
  local automatic=modifier and target==thirdRailTemplate and definition.resName==core.."ui/ulr_third_rail.tga"
  if modifier then
   local native={}
   for key,value in pairs(definition)do native[key]=value end
   native.resName=isThirdRail(definition) and thirdRailTemplate or target
   if automatic then
    local side=activeSide(select(6,...),select(3,...)) or params[sideKey]
    native.resName=(side==2 or side==3 or side==5) and profiles[side] or thirdRailTemplate
   end
   definition=native
   -- Keep the shared track-builder mode intact when leaving this modifier.
   local upgrade={}
   for key,value in pairs(params)do upgrade[key]=value end
   upgrade.mode=2
   params=upgrade
  end
  local builder=not modifier and shared.isRail(definition)and shared.TRACK_BUILDER or nil
  if builder then stripExtras(definition)end
  local count=builder and params.mode~=2 and (params[shared.KEY_COUNT]==1 and 1 or 2)or 1
  local side,spacing,reverse=shared.SIDE_LEFT,shared.GAP,false
  api.gui.fireGuiScriptEvent(shared.EVENT_ID,shared.EVENT_SET_PARAMS,{
   builder=builder,count=count,side=side,spacing=spacing,reverse=false,mode=params.mode,resName=definition and definition.resName,
   ulrModifier=modifier or nil})
  -- Native action and parameter references are forwarded exactly as in Parallelism.
  local result=getActionParams(definition,params,...)
  if builder then
   -- Known parallel-builder mods keep their ordinary settings outside ULR.
   -- Their late-added controls and extra jobs are suppressed only for this rail.
   api.gui.fireGuiScriptEvent("parallel_tracks","parallel_tracks.settings",{count=0,side=1,distance=5})
   api.gui.fireGuiScriptEvent("parallelism","parallelism.setParams",{count=1,builder=shared.TRACK_BUILDER,resName=definition.resName})
  end
		local actionParams = result and result.constructionActionParams
  if automatic and actionParams and actionParams.trackEdgeModifier and actionParams.getProposalStringsFn then
   watchSide(actionParams,definition.resName,select(6,...),select(3,...))
  end
		if builder and count > 1 and actionParams and actionParams.getProposalStringsFn then
			-- (repository, isGamepadMode, refParams, entity, notifications, refSublistParams)
			paramRefs = { select(6, ...), select(3, ...) }
			if preview.builder ~= builder or preview.count ~= count or preview.side ~= side or preview.spacing ~= spacing
				or preview.reverse ~= reverse or preview.resName ~= definition.resName then
				if shared.LOG_PLANS then
					shared.log("menu spacing param = " .. tostring(params[shared.KEY_SPACING]))
				end
				preview.builder = builder
				preview.count = count
				preview.side = side
				preview.spacing = spacing
				preview.reverse = reverse
				preview.resName = definition.resName
				clearPreview()
			end
			local wireframe = shared.DEBUG_WIREFRAME and params[shared.KEY_WIREFRAME] == 2 or false
			if wireframe ~= preview.wireframe then
				preview.wireframe = wireframe
				-- plan again, with or without the wireframe edges
				clearPreview()
				preview.signature = nil
			end
			-- dev aid: what the hidden redraw param holds, against the preview version
			local redrawValue = tostring(params[shared.KEY_REDRAW])
			if shared.LOG_PLANS and redrawValue ~= lastLoggedRedraw then
				lastLoggedRedraw = redrawValue
				shared.log("redraw param = " .. redrawValue .. ", preview version = " .. preview.version)
			end
			-- the builder clears when the drag is canceled (and after building)
			local edgeBuilder = actionParams.trackEdgeBuilder or actionParams.streetEdgeBuilder
			if edgeBuilder and edgeBuilder.onClearFn then
				local onClear = edgeBuilder.onClearFn
				edgeBuilder.onClearFn = function(...)
					onClear(...)
					local ok, err = pcall(function()
						clearPreview()
						requestRedraw()
					end)
					if not ok then
						shared.log("clearing the preview failed: " .. tostring(err))
					end
				end
			end
			injectPreview = true
			local getProposalStrings = actionParams.getProposalStringsFn
			actionParams.getProposalStringsFn = function(proposal, proposalData)
				local strings = getProposalStrings(proposal, proposalData) or {}
				local ok, err = pcall(function()
					local version = preview.version
					local started = planner.clockMs()
					-- the world changed under the preview (a build): it is planned again. Checked a
					-- few times a second, not on every call: it reads every existing edge and node
					-- the preview names, and each draw checks it anyway before showing it.
					if #preview.proposals > 0 and (started == nil or not preview.refsCheckedAt
						or started - preview.refsCheckedAt >= REFS_CHECK_MS or started < preview.refsCheckedAt) then
						preview.refsCheckedAt = started
						if not planner.refsStillThere(preview.refs) then
							clearPreview()
						end
					end
					if shared.builderRefuses(proposalData) then
						-- the drawn road itself is refused: nothing of ours to show or judge
						if #preview.proposals > 0 then
							clearPreview()
							requestRedraw()
						end
						return
					end
					updatePreview(proposal)
					countPreviewCall(preview.version ~= version, started)
					-- dev aid: a refused drag held still is one the player means, log its plan
					-- once (a moving cursor passes many refused positions nobody wants built);
					-- the tooltip is asked many times a second, also while the drag holds still
					if preview.version == version then
						preview.stillCalls = (preview.stillCalls or 0) + 1
						-- our own refusal, or the game's verdict on the preview
						local gameRefused = false
						for __, f in pairs(preview.failed or {}) do
							gameRefused = gameRefused or f
						end
						local reason = preview.firstProblem or (gameRefused and ("the game: " .. tostring(preview.gameMessage)))
						if shared.LOG_PLANS and reason and not preview.stillLogged and preview.stillCalls >= HOLD_STILL_CALLS and preview.plan then
							preview.stillLogged = true
							shared.log("refused and held still: " .. tostring(reason))
							for __, note in ipairs(preview.notes or {}) do
								shared.log("  note:" .. note)
							end
							shared.log("  refused plan: " .. planner.planToString(preview.plan))
						end
					end
					if preview.version ~= version and (shared.showPreview() or preview.wireframe) then
						requestRedraw()
					end
					local radius = radiusLine(proposal, builder)
					if radius then
						strings[#strings + 1] = radius
					end
					if #preview.proposals > 0 or (preview.problems or 0) > 0 or (preview.shallow or 0) > 0 then
						strings[#strings + 1] = previewSummary()
					end
				end)
				if not ok then
					shared.log("preview failed: " .. tostring(err))
					-- an earlier preview joined with an earlier builder proposal must not stay
					pcall(function()
						clearPreview()
						requestRedraw()
					end)
				end
				return strings
			end

  else
   injectPreview=false
   clearPreview()
  end
  return result
 end
	local ActionDescriptor = builtin.ActionDescriptor

	-- An action descriptor takes one ProposalViewer at most: a second one is a fatal
	-- assertion ("Must not specify more than 1 ProposalViewer", 2026-10-20, with Auto
	-- Bridges, which adds its bridge preview to the builder's descriptor the same way).
	-- Viewers are recognised by their constructor, whoever makes them; the first one in a
	-- descriptor stays, a second is left out (ours not added, another mod's refused while
	-- the descriptor is passed on to the wrappers after ours).
	local viewers = {}
	local ProposalViewer = builtin.ProposalViewer
	builtin.ProposalViewer = function(...)
		local node = ProposalViewer(...)
		if node ~= nil then
			viewers[node] = true
		end
		return node
	end
	local function holdsViewer(children)
		for __, child in ipairs(children) do
			if viewers[child] then
				return true
			end
		end
		return false
	end
	local loggedSecondViewer = false
	local function secondViewerLeftOut(by)
		if not loggedSecondViewer then
			loggedSecondViewer = true
			shared.log("a second preview in the builder left out (" .. by .. "): the game takes one")
		end
	end
	-- The same for EdgeRenderables: one at most ("Must not specify more than 1
	-- EdgeRenderable", fatal). Ours is left out of an action that already has one, and a
	-- second one added by a wrapper after ours is refused
	-- (docs/design/2026-10-24_cross-mod-compatibility.md).
	local renderables = {}
	local EdgeRenderable = builtin.EdgeRenderable
	builtin.EdgeRenderable = function(...)
		local node = EdgeRenderable(...)
		if node ~= nil then
			renderables[node] = true
		end
		return node
	end
	local function holdsRenderable(children)
		for __, child in ipairs(children) do
			if renderables[child] then
				return true
			end
		end
		return false
	end
	local loggedSecondRenderable = false
	local loggedProtectedChildren = false
	local function secondRenderableLeftOut(by)
		if not loggedSecondRenderable then
			loggedSecondRenderable = true
			shared.log("a second line set in an action left out (" .. by .. "): the game takes one")
		end
	end

 builtin.ActionDescriptor=function(params,...)
  if injectPreview then
   injectPreview=false
   if params and params.children and type(params.tool)=="string"and params.tool:find("construction-menu-",1,true)==1 then
    if preview.proposals[1]and not planner.refsStillThere(preview.refs)then clearPreview()end
    if preview.proposals[1]and shared.showPreview()then
     -- Lua may expose a protected metatable as an opaque token. Testing a
     -- no-op restoration leaves it intact and tells us whether an append
     -- guard can be installed. Do not inject a viewer we cannot guard safely.
     local meta=getmetatable(params.children)
     local guardable=type(params.children)=="table"and pcall(setmetatable,params.children,meta)
     if not guardable then
      if not loggedProtectedChildren then
       loggedProtectedChildren=true
       shared.log("ULR extra preview omitted: protected action children metatable; unsupported preview interoperability")
      end
     elseif holdsViewer(params.children)then secondViewerLeftOut("another mod's already there, ours")
     else params.children[#params.children+1]=makeViewer(1)end
    end
   end
  end
		-- (another mod's wrapper after ours adding a second viewer or line set: refused)
		local children = params and type(params.children) == "table" and params.children or nil
		local ownedGuard = nil
		local previousMeta = children and getmetatable(children) or nil
		if children and (previousMeta == nil or type(previousMeta) == "table") then
			-- Preserve a foreign table's behavior while guarding appends made by inner
			-- wrappers. Never modify the shared foreign metatable itself.
			local guard = {}
			if previousMeta then for key, value in pairs(previousMeta) do guard[key] = value end end
			local previousNewIndex = previousMeta and previousMeta.__newindex
			guard.__newindex = function(t, k, v)
				if viewers[v] and holdsViewer(t) then
					secondViewerLeftOut("another mod's")
					return
				end
				if renderables[v] and holdsRenderable(t) then
					secondRenderableLeftOut("another mod's")
					return
				end
				if type(previousNewIndex) == "function" then previousNewIndex(t, k, v)
				elseif previousNewIndex ~= nil then previousNewIndex[k] = v
				else rawset(t, k, v) end
			end
			-- A protected foreign metatable cannot be replaced with standard Lua.
			-- Leave it intact; do not strip its protection or use debug overrides.
			if pcall(setmetatable, children, guard) then ownedGuard = guard end
		end
		local ok, result = pcall(ActionDescriptor, params, ...)
		if ownedGuard and getmetatable(children) == ownedGuard then
			setmetatable(children, previousMeta)
		end
		viewers = {}
		renderables = {}
		if not ok then error(result, 0) end
		return result
	end

 shared.log("Parallelism adapter installed: ULR only, max 2 tracks, centers 5 m")
 return true
end
return patch
