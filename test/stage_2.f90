! L1 and L2. The usual Lua 5.5 runs L2 too, and both have to write the same. The variable LUA may name another one than lua5.5
program stage_2
  use fortseed_language, only: needs, test_stage
  use fortseed_tools, only: fail, next_processor, runs, variable
  implicit none
  character(len=:), allocatable :: lua, usual

  lua = variable('LUA', 'lua5.5')
  usual = ''
  if (needs(lua)) then
    if (.not. runs(lua//" -v | grep -q '^Lua 5.5'")) call fail(lua//' is not Lua 5.5')
    usual = lua//' -l host l2.lua'
  end if
  do while (next_processor())
    call test_stage('l1', 'l2', 'l2.lua', 'lua', usual)
  end do
end program stage_2
