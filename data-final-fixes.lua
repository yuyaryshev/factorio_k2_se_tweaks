-- data-final-fixes.lua

local yd = require('ydatafuncs');
--yd.logAllDataRaw()

---------------------------------------
-- Much cheaper fertilizer
---------------------------------------

for _, recipe in pairs(yd.findRecipes({{results = "kr-fertilizer"}}, exp)) do
  if recipe.name ~= "request-kr-fertilizer" then
	  yd.changeItemTable(recipe, "results", exp)
		.byName("kr-fertilizer")
		.multiply({ amount = 100 })
  end
end

---------------------------------------
-- Krastorio 2: Coke (kr-coke) - remove wood ingredient
---------------------------------------

if mods and mods["Krastorio2"] then
  for _, recipe in pairs(yd.findRecipes({ name = "^kr%-coke$" }, exp)) do
    yd.changeItemTable(recipe, "ingredients", exp)
      .byName("wood")
      .remove()
  end
end

if false then
	---------------------------------------
	-- Dirty water recipes
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes({
	  "dirty-water-filtration-1",
	  "dirty-water-filtration-2",
	  "dirty-water-filtration-3",
	  "se-dirty-water-filtration-holmium",
	  "se-dirty-water-filtration-iridium"
	}, exp)) do

	  yd.changeItemTable(recipe, "results", exp)
		.byName("water")
		.set(95)

	  yd.changeItemTable(recipe, "results", exp)
		.probabilityLessThan(0.5)
		.multiply({ probability = 40 })
	end

	---------------------------------------
	-- se-pyroflux: double output
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes("se%-pyroflux", exp)) do
	  yd.changeItemTable(recipe, "results", exp)
		.byName("se%-pyroflux")
		.multiply({ amount = 2 })
	end

	---------------------------------------
	-- Ingot recipes: halve molten input or double result
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes({
	  name = "^se%-[^%-]*%-ingot$",
	  result = "^se%-[^%-]*%-ingot$"
	}, exp)) do

	  log("lordodin_k2_recipes - fixing Recipe: " .. recipe.name)

	  -- Try to modify molten input, if none found then double results
	  local changed = yd.changeItemTable(recipe, "ingredients", exp)
		.byName("^se%-molten%-[^%-]*$")
		.multiply({ amount = 0.5 })

	  -- Note: our builder always updates exp.changes, so we don’t need return values
	  yd.changeItemTable(recipe, "results", exp)
		.multiply({ amount = 2 })
	end

	---------------------------------------
	-- Repair Turret (entity modifications)
	---------------------------------------

	yd.changeEntity("repair-turret", exp)
	  .type("roboport")
	  .set({
		logistics_radius = 25,
		logistics_connection_distance = 25,
	  })

	---------------------------------------
	-- se-kr-rare-metal-substrate (future extension)
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes("se%-kr%-rare%-metal%-substrate", exp)) do
	  log("lordodin_k2_recipes - fixing Recipe: " .. recipe.name)
	  -- Add further changes here with yd.changeItemTable if needed
	end

	---------------------------------------
	-- se-low-density-structure-beryllium
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes("se%-low%-density%-structure%-beryllium", exp)) do
	  log("lordodin_k2_recipes - fixing Recipe: " .. recipe.name)

	  yd.changeRecipe(recipe, exp)
		.setIngredients({
		  { amount = 1, name = "se-aeroframe-scaffold" },
		  { amount = 20, name = "glass" },
		  { "steel-plate", 20 },
		  { "plastic-bar", 20 },
		})
		.energy().set(20)
		.resultCount(20)
	end

	---------------------------------------
	-- se-delivery-cannon-capsule-iridium
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes("se%-delivery%-cannon%-capsule%-iridium", exp)) do
	  log("lordodin_k2_recipes - fixing Recipe: " .. recipe.name)
	  yd.changeRecipe(recipe, exp)
		.energy().set(30)
		.resultCount(10)
	end

	---------------------------------------
	-- Entity upgrades (furnaces and chemical plant)
	---------------------------------------

	yd.changeEntity("kr-advanced-furnace", exp)
	  .type("assembling-machine")
	  .set({
		crafting_speed = 16,
		module_slots = 12,
	  })
	  .append("crafting_categories", { "casting", "kiln" })

	yd.changeEntity("kr-advanced-chemical-plant", exp)
	  .type("assembling-machine")
	  .set({
		crafting_speed = 16,
		module_slots = 12,
	  })

	yd.changeEntity("constant-combinator", exp)
	  .type("constant-combinator")
	  .set("item_slot_count", 10 * 16)

	---------------------------------------
	-- Move logistic chests earlier
	---------------------------------------

	for _, recipe in pairs(yd.findRecipes({
	  "logistic-chest-active-provider",
	  "logistic-chest-requester",
	  "logistic-chest-buffer"
	}, exp)) do
	  yd.changeRecipe(recipe, exp)
		.unlockedWith("logistic-robotics")
	end
end
