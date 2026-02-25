-- ydatafuncs.lua

local function isRegex(str)
  return type(str) == "string" and (
    str:find("%.") or str:find("%*") or str:find("%$") or str:find("%[") or str:find("%(")
  )
end

local function isMatches(value, condition)
  if value == nil or condition == nil then return false end
  if value == condition then return true end
  if isRegex(condition) then return string.match(value, condition) ~= nil end
  return false
end

local function deepCloneNoShared(tbl, seen)
  if type(tbl) ~= "table" then return tbl end
  seen = seen or setmetatable({}, { __mode = "k" })
  if seen[tbl] then return seen[tbl] end
  local copy = {}
  seen[tbl] = copy
  for k, v in pairs(tbl) do
    copy[deepCloneNoShared(k, seen)] = deepCloneNoShared(v, seen)
  end
  return copy
end

-- Expectation system
local function isExpTable(exp)
  return type(exp) == "table" and exp.__exp == "__exp"
end

local function ensureExpStructure(exp)
  if not isExpTable(exp) then return false end
  exp.objects = exp.objects or {}
  exp.errors = exp.errors or {}
  return true
end

local function ensureObjectEntry(exp, objType, objId, obj)
  if not ensureExpStructure(exp) then return end
  local key = objType .. "/" .. objId
  if not exp.objects[key] then
    exp.objects[key] = {
      path = { objType, objId },
      old = obj and deepCloneNoShared(obj) or {},
      new = obj and deepCloneNoShared(obj) or {},
      errors = {},
    }
  end
end

local function updateObjectEntry(exp, objType, objId, obj)
  if not ensureExpStructure(exp) then return end
  local key = objType .. "/" .. objId
  local o = exp.objects[key]
  if o then o.new = deepCloneNoShared(obj or {}) end
end

local function logExpectation(exp, kind, target, info)
  if not ensureExpStructure(exp) then return end
  local key
  if type(target) == "string" and target:find("^recipe/") then key = target
  elseif type(target) == "string" and target:match("^recipe%.") then
    local id = target:match("^recipe%.([^%.]+)")
    if id then key = "recipe/" .. id end
  end
  local entry = { kind = kind, target = target, info = info }
  if key and exp.objects[key] then
    table.insert(exp.objects[key].errors, entry)
  else
    table.insert(exp.errors, entry)
  end
end

local function ensureRecipeEntry(exp, recipe)
  if not recipe or not recipe.name then return end
  ensureObjectEntry(exp, "recipe", recipe.name, recipe)
end

local function updateRecipeEntry(exp, recipe)
  if not recipe or not recipe.name then return end
  updateObjectEntry(exp, "recipe", recipe.name, recipe)
end

-- findRecipes
local function findRecipes(queries, exp)
  local recipes = {}
  local allRecipes = data.raw.recipe
  if type(queries) ~= "table" then queries = { queries } end

  local function recipeHasMatch(list, pattern)
    if not list or not pattern then return false end
    for _, item in pairs(list) do
      if item.name and isMatches(item.name, pattern) then return true end
      if item[1] and isMatches(item[1], pattern) then return true end -- handle short form {"iron-plate",2}
    end
    return false
  end

  local function recipeMatches(recipe, query)
    if type(query) == "string" then
      if isMatches(recipe.name, query) or isMatches(recipe.id, query) then
		return true
      end
      if recipe.results and #recipe.results == 1 then
        local r = recipe.results[1]
        if isMatches(r.name, query) or (r[1] and isMatches(r[1], query)) then return true end
      end
      return false
    elseif type(query) == "table" then
      if query.name and not (isMatches(recipe.name, query.name) or isMatches(recipe.id, query.name)) then return false end
      if query.results and not recipeHasMatch(recipe.results, query.results) then return false end
      if query.ingredients and not recipeHasMatch(recipe.ingredients, query.ingredients) then return false end
      if query.notName and (isMatches(recipe.name, query.notName) or isMatches(recipe.id, query.notName)) then return false end
      if query.notResults and recipeHasMatch(recipe.results, query.notResults) then return false end
      if query.notIngredients and recipeHasMatch(recipe.ingredients, query.notIngredients) then return false end

      return true
    end
    return false
  end

  for _, query in pairs(queries) do
    local found = {}
    for _, recipe in pairs(allRecipes) do
      if recipeMatches(recipe, query) then
        ensureRecipeEntry(exp, recipe)
        table.insert(found, recipe)
        table.insert(recipes, recipe)
      end
    end
    if #found == 0 then
      local key = "recipe/" .. tostring(type(query) == "table" and (query.name or "complex") or query)
      ensureObjectEntry(exp, "recipe", key, nil)
      logExpectation(exp, "findRecipes", key, "no matching recipe found")
    end
  end

  return recipes
end


