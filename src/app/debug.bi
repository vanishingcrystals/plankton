'' debug.bi - the GDB session.
''
'' Plankton drives gdb.exe through GDB/MI.  kbc -g puts #line directives
'' into the C it generates, so GDB already speaks in .kb files and lines;
'' this file turns C names back into kalkulBASIC names (v_count -> count,
'' kbm_CStack_PushL -> CStack.PushL) and hides kbc's own temporaries.
''
'' The program gets a console of its own (set new-console on).  A
'' breakpoint on exit() keeps that console open when the program ends, so
'' that its output and a panic message can still be read.

#pragma once
#include once "build.bi"

const DS_NONE = 0, DS_STARTING = 1, DS_RUNNING = 2, DS_STOPPED = 3, DS_ENDING = 4

dim shared dbg_state as integer
dim shared dbg_h as integer
dim shared dbg_partial as string
dim shared dbg_token as integer = 100
dim shared dbg_pid as integer
dim shared dbg_exit_bp as string
dim shared dbg_at_exit as boolean
dim shared dbg_job as Job
dim shared dbg_func as string             '' C name of the function of the selected frame
dim shared dbg_steps_out as integer       '' finishes issued to climb out of the runtime

'' what each numbered request was for
const RQ_NONE = 0, RQ_BREAK = 1, RQ_FRAMES = 2, RQ_LOCALS = 3, RQ_LOCALSTR = 4, RQ_WATCH = 5, RQ_WATCHSTR = 6
const RQ_EVAL = 7, RQ_EXITBP = 8, RQ_CONSOLE = 9, RQ_RUN = 10
dim shared rq_kind(255) as integer
dim shared rq_arg(255) as integer

'' frames, variables and watches as last reported
type DbgFrame
	level as integer
	func as string
	file as string
	ln as integer
end type
dim shared frames(63) as DbgFrame
dim shared nframes as integer
dim shared cur_frame as integer

type DbgVar
	name as string
	cname as string
	ctype as string
	value as string
	is_watch as boolean
end type
dim shared vars(127) as DbgVar
dim shared nvars as integer
dim shared watches(31) as string
dim shared nwatches as integer
dim shared eval_result as string

declare sub dlg_eval_result(byref s as const string)

function dbg_active() as boolean
	return dbg_state <> DS_NONE
end function

