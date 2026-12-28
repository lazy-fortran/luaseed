-- What the third step needs beyond L2 itself
global get_byte, put_byte, put_error_byte, stop, byte, array, load8, load32, load64, store8, store32, store64, address_of, call
global memory
global A <const> = 1
global D <const> = 4
global count = 0

global function show(n)
  if n < 0 then
    put_byte(byte "-")
    n = -n
  end
  if n > 9 then show(n // 10) end
  put_byte(byte "0" + n % 10)
end

global function line(n)
  show(n)
  put_byte(10)
end

global function both(a, b)                     -- quotient and rest, or the rest first
  if a < 0 then return a % b, a // b end
  return a // b, a % b
end

global function is_small(n)
  return n, n < 10
end

global function name_of(n)
  if n == A then
    return 65
  elseif n == 2 then
    if n == 0 then return 1 elseif n == 1 then return 2 elseif n == 2 then return 66 elseif n == 3 then return 3 elseif n == 5 then return 4 end
  elseif n == D then
    return 68
  elseif n == 7 then
    count = count + 1
  elseif n == 6 then
    return 70
  else
    return 63
  end
  return 71
end

global function put_text(text)
  for i = 1, #text do put_byte(byte(text, i)) end
end

global function three(a, b, c)
  return 100 * a + 10 * b + c
end

global function main()
  local q, r = both(17, 5)
  line(10 * q + r)
  q, r = both(-17, 5)
  line(10 * q + r)
  count, q = both(29, 10)
  line(10 * count + q)
  local n, small = is_small(9)
  if small then line(n) end
  n, small = is_small(10)
  if not small then line(n) end
  for i = -1, 9 do put_byte(name_of(i)) end
  put_byte(name_of(1 << 62))
  put_byte(name_of(-1 << 63))
  line(count)

  local text = "one"
  put_text(text)
  text = " two\n"
  put_text(text)

  local place = memory(4096)
  store64(place, 5000000000)
  store64(place + 8, -1)
  store32(place + 8, 3 + 4)
  store8(place + 16 * n + 2, 255)
  line(load64(place))
  line(load64(place + 8) >> 32)
  line(load32(place + 8))
  line(load32(place + 12))
  line(load8(place + 16 * n + 2) + load8(place + 16 * n + 3))
  store64(place + 8 * load8(place + 8), load64(place) + load32(place + 8))
  line(load64(place + 56))

  local f = address_of(three)
  line(call(f, 1, 2, n - 7))
  store64(place, address_of(line))
  call(load64(place), 42)
  local i = 0
  repeat
    i = i + 1
    local done = i * i > 50
    if i == 20 then break end
  until done or i < 0
  line(i)
  repeat
    i = i - 1
    if i == 3 then break end
  until i == 0
  line(i)
end

main()
