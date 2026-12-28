! L1: translates to A2 the part of Lua 5.5 in which l2.lua is written. Written in the Fortran of F0, on top of first_stage.f90 and
! small_language.f90.
!
! In this Lua there are whole numbers, true and false, texts as constants and arguments, arrays of numbers outside of functions,
! functions, local, if, while, for over numbers, break, return. Every name outside of functions is declared with global. Everything
! else is rejected. Every value takes 8 bytes, a text is the address of its length and characters. L1 knows no types: L2 and the usual
! Lua check them in the same program. Every index, every division and every shift is checked while the program runs.
program l1
  use first_stage
  use small_language
  implicit none

  ! The words of the language, in the order of enter_words
  integer, parameter :: w_global = 1, w_function = 2, w_local = 3, w_if = 4, w_then = 5, w_elseif = 6, w_else = 7, w_while = 8
  integer, parameter :: w_for = 9, w_do = 10, w_break = 11, w_return = 12, w_end = 13, w_and = 14, w_or = 15, w_not = 16
  integer, parameter :: w_true = 17, w_false = 18, w_const = 19, w_array = 20, w_byte = 21, w_get_byte = 22

  integer :: break_label                         ! 0 outside of loops
  integer :: i

  call begin()
  call enter_words('global function local if then elseif else while for do break return end and or not ')
  call enter_words('true false const array byte ')
  call enter_words('get_byte put_byte put_error_byte stop ')
  call read_tokens()
  call begin_program(w_byte, 0)                  ! main has no result
  truth = t_number
  call host_functions(w_get_byte)
  call declarations()
  do i = 1, names                                ! now all functions are known
    if (class(i) == c_function .and. place(i) /= 0) call function_body(i)
  end do
  call out_end(globals)

