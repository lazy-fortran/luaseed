global get_byte, put_byte, put_error_byte, stop, byte, array
global function f(n)
  if n > 0 then return 1 end
end

global function main()
  stop(f(0))
end

main()
