-- L2: translates a small part of Lua 5.5 to A2. Written in this part.
--
-- In it there are whole numbers with 64 bits, true and false, texts as constants and arguments, arrays of numbers outside of functions,
-- functions, local, if, while, repeat, for over numbers, break and return. Every name outside of functions is declared with global.
-- Everything else is rejected. The types follow from the use: a name has one type everywhere. Every index, every division and every shift
-- is checked while the program runs. The divisor has to be positive and a shift less than 64.
--
-- A name that is declared but has no function in the program belongs to the host, which adds it in A2 as f_NAME. load64(address),
-- store64(address, number) and so on use the memory directly, without a check. address_of(f) is a number for call(number, arguments).
-- A function may have two results, for local a, b = f() and a, b = f().
--
-- The translated program: t6 = variables outside of functions, t7 = frame of the present function, values in t0, the right side of an
-- operator in t1. Every value takes 8 bytes. A text is the address of its length in 4 bytes and its characters. Arguments are pushed
-- from left to right. A second result stands in t1.
global get_byte, put_byte, put_error_byte, stop, byte, array

global MAX_SOURCE <const> = 4000000
global MAX_NAMES <const> = 30000
global MAX_TOKENS <const> = 1500000
global MAX_SLOTS <const> = 200000
global MAX_LINES <const> = 100000
global HASHES <const> = 16384
global WINDOW <const> = 4

-- Tokens. A symbol of one character c is c, of two characters c and d it is c + 256 * d
global K_END <const> = 0
global K_NAME <const> = 1
global K_TEXT <const> = 2
global K_NUMBER <const> = 3

-- The words of the language, in the order in which they are entered
global W_GLOBAL <const> = 1
global W_FUNCTION <const> = 2
global W_LOCAL <const> = 3
global W_IF <const> = 4
global W_THEN <const> = 5
global W_ELSEIF <const> = 6
global W_ELSE <const> = 7
global W_WHILE <const> = 8
global W_FOR <const> = 9
global W_DO <const> = 10
global W_BREAK <const> = 11
global W_RETURN <const> = 12
global W_END <const> = 13
global W_AND <const> = 14
global W_OR <const> = 15
global W_NOT <const> = 16
global W_TRUE <const> = 17
global W_FALSE <const> = 18
global W_CONST <const> = 19
global W_ARRAY <const> = 20
global W_BYTE <const> = 21
global W_REPEAT <const> = 22
global W_UNTIL <const> = 23
global W_LOAD8 <const> = 24
global W_LOAD32 <const> = 25
global W_LOAD64 <const> = 26
global W_STORE8 <const> = 27
global W_STORE32 <const> = 28
global W_STORE64 <const> = 29
global W_ADDRESS_OF <const> = 30
global W_CALL <const> = 31

-- Classes of names outside of functions
global C_CONSTANT <const> = 1
global C_VARIABLE <const> = 2
global C_ARRAY <const> = 3
global C_FUNCTION <const> = 4

-- Types. Greater numbers are types that are not known yet, or that turned out to be the same as another one
global T_NUMBER <const> = 1
global T_TRUTH <const> = 2
global T_TEXT <const> = 3

-- Instructions of A2
global I_SET <const> = 1
global I_ADDRESS <const> = 2           -- of a text
global I_PLACE <const> = 3             -- of a function
global I_LOAD <const> = 4
global I_LOAD32 <const> = 5
global I_LOAD8 <const> = 6
global I_STORE <const> = 7
global I_STORE32 <const> = 8
global I_STORE8 <const> = 9
global I_ADD_NUMBER <const> = 10
global I_COPY <const> = 11
global I_ADD <const> = 12
global I_SUBTRACT <const> = 13
global I_MULTIPLY <const> = 14
global I_AND <const> = 15
global I_OR <const> = 16
global I_XOR <const> = 17
global I_LEFT <const> = 18
global I_RIGHT <const> = 19
global I_RIGHT_SIGNED <const> = 20
global I_PUSH <const> = 21
global I_POP <const> = 22
global I_EQUAL <const> = 23
global I_NOT_EQUAL <const> = 24
global I_LESS <const> = 25
global I_LESS_EQUAL <const> = 26
global I_GREATER <const> = 27
global I_GREATER_EQUAL <const> = 28

global source = array(MAX_SOURCE)
global length = 0
global at = 0
global line = 0

global names = 0
global name_first = array(MAX_NAMES)
global name_length = array(MAX_NAMES)
global name_next = array(MAX_NAMES)
global hash_name = array(HASHES)
global text_used = array(MAX_NAMES)

global tokens = 0
global token_kind = array(MAX_TOKENS)
global token_value = array(MAX_TOKENS)
global token_line = array(MAX_TOKENS)
global token = 0
global kind = 0
global value = 0

global class = array(MAX_NAMES)
global place = array(MAX_NAMES)      -- distance from t6, value of a constant, or the token behind the name of a function
global size = array(MAX_NAMES)       -- elements of an array, or number of arguments
global type_of = array(MAX_NAMES)    -- of a variable or result. The types of the arguments of a function follow behind its result
global frame_size = array(MAX_NAMES)
global used_line = array(MAX_NAMES)  -- where the result of a function is used, 0 if nowhere
global results = array(MAX_NAMES)    -- of a function, -1 as long as this is not known
global is_declared = array(MAX_NAMES)
global globals = 0

global local_place = array(MAX_NAMES)
global local_type = array(MAX_NAMES)
global local_name = array(MAX_NAMES)
global locals = 0
global frame = 0
global present = 0
global break_label = 0

global slots = 0
global same_as = array(MAX_SLOTS)
global compared = 0                  -- types that were compared with ==. When all types are known, none may be a text
global compared_type = array(MAX_NAMES)
global compared_line = array(MAX_NAMES)

global labels = 0
global is_put = array(MAX_SLOTS)
global next_label = array(MAX_SLOTS) -- another label at the same place
global line_checked = array(MAX_LINES)