'' gdb on Windows matches the forward-slash names kbc writes in #line
function gdb_path(byref p as const string) as string
	return str_replace(p, "\", "/")
end function

function same_file(byref a as const string, byref b as const string) as boolean
	return lcase(str_replace(a, "/", "\")) = lcase(str_replace(b, "/", "\"))
end function

sub gdb_log(byref s as const string, byval c as ulong = 0)
	dim as string ls()
	dim as integer n
	split_lines(s, ls(), n)
	for i as integer = 0 to n - 1
		if i = n - 1 andalso len(ls(i)) = 0 then exit for
		lb_add(gdb_list, u8_sanitize(ls(i)), 0, c)
	next
	if gdb_list.n > 2000 then
		'' keep the console from growing without end
		for i as integer = 0 to gdb_list.n - 1001
			swap gdb_list.items(i), gdb_list.items(i + 1000)
		next
		gdb_list.n -= 1000
	end if
	gdb_list.sel = gdb_list.n - 1
	gdb_list.top = gdb_list.n - 1
end sub

function gdb_send(byref cmd as const string, byval kind as integer = RQ_NONE, byval arg as integer = 0) as integer
	if dbg_h = 0 then return -1
	dbg_token += 1
	if dbg_token > 99999 then dbg_token = 100
	rq_kind(dbg_token and 255) = kind
	rq_arg(dbg_token and 255) = arg
	plat_proc_write(dbg_h, str(dbg_token) & cmd & chr(10))
	return dbg_token
end function

sub dbg_send_breakpoints()
	for d as integer = 0 to ndocs - 1
		if len(docs(d).path) = 0 then continue for
		for l as integer = 0 to docs(d).nlines - 1
			if (docs(d).marks(l) and MARK_BREAK) then
				gdb_send("-break-insert -f " & mi_quote(gdb_path(docs(d).path) & ":" & (l + 1)), RQ_BREAK)
			end if
		next
	next
	'' breakpoints of project files that are not open were saved with the session
	for i as integer = 0 to ini.n - 1
		if ini.sec(i) = "breakpoints" then
			dim as string v = ini.value(i)
			dim as integer c = instrrev(v, ":")
			if c > 2 andalso find_doc(left(v, c - 1)) < 0 then
				gdb_send("-break-insert -f " & mi_quote(gdb_path(v)), RQ_BREAK)
			end if
		end if
	next
end sub

sub debug_start(byref j as Job)
	if dbg_active() then return
	if not plat_exists(path_gdb) then
		show_note("Debug", "GDB is missing: " & path_gdb)
		return
	end if
	dbg_job = j
	dbg_partial = ""
	dbg_at_exit = false
	dbg_exit_bp = ""
	nframes = 0 : nvars = 0
	lb_clear(stack_list) : lb_clear(var_list)
	dim as string cmd = plat_quote_arg(path_gdb) & " -q -nx --interpreter=mi2 " & plat_quote_arg(j.exe)
	dbg_h = plat_spawn(cmd, j.rundir, "", PROC_PIPES)
	if dbg_h = 0 then
		show_note("Debug", "Cannot start " & path_gdb)
		return
	end if
	dbg_state = DS_STARTING
	gdb_log("-- " & cmd, th.panel_dim)
	dbg_job.report = path_join(plat_temp_dir(), "plankton-report-" & hex(hash_str(j.exe), 8) & ".txt")
	plat_delete_file(dbg_job.report)
	gdb_send("-gdb-set confirm off")
	gdb_send("-gdb-set new-console on")
	gdb_send("-gdb-set print elements 120")
	gdb_send("-environment-cd " & mi_quote(gdb_path(j.rundir)))
	dim as string args = iif(proj.isopen, proj.args, ini_get(ini, "run", "args", ""))
	if len(args) then gdb_send("-exec-arguments " & args)
	gdb_send("-interpreter-exec console " & mi_quote("set environment KB_REPORT=" & dbg_job.report))
	dbg_send_breakpoints()
	gdb_send("-break-insert -f exit", RQ_EXITBP)
	select case j.then_
	case ACT_TRACE, ACT_STEP
		gdb_send("-break-insert -t kb_main", RQ_BREAK)
	case ACT_CURSOR
		gdb_send("-break-insert -t " & mi_quote(gdb_path(j.cursor_file) & ":" & j.cursor_line), RQ_BREAK)
	end select
	gdb_send("-exec-run", RQ_RUN)
	bottom_tab = BT_DEBUG
	show_bottom = true
	set_status("Debugging " & path_file(j.exe))
end sub

sub debug_stop()
	if not dbg_active() then return
	gdb_send("-gdb-exit")
	dbg_state = DS_ENDING
	set_status("Debugging stopped")
end sub

private sub debug_cleanup()
	if dbg_h then
		plat_proc_kill(dbg_h)
		plat_proc_close(dbg_h)
	end if
	dbg_h = 0
	dbg_state = DS_NONE
	dbg_line = -1
	dbg_file = ""
	nframes = 0
	lb_clear(stack_list)
	lb_clear(var_list)
	read_report(dbg_job.report, dbg_job.rundir, dbg_job.exe)
	plat_invalidate()
end sub

'' translate a kalkulBASIC expression into C for GDB: names get kbc's
'' prefixes, fields after a dot get f_, THIS becomes this_
function kb_to_c(byref e as const string) as string
	dim as string r
	dim as integer i = 0
	dim as boolean after_dot = false
	while i < len(e)
		dim as ubyte c = e[i]
		if (c >= 65 andalso c <= 90) orelse (c >= 97 andalso c <= 122) orelse c = 95 orelse c >= 128 then
			dim as integer st = i
			while i < len(e) andalso ((e[i] >= 65 andalso e[i] <= 90) orelse (e[i] >= 97 andalso e[i] <= 122) orelse (e[i] >= 48 andalso e[i] <= 57) orelse e[i] = 95 orelse e[i] >= 128)
				i += 1
			wend
			if i < len(e) andalso (e[i] = asc("$") orelse e[i] = asc("#") orelse e[i] = asc("%")) then i += 1
			dim as string nm = mid(e, st + 1, i - st)
			'' mangle as kbc does
			dim as string m = ""
			for k as integer = 0 to len(nm) - 1
				dim as ubyte b = nm[k]
				if (b >= 48 andalso b <= 57) orelse (b >= 65 andalso b <= 90) orelse (b >= 97 andalso b <= 122) then
					m &= chr(b)
				elseif b = 95 then
					m &= "__"
				elseif b = 36 then
					m &= "_S"
				elseif b = 35 then
					m &= "_R"
				elseif b = 37 then
					m &= "_I"
				else
					m &= "_x" & hex(b, 2)
				end if
			next
			if after_dot then
				r &= "f_" & m
			elseif ascii_upper(nm) = "THIS" then
				r &= "this_"
			else
				'' a local or parameter of the selected frame, a field of
				'' THIS inside a method, or else a shared variable
				dim as string cname = ""
				for v as integer = 0 to nvars - 1
					if vars(v).is_watch then continue for
					if vars(v).cname = "v_" & m orelse vars(v).cname = "kbarg_" & m then cname = vars(v).cname : exit for
				next
				if len(cname) = 0 andalso left(dbg_func, 4) = "kbm_" andalso left(nm, 1) = "i" then
					dim as string clsname = mid(dbg_func, 5)
					dim as integer u = 0
					for k as integer = 0 to len(clsname) - 2
						if clsname[k] = 95 then
							if clsname[k + 1] = 95 then
								k += 1
							else
								u = k : exit for
							end if
						end if
					next
					if u then cname = "((struct kbC_" & left(clsname, u) & " *)this_)->f_" & m
				end if
				if len(cname) = 0 then cname = "g_" & m
				r &= cname
			end if
			after_dot = false
			continue while
		end if
		after_dot = (c = asc("."))
		r &= chr(c)
		i += 1
	wend
	return r
end function

function ctype_name(byref t as const string) as string
	select case t
	case "kb_int" : return "INTEGER"
	case "kb_real" : return "REAL"
	case "kb_str *" : return "STRING"
	case "kb_bits" : return "BITS"
	case "int" : return "BOOLEAN"
	end select
	if left(t, 12) = "struct kbC_" then return mid(t, 12)
	if left(t, 6) = "kb_obj" then return "object"
	return t
end function

sub vars_rebuild()
	lb_clear(var_list)
	for i as integer = 0 to nvars - 1
		with vars(i)
			dim as string v = .value
			if .ctype = "int" andalso (v = "0" orelse v = "1") then v = iif(v = "1", "TRUE", "FALSE")
			dim as string t = iif(len(.ctype), ctype_name(.ctype), "")
			lb_add(var_list, iif(.is_watch, u8_chr(&h25CF) & " ", "  ") & .name & " = " & v & iif(len(t), "   (" & t & ")", ""), i)
		end with
	next
end sub

sub request_frame_info()
	nvars = 0
	gdb_send("-stack-list-frames 0 40", RQ_FRAMES)
	gdb_send("-stack-list-variables --simple-values", RQ_LOCALS)
end sub

sub request_watches()
	for w as integer = 0 to nwatches - 1
		if nvars > 127 then exit for
		vars(nvars).name = watches(w)
		vars(nvars).cname = kb_to_c(watches(w))
		vars(nvars).ctype = ""
		vars(nvars).value = "?"
		vars(nvars).is_watch = true
		gdb_send("-data-evaluate-expression " & mi_quote(vars(nvars).cname), RQ_WATCH, nvars)
		nvars += 1
	next
	vars_rebuild()
end sub

sub show_frame(byval i as integer)
	if i < 0 orelse i >= nframes then return
	cur_frame = i
	dbg_func = frames(i).func
	if len(frames(i).file) andalso lcase(right(frames(i).file, 3)) = ".kb" then
		dbg_file = str_replace(frames(i).file, "/", "\")
		dbg_line = frames(i).ln - 1
		app_open_file(dbg_file, dbg_line)
	end if
end sub

'' -------------------------------------------------------------- MI records

private sub on_stopped(byref r as MiRec)
	dbg_state = DS_STOPPED
	dim as string reason = mi_str(r, "reason")
	dim as string file = mi_str(r, "frame.fullname")
	if len(file) = 0 then file = mi_str(r, "frame.file")
	dim as integer ln = valint(mi_str(r, "frame.line"))
	dim as string func = mi_str(r, "frame.func")
	dbg_func = func
	if left(reason, 6) = "exited" then
		dim as string code = mi_str(r, "exit-code")
		gdb_log("-- program ended" & iif(len(code), ", exit code " & valint("&o" & code), ""), th.panel_dim)
		set_status(path_file(dbg_job.exe) & " ended")
		gdb_send("-gdb-exit")
		dbg_state = DS_ENDING
		return
	end if
	'' the exit() breakpoint: the program has finished
	if reason = "breakpoint-hit" andalso len(dbg_exit_bp) andalso mi_str(r, "bkptno") = dbg_exit_bp then
		dbg_at_exit = true
		dbg_line = -1
		set_status("The program has ended. Ctrl+F9 lets it close; Ctrl+F2 stops at once.", 30)
		'' a panic leaves a report: show where it happened
		dim as string t
		if plat_read_file(dbg_job.report, t) andalso len(t) then
			request_frame_info()
			read_report(dbg_job.report, dbg_job.rundir, dbg_job.exe)
		end if
		plat_invalidate()
		return
	end if
	dim as boolean in_kb = len(file) andalso lcase(right(file, 3)) = ".kb"
	if not in_kb andalso (reason = "end-stepping-range" orelse reason = "function-finished") andalso dbg_steps_out < 8 then
		'' stepped into the runtime or generated C: climb back out
		dbg_steps_out += 1
		gdb_send("-exec-finish")
		dbg_state = DS_RUNNING
		return
	end if
	dbg_steps_out = 0
	if in_kb then
		dbg_file = str_replace(file, "/", "\")
		dbg_line = ln - 1
		app_open_file(dbg_file, dbg_line)
	end if
	dim as string why = ""
	select case reason
	case "breakpoint-hit" : why = "Breakpoint"
	case "end-stepping-range" : why = "Step"
	case "function-finished" : why = "Returned"
	case "signal-received" : why = "Signal " & mi_str(r, "signal-name") & " (" & mi_str(r, "signal-meaning") & ")"
	case "exception-received" : why = "Exception"
	case else : why = reason
	end select
	set_status(why & iif(in_kb, " at " & path_file(dbg_file) & " line " & ln, " in " & kb_func_name(func)), 10)
	request_frame_info()
	plat_invalidate()
end sub

private sub on_result(byref r as MiRec)
	dim as integer t = r.token
	dim as integer kind = iif(t >= 0, rq_kind(t and 255), RQ_NONE)
	dim as integer arg = iif(t >= 0, rq_arg(t and 255), 0)
	if r.what = "error" then
		dim as string m = mi_str(r, "msg")
		select case kind
		case RQ_WATCH, RQ_WATCHSTR
			if arg < nvars then vars(arg).value = "<" & m & ">" : vars_rebuild()
		case RQ_EVAL
			dlg_eval_result("Error: " & m)
		case RQ_EXITBP
			'' no exit() to stop at: the console closes with the program
		case else
			gdb_log("error: " & m, th.err_fg)
			if kind = RQ_RUN then
				show_note("Debug", m)
				debug_stop()
			end if
		end select
		return
	end if
	select case kind
	case RQ_EXITBP
		dbg_exit_bp = mi_str(r, "bkpt.number")
	case RQ_BREAK
		'' nothing: the gutter already shows it
	case RQ_RUN
		dbg_state = DS_RUNNING
	case RQ_FRAMES
		nframes = 0
		lb_clear(stack_list)
		dim as integer st = mi_find(r, "stack")
		dim as integer f = mi_first(r, st)
		dim as integer first_kb = -1
		while f >= 0 andalso nframes < 64
			with frames(nframes)
				.level = valint(mi_str(r, "level", f))
				.func = mi_str(r, "func", f)
				.file = mi_str(r, "fullname", f)
				if len(.file) = 0 then .file = mi_str(r, "file", f)
				.ln = valint(mi_str(r, "line", f))
				dim as string where = iif(len(.file), path_file(.file) & "(" & .ln & ")", mi_str(r, "addr", f))
				dim as boolean kb = lcase(right(.file, 3)) = ".kb"
				if kb andalso first_kb < 0 then first_kb = nframes
				lb_add(stack_list, "#" & .level & " " & kb_func_name(.func) & "  " & where, nframes, iif(kb, 0, th.panel_dim))
			end with
			nframes += 1
			f = mi_next(r, f)
		wend
		cur_frame = 0
		'' after a panic the top frames are in the runtime: show the user's
		if dbg_at_exit andalso first_kb > 0 then
			gdb_send("-stack-select-frame " & first_kb)
			stack_list.sel = first_kb
			show_frame(first_kb)
			nvars = 0
			gdb_send("-stack-list-variables --simple-values", RQ_LOCALS)
		end if
	case RQ_LOCALS
		nvars = 0
		dim as integer vl = mi_find(r, "variables")
		dim as integer v = mi_first(r, vl)
		while v >= 0 andalso nvars < 100
			dim as string cn = mi_str(r, "name", v)
			dim as boolean internal
			dim as string nm = kb_demangle(cn, internal)
			if not internal then
				with vars(nvars)
					.name = nm : .cname = cn
					.ctype = mi_str(r, "type", v)
					.value = mi_str(r, "value", v)
					.is_watch = false
				end with
				if vars(nvars).ctype = "kb_str *" then
					gdb_send("-data-evaluate-expression " & mi_quote("(char*)" & cn & "->d"), RQ_LOCALSTR, nvars)
				end if
				nvars += 1
			end if
			v = mi_next(r, v)
		wend
		request_watches()
	case RQ_LOCALSTR, RQ_WATCHSTR
		if arg < nvars then
			dim as string v = mi_str(r, "value")
			'' 0x1234 "text" -> "text"
			dim as integer q = instr(v, """")
			vars(arg).value = iif(q, mid(v, q), v)
			vars_rebuild()
		end if
	case RQ_WATCH
		if arg < nvars then
			dim as string v = mi_str(r, "value")
			vars(arg).value = v
			if left(v, 12) = "(kb_str *) 0" then
				gdb_send("-data-evaluate-expression " & mi_quote("(char*)(" & vars(arg).cname & ")->d"), RQ_WATCHSTR, arg)
			end if
			vars_rebuild()
		end if
	case RQ_EVAL
		dlg_eval_result(mi_str(r, "value"))
	end select
end sub

private sub dbg_line_in(byref l as const string)
	dim as MiRec r
	if not mi_parse(l, r) then return
	select case r.rclass
	case "~", "@"
		gdb_log(r.text)
	case "&"
		'' GDB's own log: echoes of commands, warnings
		if left(r.text, 1) <> "-" andalso left(r.text, 1) <> "set" then gdb_log(r.text, th.panel_dim)
	case "*"
		if r.what = "stopped" then
			on_stopped(r)
		elseif r.what = "running" then
			dbg_state = DS_RUNNING
			dbg_line = -1
			plat_invalidate()
		end if
	case "="
		if r.what = "thread-group-started" then dbg_pid = valint(mi_str(r, "pid"))
		if r.what = "thread-group-exited" andalso dbg_state <> DS_ENDING then dbg_state = DS_STOPPED
	case "^"
		on_result(r)
	case "?"
		gdb_log(r.text)
	end select
end sub

sub debug_poll()
	if dbg_h = 0 then return
	dim as string s = plat_proc_read(dbg_h)
	if len(s) then
		dbg_partial &= s
		do
			dim as integer nl = instr(dbg_partial, chr(10))
			if nl = 0 then exit do
			dbg_line_in(left(dbg_partial, nl - 1))
			dbg_partial = mid(dbg_partial, nl + 1)
		loop
		plat_invalidate()
	end if
	dim as integer code
	if plat_proc_done(dbg_h, code) then
		gdb_log("-- GDB ended", th.panel_dim)
		debug_cleanup()
		set_status("Debugging ended")
	end if
end sub

'' -------------------------------------------------------------- commands

sub debug_continue()
	if dbg_state <> DS_STOPPED then return
	dbg_line = -1
	gdb_send("-exec-continue")
end sub

sub debug_step(byval into as boolean)
	if dbg_state <> DS_STOPPED orelse dbg_at_exit then return
	dbg_steps_out = 0
	gdb_send(iif(into, "-exec-step", "-exec-next"))
end sub

sub debug_step_out()
	if dbg_state <> DS_STOPPED orelse dbg_at_exit then return
	gdb_send("-exec-finish")
end sub

sub debug_run_to(byref file as const string, byval ln as integer)
	if dbg_state <> DS_STOPPED then return
	gdb_send("-exec-until " & mi_quote(gdb_path(file) & ":" & ln))
end sub

sub debug_pause()
	if dbg_state <> DS_RUNNING then return
	if dbg_pid = 0 orelse not plat_break_process(dbg_pid) then
		gdb_send("-exec-interrupt")
	end if
end sub

sub debug_breakpoint_changed(byref file as const string, byval ln as integer, byval on_ as boolean)
	if not dbg_active() then return
	if on_ then
		gdb_send("-break-insert -f " & mi_quote(gdb_path(file) & ":" & (ln + 1)), RQ_BREAK)
	else
		gdb_send("-interpreter-exec console " & mi_quote("clear " & gdb_path(file) & ":" & (ln + 1)))
	end if
end sub

sub debug_eval(byref e as const string)
	if dbg_state <> DS_STOPPED then dlg_eval_result("The program is not stopped") : return
	gdb_send("-data-evaluate-expression " & mi_quote(kb_to_c(e)), RQ_EVAL)
end sub

sub app_gdb_console(byref cmd as const string)
	if not dbg_active() then gdb_log("(no debugging session; F7 starts one)", th.panel_dim) : return
	gdb_log("(gdb) " & cmd, th.panel_dim)
	if left(cmd, 1) = "-" then
		gdb_send(cmd, RQ_CONSOLE)
	else
		gdb_send("-interpreter-exec console " & mi_quote(cmd), RQ_CONSOLE)
	end if
end sub

sub app_frame_select(byval i as integer)
	if dbg_state <> DS_STOPPED orelse i < 0 orelse i >= nframes then return
	gdb_send("-stack-select-frame " & i)
	show_frame(i)
	nvars = 0
	gdb_send("-stack-list-variables --simple-values", RQ_LOCALS)
end sub
