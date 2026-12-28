-- Everything that L1 knows
global get_byte, put_byte, put_error_byte, stop, byte, array
global LIMIT <const> = 10
global LINE_END <const> = 10
global count = 0
global found = false
global squares = array(LIMIT)
global odd, put_number

global function put_text(text)
  for i = 1, #text do put_byte(byte(text, i)) end
end

function put_number(n)
  if n < 0 then
    put_byte(byte "-")
    n = -n
  end
  if n > 9 then put_number(n // 10) end
  put_byte(byte "0" + n % 10)
end

global function show(text, n)
  put_text(text)
  put_text(" ")
  put_number(n)
  put_byte(LINE_END)
end

global function even(n)
  if n == 0 then return true end
  return odd(n - 1)
end

function odd(n)
  if n == 0 then return false end
  return even(n - 1)
end

global function change(n)
  count = count + 1
  return n > 0
end

global function sign(n)
  if n < 0 then
    return -1
  elseif n == 0 then
    return 0
  else
    return 1
  end
end

global function nothing()
  return
end

global function main()
  for i = 1, LIMIT do squares[i] = i * i end
  local sum = 0
  for i = LIMIT, 1, -1 do
    if i == 3 then break end
    sum = sum + squares[i]
  end
  show("sum", sum)
  for i = 5, 4 do show("never", i) end
  show("floor", -7 // 2)
  show("rest", -7 % 3)
  show("whole", -6 // 3)
  show("smallest", (1 << 63) // 1000)
  show("whole rest", -6 % 3)
  show("shifts", (1 << 40) >> 38)
  show("without sign", -1 >> 60)
  show("and", 12 & 10 + 4)
  show("order", 1 + 2 * 3 - (4 - 5))
  show("negative", - - 3 - -2)
  if even(10) and not odd(10) then put_text("even\n") end
  if change(0) and change(1) or change(1) then show("calls", count) end
  if not (1 ~= 1) and 2 <= 2 and 3 >= 2 and 2 < 3 and 3 > 2 then put_text("compared\n") end
  show("sign", sign(-5) + 10 * sign(0) + 100 * sign(7))
  found = sum == 371
  if found then put_text("found \"\\\"\t|\n") end
  local i = 0
  while true do
    i = i + 1
    while i > 3 do break end
    if i > 5 then break end
  end
  show("rounds", i)
  show("length", #"four")
  show("character", byte("xyz", 2))
  nothing()
  local c = get_byte()
  while c >= 0 do
    put_byte(c)
    c = get_byte()
  end
end

main()
