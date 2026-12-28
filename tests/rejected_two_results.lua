global get_byte, put_byte, put_error_byte, stop, byte, array
global function f()
  return 1, 2
end

global function main()
  put_byte(f())
end

main()
