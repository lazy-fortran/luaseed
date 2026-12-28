-- What L2 knows beyond L1, and every case in which it writes shorter instructions
global get_byte, put_byte, put_error_byte, stop, byte, array
global BIG <const> = 0x7fffffffffffffff
global numbers = array(8)
global count = 0
global odd

global function digits(n)                      -- of the absolute value, also for the smallest number
  if n <= -10 or n >= 10 then
    local rest = n // 10
    if n < 0 and n % 10 ~= 0 then rest = rest + 1 end
    digits(rest)
  end
  local last = n % 10
  if n < 0 and last ~= 0 then last = 10 - last end
  put_byte(byte "0" + last)
end

global function show(n)
  if n < 0 then put_byte(byte "-") end
  digits(n)
  put_byte(byte " ")
end

global function show_truth(yes)
  if yes then
    put_byte(byte "t")
  else
    put_byte(byte "f")
  end
end

global function next_number()                  -- shows how often and when it is called
  count = count + 1
  return count
end

global function is_seen(yes)
  put_byte(byte ".")
  return yes
end

global function three(a, b, c)
  return 100 * a + 10 * b + c
end

global function even(n)
  if n == 0 then return true end
  return odd(n - 1)
end

function odd(n)
  if n == 0 then return false end
  return even(n - 1)
end

global function divisions(a, b)
  show(a // b)
  show(a % b)
  show(a // 8)
  show(a % 8)
  show(a // 7)
  show(a % 7)
  show(a // 1)
  show(a % 1)
end

global function comparisons(a, b)
  show_truth(a == b)
  show_truth(a ~= b)
  show_truth(a < b)
  show_truth(a <= b)
  show_truth(a > b)
  show_truth(a >= b)
  if a == b then put_byte(byte "1") end
  if a ~= b then put_byte(byte "2") end
  if a < b then put_byte(byte "3") end
  if a <= b then put_byte(byte "4") end
  if a > b then put_byte(byte "5") end
  if a >= b then put_byte(byte "6") end
  if not (a < b) then put_byte(byte "7") end
  put_byte(byte " ")
end

global function main()
  show(BIG)
  show(BIG + 1)
  show(0xffffffffffffffff)
  show(0xAbC)
  show(-BIG)
  put_byte(10)
  divisions(17, 5)
  divisions(-17, 5)
  divisions(-16, 4)
  divisions(BIG + 1, 3)
  put_byte(10)
  comparisons(1, 2)
  comparisons(2, 2)
  comparisons(-3, -4)
  comparisons(BIG + 1, BIG)
  put_byte(10)
  local a = 12
  local b = 10
  show(a & b)
  show(a | b)
  show(a ~ b)
  show(~a)
  show(-a)
  show(a - b - 1)
  show(a - (b - 1))
  show(1 - a)
  show(a - 5000000000)
  show(a * b + a // b)
  show(1 << a)
  show(-1 >> 60)
  show(-1 << 63)
  show(1 | 2 ~ 3 & 4 << 1 + 1)
  put_byte(10)
  show(three(next_number(), next_number(), next_number()))
  show(next_number() - next_number())
  numbers[next_number()] = next_number()
  show(numbers[6])
  numbers[8] = numbers[6] + 1
  numbers[numbers[8] - 1] = numbers[8] * numbers[8]
  show(numbers[7])
  put_byte(10)
  show_truth(is_seen(true) or is_seen(false))
  show_truth(is_seen(false) or is_seen(true) and is_seen(false))
  show_truth(is_seen(false) and is_seen(true) or is_seen(true))
  if (is_seen(false) or is_seen(true)) and not is_seen(false) then put_byte(byte "y") end
  if is_seen(false) or is_seen(false) then
    put_byte(byte "n")
  elseif is_seen(true) and is_seen(true) or is_seen(false) then
    put_byte(byte "e")
  else
    put_byte(byte "n")
  end
  show_truth(even(10) == true)
  show_truth(odd(10) ~= even(7))
  put_byte(10)
  for i = 3, 1 do show(i) end
  for i = 3, 1, -1 do
    for j = i, 9 do
      if j == 5 then break end
      show(10 * i + j)
    end
  end
  local i = 0
  while true do
    i = i + 1
    if i > 20 or i * i > 50 then break end
  end
  show(i)
  put_byte(byte("text\t\\\"\n", 7))
  put_byte(byte("text\t\\\"\n", 8))
end

main()
