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
 return rules
end
