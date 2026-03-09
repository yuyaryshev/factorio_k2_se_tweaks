-- data-final-fixes.lua

local yd = require('ydatafuncs');
--yd.logAllDataRaw()
local deepcopy = (table and table.deepcopy) or (util and util.table and util.table.deepcopy)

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

---------------------------------------
-- Enriched -> Dust and Dust -> Molten tweaks
---------------------------------------

local function first_icon_for(proto_type, name)
  local proto = data.raw[proto_type] and data.raw[proto_type][name]
  if not proto then return nil end
  if proto.icons then return proto.icons end
  if proto.icon then
    return {{
      icon = proto.icon,
      icon_size = proto.icon_size,
      icon_mipmaps = proto.icon_mipmaps
    }}
  end
  return nil
end

if not deepcopy then
  local function _copy(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local c = {}
    seen[v] = c
    for k, vv in pairs(v) do
      c[_copy(k, seen)] = _copy(vv, seen)
    end
    return c
  end
  deepcopy = _copy
end

local function add_unlock_from_source(new_recipe_name, source_recipe_name)
  for _, tech in pairs(data.raw.technology or {}) do
    if tech.effects then
      local has_source = false
      local has_new = false
      for _, effect in pairs(tech.effects) do
        if effect.type == "unlock-recipe" and effect.recipe == source_recipe_name then
          has_source = true
        elseif effect.type == "unlock-recipe" and effect.recipe == new_recipe_name then
          has_new = true
        end
      end
      if has_source and not has_new then
        table.insert(tech.effects, { type = "unlock-recipe", recipe = new_recipe_name })
      end
    end
  end
end

local function add_enriched_to_dust_recipe(new_name, enriched_name, dust_name, source_unlock_recipe)
  local dust_icons = first_icon_for("item", dust_name)
  local recipe = {
    type = "recipe",
    name = new_name,
    category = "smelting",
    enabled = false,
    energy_required = 2,
    localised_name = {"", {"item-name." .. dust_name}, " <- ", {"item-name." .. enriched_name}},
    ingredients = {
      { type = "item", name = enriched_name, amount = 1 }
    },
    results = {
      { type = "item", name = dust_name, amount = 1 },
      { type = "item", name = dust_name, amount = 1, probability = 0.2 }
    },
    main_product = dust_name,
    allow_productivity = true,
  }
  if dust_icons then
    recipe.icons = dust_icons
  end
  data:extend({ recipe })
  add_unlock_from_source(new_name, source_unlock_recipe)
end

local function copy_recipe_results(source_recipe)
  if source_recipe.results then
    return deepcopy(source_recipe.results)
  end
  if source_recipe.result then
    return {{
      type = "item",
      name = source_recipe.result,
      amount = source_recipe.result_count or 1
    }}
  end
  return {}
end

local function copy_recipe_ingredients(source_recipe)
  if source_recipe.normal and source_recipe.normal.ingredients then
    return deepcopy(source_recipe.normal.ingredients)
  end
  return deepcopy(source_recipe.ingredients or {})
end

local function add_dust_to_molten_recipe(new_name, dust_name, enriched_name, molten_name, source_molten_recipe)
  local source = data.raw.recipe[source_molten_recipe]
  if not source then
    return
  end

  local ingredients = copy_recipe_ingredients(source)
  for _, ing in pairs(ingredients) do
    local iname = ing.name or ing[1]
    local itype = ing.type or "item"
    if itype == "item" and iname == enriched_name then
      ing.name = dust_name
      ing[1] = nil
    end
  end

  local molten_icons = first_icon_for("fluid", molten_name)
  local recipe = {
    type = "recipe",
    name = new_name,
    category = source.category or "smelting",
    enabled = false,
    energy_required = source.energy_required or (source.normal and source.normal.energy_required) or 1,
    localised_name = {"", {"fluid-name." .. molten_name}, " (", {"item-name." .. dust_name}, ")"},
    ingredients = ingredients,
    results = copy_recipe_results(source),
    main_product = molten_name,
    allow_productivity = true,
  }
  if molten_icons then
    recipe.icons = molten_icons
  end
  data:extend({ recipe })
  add_unlock_from_source(new_name, source_molten_recipe)
end

if data.raw.item["kr-enriched-iron"] and data.raw.item["iron-dust"] then
  add_enriched_to_dust_recipe(
    "lo-kr-enriched-iron-to-iron-dust",
    "kr-enriched-iron",
    "iron-dust",
    "kr-crush-kr-enriched-iron"
  )
end

if data.raw.item["kr-enriched-copper"] and data.raw.item["copper-dust"] then
  add_enriched_to_dust_recipe(
    "lo-kr-enriched-copper-to-copper-dust",
    "kr-enriched-copper",
    "copper-dust",
    "kr-crush-kr-enriched-copper"
  )
end

if data.raw.item["kr-enriched-rare-metals"] and data.raw.item["rare-metals-dust"] then
  add_enriched_to_dust_recipe(
    "lo-kr-enriched-rare-metals-to-rare-metals-dust",
    "kr-enriched-rare-metals",
    "rare-metals-dust",
    "kr-crush-kr-enriched-rare-metals"
  )
end

if data.raw.item["iron-dust"] and data.raw.fluid["se-molten-iron"] and data.raw.recipe["se-molten-iron"] then
  add_dust_to_molten_recipe(
    "lo-iron-dust-to-se-molten-iron",
    "iron-dust",
    "kr-enriched-iron",
    "se-molten-iron",
    "se-molten-iron"
  )
end

if data.raw.item["copper-dust"] and data.raw.fluid["se-molten-copper"] and data.raw.recipe["se-molten-copper"] then
  add_dust_to_molten_recipe(
    "lo-copper-dust-to-se-molten-copper",
    "copper-dust",
    "kr-enriched-copper",
    "se-molten-copper",
    "se-molten-copper"
  )
end

---------------------------------------
-- Optional: remove iron plate from all rocket fuel recipes
---------------------------------------

local remove_iron_from_rocket_fuel = settings.startup["lod-k2se-remove-iron-from-rocket-fuel"]
  and settings.startup["lod-k2se-remove-iron-from-rocket-fuel"].value

local function recipe_produces_item(recipe, item_name)
  if recipe.result and recipe.result == item_name then
    return true
  end
  for _, r in pairs(recipe.results or {}) do
    local rname = r.name or r[1]
    if rname == item_name then
      return true
    end
  end
  return false
end

local function remove_ingredient_by_name(ingredients, item_name)
  if not ingredients then return end
  for i = #ingredients, 1, -1 do
    local ing = ingredients[i]
    local iname = ing.name or ing[1]
    if iname == item_name then
      table.remove(ingredients, i)
    end
  end
end

if remove_iron_from_rocket_fuel then
  for _, recipe in pairs(data.raw.recipe or {}) do
    if recipe_produces_item(recipe, "rocket-fuel") then
      remove_ingredient_by_name(recipe.ingredients, "iron-plate")
      if recipe.normal then
        remove_ingredient_by_name(recipe.normal.ingredients, "iron-plate")
      end
      if recipe.expensive then
        remove_ingredient_by_name(recipe.expensive.ingredients, "iron-plate")
      end
    end
  end
end

---------------------------------------
-- Optional: remove sand from Space Exploration ingot recipes
---------------------------------------

local remove_sand_from_se_ingots = settings.startup["lod-k2se-remove-sand-from-se-ingots"]
  and settings.startup["lod-k2se-remove-sand-from-se-ingots"].value

local function recipe_has_result_matching(recipe, pattern)
  if recipe.result and string.match(recipe.result, pattern) then
    return true
  end
  for _, r in pairs(recipe.results or {}) do
    local rname = r.name or r[1]
    if rname and string.match(rname, pattern) then
      return true
    end
  end
  return false
end

local function is_se_ingot_recipe(recipe)
  if not recipe or not recipe.name then return false end
  if not string.match(recipe.name, "^se%-") then return false end
  if string.match(recipe.name, "%-ingot$") then return true end
  return recipe_has_result_matching(recipe, "^se%-.*%-ingot$")
end

if remove_sand_from_se_ingots and mods and mods["space-exploration"] then
  for _, recipe in pairs(data.raw.recipe or {}) do
    if is_se_ingot_recipe(recipe) then
      remove_ingredient_by_name(recipe.ingredients, "sand")
      if recipe.normal then
        remove_ingredient_by_name(recipe.normal.ingredients, "sand")
      end
      if recipe.expensive then
        remove_ingredient_by_name(recipe.expensive.ingredients, "sand")
      end
    end
  end
end

---------------------------------------
-- Optional: add final cooling thermofluid recipe
---------------------------------------

local add_final_cooling_thermofluid = settings.startup["lod-k2se-add-final-cooling-thermofluid"]
  and settings.startup["lod-k2se-add-final-cooling-thermofluid"].value

if add_final_cooling_thermofluid and mods and mods["space-exploration"] then
  local source = data.raw.recipe["se-radiating-space-coolant-slow"]
  if source and not data.raw.recipe["lo-final-cooling-thermofluid"] then
    local recipe = deepcopy(source)
    recipe.name = "lo-final-cooling-thermofluid"
    recipe.localised_name = {"recipe-name.lo-final-cooling-thermofluid"}
    recipe.ingredients = {
      { type = "fluid", name = "se-space-coolant-hot", amount = 50 }
    }
    recipe.results = {
      { type = "fluid", name = "se-space-coolant-warm", amount = 50 }
    }
    recipe.energy_required = 5
    recipe.enabled = false
    if recipe.normal then recipe.normal = nil end
    if recipe.expensive then recipe.expensive = nil end

    data:extend({ recipe })

    local tech = data.raw.technology["se-space-radiator-2"]
    if tech then
      tech.effects = tech.effects or {}
      local has_unlock = false
      for _, e in pairs(tech.effects) do
        if e.type == "unlock-recipe" and e.recipe == recipe.name then
          has_unlock = true
          break
        end
      end
      if not has_unlock then
        table.insert(tech.effects, { type = "unlock-recipe", recipe = recipe.name })
      end
    end
  end
end

---------------------------------------
-- Optional: set storehouse/warehouse inventory sizes
---------------------------------------

local storehouse_size = settings.startup["lod-k2se-storehouse-size"]
  and settings.startup["lod-k2se-storehouse-size"].value
  or 0

local warehouse_size = settings.startup["lod-k2se-warehouse-size"]
  and settings.startup["lod-k2se-warehouse-size"].value
  or 0

local function set_inventory_size_for_named_containers(container_type, name_part, size)
  if size <= 0 then return end
  for name, prototype in pairs(data.raw[container_type] or {}) do
    if string.find(name, name_part, 1, true) then
      prototype.inventory_size = size
    end
  end
end

if mods and mods["Warehousing"] then
  set_inventory_size_for_named_containers("container", "storehouse", storehouse_size)
  set_inventory_size_for_named_containers("logistic-container", "storehouse", storehouse_size)
  set_inventory_size_for_named_containers("container", "warehouse", warehouse_size)
  set_inventory_size_for_named_containers("logistic-container", "warehouse", warehouse_size)
end

---------------------------------------
-- Optional: SE real catalyzes (3x catalyst plate flow, no net catalyst change)
---------------------------------------

local real_catalyzes = settings.startup["lod-k2se-real-catalyzes"]
  and settings.startup["lod-k2se-real-catalyzes"].value

local function is_catalyzed_se_recipe(recipe)
  if not recipe or not recipe.name then return false end
  if not string.match(recipe.name, "^se%-") then return false end
  local n = string.lower(recipe.name)
  return string.find(n, "catalysed", 1, true) or string.find(n, "catalyzed", 1, true)
end

local function item_name(entry)
  return entry and (entry.name or entry[1]) or nil
end

local function item_amount(entry)
  if not entry then return 0 end
  if type(entry.amount) == "number" then return entry.amount end
  if type(entry.amount_max) == "number" then return entry.amount_max end
  if type(entry.amount_min) == "number" then return entry.amount_min end
  if type(entry[2]) == "number" then return entry[2] end
  return 0
end

local function get_recipe_part_lists(recipe)
  local parts = {}
  if recipe.normal then
    table.insert(parts, { ingredients = recipe.normal.ingredients or {}, results = recipe.normal.results or {} })
  end
  if recipe.expensive then
    table.insert(parts, { ingredients = recipe.expensive.ingredients or {}, results = recipe.expensive.results or {} })
  end
  if #parts == 0 then
    table.insert(parts, { ingredients = recipe.ingredients or {}, results = recipe.results or {} })
  end
  return parts
end

local function collect_plate_totals(entries)
  local totals = {}
  local indexes = {}
  for i, e in ipairs(entries or {}) do
    if (e.type == nil or e.type == "item") then
      local n = item_name(e)
      if n and string.match(n, "%-plate$") then
        totals[n] = (totals[n] or 0) + item_amount(e)
        indexes[n] = indexes[n] or {}
        table.insert(indexes[n], i)
      end
    end
  end
  return totals, indexes
end

local function set_single_item_entry_amount(entries, indices, target_amount)
  if not indices or #indices == 0 then return end
  local first = indices[1]
  local e = entries[first]
  e.amount = target_amount
  e.amount_min = nil
  e.amount_max = nil
  e.probability = nil
  if e.ignored_by_stats ~= nil then
    e.ignored_by_stats = target_amount
  end
  for i = #indices, 2, -1 do
    table.remove(entries, indices[i])
  end
end

if real_catalyzes and mods and mods["space-exploration"] then
  for _, recipe in pairs(data.raw.recipe or {}) do
    if is_catalyzed_se_recipe(recipe) then
      for _, part in pairs(get_recipe_part_lists(recipe)) do
        local ing_totals, ing_indexes = collect_plate_totals(part.ingredients)
        local res_totals, res_indexes = collect_plate_totals(part.results)
        for plate_name, ing_amount in pairs(ing_totals) do
          local res_amount = res_totals[plate_name]
          if res_amount and ing_indexes[plate_name] and res_indexes[plate_name] then
            local target_amount = math.max(ing_amount, res_amount, 1) * 3
            set_single_item_entry_amount(part.ingredients, ing_indexes[plate_name], target_amount)
            set_single_item_entry_amount(part.results, res_indexes[plate_name], target_amount)
          end
        end
      end
    end
  end
end

---------------------------------------
-- SE Biosludge conservation
---------------------------------------

local function set_result_amount_by_name(results, result_name, amount)
  if not results then return false end
  for _, r in pairs(results) do
    local n = r.name or r[1]
    if n == result_name then
      r.name = result_name
      r.type = r.type or "fluid"
      r.amount = amount
      r.amount_min = nil
      r.amount_max = nil
      r.probability = nil
      return true
    end
  end
  return false
end

local function remove_result_by_name(results, result_name)
  if not results then return end
  for i = #results, 1, -1 do
    local r = results[i]
    local n = r.name or r[1]
    if n == result_name then
      table.remove(results, i)
    end
  end
end

if mods and mods["space-exploration"] then
  local methane_to_crude = data.raw.recipe["se-bio-methane-to-crude-oil"]
  if methane_to_crude then
    set_result_amount_by_name(methane_to_crude.results, "se-bio-sludge", 90)
    if methane_to_crude.normal then
      set_result_amount_by_name(methane_to_crude.normal.results, "se-bio-sludge", 90)
    end
    if methane_to_crude.expensive then
      set_result_amount_by_name(methane_to_crude.expensive.results, "se-bio-sludge", 90)
    end
  end

  local sludge_decon = data.raw.recipe["se-bio-sludge-decontamination"]
  if sludge_decon then
    sludge_decon.results = {
      { type = "fluid", name = "se-bio-sludge", amount = 100 }
    }
    if sludge_decon.normal then
      sludge_decon.normal.results = {
        { type = "fluid", name = "se-bio-sludge", amount = 100 }
      }
    end
    if sludge_decon.expensive then
      sludge_decon.expensive.results = {
        { type = "fluid", name = "se-bio-sludge", amount = 100 }
      }
    end

    -- Safety cleanup for variant packs that use different byproduct names.
    remove_result_by_name(sludge_decon.results, "se-contaminated-scrap")
    remove_result_by_name(sludge_decon.results, "spoilage")
    if sludge_decon.normal then
      remove_result_by_name(sludge_decon.normal.results, "se-contaminated-scrap")
      remove_result_by_name(sludge_decon.normal.results, "spoilage")
    end
    if sludge_decon.expensive then
      remove_result_by_name(sludge_decon.expensive.results, "se-contaminated-scrap")
      remove_result_by_name(sludge_decon.expensive.results, "spoilage")
    end
  end
end

---------------------------------------
-- SE Alter space rails
---------------------------------------

local function set_item_ingredient_amount(ingredients, item_name, amount)
  if not ingredients then return end
  for _, ing in pairs(ingredients) do
    local n = ing.name or ing[1]
    if n == item_name then
      ing.name = item_name
      ing.type = ing.type or "item"
      ing.amount = amount
      return
    end
  end
  table.insert(ingredients, { type = "item", name = item_name, amount = amount })
end

if mods and mods["space-exploration"] then
  local space_rail = data.raw.recipe["se-space-rail"]
  if space_rail then
    remove_ingredient_by_name(space_rail.ingredients, "se-energy-catalogue-1")
    remove_ingredient_by_name(space_rail.ingredients, "steel-plate")
    set_item_ingredient_amount(space_rail.ingredients, "se-beryllium-plate", 20)

    if space_rail.normal then
      remove_ingredient_by_name(space_rail.normal.ingredients, "se-energy-catalogue-1")
      remove_ingredient_by_name(space_rail.normal.ingredients, "steel-plate")
      set_item_ingredient_amount(space_rail.normal.ingredients, "se-beryllium-plate", 20)
    end
    if space_rail.expensive then
      remove_ingredient_by_name(space_rail.expensive.ingredients, "se-energy-catalogue-1")
      remove_ingredient_by_name(space_rail.expensive.ingredients, "steel-plate")
      set_item_ingredient_amount(space_rail.expensive.ingredients, "se-beryllium-plate", 20)
    end
  end
end

---------------------------------------
-- Optional: simplify recipes
---------------------------------------

local simplify_recipes = settings.startup["lod-k2se-simplify-recipes"]
  and settings.startup["lod-k2se-simplify-recipes"].value

if simplify_recipes then
  local pyroflux = data.raw.recipe["se-pyroflux"]
  if pyroflux then
    remove_ingredient_by_name(pyroflux.ingredients, "kr-sand")
    remove_ingredient_by_name(pyroflux.ingredients, "sand")
    if pyroflux.normal then
      remove_ingredient_by_name(pyroflux.normal.ingredients, "kr-sand")
      remove_ingredient_by_name(pyroflux.normal.ingredients, "sand")
    end
    if pyroflux.expensive then
      remove_ingredient_by_name(pyroflux.expensive.ingredients, "kr-sand")
      remove_ingredient_by_name(pyroflux.expensive.ingredients, "sand")
    end
  end
end

---------------------------------------
-- Optional: remove sand from molten casting recipes
---------------------------------------

local remove_sand_from_casting = settings.startup["lod-k2se-remove-sand-from-casting"]
  and settings.startup["lod-k2se-remove-sand-from-casting"].value

local function has_molten_fluid_input(ingredients)
  for _, ing in pairs(ingredients or {}) do
    local iname = ing.name or ing[1]
    local itype = ing.type or "item"
    if itype == "fluid" and iname and string.find(iname, "molten", 1, true) then
      return true
    end
  end
  return false
end

local function has_ingot_or_plate_output(recipe, results)
  if recipe and recipe.result and (string.match(recipe.result, "%-ingot$") or string.match(recipe.result, "%-plate$")) then
    return true
  end
  for _, r in pairs(results or {}) do
    local rname = r.name or r[1]
    if rname and (string.match(rname, "%-ingot$") or string.match(rname, "%-plate$")) then
      return true
    end
  end
  return false
end

local function strip_sand_from_part(ingredients)
  remove_ingredient_by_name(ingredients, "sand")
  remove_ingredient_by_name(ingredients, "kr-sand")
end

if remove_sand_from_casting then
  for _, recipe in pairs(data.raw.recipe or {}) do
    if recipe.normal or recipe.expensive then
      if recipe.normal
        and has_molten_fluid_input(recipe.normal.ingredients)
        and has_ingot_or_plate_output(recipe.normal, recipe.normal.results) then
        strip_sand_from_part(recipe.normal.ingredients)
      end
      if recipe.expensive
        and has_molten_fluid_input(recipe.expensive.ingredients)
        and has_ingot_or_plate_output(recipe.expensive, recipe.expensive.results) then
        strip_sand_from_part(recipe.expensive.ingredients)
      end
    elseif has_molten_fluid_input(recipe.ingredients) and has_ingot_or_plate_output(recipe, recipe.results) then
      strip_sand_from_part(recipe.ingredients)
    end
  end
end

---------------------------------------
-- Optional: move loader unlocks to logistics technologies
---------------------------------------

local move_loader_tech = settings.startup["lod-k2se-move-loader-tech-to-logistics"]
  and settings.startup["lod-k2se-move-loader-tech-to-logistics"].value

local function lower(s) return string.lower(s or "") end

local function get_recipe_ingredients(recipe)
  if recipe.normal and recipe.normal.ingredients then
    return recipe.normal.ingredients
  end
  return recipe.ingredients or {}
end

local function ingredient_name(ing)
  return ing.name or ing[1]
end

local function find_tech_unlocking_recipe(recipe_name)
  for _, tech in pairs(data.raw.technology or {}) do
    for _, effect in pairs(tech.effects or {}) do
      if effect.type == "unlock-recipe" and effect.recipe == recipe_name then
        return tech.name
      end
    end
  end
  return nil
end

local function find_belt_ingredient_in_recipe(recipe)
  local ingredients = get_recipe_ingredients(recipe)
  for _, ing in pairs(ingredients) do
    local iname = ingredient_name(ing)
    if iname and data.raw.item and data.raw.item[iname] then
      if string.find(lower(iname), "transport%-belt") then
        return iname
      end
    end
  end
  return nil
end

local function add_unlock_effect(tech, recipe_name)
  tech.effects = tech.effects or {}
  for _, e in pairs(tech.effects) do
    if e.type == "unlock-recipe" and e.recipe == recipe_name then
      return
    end
  end
  table.insert(tech.effects, { type = "unlock-recipe", recipe = recipe_name })
end

local function collect_items_placing_entities(entity_bucket)
  local placed_item_names = {}
  local function scan_item_bucket(bucket)
    for name, proto in pairs(bucket or {}) do
      if proto.place_result and entity_bucket[proto.place_result] then
        placed_item_names[name] = true
      end
    end
  end
  scan_item_bucket(data.raw.item)
  scan_item_bucket(data.raw["item-with-entity-data"])
  scan_item_bucket(data.raw["item-with-tags"])
  return placed_item_names
end

local function find_recipe_by_result_item(item_name)
  for _, recipe in pairs(data.raw.recipe or {}) do
    if not recipe.hidden and not recipe.hide_from_player_crafting and not recipe.hidden_in_factoriopedia then
      if recipe.result and recipe.result == item_name then
        return recipe
      end
      for _, r in pairs(recipe.results or {}) do
        local rname = r.name or r[1]
        if rname == item_name then
          return recipe
        end
      end
    end
  end
  return nil
end

if move_loader_tech then
  local moved_recipe_names = {}
  local loader_entities = {}
  for name, _ in pairs(data.raw.loader or {}) do
    loader_entities[name] = true
  end
  for name, _ in pairs(data.raw["loader-1x1"] or {}) do
    loader_entities[name] = true
  end

  -- Step 1 + 2: loader entities -> item -> recipe with belt ingredient.
  local loader_items = collect_items_placing_entities(loader_entities)
  local loaders_by_belt = {}
  for item_name, _ in pairs(loader_items) do
    local recipe = find_recipe_by_result_item(item_name)
    if recipe then
      local belt_item = find_belt_ingredient_in_recipe(recipe)
      if belt_item then
        loaders_by_belt[belt_item] = loaders_by_belt[belt_item] or {}
        table.insert(loaders_by_belt[belt_item], recipe)
      end
    end
  end

  -- Step 3: underground belts with recipes that include belt ingredient.
  local underground_entities = {}
  for name, _ in pairs(data.raw["underground-belt"] or {}) do
    underground_entities[name] = true
  end
  local underground_items = collect_items_placing_entities(underground_entities)
  local underground_by_belt = {}
  for item_name, _ in pairs(underground_items) do
    local recipe = find_recipe_by_result_item(item_name)
    if recipe then
      local belt_item = find_belt_ingredient_in_recipe(recipe)
      if belt_item then
        underground_by_belt[belt_item] = underground_by_belt[belt_item] or {}
        table.insert(underground_by_belt[belt_item], recipe)
      end
    end
  end

  -- Step 4 + 5: match by belt item, then move loader unlock to tech of matched underground recipe.
  for belt_item, loader_recipes in pairs(loaders_by_belt) do
    local underground_recipes = underground_by_belt[belt_item]
    if underground_recipes and #underground_recipes > 0 then
      local target_tech_name = find_tech_unlocking_recipe(underground_recipes[1].name)
      local target_tech = target_tech_name and data.raw.technology[target_tech_name] or nil
      if target_tech then
        for _, recipe in pairs(loader_recipes) do
          add_unlock_effect(target_tech, recipe.name)
          recipe.enabled = false
          moved_recipe_names[recipe.name] = true
        end
      end
    end
  end

  -- Hide dedicated loader techs that only served those unlocks.
  for _, tech in pairs(data.raw.technology or {}) do
    local tname = lower(tech.name)
    if string.find(tname, "loader", 1, true)
      and not string.find(tname, "stack", 1, true)
      and not string.find(tname, "lane", 1, true)
      and not string.find(tname, "split", 1, true)
      and tech.effects then
      local new_effects = {}
      local removed_any = false
      for _, e in pairs(tech.effects) do
        if e.type == "unlock-recipe" and moved_recipe_names[e.recipe] then
          removed_any = true
        else
          table.insert(new_effects, e)
        end
      end
      if removed_any then
        tech.effects = new_effects
        if #new_effects == 0 then
          tech.hidden = true
          tech.enabled = false
        end
      end
    end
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
