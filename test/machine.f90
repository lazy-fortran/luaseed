! The third step: lua, a program for Linux without the starter. L2 translates the programs in tests/machine for it, and their output has to be
! NAME.expected
program machine
  use fortseed_language, only: place
  use fortseed_tools, only: build, fail, newline, next_processor, number_text, output_line, output_of, processor, read_file, run, starter, work
  implicit none
  character(len=:), allocatable :: names, name, output, expected, emulator
  integer :: length, count, status

  do while (next_processor())
    emulator = output_line('test "$(uname -m | sed s/arm64/aarch64/)" = '//processor//' && echo || echo qemu-'//processor)
    names = output_of('ls tests/machine/*.lua')
    count = 0
    do while (len(names) > 0)
      length = index(names, newline)
      name = names(:length - 5)
      call run(starter//build//'/l2 < '//name//'.lua > '//work//'/text')
      call run('cat linux/'//processor//'.a2 linux/start.a2 '//work//'/text machine/machine.a2 machine/'//processor//'.a2 '// &
               place('fortseed')//'/runtime.a2 linux/end.a2 | '//starter//build//'/a2 > '//work//'/program')
      call run('chmod +x '//work//'/program')
      output = output_of('timeout 20 '//emulator//' '//work//'/program', status)
      expected = read_file(name//'.expected')
      if (len(output) /= len(expected) .or. output /= expected) call fail(name//': other output', output)
      if (status /= 0) call fail(name//': status '//number_text(status))
      names = names(length + 1:)
      count = count + 1
    end do
    write (*, '(a)') number_text(count)//' programs for Linux passed on '//processor
  end do
end program machine
