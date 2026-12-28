global get_byte, put_byte, put_error_byte, stop, byte, array
global function f(s, i)
  return byte(s, i)
end

global function main()
  stop(f("abc", 4))
end

main()