-- ifBoolSetting
local function ifBoolSetting(settingId, settingType, defaultValue, exp)
  local ok = false
  local result = defaultValue
  local group = data.raw["bool-setting"]

  if data.raw and settingType and data.raw[settingType] and data.raw[settingType][settingId] then
    local s = data.raw[settingType][settingId]
    result = s.default_value
    ok = true
  elseif group and group[settingId] then
    local s = group[settingId]
    result = s.default_value
    ok = true
  end

  if not ok then
    ensureObjectEntry(exp, "setting", settingId, nil)
    logExpectation(exp, "ifBoolSetting", "setting/" .. settingId,
      "setting '" .. settingId .. "' of type '" .. tostring(settingType) .. "' not found")
  else
    ensureObjectEntry(exp, "setting", settingId, data.raw[settingType] and data.raw[settingType][settingId])
    updateObjectEntry(exp, "setting", settingId, data.raw[settingType] and data.raw[settingType][settingId])
  end

  if result == nil then result = defaultValue end
  return not not result
end

-- changeItemTable
local function changeItemTable(recipe, field, exp)
  ensureRecipeEntry(exp, recipe)
  local ctx = { recipe = recipe, field = field, exp = exp, filters = {} }

  local function getTable()
    return (recipe.normal and recipe.normal[field]) or recipe[field]
  end
  local function applyFilter(item)
    for _, f in ipairs(ctx.filters) do if not f(item) then return false end end
    return true
  end
  local function logNoMatch(action)
    logExpectation(ctx.exp, "changeItemTable", "recipe." .. recipe.name .. "." .. field, "no matches for " .. action)
  end
  local function markNoChange(action)
    logExpectation(ctx.exp, "changeItemTable", "recipe." .. recipe.name .. "." .. field, "no-op " .. action)
  end

  local api = {}
  function api.byName(name)
    table.insert(ctx.filters, function(i) return i.name and isMatches(i.name, name) end)
    return api
  end
  function api.probabilityLessThan(v)
    table.insert(ctx.filters, function(i) return (i.probability or 1) < v end)
    return api
  end
  function api.probabilityMoreThan(v)
    table.insert(ctx.filters, function(i) return (i.probability or 1) > v end)
    return api
  end

  local function applyChange(funcName, changer)
    local t = getTable()
    if not t then
      logExpectation(ctx.exp, "changeItemTable", "recipe." .. recipe.name .. "." .. field, "table not found")
      return api
    end
    local changed = false
    for _, i in pairs(t) do
      if applyFilter(i) then
        local before = serpent.line(i)
        changer(i)
        if serpent.line(i) ~= before then changed = true end
      end
    end
    if not changed then markNoChange(funcName) end
    updateRecipeEntry(exp, recipe)
    return api
  end

  function api.set(val)
    return applyChange("set(" .. tostring(val) .. ")", function(i)
      if type(val) == "number" then i.amount = val
      elseif type(val) == "table" then for k, v in pairs(val) do i[k] = v end end
    end)
  end

  function api.add(val)
    return applyChange("add(" .. tostring(val) .. ")", function(i)
      if type(val) == "number" then
        i.amount = (i.amount or 1) + val
      elseif type(val) == "table" then
        for k, v in pairs(val) do
          if type(v) == "number" then i[k] = (i[k] or 1) + v end
        end
      end
    end)
  end

  function api.multiply(val)
    return applyChange("multiply(" .. tostring(val) .. ")", function(i)
      if type(val) == "number" then
        i.amount = (i.amount or 1) * val
      elseif type(val) == "table" then
        for k, v in pairs(val) do
          if type(v) == "number" then i[k] = (i[k] or 1) * v end
        end
      end
    end)
  end

  function api.remove()
    local t = getTable()
    if not t then logExpectation(ctx.exp, "changeItemTable", "recipe." .. recipe.name .. "." .. field, "table not found") return api end
    local removed = 0
    for idx = #t, 1, -1 do
      if applyFilter(t[idx]) then table.remove(t, idx) removed = removed + 1 end
    end
    if removed == 0 then logNoMatch("remove()") end
    updateRecipeEntry(exp, recipe)
    return api
  end

  function api.new(entry)
    local t = getTable()
    if not t then
      logExpectation(ctx.exp, "changeItemTable", "recipe." .. recipe.name .. "." .. field, "table not found")
      return api
    end
    table.insert(t, entry)
    updateRecipeEntry(exp, recipe)
    return api
  end

  return api
end

