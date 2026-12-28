global get_byte, put_byte, put_error_byte, stop, byte, array
global function f()
  return 1, true
end

global function main()
  local a, b = f()
  put_byte(b)
end

main()