global waiting = 0                   -- instructions that are not written yet
global op_of = array(WINDOW)
global a_of = array(WINDOW)
global b_of = array(WINDOW)
global n_of = array(WINDOW)

global expression, statement, statements

-- ====== Errors ======

global function say(text)
  for i = 1, #text do put_error_byte(byte(text, i)) end
end

global function say_number(n)
  if n > 9 then say_number(n // 10) end
  put_error_byte(byte "0" + n % 10)
end

global function fail(reason)
  say("line ")
  say_number(line)
  say(": ")
  say(reason)
  if kind == K_NAME and value > 0 then
    say(", near: ")
    for i = 1, name_length[value] do put_error_byte(source[name_first[value] + i - 1]) end
  end
  say("\n")
  stop(1)
end

global function limit(n, most)
  if n > most then fail("program too large") end
end

-- ====== Output ======

global function out(text)
  for i = 1, #text do put_byte(byte(text, i)) end
end

global function out_digit(digit)
  if digit < 10 then
    put_byte(byte "0" + digit)
  else
    put_byte(byte "a" + digit - 10)
  end
end

global function out_hex(n, digits)             -- at least so many digits
  local shown = false
  for i = 15, 0, -1 do
    local digit = (n >> 4 * i) & 15
    if digit ~= 0 or i < digits then shown = true end
    if shown then out_digit(digit) end
  end
end

global function out_label(text, label)
  out(text)
  out_hex(label, 1)
  put_byte(10)
end

global function out_name(text, name)
  out(text)
  for i = 1, name_length[name] do put_byte(source[name_first[name] + i - 1]) end
  put_byte(10)
end

global function out_operation(op)
  if op == I_SET then
    out("set")
  elseif op == I_ADDRESS then
    out("address")
  elseif op == I_PLACE then
    out("address")
  elseif op == I_LOAD then
    out("load64")
  elseif op == I_LOAD32 then
    out("load32")
  elseif op == I_LOAD8 then
    out("load8")
  elseif op == I_STORE then
    out("store64")
  elseif op == I_STORE32 then
    out("store32")
  elseif op == I_STORE8 then
    out("store8")
  elseif op == I_ADD_NUMBER then
    out("add_number")
  elseif op == I_COPY then
    out("copy")
  elseif op == I_ADD then
    out("add")
  elseif op == I_SUBTRACT then
    out("subtract")
  elseif op == I_MULTIPLY then
    out("multiply")
  elseif op == I_AND then
    out("and")
  elseif op == I_OR then
    out("or")
  elseif op == I_XOR then
    out("xor")
  elseif op == I_LEFT then
    out("shift_left")
  elseif op == I_RIGHT then
    out("shift_right")
  elseif op == I_RIGHT_SIGNED then
    out("shift_right_signed")
  elseif op == I_PUSH then
    out("push")
  else
    out("pop")
  end
end

global function out_comparison(op)             -- of t0 and t1, 1 or 0 in t0
  if op == I_EQUAL or op == I_NOT_EQUAL then
    out("equal t0 t1\n")
  elseif op == I_LESS or op == I_GREATER_EQUAL then
    out("less t0 t1\n")
  else
    out("less_equal t0 t1\n")
  end
  if op == I_NOT_EQUAL or op == I_GREATER_EQUAL or op == I_GREATER then out("set t1 1\nxor t0 t1\n") end
end

global function out_instruction(i)
  local op = op_of[i]
  if op >= I_EQUAL then
    out_comparison(op)
    return
  end
  out_operation(op)
  out(" t")
  out_digit(a_of[i])
  if op >= I_LOAD and op <= I_STORE8 or op >= I_COPY and op <= I_RIGHT_SIGNED then
    out(" t")
    out_digit(b_of[i])
  end
  if op == I_ADDRESS then
    out(" d")
    out_hex(n_of[i], 1)
  elseif op == I_PLACE then
    out_name(" f_", n_of[i])
    return
  elseif op == I_SET then
    out(" ")
    out_hex(n_of[i], 1)
  elseif op >= I_LOAD and op <= I_ADD_NUMBER then
    out(" ")
    out_hex(n_of[i] & (1 << 32) - 1, 1)
  end
  put_byte(10)
end

global function flush()
  for i = 1, waiting do out_instruction(i) end
  waiting = 0
end

global function text_line(text)                -- an instruction that is never changed
  flush()
  out(text)
  put_byte(10)
end

global function instruction(op, a, b, n)
  if waiting == WINDOW then
    out_instruction(1)
    waiting = WINDOW - 1
    for i = 1, waiting do
      op_of[i] = op_of[i + 1]
      a_of[i] = a_of[i + 1]
      b_of[i] = b_of[i + 1]
      n_of[i] = n_of[i + 1]
    end
  end
  waiting = waiting + 1
  op_of[waiting] = op
  a_of[waiting] = a
  b_of[waiting] = b
  n_of[waiting] = n
end

global function add_number(n)                  -- to t0
  if waiting > 0 and op_of[waiting] == I_SET then
    n_of[waiting] = n_of[waiting] + n
  elseif waiting > 0 and op_of[waiting] == I_ADD_NUMBER and n_of[waiting] < 1000000 and n < 1000000 then
    n_of[waiting] = n_of[waiting] + n
  elseif n ~= 0 then
    instruction(I_ADD_NUMBER, 0, 0, n)
  end
end

-- The left side was pushed, then the right one was calculated in t0. Afterwards they stand in t0 and t1, or for an address in t1 and t0.
-- If a single instruction calculated the right one, nothing is pushed
global function last_is_simple()
  if waiting < 2 then return false end
  local op = op_of[waiting]
  if op_of[waiting - 1] ~= I_PUSH or a_of[waiting] ~= 0 then return false end
  return op == I_SET or op == I_ADDRESS or op == I_PLACE or op == I_LOAD and b_of[waiting] >= 6
end

global function take_left()
  if last_is_simple() then
    op_of[waiting - 1] = op_of[waiting]
    a_of[waiting - 1] = 1
    b_of[waiting - 1] = b_of[waiting]
    n_of[waiting - 1] = n_of[waiting]
    waiting = waiting - 1
  else
    instruction(I_COPY, 1, 0, 0)
    instruction(I_POP, 0, 0, 0)
  end
end

global function take_address()
  if last_is_simple() then
    op_of[waiting - 1] = I_COPY
    a_of[waiting - 1] = 1
    b_of[waiting - 1] = 0
  else
    instruction(I_POP, 1, 0, 0)
  end
end

global function new_label()
  labels = labels + 1
  limit(labels, MAX_SLOTS)
  return labels
end

global function put_label(label)               -- and those that belong to the same place
  flush()
  while label ~= 0 do
    out_label(":l", label)
    is_put[label] = 1
    label = next_label[label]
  end
end

global function same_place(label, other)       -- label is put when other is put
  while next_label[other] ~= 0 do other = next_label[other] end
  next_label[other] = label
end

global function jump(text, label)
  flush()
  out_label(text, label)
end

global function check(text)                    -- a jump out of the program, which then shows the line
  flush()
  out_label(text, line)
  line_checked[line] = 1
end

global function jump_if_false(label)
  local op = 0
  if waiting > 0 then op = op_of[waiting] end
  if op >= I_EQUAL then waiting = waiting - 1 end
  if op == I_EQUAL then
    jump("jump_not_equal t0 t1 l", label)
  elseif op == I_NOT_EQUAL then
    jump("jump_equal t0 t1 l", label)
  elseif op == I_LESS then
    jump("jump_less_equal t1 t0 l", label)
  elseif op == I_LESS_EQUAL then
    jump("jump_less t1 t0 l", label)
  elseif op == I_GREATER then
    jump("jump_less_equal t0 t1 l", label)
  elseif op == I_GREATER_EQUAL then
    jump("jump_less t0 t1 l", label)
  elseif op == I_SET and n_of[waiting] ~= 0 then
    waiting = waiting - 1                      -- while true
  else
    jump("jump_is t0 0 l", label)
  end
end

-- ====== Names ======

global function add_source(c)
  length = length + 1
  limit(length, MAX_SOURCE - 2)
  source[length] = c
end

global function is_same(name, first, last)     -- these characters of the source are the name
  if name_length[name] ~= last - first + 1 then return false end
  for i = first, last do
    if source[name_first[name] + i - first] ~= source[i] then return false end
  end
  return true
end

global function keep(first, last)              -- the number of the name with these characters of the source
  local hash = 0
  for i = first, last do hash = (31 * hash + source[i]) % HASHES end
  local name = hash_name[hash + 1]
  while name ~= 0 do
    if is_same(name, first, last) then return name end
    name = name_next[name]
  end
  names = names + 1
  limit(names, MAX_NAMES)
  name_first[names] = first
  name_length[names] = last - first + 1
  name_next[names] = hash_name[hash + 1]
  hash_name[hash + 1] = names
  return names
end

global function enter_words(text)              -- a blank behind each
  local first = length + 1
  for i = 1, #text do
    add_source(byte(text, i))
    if byte(text, i) == byte " " then
      keep(first, length - 1)
      first = length + 1
    end
  end
end

-- ====== Tokens ======

global function is_digit(c)
  return c >= byte "0" and c <= byte "9"
end

global function is_letter(c)
  return c >= byte "a" and c <= byte "z" or c >= byte "A" and c <= byte "Z" or c == byte "_"
end

global function add_token(its_kind, its_value)
  tokens = tokens + 1
  limit(tokens, MAX_TOKENS)
  limit(line, MAX_LINES)
  token_kind[tokens] = its_kind
  token_value[tokens] = its_value
  token_line[tokens] = line
end

global function read_name()
  local first = at
  while is_letter(source[at]) or is_digit(source[at]) do at = at + 1 end
  add_token(K_NAME, keep(first, at - 1))
end

global function digit_value(c)                 -- 16 for a character that is no digit
  if is_digit(c) then return c - byte "0" end
  if c >= byte "a" and c <= byte "f" then return c - byte "a" + 10 end
  if c >= byte "A" and c <= byte "F" then return c - byte "A" + 10 end
  return 16
end

global function read_number()
  local n = 0
  if source[at] == byte "0" and source[at + 1] == byte "x" then
    at = at + 2
    local first = at
    while digit_value(source[at]) < 16 do
      n = (n << 4) + digit_value(source[at])
      at = at + 1
    end
    if at == first or at > first + 16 then fail("unknown number") end
  else
    while is_digit(source[at]) do
      local digit = source[at] - byte "0"
      if n > (0 - 1 >> 1) // 10 or 10 * n > (0 - 1 >> 1) - digit then fail("number too large") end
      n = 10 * n + digit
      at = at + 1
    end
  end
  if is_letter(source[at]) or is_digit(source[at]) or source[at] == byte "." then fail("unknown number") end
  add_token(K_NUMBER, n)
end

global function read_text()                    -- its characters replace it in the source
  at = at + 1
  local first = at
  local last = at - 1
  while source[at] ~= byte "\"" do
    local c = source[at]
    if c < 0 or c == 10 then fail("quote missing") end
    at = at + 1
    if c == byte "\\" then
      c = source[at]
      at = at + 1
      if c == byte "n" then
        c = 10
      elseif c == byte "t" then
        c = 9
      elseif c == byte "0" then
        c = 0
      elseif c ~= byte "\\" and c ~= byte "\"" then
        fail("unknown character")
      end
    end
    last = last + 1
    source[last] = c
  end
  at = at + 1
  add_token(K_TEXT, keep(first, last))
end

global function read_symbol()
  local c = source[at]
  local d = source[at + 1]
  at = at + 1
  local two = d == byte "=" and (c == byte "=" or c == byte "~" or c == byte "<" or c == byte ">")
  if c == d and (c == byte "/" or c == byte "<" or c == byte ">") then two = true end
  if two then
    at = at + 1
    c = c + 256 * d
  end
  add_token(c, 0)
end

global function read_tokens()
  while source[at] >= 0 do
    local c = source[at]
    if c == 10 then
      line = line + 1
      at = at + 1
    elseif c == byte " " then
      at = at + 1
    elseif is_digit(c) then
      read_number()
    elseif is_letter(c) then
      read_name()
    elseif c == byte "\"" then
      read_text()
    elseif c == byte "-" and source[at + 1] == c then
      if source[at + 2] == byte "[" then fail("comment of several lines") end
      while source[at] ~= 10 and source[at] >= 0 do at = at + 1 end
    elseif c < byte " " then
      fail("unknown character")
    else
      read_symbol()
    end
  end
  add_token(K_END, 0)
end

global function go_to(number)
  token = number
  kind = token_kind[token]
  value = token_value[token]
  line = token_line[token]
end

global function next_token()
  if kind ~= K_END then go_to(token + 1) end
end

global function is_word(word)
  return kind == K_NAME and value == word
end

global function take_word(word)                -- true if it stood here
  if not is_word(word) then return false end
  next_token()
  return true
end

global function expect_word(word)
  if not take_word(word) then fail("another word expected") end
end

global function take(symbol)
  if kind ~= symbol then return false end
  next_token()
  return true
end

global function expect(symbol)
  if not take(symbol) then
    say("missing: ")
    put_error_byte(symbol & 255)
    say("  ")
    fail("syntax")
  end
end

global function take_name()                    -- a name that is no word of the language
  if kind ~= K_NAME or value <= W_CALL then fail("name expected") end
  local name = value
  next_token()
  return name
end

global function constant()
  local negative = take(byte "-")
  local n = value
  if kind == K_NAME then
    if class[value] ~= C_CONSTANT then fail("constant expected") end
    n = place[value]
  elseif kind ~= K_NUMBER then
    fail("constant expected")
  end
  next_token()
  if negative then return -n end
  return n
end

-- ====== Types ======

global function new_type()
  slots = slots + 1
  limit(slots, MAX_SLOTS)
  return slots
end

global function known(its_type)
  while same_as[its_type] ~= 0 do its_type = same_as[its_type] end
  return its_type
end

global function unite(one, other)              -- both types are the same from now on
  local a = known(one)
  local b = known(other)
  if a == b then return end
  if a <= T_TEXT and b <= T_TEXT then fail("wrong type") end
  if a > b then
    same_as[a] = b
  else
    same_as[b] = a
  end
end

-- ====== Expressions. Their value is calculated in t0, the result of these functions is its type ======

global function value_of(wanted)
  unite(expression(1), wanted)
end

global function argument_list(least, its_type)  -- behind (, pushes them. their number. their types follow behind its_type, 0 for numbers
  local count = 0
  local more = not take(byte ")")
  while more do
    count = count + 1
    if least >= 0 and count > least then fail("too many arguments") end
    if its_type == 0 then
      value_of(T_NUMBER)
    else
      value_of(its_type + count)
    end
    instruction(I_PUSH, 0, 0, 0)
    more = not take(byte ")")
    if more then expect(byte ",") end
  end
  if count < least then fail("argument missing") end
  flush()
  return count
end

global function arguments(name)                -- of a call
  if class[name] == 0 and is_declared[name] == 1 then
    class[name] = C_FUNCTION                   -- of the host
    size[name] = -1
    results[name] = 1
    type_of[name] = T_NUMBER
  end
  if local_place[name] ~= 0 or class[name] ~= C_FUNCTION then fail("no function") end
  expect(byte "(")
  if place[name] == 0 then
    size[name] = argument_list(size[name], 0)
  else
    argument_list(size[name], type_of[name])
  end
  out_name("call f_", name)
  if size[name] > 0 then out_label("drop ", 8 * size[name]) end
end

global function call_of_address()              -- behind call
  expect(byte "(")
  value_of(T_NUMBER)
  instruction(I_PUSH, 0, 0, 0)
  local count = 0
  if take(byte ",") then
    count = argument_list(-1, 0)
  else
    expect(byte ")")
    flush()
  end
  out_label("stack_to t1\nload64 t0 t1 ", 8 * count)
  out_label("call_address t0\ndrop ", 8 * count + 8)
end

global function distance()                     -- a number that was just added to an address
  if waiting == 0 or op_of[waiting] ~= I_ADD_NUMBER then return 0 end
  waiting = waiting - 1
  return n_of[waiting + 1]
end

global function read_memory(word)                     -- behind load8, load32 or load64
  expect(byte "(")
  value_of(T_NUMBER)
  expect(byte ")")
  instruction(I_LOAD8 - (word - W_LOAD8), 0, 0, distance())
end

global function write_memory(word)
  expect(byte "(")
  value_of(T_NUMBER)
  local n = distance()
  instruction(I_PUSH, 0, 0, 0)
  expect(byte ",")
  value_of(T_NUMBER)
  expect(byte ")")
  take_address()
  instruction(I_STORE8 - (word - W_STORE8), 0, 1, n)
end

global function byte_of_text()                 -- byte "c" or byte(text, i)
  if kind == K_TEXT then
    if name_length[value] ~= 1 then fail("one character expected") end
    instruction(I_SET, 0, 0, source[name_first[value]])
    next_token()
    return
  end
  expect(byte "(")
  value_of(T_TEXT)
  instruction(I_PUSH, 0, 0, 0)
  expect(byte ",")
  value_of(T_NUMBER)
  expect(byte ")")
  add_number(-1)
  take_address()
  text_line("load32 t2 t1 0")
  check("jump_outside t0 t2 c")
  instruction(I_ADD, 0, 1, 0)
  instruction(I_LOAD8, 0, 0, 4)
end

global function element(name)                  -- behind [. t0 = address of the element, without the distance of the array, which is the result
  if local_place[name] ~= 0 or class[name] ~= C_ARRAY then fail("no array") end
  value_of(T_NUMBER)
  expect(byte "]")
  add_number(-1)
  flush()
  out("jump_outside_number t0 ")
  out_hex(size[name], 1)
  check(" c")
  instruction(I_SET, 1, 0, 3)
  instruction(I_LEFT, 0, 1, 0)
  instruction(I_ADD, 0, 6, 0)
  return place[name]
end

global function named(name)                    -- a call, an element, a variable or a constant
  if kind == byte "(" then
    arguments(name)
    if results[name] == 2 then fail("two results where one is expected") end
    if used_line[name] == 0 then used_line[name] = line end
    return type_of[name]
  end
  if take(byte "[") then
    local distance = element(name)
    instruction(I_LOAD, 0, 0, distance)
    return T_NUMBER
  end
  if local_place[name] ~= 0 then
    instruction(I_LOAD, 0, 7, local_place[name])
    return local_type[name]
  end
  if class[name] == C_CONSTANT then
    instruction(I_SET, 0, 0, place[name])
    return T_NUMBER
  end
  if class[name] ~= C_VARIABLE then fail("unknown name") end
  instruction(I_LOAD, 0, 6, place[name])
  return type_of[name]
end

global function primary()
  local its_type = T_NUMBER
  if kind == K_NUMBER then
    instruction(I_SET, 0, 0, value)
    next_token()
  elseif kind == K_TEXT then
    instruction(I_ADDRESS, 0, 0, value)
    text_used[value] = 1
    next_token()
    its_type = T_TEXT
  elseif take(byte "(") then
    its_type = expression(1)
    expect(byte ")")
  elseif is_word(W_TRUE) or is_word(W_FALSE) then
    instruction(I_SET, 0, 0, W_FALSE - value)
    next_token()
    its_type = T_TRUTH
  elseif take_word(W_BYTE) then
    byte_of_text()
  elseif is_word(W_LOAD8) or is_word(W_LOAD32) or is_word(W_LOAD64) then
    local word = value
    next_token()
    read_memory(word)
  elseif take_word(W_CALL) then
    call_of_address()
  elseif take_word(W_ADDRESS_OF) then
    expect(byte "(")
    local name = take_name()
    if class[name] ~= C_FUNCTION then fail("no function") end
    instruction(I_PLACE, 0, 0, name)
    expect(byte ")")
  else
    its_type = named(take_name())
  end
  return its_type
end

global function unary()
  if take_word(W_NOT) then
    unite(unary(), T_TRUTH)
    text_line("set t1 1")
    instruction(I_XOR, 0, 1, 0)
    return T_TRUTH
  end
  if take(byte "-") then
    unite(unary(), T_NUMBER)
    if waiting > 0 and op_of[waiting] == I_SET then
      n_of[waiting] = -n_of[waiting]
    else
      instruction(I_COPY, 1, 0, 0)
      instruction(I_SET, 0, 0, 0)
      instruction(I_SUBTRACT, 0, 1, 0)
    end
    return T_NUMBER
  end
  if take(byte "~") then
    unite(unary(), T_NUMBER)
    instruction(I_SET, 1, 0, -1)
    instruction(I_XOR, 0, 1, 0)
    return T_NUMBER
  end
  if take(byte "#") then
    unite(unary(), T_TEXT)
    instruction(I_LOAD32, 0, 0, 0)
    return T_NUMBER
  end
  return primary()
end

global function level()                        -- of the operator that stands here, 0 if there is none
  if is_word(W_OR) then return 1 end
  if is_word(W_AND) then return 2 end
  local c = kind & 255
  local d = kind >> 8
  if d == byte "=" or d == 0 and (c == byte "<" or c == byte ">") then return 3 end
  if kind == byte "|" then return 4 end
  if kind == byte "~" then return 5 end
  if kind == byte "&" then return 6 end
  if d ~= 0 and (c == byte "<" or c == byte ">") then return 7 end
  if kind == byte "+" or kind == byte "-" then return 8 end
  if kind == byte "*" or kind == byte "%" or d == byte "/" then return 9 end
  return 0
end

global function power_of(n)                    -- the k with 2^k = n, -1 if there is none
  for k = 0, 62 do
    if n == 1 << k then return k end
  end
  return -1
end

global function divide(c)                      -- c is / for the quotient, rounded down, or % for the rest
  local power = -1
  local constant_divisor = 0
  if waiting > 0 and op_of[waiting] == I_SET and a_of[waiting] == 1 then constant_divisor = n_of[waiting] end
  if constant_divisor > 0 then power = power_of(constant_divisor) end
  if power >= 0 and c == byte "/" then
    n_of[waiting] = power
    instruction(I_RIGHT_SIGNED, 0, 1, 0)
  elseif power >= 0 then
    n_of[waiting] = constant_divisor - 1
    instruction(I_AND, 0, 1, 0)
  else
    if constant_divisor <= 0 then
      text_line("set t2 0")
      check("jump_less_equal t1 t2 c")
    end
    if c == byte "/" then text_line("copy t4 t0") end
    text_line("remainder t0 t1\ncopy t2 t0\nset t3 3f\nshift_right_signed t2 t3")
    if c == byte "/" then
      text_line("divide t4 t1\ncopy t0 t4\nadd t0 t2")   -- one less if the rest is negative
    else
      text_line("and t2 t1\nadd t0 t2")
    end
  end
end

global function shift(op)
  if waiting == 0 or op_of[waiting] ~= I_SET or a_of[waiting] ~= 1 or n_of[waiting] < 0 or n_of[waiting] > 63 then
    check("jump_outside_number t1 40 c")
  end
  instruction(op, 0, 1, 0)
end

global function comparison(operator)
  if operator == byte "<" then return I_LESS end
  if operator == byte ">" then return I_GREATER end
  if operator == byte "<" + 256 * byte "=" then return I_LESS_EQUAL end
  if operator == byte ">" + 256 * byte "=" then return I_GREATER_EQUAL end
  if operator == byte "=" + 256 * byte "=" then return I_EQUAL end
  return I_NOT_EQUAL
end

global function calculate(operator)            -- t0 = t0 operator t1
  local c = operator & 255
  if c == byte "+" or c == byte "-" then
    if waiting > 0 and op_of[waiting] == I_SET and a_of[waiting] == 1 then
      local n = n_of[waiting]
      if c == byte "-" then n = -n end
      if n < 1000000000 and n > -1000000000 then
        waiting = waiting - 1
        add_number(n)
        return
      end
    end
    if c == byte "+" then instruction(I_ADD, 0, 1, 0) end
    if c == byte "-" then instruction(I_SUBTRACT, 0, 1, 0) end
  elseif c == byte "*" then
    instruction(I_MULTIPLY, 0, 1, 0)
  elseif c == byte "/" or c == byte "%" then
    divide(c)
  elseif c == byte "<" then
    shift(I_LEFT)
  elseif c == byte ">" then
    shift(I_RIGHT)
  elseif c == byte "&" then
    instruction(I_AND, 0, 1, 0)
  elseif c == byte "|" then
    instruction(I_OR, 0, 1, 0)
  else
    instruction(I_XOR, 0, 1, 0)
  end
end

function expression(least)                     -- with operators of this level and higher ones
  local its_type = unary()
  local its_level = level()
  while its_level >= least do
    local operator = kind
    next_token()
    if its_level <= 2 then                     -- the right side only if the left one does not decide
      unite(its_type, T_TRUTH)
      local behind = new_label()
      if its_level == 1 then jump("jump_is_not t0 0 l", behind) end
      if its_level == 2 then jump("jump_is t0 0 l", behind) end
      unite(expression(its_level + 1), T_TRUTH)
      put_label(behind)
    else
      instruction(I_PUSH, 0, 0, 0)
      local right = expression(its_level + 1)
      if its_level == 3 then
        if operator >> 8 == byte "=" and (operator & 255 == byte "=" or operator & 255 == byte "~") then
          unite(its_type, right)
          compared = compared + 1
          limit(compared, MAX_NAMES)
          compared_type[compared] = right
          compared_line[compared] = line
        else
          unite(its_type, T_NUMBER)
          unite(right, T_NUMBER)
        end
        take_left()
        instruction(comparison(operator), 0, 1, 0)
        its_type = T_TRUTH
      else
        unite(its_type, T_NUMBER)
        unite(right, T_NUMBER)
        take_left()
        calculate(operator)
        its_type = T_NUMBER
      end
    end
    its_level = level()
  end
  return its_type
end

-- ====== Statements ======

global function terms(otherwise)               -- a and b and c: jumps to otherwise if one of them is false
  local more = true
  while more do
    unite(expression(3), T_TRUTH)
    jump_if_false(otherwise)
    more = take_word(W_AND)
  end
end

global function condition(otherwise)           -- jumps if it is false
  local fulfilled = new_label()
  local more = true
  while more do
    local next = new_label()
    terms(next)
    more = take_word(W_OR)
    if more then
      jump("jump l", fulfilled)
      put_label(next)
    else
      same_place(next, otherwise)
    end
  end
  put_label(fulfilled)
end

global function is_end()                       -- of the statements of a block
  return is_word(W_END) or is_word(W_ELSE) or is_word(W_ELSEIF) or is_word(W_UNTIL) or kind == K_END
end

global function new_local(name, its_place, its_type)
  if local_place[name] ~= 0 then fail("name used twice") end
  local_place[name] = its_place
  local_type[name] = its_type
  locals = locals + 1
  local_name[locals] = name
end

global function leave_scope(count)             -- only the first names of the function stay known
  while locals > count do
    local_place[local_name[locals]] = 0
    locals = locals - 1
  end
end

global function new_place()
  frame = frame + 8
  return -frame
end

global function case()                         -- true if NAME == constant then stands here, for a local name
  if kind ~= K_NAME or local_place[value] == 0 then return false end
  if token_kind[token + 1] ~= byte "=" + 256 * byte "=" then return false end
  if not (token_kind[token + 3] == K_NAME and token_value[token + 3] == W_THEN) then return false end
  if token_kind[token + 2] == K_NUMBER then return true end
  return token_kind[token + 2] == K_NAME and local_place[token_value[token + 2]] == 0 and class[token_value[token + 2]] == C_CONSTANT
end

global function case_value()
  local n = token_value[token + 2]
  if token_kind[token + 2] == K_NAME then n = place[n] end
  return n
end

global function next_branch()                  -- goes behind the elseif that belongs to this branch. false if there is none
  local depth = 1
  while depth > 0 do
    if is_word(W_IF) or is_word(W_DO) then depth = depth + 1 end
    if is_word(W_END) then depth = depth - 1 end
    if depth == 1 and (is_word(W_ELSEIF) or is_word(W_ELSE)) then depth = 0 end
    if kind == K_END then fail("end missing") end
    next_token()
  end
  return token_value[token - 1] == W_ELSEIF
end

-- Many branches that compare the same name with constants become a table of distances. The result is false if this is another statement
global function cases()
  local first = token
  local name = value
  local count = 0
  local least = 0
  local most = 0
  local more = case()
  while more do
    local n = case_value()
    if count == 0 or n < least then least = n end
    if count == 0 or n > most then most = n end
    count = count + 1
    more = next_branch()
    if more and not (case() and value == name) then count = -1000000 end
  end
  go_to(first)
  if count < 5 or most - least > 4 * count then return false end
  local behind = new_label()
  local other = labels + 1
  for i = least, most + 1 do new_label() end
  local label = other + 1 - least              -- of the value 0
  instruction(I_LOAD, 0, 7, local_place[name])
  add_number(-least)
  flush()
  out("jump_outside_number t0 ")
  out_hex(most - least + 1, 1)
  out_label(" l", other)
  out_label("set t1 2\nshift_left t0 t1\naddress t1 t", other)
  out("add t0 t1\nload32 t1 t0 0\nadd t0 t1\nadd_number t0 4\njump_address t0\n")
  out_label(":t", other)
  for i = least, most do out_label(">l", label + i) end
  more = true
  while more do
    if is_put[label + case_value()] == 1 then fail("value used twice") end
    put_label(label + case_value())
    go_to(token + 4)
    statements()
    jump("jump l", behind)
    more = take_word(W_ELSEIF)
  end
  for i = least, most do
    if is_put[label + i] == 0 then put_label(label + i) end
  end
  put_label(other)
  if take_word(W_ELSE) then statements() end
  expect_word(W_END)
  put_label(behind)
  return true
end

global function if_statement()                 -- behind if
  if cases() then return end
  local behind = new_label()
  local more = true
  while more do
    local other = new_label()
    condition(other)
    expect_word(W_THEN)
    statements()
    if not is_word(W_END) then jump("jump l", behind) end
    put_label(other)
    more = take_word(W_ELSEIF)
  end
  if take_word(W_ELSE) then statements() end
  expect_word(W_END)
  put_label(behind)
end

global function loop_body(behind)
  local outer = break_label
  break_label = behind
  expect_word(W_DO)
  statements()
  expect_word(W_END)
  break_label = outer
end

global function while_statement()
  local top = new_label()
  local behind = new_label()
  put_label(top)
  condition(behind)
  loop_body(behind)
  jump("jump l", top)
  put_label(behind)
end

global function repeat_statement()
  local count = locals
  local outer = break_label
  local top = new_label()
  break_label = new_label()
  put_label(top)
  while not is_end() do statement() end
  expect_word(W_UNTIL)
  local again = new_label()
  condition(again)
  jump("jump l", break_label)
  put_label(again)
  jump("jump l", top)
  put_label(break_label)
  break_label = outer
  leave_scope(count)
end

global function for_statement()                -- i = first, last or i = first, last, -1
  local count = locals
  local name = take_name()
  expect(byte "=")
  value_of(T_NUMBER)
  local its_place = new_place()
  instruction(I_STORE, 0, 7, its_place)
  expect(byte ",")
  value_of(T_NUMBER)
  local last = new_place()
  instruction(I_STORE, 0, 7, last)
  local down = take(byte ",")
  if down then
    if constant() ~= -1 then fail("only -1 is a step") end
  end
  new_local(name, its_place, T_NUMBER)
  local top = new_label()
  local behind = new_label()
  put_label(top)
  instruction(I_LOAD, 0, 7, its_place)
  instruction(I_LOAD, 1, 7, last)
  if down then
    jump("jump_less t0 t1 l", behind)
  else
    jump("jump_less t1 t0 l", behind)
  end
  loop_body(behind)
  instruction(I_LOAD, 0, 7, its_place)
  if down then
    add_number(-1)
  else
    add_number(1)
  end
  instruction(I_STORE, 0, 7, its_place)
  jump("jump l", top)
  put_label(behind)
  leave_scope(count)
end

global function call_with_two()                -- the name of a function whose two results are in t0 and t1
  local name = take_name()
  arguments(name)
  if results[name] ~= 2 then fail("two results expected") end
  return name
end

global function local_statement()
  local name = take_name()
  if take(byte ",") then
    local second = take_name()
    expect(byte "=")
    local called = call_with_two()
    local its_place = new_place()
    instruction(I_STORE, 0, 7, its_place)
    instruction(I_STORE, 1, 7, new_place())
    new_local(name, its_place, type_of[called])
    new_local(second, its_place - 8, type_of[called] + size[called] + 1)
  else
    expect(byte "=")
    local its_type = expression(1)
    local its_place = new_place()
    instruction(I_STORE, 0, 7, its_place)
    new_local(name, its_place, its_type)
  end
end

global function set_variable(name, register, its_type)
  if local_place[name] ~= 0 then
    unite(its_type, local_type[name])
    instruction(I_STORE, register, 7, local_place[name])
  else
    if class[name] ~= C_VARIABLE then fail("no variable") end
    unite(its_type, type_of[name])
    instruction(I_STORE, register, 6, place[name])
  end
end

global function assignment(name)
  if take(byte "[") then
    local distance = element(name)
    instruction(I_PUSH, 0, 0, 0)
    expect(byte "=")
    value_of(T_NUMBER)
    take_address()
    instruction(I_STORE, 0, 1, distance)
  elseif take(byte ",") then
    local second = take_name()
    expect(byte "=")
    local called = call_with_two()
    set_variable(name, 0, type_of[called])
    set_variable(second, 1, type_of[called] + size[called] + 1)
  else
    expect(byte "=")
    set_variable(name, 0, expression(1))
  end
end

global function leave()                        -- the present function
  text_line("stack_from t7\npop t7\nreturn")
end

global function return_statement()
  local count = 0
  if not is_end() then
    value_of(type_of[present])
    count = 1
    if take(byte ",") then
      instruction(I_PUSH, 0, 0, 0)
      value_of(type_of[present] + size[present] + 1)
      take_left()
      count = 2
    end
  end
  if results[present] < 0 then results[present] = count end
  if results[present] ~= count then fail("another number of results than before") end
  leave()
  if not is_end() then fail("return is the last statement of a block") end
end

function statement()
  if take_word(W_IF) then
    if_statement()
  elseif take_word(W_WHILE) then
    while_statement()
  elseif take_word(W_FOR) then
    for_statement()
  elseif take_word(W_REPEAT) then
    repeat_statement()
  elseif take_word(W_LOCAL) then
    local_statement()
  elseif take_word(W_BREAK) then
    if break_label == 0 then fail("break outside of a loop") end
    jump("jump l", break_label)
  elseif take_word(W_RETURN) then
    return_statement()
  elseif take_word(W_CALL) then
    call_of_address()
  elseif is_word(W_STORE8) or is_word(W_STORE32) or is_word(W_STORE64) then
    local word = value
    next_token()
    write_memory(word)
  else
    local name = take_name()
    if kind == byte "(" then
      arguments(name)
    else
      assignment(name)
    end
  end
end

function statements()
  local count = locals
  while not is_end() do statement() end
  leave_scope(count)
end

-- ====== Declarations ======

global function new_global(name, its_class, its_place)
  if class[name] ~= 0 then fail("name used twice") end
  class[name] = its_class
  place[name] = its_place
end

global function new_variable(name, its_type, elements)
  if elements < 0 or elements > 50000000 then fail("wrong length") end
  new_global(name, C_VARIABLE, globals)
  type_of[name] = its_type
  if elements > 0 then
    class[name] = C_ARRAY
    size[name] = elements
    globals = globals + 8 * elements
  else
    globals = globals + 8
  end
  if globals > 2000000000 then fail("too many bytes of variables") end
end

global function take_declared()                -- the first lines also declare the functions that L2 knows, such as byte
  if kind ~= K_NAME or value < W_ARRAY or value == W_REPEAT or value == W_UNTIL then fail("name expected") end
  local name = value
  next_token()
  is_declared[name] = 1
  return name
end

global function global_names()                 -- name <const> = 5, name = 0, name = false, name = array(5), or names of functions that follow
  local name = take_declared()
  if take(byte "<") then
    expect_word(W_CONST)
    expect(byte ">")
    expect(byte "=")
    new_global(name, C_CONSTANT, constant())
  elseif not take(byte "=") then
    while take(byte ",") do take_declared() end
  elseif take_word(W_ARRAY) then
    expect(byte "(")
    local elements = constant()
    if elements == 0 then fail("wrong length") end
    new_variable(name, T_NUMBER, elements)
    expect(byte ")")
  elseif take_word(W_FALSE) then
    new_variable(name, T_TRUTH, 0)
  else
    if constant() ~= 0 then fail("variables begin with 0 or false") end
    new_variable(name, T_NUMBER, 0)
  end
end

global function function_head()                -- goes on behind the body, which is translated later
  local name = take_name()
  new_global(name, C_FUNCTION, token)
  type_of[name] = new_type()
  expect(byte "(")
  local more = not take(byte ")")
  while more do
    take_name()
    new_type()
    size[name] = size[name] + 1
    more = not take(byte ")")
    if more then expect(byte ",") end
  end
  new_type()                                   -- of a second result
  results[name] = -1
  local depth = 1
  local nested = 1                             -- in how many brackets. 0 only behind return
  while depth > 0 do
    if is_word(W_RETURN) then nested = 0 end
    if is_word(W_END) or is_word(W_ELSE) or is_word(W_ELSEIF) or is_word(W_UNTIL) then nested = 1 end
    if kind == byte "(" or kind == byte "[" then nested = nested + 1 end
    if kind == byte ")" or kind == byte "]" then nested = nested - 1 end
    if kind == byte "," and nested == 0 then results[name] = 2 end
    if is_word(W_IF) or is_word(W_DO) then depth = depth + 1 end
    if is_word(W_END) then depth = depth - 1 end
    if is_word(W_LOCAL) then frame_size[name] = frame_size[name] + 16 end
    if is_word(W_FOR) then frame_size[name] = frame_size[name] + 16 end
    if is_word(W_FUNCTION) or is_word(W_GLOBAL) or kind == K_END then fail("end missing") end
    next_token()
  end
end

global function function_body(name)
  present = name
  frame = 0
  break_label = 0
  go_to(place[name])
  expect(byte "(")
  for i = 1, size[name] do
    new_local(take_name(), 16 + 8 * (size[name] - i), type_of[name] + i)
    next_token()                               -- , or )
  end
  if size[name] == 0 then next_token() end
  flush()
  out_name(":f_", name)
  text_line("push t7\nstack_to t7")
  if frame_size[name] > 0 then out_label("reserve ", frame_size[name]) end
  statements()
  if results[name] > 0 then
    check("jump c")                            -- the end without a result
  else
    results[name] = 0
    leave()
  end
  leave_scope(0)
end

global function declarations()                 -- the last one is the call main()
  while is_word(W_GLOBAL) or is_word(W_FUNCTION) do
    local declared = take_word(W_GLOBAL)
    if take_word(W_FUNCTION) then
      function_head()
    else
      if not declared then fail("declaration expected") end
      global_names()
    end
  end
  local name = take_name()
  if class[name] ~= C_FUNCTION or size[name] ~= 0 then fail("main() expected") end
  expect(byte "(")
  expect(byte ")")
  if kind ~= K_END then fail("main() is not the last line") end
  out_name("jump memory\n:start\ncall f_", name)
  out("set t0 0\npush t0\ncall f_stop\n")
end

global function out_texts()
  for name = 1, names do
    if text_used[name] == 1 then
      out_label(":d", name)
      local count = name_length[name]
      for i = 0, 3 do
        out_hex((count >> 8 * i) & 255, 2)
        put_byte(10)
      end
      for i = 1, count do
        out_hex(source[name_first[name] + i - 1], 2)
        put_byte(10)
      end
    end
  end
end

global function out_memory()                   -- the memory for variables, then the checks
  out_label(":memory\ncopy t5 t0\nset t0 ", globals)
  out("load64 t1 t5 18\ncall_address t1\ncopy t6 t0\nstore64 t5 t6 0\njump start\n")
  for i = 1, MAX_LINES do
    if line_checked[i] == 1 then
      out_label(":c", i)
      out_label("set t3 ", i)
      out("jump x_outside\n")
    end
  end
end

global function main()
  line = 1
  slots = T_TEXT
  globals = 512                                -- table of operations and memory of the runtime
  enter_words("global function local if then elseif else while for do break return end and or not ")
  enter_words("true false const array byte repeat until load8 load32 load64 store8 store32 store64 address_of call ")
  at = length + 1
  local c = get_byte()
  while c >= 0 do
    add_source(c)
    c = get_byte()
  end
  source[length + 1] = -1
  source[length + 2] = -1
  read_tokens()
  go_to(1)
  declarations()
  for name = 1, names do                       -- now all functions are known
    if class[name] == C_FUNCTION and place[name] ~= 0 then function_body(name) end
  end
  for name = 1, names do
    if used_line[name] ~= 0 and results[name] == 0 then
      line = used_line[name]
      fail("this function has no result")
    end
  end
  for i = 1, compared do
    line = compared_line[i]
    if known(compared_type[i]) == T_TEXT then fail("texts cannot be compared") end
  end
  flush()
  out_texts()
  out_memory()
end

main()
