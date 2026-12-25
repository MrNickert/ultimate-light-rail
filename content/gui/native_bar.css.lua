-- Match the two native module-editing states. Structured levels preserve
-- the underscore in our button ID, which stylesheetutil's selector parser drops.
function data()
 local rules = {}
 for _, state in ipairs({ "tool-construction-menu-modules", "tool-construction-menu-module-bulldozer" }) do
  rules[#rules + 1] = {
   levels = {
    { id = "mainView", classList = { state }, pseudoClassList = {}, childCombinator = 0 },
    { id = "menu.construction.light_rail", classList = {}, pseudoClassList = {}, childCombinator = 0 },
   },
   styleSheet = { visibility = "transparent" },
  }
 end
 -- Recover one native button (30 + 2 * 6) and its 10 px gap. Take up to
 -- 5 px per internal gap and share the rest between the 25 px separators.
 for count = 3, 10 do
  local gaps = count - 1
  local reduction = math.min(5, math.floor(20 / gaps + 0.5))
  local remaining = 52 - gaps * reduction
  local left = math.floor(remaining / 2)
  local class = "ulr-routes-" .. count
  rules[#rules + 1] = {
   levels = {
    { element = "R::ULRAdditiveConstructionButtonGroup", classList = { class }, pseudoClassList = {}, childCombinator = 0 },
   },
   styleSheet = { margin = { 0, left - remaining, 0, -left } },
  }
  rules[#rules + 1] = {
   levels = {
    { element = "R::ULRAdditiveConstructionButtonGroup", classList = { class }, pseudoClassList = {}, childCombinator = 1 },
    { element = "BoxLayout", classList = {}, pseudoClassList = {}, childCombinator = 1 },
    { element = "R::ConstructionToolButtonGroup", classList = {}, pseudoClassList = {}, childCombinator = 1 },
    { element = "BoxLayout", classList = {}, pseudoClassList = {}, childCombinator = 0 },
   },
   styleSheet = { innerSpacing = { 10 - reduction, 0 } },
  }
 end
 return rules
end
