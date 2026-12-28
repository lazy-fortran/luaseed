global get_byte, put_byte, put_error_byte, stop, byte, array
global function f(s)
  put_byte(#s)
end

global function main()
  f("a")
  f(1)
end

main()
