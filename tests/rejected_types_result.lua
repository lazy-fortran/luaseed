global get_byte, put_byte, put_error_byte, stop, byte, array
global function f(n)
  if n > 0 then return 1 end
  return false
end

global function main()
  f(1)
end

main()
