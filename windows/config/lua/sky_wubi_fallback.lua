-- MIT. Match the Mac fallback policy: exact candidates, then true prefixes,
-- then one-edit suggestions. Non-Phrase candidates never train mistyped codes.
local M = {}
local function better(a, b)
  if a.weight ~= b.weight then return a.weight > b.weight end
  if a.code ~= b.code then return a.code < b.code end
  return a.text < b.text
end
function M.init(env)
  env.lookup = nil
end
local function load(env)
  if env.lookup then return end
  local lookup = {}
  local path = rime_api.get_user_data_dir() .. "/wubi86.dict.yaml"
  local file = io.open(path, "r")
  if not file then
    file = io.open(rime_api.get_shared_data_dir() .. "/wubi86.dict.yaml", "r")
  end
  if file then
    local body = false
    for line in file:lines() do
      line = line:gsub("\r$", "")
      if line == "..." then body = true
      elseif body and line:sub(1, 1) ~= "#" then
        local text, code, weight = line:match("^([^\t]+)\t([a-y]+)\t([0-9.]+)")
        if code and #code >= 3 and #code <= 4 then
          local bucket = lookup[code] or {}
          bucket[#bucket + 1] = {text=text, code=code, weight=tonumber(weight)}
          table.sort(bucket, better)
          if #bucket > 3 then table.remove(bucket) end
          lookup[code] = bucket
        end
      end
    end
    file:close()
  end
  env.lookup = lookup
end
function M.func(translation, env)
  local found = false
  for candidate in translation:iter() do
    found = true
    yield(candidate)
  end
  if found then return end
  local context = env.engine.context
  local input = context.input
  if #input < 3 or #input > 5 or not input:match("^[a-z]+$") then return end
  local composition = context.composition
  if composition:empty() or composition:back().start ~= 0 then return end
  load(env)
  local codes, matches = {}, {}
  local function add(code)
    if codes[code] then return end
    codes[code] = true
    for _, item in ipairs(env.lookup[code] or {}) do matches[#matches+1] = item end
  end
  if #input == 3 then
    for c=97,121 do add(input .. string.char(c)) end
  end
  local completion = #matches > 0
  if not completion then
    for i=1,#input do
      add(input:sub(1,i-1) .. input:sub(i+1))
      if i < #input then
        add(input:sub(1,i-1) .. input:sub(i+1,i+1) .. input:sub(i,i) .. input:sub(i+2))
      end
      if #input <= 4 then
        for c=97,121 do add(input:sub(1,i-1) .. string.char(c) .. input:sub(i+1)) end
      end
    end
    if #input == 3 then
      for i=0,#input do
        for c=97,121 do add(input:sub(1,i) .. string.char(c) .. input:sub(i+1)) end
      end
    end
  end
  table.sort(matches, better)
  local seen, count = {}, 0
  for _, item in ipairs(matches) do
    if not seen[item.text] then
      seen[item.text] = true
      local label = completion and "补全" or "近似"
      yield(Candidate("sky_fallback", 0, #input, item.text, "〔" .. label .. " 五笔 " .. item.code .. "〕"))
      count = count + 1
      if count == 7 then break end
    end
  end
end
return M
