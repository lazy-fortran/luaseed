-- The operations of L2 for a run with the usual Lua 5.5: lua -l host l2.lua
byte = string.byte

function array(n)
  local a = {}
  for i = 1, n do a[i] = 0 end
  return setmetatable(a, {__index = function() error "index" end, __newindex = function() error "index" end})
end

function get_byte()
  local c = io.read(1)
  return c and byte(c) or -1
end

function put_byte(c) io.write(string.char(c & 255)) end

function put_error_byte(c) io.stderr:write(string.char(c & 255)) end

function stop(status)
  io.stdout:flush()
  os.exit(status)
end
