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

  local function list_has_ingredient(list, ingredient_name)
    for _, ing in pairs(list or {}) do
      local n = ing.name or ing[1]
      if n == ingredient_name then
        return true
      end
    end
    return false
  end

  local function recipe_has_ingredient(recipe, ingredient_name)
    if list_has_ingredient(recipe.ingredients, ingredient_name) then return true end
    if recipe.normal and list_has_ingredient(recipe.normal.ingredients, ingredient_name) then return true end
    if recipe.expensive and list_has_ingredient(recipe.expensive.ingredients, ingredient_name) then return true end
    return false
  end

  local sulfuric_recipes = yd.findRecipes({{ results = "sulfuric-acid" }}, exp)
  log("lod-k2se sulfuric-acid scan: found recipes=" .. tostring(#sulfuric_recipes))
  for _, recipe in pairs(sulfuric_recipes) do
    if recipe.name ~= "request-sulfuric-acid" then
      local had_iron_plate = recipe_has_ingredient(recipe, "iron-plate")
      log("lod-k2se sulfuric-acid before: " .. recipe.name .. " iron-plate=" .. tostring(had_iron_plate))

      -- Keep yd syntax as requested.
      yd.changeItemTable(recipe, "ingredients", exp)
        .byName("iron%-plate")
        .remove()

      -- Force removal on all variants so no recipe mode keeps iron-plate.
      remove_ingredient_by_name(recipe.ingredients, "iron-plate")
      if recipe.normal then
        remove_ingredient_by_name(recipe.normal.ingredients, "iron-plate")
      end
      if recipe.expensive then
        remove_ingredient_by_name(recipe.expensive.ingredients, "iron-plate")
      end

      local has_iron_plate = recipe_has_ingredient(recipe, "iron-plate")
      log("lod-k2se sulfuric-acid after: " .. recipe.name .. " iron-plate=" .. tostring(has_iron_plate))
    end
  end
end

---------------------------------------
-- Optional: remove electronic components item usage
---------------------------------------

local remove_electronic_components = settings.startup["lod-k2se-remove-electronic-components"]
  and settings.startup["lod-k2se-remove-electronic-components"].value

local function merge_duplicate_item_ingredients(ingredients)
  if not ingredients then return end
  local index_by_key = {}
  for i = #ingredients, 1, -1 do
    local ing = ingredients[i]
    local iname = ing.name or ing[1]
    local itype = ing.type or "item"
    if iname and itype == "item" then
      local key = itype .. ":" .. iname
      local existing = index_by_key[key]
      if existing then
        local a1 = ingredients[existing].amount or ingredients[existing][2]
        local a2 = ing.amount or ing[2]
        if type(a1) == "number" and type(a2) == "number" then
          if ingredients[existing].amount ~= nil then
            ingredients[existing].amount = a1 + a2
          else
            ingredients[existing][2] = a1 + a2
          end
          table.remove(ingredients, i)
        end
      else
        index_by_key[key] = i
      end
    end
  end
end

local function replace_item_ingredient(ingredients, old_name, new_name)
  if not ingredients then return end
  for _, ing in pairs(ingredients) do
    local iname = ing.name or ing[1]
    if iname == old_name then
      if ing.name then
        ing.name = new_name
      else
        ing[1] = new_name
      end
      ing.type = ing.type or "item"
    end
  end
  merge_duplicate_item_ingredients(ingredients)
end

if remove_electronic_components and mods and mods["Krastorio2"] then
  for _, recipe in pairs(data.raw.recipe or {}) do
    local replacement_name = (recipe.name == "advanced-circuit") and "plastic-bar" or "advanced-circuit"
    replace_item_ingredient(recipe.ingredients, "kr-electronic-components", replacement_name)
    if recipe.normal then
      replace_item_ingredient(recipe.normal.ingredients, "kr-electronic-components", replacement_name)
    end
    if recipe.expensive then
      replace_item_ingredient(recipe.expensive.ingredients, "kr-electronic-components", replacement_name)
    end
  end
end

---------------------------------------
-- Optional: alternative vitamelange bloom recipes
---------------------------------------

local alt_vitamelange_bloom = settings.startup["lod-k2se-alt-vitamelange-bloom"]
  and settings.startup["lod-k2se-alt-vitamelange-bloom"].value

local debug_logging = settings.startup["lod-k2se-debug-logging"]
  and settings.startup["lod-k2se-debug-logging"].value

local function replace_nugget_with_bloom(ingredients)
  if not ingredients then return false end
  local changed = false
  local before_amount = 0
  local after_amount = 0
  for _, ing in pairs(ingredients) do
    local iname = ing.name or ing[1]
    local itype = ing.type or "item"
    if itype == "item" and iname == "se-vitamelange-nugget" then
      local current_amount = ing.amount or ing[2] or 1
      local new_amount = math.max(1, math.floor(current_amount * 0.5))
      before_amount = before_amount + current_amount
      after_amount = after_amount + new_amount
      if ing.name then
        ing.name = "se-vitamelange-bloom"
        ing.amount = new_amount
      else
        ing[1] = "se-vitamelange-bloom"
        ing[2] = new_amount
      end
      changed = true
    end
  end
  return changed, before_amount, after_amount
end

if alt_vitamelange_bloom and mods and mods["space-exploration"] then
  local target_recipes = {
    "se-bio-sludge-from-vitamelange",
    "biosulfur",
  }

  local function apply_bloom_overlay_icon(recipe)
    local icons = nil
    if recipe.icons then
      icons = deepcopy(recipe.icons)
    elseif recipe.icon then
      icons = {{
        icon = recipe.icon,
        icon_size = recipe.icon_size or 64,
        icon_mipmaps = recipe.icon_mipmaps
      }}
    else
      icons = {}
    end

    table.insert(icons, {
      icon = "__space-exploration-graphics__/graphics/icons/vitamelange-bloom.png",
      icon_size = 64,
      scale = 0.28,
      shift = { 8, -8 },
      draw_background = true,
    })

    recipe.icons = icons
    recipe.icon = nil
    recipe.icon_size = nil
    recipe.icon_mipmaps = nil
  end

  local function create_alt_bloom_recipe(source_name)
    local source = data.raw.recipe and data.raw.recipe[source_name]
    if not source then
      if debug_logging then
        log("lod-k2se vitamelange-alt: source missing: " .. source_name)
      end
      return
    end

    local new_name = source_name .. "-alt-vitamelange-bloom"
    if data.raw.recipe[new_name] then
      if debug_logging then
        log("lod-k2se vitamelange-alt: already exists: " .. new_name)
      end
      return
    end

    local new_recipe = deepcopy(source)
    local changed = false
    local before_amount_total = 0
    local after_amount_total = 0

    if new_recipe.normal or new_recipe.expensive then
      if new_recipe.normal and new_recipe.normal.ingredients then
        local c, b, a = replace_nugget_with_bloom(new_recipe.normal.ingredients)
        changed = c or changed
        before_amount_total = before_amount_total + b
        after_amount_total = after_amount_total + a
      end
      if new_recipe.expensive and new_recipe.expensive.ingredients then
        local c, b, a = replace_nugget_with_bloom(new_recipe.expensive.ingredients)
        changed = c or changed
        before_amount_total = before_amount_total + b
        after_amount_total = after_amount_total + a
      end
    elseif new_recipe.ingredients then
      local c, b, a = replace_nugget_with_bloom(new_recipe.ingredients)
      changed = c or changed
      before_amount_total = before_amount_total + b
      after_amount_total = after_amount_total + a
    end

    if not changed then
      if debug_logging then
        log("lod-k2se vitamelange-alt: no nugget ingredient found in " .. source_name)
      end
      return
    end

    new_recipe.name = new_name
    new_recipe.localised_name = {"", {"recipe-name." .. source_name}, " (Bloom)"}
    apply_bloom_overlay_icon(new_recipe)
    data:extend({ new_recipe })
    add_unlock_from_source(new_name, source_name)

    if debug_logging then
      log("lod-k2se vitamelange-alt: created " .. new_name
        .. " from " .. source_name
        .. " nugget=" .. tostring(before_amount_total)
        .. " bloom=" .. tostring(after_amount_total))
    end
  end

  for _, name in pairs(target_recipes) do
    create_alt_bloom_recipe(name)
  end
end

---------------------------------------
-- Optional: aeroframe pole from beryl
---------------------------------------

local aeroframe_pole_from_beryl = settings.startup["lod-k2se-aeroframe-pole-from-beryl"]
  and settings.startup["lod-k2se-aeroframe-pole-from-beryl"].value

if aeroframe_pole_from_beryl and mods and mods["space-exploration"] then
  local pole_recipe = data.raw.recipe and data.raw.recipe["se-aeroframe-pole"]
  if pole_recipe then
    remove_ingredient_by_name(pole_recipe.ingredients, "iron-stick")
    if pole_recipe.normal then
      remove_ingredient_by_name(pole_recipe.normal.ingredients, "iron-stick")
    end
    if pole_recipe.expensive then
      remove_ingredient_by_name(pole_recipe.expensive.ingredients, "iron-stick")
    end
  end

  local cast_name = "casting-se-aeroframe-pole-beryl"
  if not data.raw.recipe[cast_name] and data.raw.fluid and data.raw.fluid["se-molten-beryllium"] then
    local cast_recipe = {
      type = "recipe",
      name = cast_name,
      category = "casting",
      enabled = false,
      energy_required = 5,
      allow_productivity = true,
      icons = {
        { icon = "__space-exploration-graphics__/graphics/icons/aeroframe-pole.png", icon_size = 64, shift = {2, 0} },
        {
          draw_background = true,
          icon = "__space-exploration-graphics__/graphics/icons/fluid/molten-beryllium.png",
          icon_size = 64,
          scale = 0.25,
          shift = { -7, -7 },
        },
      },
      ingredients = {
        { type = "fluid", name = "se-molten-beryllium", amount = 50 },
      },
      results = {
        { type = "item", name = "se-aeroframe-pole", amount = 1 },
      },
      subgroup = "advanced-assembling",
      order = "a[space-productivity]-a[aeroframe-pole]-z-casting",
    }

    data:extend({ cast_recipe })
    add_unlock_from_source(cast_name, "se-aeroframe-pole")

    if debug_logging then
      log("lod-k2se aeroframe-beryl: created " .. cast_name .. " (50 molten beryllium -> 1 se-aeroframe-pole)")
    end
  elseif debug_logging then
    log("lod-k2se aeroframe-beryl: casting recipe already exists or molten fluid missing")
  end
end

---------------------------------------
-- Optional: allow Krastorio 2 heavy rockets on normal rocket platforms
---------------------------------------

local allow_heavy_rockets = settings.startup["lod-k2se-allow-heavy-rockets"]
  and settings.startup["lod-k2se-allow-heavy-rockets"].value

local function remap_heavy_rocket_category_in_attack_parameters(attack)
  if type(attack) ~= "table" then return end

  if attack.ammo_category == "kr-heavy-rocket" then
    attack.ammo_category = "rocket"
  end

  if type(attack.ammo_categories) == "table" then
    for i, cat in pairs(attack.ammo_categories) do
      if cat == "kr-heavy-rocket" then
        attack.ammo_categories[i] = "rocket"
      end
    end
  end

  if type(attack.attacks) == "table" then
    for _, sub in pairs(attack.attacks) do
      remap_heavy_rocket_category_in_attack_parameters(sub)
    end
  end
end

if allow_heavy_rockets and mods and mods["Krastorio2"] then
  -- Remap all heavy-rocket ammo to normal rocket category.
  for _, ammo in pairs(data.raw.ammo or {}) do
    if ammo.ammo_category == "kr-heavy-rocket" then
      ammo.ammo_category = "rocket"
    end
    if type(ammo.ammo_type) == "table" and ammo.ammo_type.category == "kr-heavy-rocket" then
      ammo.ammo_type.category = "rocket"
    end
  end

  -- Remap all weapon attack parameters using heavy-rocket category.
  for _, bucket in pairs(data.raw or {}) do
    for _, proto in pairs(bucket or {}) do
      if proto.attack_parameters then
        remap_heavy_rocket_category_in_attack_parameters(proto.attack_parameters)
      end
    end
  end
end

---------------------------------------
-- Optional: coal from wood
---------------------------------------

local coal_from_wood = settings.startup["lod-k2se-coal-from-wood"]
  and settings.startup["lod-k2se-coal-from-wood"].value

if coal_from_wood and not data.raw.recipe["lo-coal-from-wood"] then
  data:extend({
    {
      type = "recipe",
      name = "lo-coal-from-wood",
      category = "smelting",
      enabled = true,
      energy_required = 5,
      ingredients = {
        { type = "item", name = "wood", amount = 5 },
      },
      results = {
        { type = "item", name = "coal", amount = 1 },
      },
      allow_productivity = true,
    }
  })
end

---------------------------------------
-- Optional: double oil cracking output
---------------------------------------

local double_oil_cracking_output = settings.startup["lod-k2se-double-oil-cracking-output"]
  and settings.startup["lod-k2se-double-oil-cracking-output"].value

local function multiply_results_amount(results, factor)
  if not results then return end
  for _, r in pairs(results) do
    if type(r.amount) == "number" then
      r.amount = r.amount * factor
    elseif type(r[2]) == "number" then
      r[2] = r[2] * factor
    end
    if type(r.amount_min) == "number" then
      r.amount_min = r.amount_min * factor
    end
    if type(r.amount_max) == "number" then
      r.amount_max = r.amount_max * factor
    end
  end
end

if double_oil_cracking_output then
  for _, recipe_name in pairs({ "heavy-oil-cracking", "light-oil-cracking" }) do
    local recipe = data.raw.recipe and data.raw.recipe[recipe_name]
    if recipe then
      multiply_results_amount(recipe.results, 2)
      if recipe.normal then
        multiply_results_amount(recipe.normal.results, 2)
      end
      if recipe.expensive then
        multiply_results_amount(recipe.expensive.results, 2)
      end
    end
  end
end

---------------------------------------
-- Optional: boost advanced furnaces
---------------------------------------

local boost_advanced_furnaces = settings.startup["lod-k2se-boost-advanced-furnaces"]
  and settings.startup["lod-k2se-boost-advanced-furnaces"].value

if boost_advanced_furnaces then
  local af_plus = (data.raw["assembling-machine"] and data.raw["assembling-machine"]["advanced-furnace"])
    or (data.raw.furnace and data.raw.furnace["advanced-furnace"])
  if af_plus then
    af_plus.crafting_speed = 20
  end

  local k2_af = data.raw["assembling-machine"] and data.raw["assembling-machine"]["kr-advanced-furnace"]
  if k2_af then
    k2_af.crafting_speed = 60
    k2_af.module_slots = 8
    k2_af.base_productivity = 0.8
  end
end

---------------------------------------
-- Optional: simplify casting recipes (recursive molten substitution, 50% discount)
---------------------------------------

local simplify_casting_recipes = settings.startup["lod-k2se-simplify-casting-recipes"]
  and settings.startup["lod-k2se-simplify-casting-recipes"].value

local function entry_name(entry)
  return entry and (entry.name or entry[1]) or nil
end

local function entry_amount(entry)
  if not entry then return 0 end
  if type(entry.amount) == "number" then return entry.amount end
  if type(entry[2]) == "number" then return entry[2] end
  if type(entry.amount_min) == "number" and type(entry.amount_max) == "number" then
    return (entry.amount_min + entry.amount_max) * 0.5
  end
  if type(entry.amount_min) == "number" then return entry.amount_min end
  if type(entry.amount_max) == "number" then return entry.amount_max end
  return 0
end

local function result_amount_for_item(recipe_like, item_name)
  local total = 0
  if recipe_like.result == item_name then
    total = total + (recipe_like.result_count or 1)
  end
  for _, r in pairs(recipe_like.results or {}) do
    local n = entry_name(r)
    local rtype = r.type or "item"
    if rtype == "item" and n == item_name then
      local a = entry_amount(r)
      local p = r.probability or 1
      total = total + (a * p)
    end
  end
  return total
end

local function choose_recipe_ingredients_and_results(recipe)
  if recipe.normal then
    return recipe.normal.ingredients or {}, recipe.normal.results or {}
  end
  return recipe.ingredients or {}, recipe.results or {}
end

local function map_total(map)
  local s = 0
  for _, v in pairs(map or {}) do s = s + v end
  return s
end

if simplify_casting_recipes then
  local casting_candidates_by_item = {}

  for _, recipe in pairs(data.raw.recipe or {}) do
    local ingredients, results = choose_recipe_ingredients_and_results(recipe)
    local has_molten_input = false

    for _, ing in pairs(ingredients or {}) do
      local iname = entry_name(ing)
      local itype = ing.type or "item"
      if itype == "fluid" and iname and string.find(iname, "molten", 1, true) then
        has_molten_input = true
        break
      end
    end

    if has_molten_input then
      local products = {}
      if recipe.result then
        products[recipe.result] = recipe.result_count or 1
      end
      for _, r in pairs(results or {}) do
        local rname = entry_name(r)
        local rtype = r.type or "item"
        if rtype == "item" and rname then
          products[rname] = (products[rname] or 0) + (entry_amount(r) * (r.probability or 1))
        end
      end

      for product_name, amount_out in pairs(products) do
        if amount_out > 0 then
          casting_candidates_by_item[product_name] = casting_candidates_by_item[product_name] or {}
          table.insert(casting_candidates_by_item[product_name], {
            recipe_name = recipe.name,
            ingredients = deepcopy(ingredients or {}),
            amount_out = amount_out,
          })
        end
      end
    end
  end

  local molten_cost_cache = {}

  local function resolve_molten_cost_per_item(item_name, stack)
    if molten_cost_cache[item_name] ~= nil then
      return molten_cost_cache[item_name]
    end
    stack = stack or {}
    if stack[item_name] then
      molten_cost_cache[item_name] = false
      return false
    end

    local candidates = casting_candidates_by_item[item_name]
    if not candidates or #candidates == 0 then
      molten_cost_cache[item_name] = false
      return false
    end

    stack[item_name] = true
    local best = nil
    local best_total = nil

    for _, cand in pairs(candidates) do
      local molten_map = {}
      local valid = true

      for _, ing in pairs(cand.ingredients or {}) do
        local iname = entry_name(ing)
        local itype = ing.type or "item"
        local iamnt = entry_amount(ing)

        if iamnt > 0 then
          if itype == "fluid" and iname and string.find(iname, "molten", 1, true) then
            molten_map[iname] = (molten_map[iname] or 0) + iamnt
          elseif itype == "item" and iname then
            local sub_cost = resolve_molten_cost_per_item(iname, stack)
            if not sub_cost then
              valid = false
              break
            end
            for fluid_name, fluid_amount in pairs(sub_cost) do
              local discounted = math.floor(fluid_amount * iamnt * 0.5)
              if discounted > 0 then
                molten_map[fluid_name] = (molten_map[fluid_name] or 0) + discounted
              end
            end
          else
            valid = false
            break
          end
        end
      end

      if valid and cand.amount_out and cand.amount_out > 0 then
        local per_item = {}
        for fluid_name, fluid_amount in pairs(molten_map) do
          per_item[fluid_name] = fluid_amount / cand.amount_out
        end
        local total = map_total(per_item)
        if best_total == nil or total < best_total then
          best_total = total
          best = per_item
        end
      end
    end

    stack[item_name] = nil
    molten_cost_cache[item_name] = best or false
    return molten_cost_cache[item_name]
  end

  local function add_or_increase_fluid_ingredient(ingredients, fluid_name, amount)
    if amount <= 0 then return end
    for _, ing in pairs(ingredients) do
      local iname = entry_name(ing)
      local itype = ing.type or "item"
      if itype == "fluid" and iname == fluid_name then
        ing.amount = (entry_amount(ing) or 0) + amount
        ing[2] = nil
        return
      end
    end
    table.insert(ingredients, { type = "fluid", name = fluid_name, amount = amount })
  end

  local function rewrite_recipe_part_for_molten_substitution(ingredients)
    if not ingredients then return end

    local has_molten_input = false
    for _, ing in pairs(ingredients) do
      local iname = entry_name(ing)
      local itype = ing.type or "item"
      if itype == "fluid" and iname and string.find(iname, "molten", 1, true) then
        has_molten_input = true
        break
      end
    end
    if not has_molten_input then return end

    local extra_molten = {}
    local removed_indices = {}

    for idx, ing in pairs(ingredients) do
      local iname = entry_name(ing)
      local itype = ing.type or "item"
      local iamnt = entry_amount(ing)
      if itype == "item" and iname and iamnt > 0 then
        local molten_per_item = resolve_molten_cost_per_item(iname, {})
        if molten_per_item then
          for fluid_name, per_item_amount in pairs(molten_per_item) do
            local discounted = math.floor(per_item_amount * iamnt * 0.5)
            if discounted > 0 then
              extra_molten[fluid_name] = (extra_molten[fluid_name] or 0) + discounted
            end
          end
          table.insert(removed_indices, idx)
        end
      end
    end

    table.sort(removed_indices, function(a, b) return a > b end)
    for _, idx in pairs(removed_indices) do
      table.remove(ingredients, idx)
    end

    for fluid_name, amount in pairs(extra_molten) do
      add_or_increase_fluid_ingredient(ingredients, fluid_name, amount)
    end
  end

  for _, recipe in pairs(data.raw.recipe or {}) do
    if recipe.normal or recipe.expensive then
      if recipe.normal and recipe.normal.ingredients then
        rewrite_recipe_part_for_molten_substitution(recipe.normal.ingredients)
      end
      if recipe.expensive and recipe.expensive.ingredients then
        rewrite_recipe_part_for_molten_substitution(recipe.expensive.ingredients)
      end
    elseif recipe.ingredients then
      rewrite_recipe_part_for_molten_substitution(recipe.ingredients)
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
-- Optional: faster filtration facilities
---------------------------------------

local faster_filtration = settings.startup["lod-k2se-faster-filtration"]
  and settings.startup["lod-k2se-faster-filtration"].value

local function multiply_energy_usage_value(energy_usage, factor)
  if type(energy_usage) == "number" then
    return energy_usage * factor
  end
  if type(energy_usage) ~= "string" then
    return energy_usage
  end

  local n, unit = string.match(energy_usage, "^%s*([%d%.]+)%s*([%a]+)%s*$")
  if n and unit then
    return tostring(tonumber(n) * factor) .. unit
  end
  return energy_usage
end

local function multiply_machine_speed_and_energy(entity_name, factor)
  local machine = (data.raw["assembling-machine"] and data.raw["assembling-machine"][entity_name])
    or (data.raw.furnace and data.raw.furnace[entity_name])

  if not machine then return end

  if type(machine.crafting_speed) == "number" then
    machine.crafting_speed = machine.crafting_speed * factor
  end
  machine.energy_usage = multiply_energy_usage_value(machine.energy_usage, factor)
end

if faster_filtration then
  multiply_machine_speed_and_energy("kr-filtration-plant", 10)
  multiply_machine_speed_and_energy("se-space-decontamination-facility", 10)
  multiply_machine_speed_and_energy("se-space-decontamination-facility-grounded", 10)
end

---------------------------------------
-- Enriched iron -> iron dust should be crusher recipe
---------------------------------------

do
  local enriched_iron_dust = data.raw.recipe["lo-kr-enriched-iron-to-iron-dust"]
  if enriched_iron_dust then
    local source_crush = data.raw.recipe["kr-crush-kr-enriched-iron"]
    local target_category = (source_crush and source_crush.category) or "kr-void-crushing"
    enriched_iron_dust.category = target_category
    if enriched_iron_dust.normal then
      enriched_iron_dust.normal.category = target_category
    end
    if enriched_iron_dust.expensive then
      enriched_iron_dust.expensive.category = target_category
    end
  end
end

---------------------------------------
-- Optional: remove enriched ore byproducts from EV chunk/clump recipes
---------------------------------------

local remove_enriched_ores_from_ev = settings.startup["lod-k2se-remove-enriched-ores-from-ev"]
  and settings.startup["lod-k2se-remove-enriched-ores-from-ev"].value

local function get_result_entry_amount(result)
  if not result then return 0 end
  if type(result.amount) == "number" then return result.amount end
  if type(result[2]) == "number" then return result[2] end
  if type(result.amount_min) == "number" and type(result.amount_max) == "number" then
    return (result.amount_min + result.amount_max) * 0.5
  end
  if type(result.amount_min) == "number" then return result.amount_min end
  if type(result.amount_max) == "number" then return result.amount_max end
  return 0
end

local function find_result_index(results, item_name)
  if not results then return nil end
  for idx, r in pairs(results) do
    local rname = r.name or r[1]
    local rtype = r.type or "item"
    if rtype == "item" and rname == item_name then
      return idx
    end
  end
  return nil
end

local function add_to_item_result_amount(results, idx, amount_to_add)
  local r = results and results[idx]
  if not r or amount_to_add == 0 then return end

  local base = get_result_entry_amount(r)
  local total = base + amount_to_add
  r.type = r.type or "item"
  r.amount = total
  r.amount_min = nil
  r.amount_max = nil
  r.probability = nil
  r[2] = nil
end

local function rewrite_ev_recipe_results(results)
  if not results then return end

  local mapping = {
    ["kr-enriched-copper"] = { "copper-clump", "copper-chunk" },
    ["kr-enriched-iron"] = { "iron-clump", "iron-chunk" },
    ["kr-enriched-rare-metals"] = { "rare-metals-clump", "rare-metals-chunk" },
  }

  for enriched_name, targets in pairs(mapping) do
    local enriched_idx = find_result_index(results, enriched_name)
    if enriched_idx then
      local enriched = results[enriched_idx]
      local enriched_amount = get_result_entry_amount(enriched) * (enriched.probability or 1)
      if enriched_amount > 0 then
        local target_idx = find_result_index(results, targets[1]) or find_result_index(results, targets[2])
        if target_idx then
          add_to_item_result_amount(results, target_idx, enriched_amount)
          table.remove(results, enriched_idx)
        end
      end
    end
  end
end

if remove_enriched_ores_from_ev then
  for _, recipe in pairs(data.raw.recipe or {}) do
    if recipe.normal or recipe.expensive then
      if recipe.normal then
        rewrite_ev_recipe_results(recipe.normal.results)
      end
      if recipe.expensive then
        rewrite_ev_recipe_results(recipe.expensive.results)
      end
    else
      rewrite_ev_recipe_results(recipe.results)
    end
  end
end

---------------------------------------
-- Optional: early foundry (remove material science packs from foundry tech)
---------------------------------------

local early_foundry = settings.startup["lod-k2se-early-foundry"]
  and settings.startup["lod-k2se-early-foundry"].value

local function remove_tech_pack_by_name(unit_ingredients, pack_name)
  if not unit_ingredients then return false end
  local changed = false
  for i = #unit_ingredients, 1, -1 do
    local ing = unit_ingredients[i]
    local name = ing.name or ing[1]
    if name == pack_name then
      table.remove(unit_ingredients, i)
      changed = true
    end
  end
  return changed
end

local function strip_material_science_packs_from_tech(tech)
  if not tech or not tech.unit or not tech.unit.ingredients then return false end
  local changed = false
  local packs = {
    "material-science-pack",
    "se-material-science-pack-1",
    "se-material-science-pack-2",
    "se-material-science-pack-3",
    "se-material-science-pack-4",
  }
  for _, pack_name in pairs(packs) do
    if remove_tech_pack_by_name(tech.unit.ingredients, pack_name) then
      changed = true
    end
  end
  return changed
end

local function tech_unlocks_recipe(tech, recipe_name)
  for _, effect in pairs(tech.effects or {}) do
    if effect.type == "unlock-recipe" and effect.recipe == recipe_name then
      return true
    end
  end
  return false
end

if early_foundry then
  -- Direct tech name path (vanilla SA).
  if data.raw.technology and data.raw.technology["foundry"] then
    strip_material_science_packs_from_tech(data.raw.technology["foundry"])
  end

  -- Fallback path for modpacks that rename/move foundry unlock.
  for _, tech in pairs(data.raw.technology or {}) do
    if tech_unlocks_recipe(tech, "foundry") then
      strip_material_science_packs_from_tech(tech)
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
