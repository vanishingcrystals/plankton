' kbrun.bas - runs a program in its own console window and waits at the end
'
'     kbrun program.exe [arguments]
'
' Plankton starts programs through kbrun so that their output stays on the
' screen after they finish.  kbrun returns the program's own exit code.

#include once "windows.bi"

function quote_arg(byref s as const string) as string
	if len(s) andalso instr(s, " ") = 0 andalso instr(s, chr(9)) = 0 andalso instr(s, """") = 0 then return s
	return """" & s & """"
end function

function what(byval code as long) as string
	select case code
	case 0 : return "ended normally"
	case 2 : return "a leave was not trapped"
	case 3 : return "panic"
	case &hC0000005 : return "access violation"
	case &hC00000FD : return "stack overflow"
	case &hC000013A : return "stopped with Ctrl+C"
	case else : return "END " & code
	end select
end function

dim as string prog = command(1)
if len(prog) = 0 then
	print "usage: kbrun program.exe [arguments]"
	end 1
end if

'' the program's own command line: everything after kbrun's first argument
dim as string cmdline = quote_arg(prog)
dim as integer i = 2
while len(command(i))
	cmdline &= " " & quote_arg(command(i))
	i += 1
wend

SetConsoleTitle(prog)
dim as STARTUPINFO si
dim as PROCESS_INFORMATION pi
si.cb = sizeof(si)
dim as zstring * 32768 buf = cmdline
dim as long code = 1
dim as double t0 = timer
if CreateProcess(NULL, @buf, NULL, NULL, FALSE, 0, NULL, NULL, @si, @pi) = 0 then
	print
	print "kbrun: cannot start "; prog; " (error"; GetLastError(); ")"
else
	WaitForSingleObject(pi.hProcess, INFINITE)
	dim as DWORD ec
	GetExitCodeProcess(pi.hProcess, @ec)
	code = ec
	CloseHandle(pi.hThread)
	CloseHandle(pi.hProcess)
	print
	dim as string secs = str(int((timer - t0) * 100 + 0.5) / 100)
	print "-- "; mid(prog, instrrev(prog, "\") + 1); " exit code"; code; " ("; what(code); "), "; secs; " s"
end if
print "Press any key to close this window."
'' throw away keys pressed while the program ran
FlushConsoleInputBuffer(GetStdHandle(STD_INPUT_HANDLE))
sleep
end code
