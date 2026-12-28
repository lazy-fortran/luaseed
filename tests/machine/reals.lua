-- Real numbers, protected calls and a second stack. The bits of the results come from the usual Lua
global get_byte, put_byte, put_error_byte, stop, byte, array, load8, load32, load64, store8, store32, store64, address_of, call
global memory, protect, throw, switch, system
global real_add, real_subtract, real_multiply, real_divide, real_root, real_less, real_less_equal, real_equal, real_of, whole_of
global here = 0
global there = 0

global function show(n)
  for i = 15, 0, -1 do
    local digit = (n >> 4 * i) & 15
    if digit < 10 then
      put_byte(byte "0" + digit)
    else
      put_byte(byte "a" + digit - 10)
    end
  end
  put_byte(10)
end

global function comparisons(a, b)
  show(100 * real_less(a, b) + 10 * real_less_equal(a, b) + real_equal(a, b))
end

global function deep(n)
  if n == 0 then throw(77) end
  deep(n - 1)
end

global function calm(n)
  put_byte(65 + n)
end

global function nested(n)
  show(protect(address_of(deep), n))
  throw(5)
end

global function other()                        -- in its own stack
  put_byte(byte "2")
  show(protect(address_of(deep), 3))
  switch(there, load64(here))
  put_byte(byte "4")
  switch(there, load64(here))
end

global function main()
  local one = real_of(1)
  local three = real_of(3)
  local third = real_divide(one, three)
  show(one)
  show(third)
  show(real_add(third, one))
  show(real_subtract(third, one))
  show(real_multiply(third, third))
  show(real_root(three))
  show(real_of(-9007199254740993))
  show(whole_of(real_divide(real_of(-7), real_of(2))))
  local not_a_number = real_subtract(real_divide(one, 0), real_divide(one, 0))
  comparisons(one, three)
  comparisons(three, one)
  comparisons(one, one)
  comparisons(not_a_number, one)
  comparisons(one, not_a_number)
  comparisons(not_a_number, not_a_number)
  show(protect(address_of(calm), 1))
  show(protect(address_of(nested), 5))
  here = memory(16)
  there = here + 8
  local stack = memory(65536) + 65536 - 32
  store64(stack + 16, address_of(other))
  store64(there, stack)
  put_byte(byte "1")
  switch(here, load64(there))
  put_byte(byte "3")
  switch(here, load64(there))
  put_byte(byte "5")
  put_byte(10)
  show(protect(address_of(nested), 1))
end

main()