contains

  ! ====== Tokens ======

  subroutine read_tokens()
    integer :: c, lines
    call read_source()
    c = source(at)
    lines = 1
    do while (c >= 0)
      line = lines
      if (c == ichar(' ')) then
        at = at + 1
      else if (c == line_end) then
        lines = lines + 1
        at = at + 1
      else if (is_digit(c)) then
        if (c == ichar('0') .and. is_letter(source(at + 1))) call error('unknown number')
        call read_number()
        if (is_letter(source(at)) .or. source(at) == ichar('.')) call error('unknown number')
      else if (is_letter(c)) then
        call read_name()
      else if (c == ichar('"')) then
        call read_text(.false.)
      else if (c == ichar('-') .and. source(at + 1) == ichar('-')) then
        if (source(at + 2) == ichar('[')) call error('comment of several lines')
        call skip_line()
      else
        call read_symbol('== ~= <= >= // << >> ')
      end if
      c = source(at)
    end do
    call add_token(k_end, 0)
  end subroutine read_tokens

  subroutine expect_symbol_of_const()            ! <const>
    call expect('<')
    call expect_word(w_const)
    call expect('>')
  end subroutine expect_symbol_of_const

  ! ====== Expressions ======

  subroutine out_length_and_text(text)           ! address in t0: 4 bytes for the length, then the characters
    integer, intent(in) :: text
    integer :: label, i, n, c
    call new_label(label)
    call out_number('jump l', label)
    call out_number(':d', label)
    n = name_length(text)
    do i = 1, 4
      call out_byte(mod(n, 256))
      n = n/256
    end do
    do i = 0, name_length(text) - 1
      c = source(name_first(text) + i)
      call out_byte(c)
    end do
    call out_number(':l', label)
    call out_number('address t0 d', label)
  end subroutine out_length_and_text

  subroutine out_byte(b)
    integer, intent(in) :: b
    call out_hex(b/16)
    call out_hex(mod(b, 16))
    call put_byte(line_end)
  end subroutine out_byte

  recursive subroutine expression()
    call binary(1)
    call to_value(t_number)
  end subroutine expression

  recursive subroutine arguments(name)           ! of a call
    integer, intent(in) :: name
    integer :: signature, pushed
    signature = 1
    pushed = 0
    call expect('(')
    call take(')')
    do while (.not. taken)
      call expression()
      call push_argument()
      signature = signature_with(signature, t_number)
      pushed = pushed + 8
      call take_end(')')
    end do
    call end_call(name, signature, pushed)
    call set_value(t_number)
  end subroutine arguments

  recursive subroutine byte_of_text()            ! byte "c" or byte(text, i)
    if (kind == k_text) then
      if (name_length(value) /= 1) call error('one character expected')
      call set_number(source(name_first(value)))
      call next_token()
    else
      call expect('(')
      call expression()
      call out_line('push t0')
      call expect(',')
      call expression()
      call expect(')')
      call out_line('add_number t0 ffffffff')
      call out_line('pop t2')
      call out_line('load32 t1 t2 0')
      call out_check('jump_outside t0 t1 c')
      call out_line('add t0 t2')
      call out_line('load8 t0 t0 4')
      call set_value(t_number)
    end if
  end subroutine byte_of_text

  recursive subroutine named(name)               ! a call, name[index], a variable or a constant
    integer, intent(in) :: name
    if (is('(')) then
      call arguments(name)
    else if (is('[')) then
      call next_token()
      if (local_place(name) /= 0 .or. class(name) /= c_array) call error('no array')
      call expression()
      call expect(']')
      call out_line('add_number t0 ffffffff')
      call element(t_number, place(name), size(name))
    else
      call variable(name)
    end if
  end subroutine named

  recursive subroutine primary()
    integer :: name, word
    word = 0
    if (kind == k_name .and. value <= w_byte) word = value
    if (kind == k_number) then
      call set_number(value)
      call next_token()
    else if (kind == k_text) then
      call out_length_and_text(value)
      call set_value(t_number)
      call next_token()
    else if (is('(')) then
      call next_token()
      call expression()
      call expect(')')
    else if (word == w_true .or. word == w_false) then
      call set_number(w_false - word)
      call next_token()
    else if (word == w_byte) then
      call next_token()
      call byte_of_text()
    else
      call take_name(name)
      call named(name)
    end if
  end subroutine primary

  recursive subroutine unary()
    if (is_word(w_not)) then
      call next_token()
      call unary()
      call invert()
    else if (is('-')) then
      call next_token()
      call unary()
      call negate()
    else if (is('#')) then                       ! of a text
      call next_token()
      call unary()
      call to_value(t_number)
      call out_line('load32 t0 t0 0')
    else
      call primary()
    end if
  end subroutine unary

  pure function level() result(r)                ! of the operator that stands here, 0 if there is none
    integer :: r
    r = 0
    if (is_word(w_or)) r = 1
    if (is_word(w_and)) r = 2
    if (is('==') .or. is('~=')) r = 3
    if (is('<') .or. is('>') .or. is('<=') .or. is('>=')) r = 3
    if (is('&')) r = 4
    if (is('<<') .or. is('>>')) r = 5
    if (is('+') .or. is('-')) r = 6
    if (is('*') .or. is('//') .or. is('%')) r = 7
  end function level

  subroutine out_lua_operator(operator)          ! t0 = t0 operator t1. Division rounds down and needs a positive divisor
    integer, intent(in) :: operator
    integer :: c, d
    c = mod(operator, 256)
    d = operator/256 - 1
    if (c == ichar('%') .or. c == ichar('/')) then
      call out_line('set t2 0')
      call out_check('jump_less_equal t1 t2 c')
      call out_line('copy t4 t0')
      call out_line('remainder t0 t1')
      call out_line('copy t2 t0')                ! -1 if it is negative, otherwise 0
      call out_line('set t3 3f')
      call out_line('shift_right_signed t2 t3')
      if (c == ichar('/')) then
        call out_line('divide t4 t1')
        call out_line('copy t0 t4')
      else
        call out_line('and t2 t1')
      end if
      call out_line('add t0 t2')
    else if (c == ichar('>') .and. d == c) then
      call out_check('jump_outside_number t1 40 c')
      call out_line('shift_right t0 t1')
    else if (c == ichar('~')) then
      call out_operator(ichar('!') + 256 + 256*ichar('='))
    else
      call out_operator(operator)
    end if
  end subroutine out_lua_operator

  recursive subroutine binary(least)             ! operators of this level and higher ones
    integer, intent(in) :: least
    integer :: operator, present, label
    call unary()
    present = level()
    do while (present >= least)
      operator = kind
      call left_side(present, label)
      call binary(present + 1)
      call to_value(t_number)
      if (present <= 2) then
        call out_number(':l', label)
      else
        call out_line('copy t1 t0')
        call out_line('pop t0')
        call out_lua_operator(operator)
      end if
      present = level()
    end do
  end subroutine binary

  ! ====== Statements ======

  recursive subroutine condition(label)          ! jumps if it is false
    integer, intent(in) :: label
    call expression()
    call out_number('jump_is t0 0 l', label)
  end subroutine condition

  recursive subroutine if_statement()            ! behind if or elseif
    integer :: other, behind
    call new_label(other)
    call new_label(behind)
    call condition(other)
    call expect_word(w_then)
    call statements()
    call out_number('jump l', behind)
    call out_number(':l', other)
    call take_word(w_elseif)
    if (taken) then
      call if_statement()
    else
      call take_word(w_else)
      if (taken) call statements()
      call expect_word(w_end)
    end if
    call out_number(':l', behind)
  end subroutine if_statement

  recursive subroutine loop_body(top, behind)
    integer, intent(in) :: top, behind
    integer :: outer
    outer = break_label
    break_label = behind
    call expect_word(w_do)
    call statements()
    call expect_word(w_end)
    call out_number(':l', top)                   ! where a round ends
    break_label = outer
  end subroutine loop_body

  recursive subroutine while_statement()
    integer :: top, behind, last
    call new_label(top)
    call new_label(behind)
    call new_label(last)
    call out_number(':l', top)
    call condition(behind)
    call loop_body(last, behind)
    call out_number('jump l', top)
    call out_number(':l', behind)
  end subroutine while_statement

  recursive subroutine for_statement()           ! i = first, last or i = first, last, -1
    integer :: name, its_place, last, top, step, behind, count, by
    count = locals
    call take_name(name)
    call expect('=')
    call expression()
    call new_copy(its_place)
    call expect(',')
    call expression()
    call new_copy(last)
    by = 1
    call take(',')
    if (taken) then
      call expect('-')
      if (kind /= k_number .or. value /= 1) call error('only -1 is a step')
      call next_token()
      by = -1
    end if
    call new_local(name, its_place, t_number)
    call new_label(top)
    call new_label(step)
    call new_label(behind)
    call out_number(':l', top)
    call out_memory('load64 t0 t', 7, its_place)
    call out_memory('load64 t1 t', 7, last)
    if (by == 1) call out_number('jump_less t1 t0 l', behind)
    if (by == -1) call out_number('jump_less t0 t1 l', behind)
    call loop_body(step, behind)
    call out_memory('load64 t0 t', 7, its_place)
    call out_signed('add_number t0 ', by)
    call out_memory('store64 t0 t', 7, its_place)
    call out_number('jump l', top)
    call out_number(':l', behind)
    call leave_scope(count)
  end subroutine for_statement

  recursive subroutine assignment()              ! to the place in x
    integer :: base, distance
    base = x_base
    distance = x_distance
    call push_place()
    call expect('=')
    call expression()
    call store(base, distance)
  end subroutine assignment

  recursive subroutine local_statement()
    integer :: name, its_place
    call take_name(name)
    call expect('=')
    call expression()
    call new_copy(its_place)
    call new_local(name, its_place, t_number)
  end subroutine local_statement

  recursive subroutine statement()
    integer :: name, word
    word = 0
    if (kind == k_name .and. value <= w_byte) word = value
    if (word /= 0) call next_token()
    if (word == w_if) then
      call if_statement()
    else if (word == w_while) then
      call while_statement()
    else if (word == w_for) then
      call for_statement()
    else if (word == w_local) then
      call local_statement()
    else if (word == w_break) then
      if (break_label == 0) call error('break outside of a loop')
      call out_number('jump l', break_label)
    else if (word == w_return) then
      if (.not. is_end()) call expression()
      call out_leave()
      if (.not. is_end()) call error('return is the last statement of a block')
    else if (word /= 0) then
      call error('statement expected')
    else
      call take_name(name)
      if (is('(')) then
        call arguments(name)
      else
        call named(name)
        call assignment()
      end if
    end if
  end subroutine statement

  pure function is_end() result(yes)             ! of the statements of a block
    logical :: yes
    yes = is_word(w_end) .or. is_word(w_else) .or. is_word(w_elseif) .or. kind == k_end
  end function is_end

  recursive subroutine statements()
    integer :: count
    count = locals
    do while (.not. is_end())
      call statement()
    end do
    call leave_scope(count)
  end subroutine statements

  ! ====== Declarations ======

  subroutine global_names()                      ! name <const> = 5, name = 5, name = array(5), or names of functions that follow
    integer :: name, n, its_class
    call take_name(name)
    its_class = c_variable
    if (is('<')) then
      call expect_symbol_of_const()
      its_class = c_constant
    end if
    if (its_class == c_variable .and. .not. is('=')) then
      call take(',')
      do while (taken)
        if (kind /= k_name) call error('name expected')
        call next_token()
        call take(',')
      end do
      return
    end if
    call expect('=')
    call take_word(w_array)
    if (taken) then
      call expect('(')
      call constant(n)
      call expect(')')
      if (n == 0 .or. its_class == c_constant) call error('unknown length')
      call new_variable(name, t_number, n)
    else if (its_class == c_constant) then
      call constant(n)
      call new_global(name, c_constant, n)
    else if (is_word(w_false)) then
      call next_token()
      call new_variable(name, t_number, 0)
    else                                         ! the memory begins with zeros
      call constant(n)
      if (n /= 0) call error('variables begin with 0 or false')
      call new_variable(name, t_number, 0)
    end if
  end subroutine global_names

  subroutine head(signature)
    integer, intent(out) :: signature
    integer :: name
    signature = 1
    call expect('(')
    call take(')')
    do while (.not. taken)
      call take_name(name)
      call new_argument(name, t_number)
      signature = signature_with(signature, t_number)
      call take_end(')')
    end do
  end subroutine head

  subroutine function_head()                     ! goes on behind the body, which is translated later
    integer :: name, signature, depth
    call take_name(name)
    call new_global(name, c_function, token)
    call head(signature)
    if (signature == 0) call error('too many arguments')
    size(name) = signature
    type(name) = t_number
    call leave_scope(0)
    depth = 1
    do while (depth > 0)
      if (is_word(w_if) .or. is_word(w_do)) depth = depth + 1
      if (is_word(w_end)) depth = depth - 1
      if (is_word(w_function) .or. is_word(w_global) .or. kind == k_end) call error('end missing')
      call next_token()
    end do
  end subroutine function_head

  subroutine function_body(name)
    integer, intent(in) :: name
    integer :: signature, label
    call go_to(place(name))
    call head(signature)
    call begin_body(label)
    break_label = 0
    call statements()
    call end_body(name, label)
    call expect_word(w_end)
  end subroutine function_body

  subroutine declarations()                      ! the last one is the call main()
    integer :: name
    do while (kind == k_name .and. value <= w_function)
      call take_word(w_global)
      call take_word(w_function)
      if (taken) then
        call function_head()
      else
        call global_names()
      end if
    end do
    call take_name(name)
    if (class(name) /= c_function .or. size(name) /= 1) call error('main() expected')
    call expect('(')
    call expect(')')
    if (kind /= k_end) call error('main() is not the last line')
  end subroutine declarations

end program l1
