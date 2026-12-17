-- Turns the plain BiS data file (one big Lua table file, as tools/extract_bis.lua writes it) into
-- pieces of code in strings: ns.BiSChunks = { "code", "code", ... }.
--
-- Why: the game compiles a 2.4 MB Lua file at login in one go (a few hundred milliseconds), and the
-- client warns that the addon is slow. A long string costs almost nothing to load. Track/BiS.lua
-- compiles the pieces one by one after login (one per frame), or all at once when the data is needed.
--
-- Usage: luajit tools/chunk_bis.lua PVPDetonator/Data/BiS.lua [out]   (the same file by default)
-- extract_bis.lua runs it by itself at the end.
local PER_CHUNK = 250 -- item lines per piece

local function Level(text)
  local level = 1
  while text:find("]" .. string.rep("=", level) .. "]", 1, true) do
    level = level + 1
  end
  return string.rep("=", level)
end

local function Chunk(inPath, outPath)
  local f = assert(io.open(inPath, "rb"))
  local all = f:read("*a")
  f:close()
  if all:find("ns.BiSChunks", 1, true) then
    print("already in pieces: " .. inPath)
    return
  end
  local comments, header, items = {}, {}, {}
  local body = false
  for line in all:gmatch("([^\n]*)\n?") do
    if not body then
      if line:match("^%-%-") then
        comments[#comments + 1] = line
      elseif line == "local _, ns = ..." then
        body = true
      end
    elseif line:match("^I%[") then
      items[#items + 1] = line
    elseif line ~= "" and line ~= "local I = ns.BiSData.items" then
      header[#header + 1] = line
    end
  end
  assert(#header > 0 and #items > 0, "not a plain BiS data file")
  local pieces = { "local ns = ...\n" .. table.concat(header, "\n") .. "\n" }
  for i = 1, #items, PER_CHUNK do
    local part = {}
    for j = i, math.min(i + PER_CHUNK - 1, #items) do
      part[#part + 1] = items[j]
    end
    pieces[#pieces + 1] = "local ns = ...\nlocal I = ns.BiSData.items\n" .. table.concat(part, "\n") .. "\n"
  end
  local out = assert(io.open(outPath or inPath, "wb"))
  for _, c in ipairs(comments) do
    out:write(c, "\n")
  end
  out:write("-- In pieces (tools/chunk_bis.lua): Track/BiS.lua compiles them after login, one per frame.\n")
  out:write("local _, ns = ...\n")
  out:write("ns.BiSChunks = {\n")
  for _, piece in ipairs(pieces) do
    local eq = Level(piece)
    out:write("[", eq, "[\n", piece, "]", eq, "],\n")
  end
  out:write("}\n")
  out:close()
  print(string.format("pieces: %d (%d items)", #pieces, #items))
end

-- As a script the paths come in "..."; with dofile() nothing comes and we only give the function.
local inPath, outPath = ...
if inPath then
  Chunk(inPath, outPath)
end
return Chunk