-- changeRecipe
local function changeRecipe(recipe, exp)
  ensureRecipeEntry(exp, recipe)
  local ctx = { recipe = recipe, exp = exp, key = nil }
  local api = {}
  local function commit() updateRecipeEntry(exp, recipe) end

  function api.energy() ctx.key = "energy_required" return api end
  function api.set(val)
    if not ctx.key then return api end
    local old = recipe[ctx.key] or (recipe.normal and recipe.normal[ctx.key])
    if old == val then
      logExpectation(exp, "changeRecipe", "recipe." .. recipe.name .. "." .. ctx.key, "no-op set(" .. val .. ")")
    else
      if recipe.normal then recipe.normal[ctx.key] = val else recipe[ctx.key] = val end
      commit()
    end
    return api
  end
  function api.add(val)
    if not ctx.key then return api end
    local base = recipe.normal and recipe.normal[ctx.key] or recipe[ctx.key]
    local new = (base or 0) + val
    if recipe.normal then recipe.normal[ctx.key] = new else recipe[ctx.key] = new end
    commit()
    return api
  end
  function api.multiply(val)
    if not ctx.key then return api end
    local base = recipe.normal and recipe.normal[ctx.key] or recipe[ctx.key]
    local new = (base or 1) * val
    if recipe.normal then recipe.normal[ctx.key] = new else recipe[ctx.key] = new end
    commit()
    return api
  end
  function api.setIngredients(tbl)
    if recipe.normal then recipe.normal.ingredients = tbl else recipe.ingredients = tbl end
    commit()
    return api
  end
  function api.results(tbl)
    if recipe.normal then recipe.normal.results = tbl else recipe.results = tbl end
    commit()
    return api
  end
  function api.resultCount(val)
    recipe.result_count = val
    commit()
    return api
  end
  function api.unlockedWith(techName)
    local tech = data.raw.technology[techName]
    if tech then
      tech.effects = tech.effects or {}
      table.insert(tech.effects, { type = "unlock-recipe", recipe = recipe.name })
      recipe.enabled = false
    else
      logExpectation(exp, "changeRecipe", "recipe." .. recipe.name, "technology '" .. techName .. "' not found; recipe enabled without tech!")
      recipe.enabled = true
    end
    commit()
    return api
  end
  return api
end

-- Entities
local function findEntities(query, exp)
  local results = {}
  for typeName, group in pairs(data.raw) do
    for name, entity in pairs(group) do
      local ok = true
      if query.type and not isMatches(typeName, query.type) then ok = false end
      if query.name and not isMatches(name, query.name) then ok = false end
      if ok then table.insert(results, entity) end
    end
  end
  if #results == 0 then
    local id = query.name or query.type or "unknown"
    ensureObjectEntry(exp, "entity", id, nil)
    logExpectation(exp, "findEntities", "entity/" .. id, "no entity found")
  end
  return results
end

local function changeEntity(nameOrEntity, exp)
  local entity, etype
  if type(nameOrEntity) == "table" then
    entity = nameOrEntity
  else
    for typeName, group in pairs(data.raw) do
      if group[nameOrEntity] then entity = group[nameOrEntity] etype = typeName break end
    end
  end
  if entity then ensureObjectEntry(exp, "entity", entity.name or nameOrEntity, entity)
  else ensureObjectEntry(exp, "entity", nameOrEntity, nil) end

  local ctx = { entity = entity, exp = exp, etype = etype }
  local api = {}
  function api.type(t)
    ctx.etype = t
    if ctx.entity == nil and data.raw[t] then ctx.entity = data.raw[t][nameOrEntity] end
    return api
  end
  function api.set(fieldOrTbl, val)
    if not ctx.entity then
      logExpectation(exp, "changeEntity", "entity/" .. tostring(nameOrEntity), "entity not found")
      return api
    end
    if type(fieldOrTbl) == "table" then
      for k, v in pairs(fieldOrTbl) do ctx.entity[k] = v end
    else ctx.entity[fieldOrTbl] = val end
    updateObjectEntry(exp, "entity", ctx.entity.name or nameOrEntity, ctx.entity)
    return api
  end
  function api.add(field, val)
    if not ctx.entity then return api end
    ctx.entity[field] = (ctx.entity[field] or 0) + val
    updateObjectEntry(exp, "entity", ctx.entity.name or nameOrEntity, ctx.entity)
    return api
  end
  function api.multiply(field, val)
    if not ctx.entity then return api end
    ctx.entity[field] = (ctx.entity[field] or 1) * val
    updateObjectEntry(exp, "entity", ctx.entity.name or nameOrEntity, ctx.entity)
    return api
  end
  function api.append(field, values)
    if not ctx.entity then return api end
    ctx.entity[field] = ctx.entity[field] or {}
    for _, v in pairs(values) do table.insert(ctx.entity[field], v) end
    updateObjectEntry(exp, "entity", ctx.entity.name or nameOrEntity, ctx.entity)
    return api
  end
  return api
end

local function cloneDataRawNoShared()
  local seen = setmetatable({}, { __mode = "k" })
  return deepCloneNoShared(data.raw, seen)
end

local function logAllDataRaw(tag)
  log('----- $# logAllDataRaw start #$ ===== ' .. (tag or "") .. ' -----')
  local cloned = cloneDataRawNoShared()
  log(serpent.block(cloned, { comment = true, refcomment = true, tablecomment = false }))
  log('----- $# logAllDataRaw end #$ -----')
end

return {
  findRecipes = findRecipes,
  changeItemTable = changeItemTable,
  changeRecipe = changeRecipe,
  findEntities = findEntities,
  changeEntity = changeEntity,
  logAllDataRaw = logAllDataRaw,
}
