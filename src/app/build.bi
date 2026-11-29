'' build.bi - building, checking and running programs with kbc.
''
'' Every build is one kbc command line.  kbc does the incremental part
'' itself (-modules): it keeps one object per source file and recompiles a
'' file only when its code changed, and the runtime object is compiled once.
'' Its messages have the form file.kb(12) error: ..., which
'' parse_diag reads into the Messages window.

#pragma once
#include once "state.bi"
#include once "../ui/panels.bi"

const JOB_NONE = 0, JOB_BUILD = 1, JOB_CHECK = 2, JOB_BGCHECK = 3, JOB_RUN = 4
const ACT_NONE = 0, ACT_RUN = 1, ACT_DEBUG = 2, ACT_TRACE = 3, ACT_STEP = 4, ACT_CURSOR = 5

type Job
	h as integer
	kind as integer
	partial as string
	then_ as integer
	t0 as double
	exe as string
	main as string
	rundir as string
	report as string
	errors as integer
	warnings as integer
	debug as boolean
	cursor_file as string
	cursor_line as integer
end type

dim shared job as Job           '' a build or check the user asked for
dim shared bgjob as Job         '' check-on-save, quiet
dim shared runjob as Job        '' the program running in its console

'' an information note in the middle of the screen
dim shared note_text as string
dim shared note_title as string
dim shared note_until as double

declare sub debug_start(byref j as Job)
declare sub app_save_doc(byval i as integer, byval ask_name as boolean, byval then_cmd as integer)
declare function app_save_all_for_build() as boolean

sub show_note(byref title as const string, byref text as const string, byval secs as double = 4)
	note_title = title
	note_text = text
	note_until = plat_ticks() + secs
	plat_invalidate()
end sub

function is_busy() as boolean
	return job.h <> 0
end function

'' the main program, its executable and where kbc keeps module objects
function build_target(byref main as string, byref exe as string, byref objdir as string, byref rundir as string, _
                      byval debug as boolean) as boolean
	if proj.isopen andalso proj.nsources > 0 then
		main = proj_source_full(proj, 0)
		dim as integer save_cfg = proj.config
		if debug then proj.config = CFG_DEBUG
		exe = proj_exe_path(proj)
		objdir = proj_obj_dir(proj)
		proj.config = save_cfg
		rundir = proj.folder
		return true
	end if
	if not have_doc() then return false
	if len(docs(cur_doc).path) = 0 then return false
	main = docs(cur_doc).path
	exe = path_noext(main) & ".exe"
	'' single files keep their objects out of the way, in the temp folder
	objdir = path_join(plat_temp_dir(), "Plankton" & PATH_SEP & "obj" & PATH_SEP & hex(hash_str(lcase(main)), 16) & PATH_SEP & iif(debug, "debug", "release"))
	rundir = path_dir(main)
	return true
end function

function kbc_command(byref main as const string, byref exe as const string, byref objdir as const string, _
                     byval check_only as boolean, byval debug as boolean) as string
	dim as string c = plat_quote_arg(path_kbc)
	dim as boolean use_gcc = proj.isopen andalso proj.compiler = "GCC"
	if not check_only then
		if use_gcc then
			c &= " -cc gcc"
		else
			c &= " -cc " & plat_quote_arg(path_tcc)
		end if
		if debug then
			c &= " -g"
		else
			c &= " -O" & iif(proj.isopen, proj.optimise, 2)
		end if
		dim as boolean mods = iif(proj.isopen, proj.modules, true)
		if mods then c &= " -modules " & plat_quote_arg(objdir)
		c &= " -x " & plat_quote_arg(exe)
	else
		c &= " -check"
	end if
	'' the Zelle class library is always on the include path
	if len(dir_zelle) then c &= " -i " & plat_quote_arg(dir_zelle)
	if proj.isopen then
		for i as integer = 0 to proj.nincludes - 1
			c &= " -i " & plat_quote_arg(path_join(proj.folder, proj.includes(i)))
		next
		for i as integer = 0 to proj.nmacros - 1
			c &= " -d " & plat_quote_arg(proj.macros(i))
		next
	end if
	if debug then c &= " -d DEBUG"
	c &= " " & plat_quote_arg(main)
	return c
end function

sub clear_message_marks()
	for i as integer = 0 to ndocs - 1
		for l as integer = 0 to docs(i).nlines - 1
			docs(i).marks(l) and= not (MARK_ERROR or MARK_WARNING)
		next
	next
end sub

sub mark_message(byref m as Message)
	if m.ln <= 0 then return
	dim as integer d = find_doc(m.file)
	if d < 0 then return
	dim as integer l = m.ln - 1
	if l >= docs(d).nlines then return
	if m.kind = "warning" then
		docs(d).marks(l) or= MARK_WARNING
	elseif m.kind = "error" orelse m.kind = "panic" orelse m.kind = "leave" then
		docs(d).marks(l) or= MARK_ERROR
	end if
end sub

'' a line of kbc output
sub job_line(byref j as Job, byref l0 as const string)
	dim as string l = l0
	if len(l) andalso l[len(l) - 1] = 13 then l = left(l, len(l) - 1)
	if j.kind <> JOB_BGCHECK then log_add(l)
	dim as Diag dg
	if parse_diag(l, dg) then
		dim as string f = dg.file
		'' kbc names files as it was given them; make them full paths
		if instr(f, ":") = 0 andalso left(f, 1) <> "\" andalso left(f, 1) <> "/" then f = path_join(j.rundir, f)
		msg_add(dg.kind, f, dg.ln, dg.msg)
		mark_message(msgs(nmsgs - 1))
		if dg.kind = "error" then j.errors += 1
		if dg.kind = "warning" then j.warnings += 1
	elseif left(l, 5) = "kbc: " andalso instr(l, "module(s) compiled") then
		msg_add("info", "", 0, mid(l, 6))
	elseif left(l, 5) = "kbc: " andalso instr(l, "error(s)") = 0 andalso instr(l, "warning(s)") = 0 then
		msg_add("error", "", 0, mid(l, 6))
		j.errors += 1
	elseif instr(l, ": error: ") orelse instr(l, ": error ") then
		'' a message from the C compiler: shown as it is
		msg_add("error", "", 0, l)
		j.errors += 1
	end if
end sub

sub start_job(byref j as Job, byref cmd as const string, byref cwd as const string, byval kind as integer)
	j.kind = kind
	j.partial = ""
	j.errors = 0 : j.warnings = 0
	j.t0 = plat_ticks()
	j.h = plat_spawn(cmd, cwd, "", PROC_PIPES)
	if j.h = 0 then
		if kind <> JOB_BGCHECK then
			log_add("Cannot start " & path_kbc)
			msg_add("error", "", 0, "Cannot start kbc (" & path_kbc & "). Is the bin folder next to plankton.exe?")
			msgs_rebuild()
			show_note("Build", "kbc could not be started.")
		end if
	end if
end sub

'' Build (F9), check (Alt+F9), or build and then run/debug
sub build_start(byval check_only as boolean, byval then_ as integer, byval force_all as boolean = false)
	if is_busy() then set_status("Busy: wait for the build to finish") : return
	if save_before_build andalso not app_save_all_for_build() then return
	dim as string main, exe, objdir, rundir
	dim as boolean debug = (then_ = ACT_DEBUG orelse then_ = ACT_TRACE orelse then_ = ACT_STEP orelse then_ = ACT_CURSOR)
	if not debug andalso proj.isopen then debug = (proj.config = CFG_DEBUG)
	if not build_target(main, exe, objdir, rundir, debug) then
		if have_doc() andalso len(docs(cur_doc).path) = 0 then
			app_save_doc(cur_doc, true, iif(check_only, CMD_COMPILE, CMD_MAKE))
		else
			show_note("Build", "Nothing to build. Open a .kb file or a project.")
		end if
		return
	end if
	if not check_only then
		plat_mkdir_all(path_dir(exe))
		plat_mkdir_all(objdir)
		if force_all then
			'' Build all: forget every module object
			dim as string names()
			dim as boolean isdir()
			dim as integer n = plat_list_dir(objdir, names(), isdir())
			for i as integer = 0 to n - 1
				if not isdir(i) then plat_delete_file(path_join(objdir, names(i)))
			next
		end if
	end if
	nmsgs = 0
	clear_message_marks()
	dim as string cmd = kbc_command(main, exe, objdir, check_only, debug)
	log_add("")
	if proj.isopen then
		log_add("**** " & iif(check_only, "Check", "Build") & " of configuration " & iif(debug, "Debug", "Release") _
		        & " for project " & proj.name & " ****")
	else
		log_add("**** " & iif(check_only, "Check", "Build") & " of " & path_file(main) & " ****")
	end if
	log_add(cmd)
	job.then_ = then_
	job.exe = exe
	job.main = main
	job.rundir = rundir
	job.debug = debug
	start_job(job, cmd, rundir, iif(check_only, JOB_CHECK, JOB_BUILD))
	log_sync()
	set_status(iif(check_only, "Checking ", "Building ") & path_file(main) & " ...", 30)
end sub

'' quiet check after saving a file, so the gutter shows mistakes early
sub bgcheck_start()
	if bgjob.h <> 0 orelse job.h <> 0 then return
	dim as string main, exe, objdir, rundir
	if not build_target(main, exe, objdir, rundir, true) then return
	bgjob.rundir = rundir
	bgjob.main = main
	start_job(bgjob, kbc_command(main, exe, objdir, true, false), rundir, JOB_BGCHECK)
end sub

sub run_start(byref exe as const string, byref rundir as const string)
	if runjob.h <> 0 then
		dim as integer code
		if not plat_proc_done(runjob.h, code) then
			show_note("Run", path_file(exe) & " is still running.")
			return
		end if
		plat_proc_close(runjob.h)
		runjob.h = 0
	end if
	if not plat_exists(exe) then show_note("Run", "There is no " & path_file(exe) & " yet. Build it first (F9).") : return
	runjob.exe = exe
	runjob.rundir = rundir
	runjob.report = path_join(plat_temp_dir(), "plankton-report-" & hex(hash_str(exe), 8) & ".txt")
	plat_delete_file(runjob.report)
	dim as string args = iif(proj.isopen, proj.args, ini_get(ini, "run", "args", ""))
	dim as string cmd = plat_quote_arg(path_kbrun) & " " & plat_quote_arg(exe)
	if len(args) then cmd &= " " & args
	runjob.kind = JOB_RUN
	runjob.t0 = plat_ticks()
	runjob.h = plat_spawn(cmd, rundir, "KB_REPORT=" & runjob.report, PROC_CONSOLE)
	if runjob.h = 0 then
		show_note("Run", "Cannot start " & path_file(exe))
		return
	end if
	log_add("Running " & exe & iif(len(args), " " & args, ""))
	log_sync()
	set_status("Running " & path_file(exe))
end sub

'' the report a program writes when it panics or leaves untrapped
sub read_report(byref path as const string, byref rundir as const string, byref exe as const string)
	dim as string t
	if not plat_read_file(path, t) orelse len(t) = 0 then return
	dim as string ls()
	dim as integer n
	split_lines(t, ls(), n)
	for i as integer = 0 to n - 1
		if len(ls(i)) = 0 then continue for
		dim as Diag dg
		if parse_diag(ls(i), dg) then
			msg_add(dg.kind, dg.file, dg.ln, dg.msg)
			mark_message(msgs(nmsgs - 1))
			'' a note naming the program, with the panic and where it happened
			show_note(path_file(exe) & " closed", dg.msg & !"\n" & path_file(dg.file) & " line " & dg.ln, 6)
		else
			msg_add("panic", "", 0, ls(i))
			show_note(path_file(exe) & " closed", ls(i), 6)
		end if
	next
	msgs_rebuild()
	bottom_tab = BT_MESSAGES
	plat_delete_file(path)
end sub

private sub job_finish(byref j as Job, byval code as integer)
	dim as double secs = plat_ticks() - j.t0
	if j.kind = JOB_BGCHECK then
		'' only the gutter marks change; the Messages window is left alone
		' (the messages were collected into msgs too; keep them if there were errors)
		if j.errors = 0 andalso j.warnings = 0 then
			nmsgs = 0
			clear_message_marks()
		end if
		msgs_rebuild()
		return
	end if
	dim as string what = iif(j.kind = JOB_CHECK, "Check", "Build")
	dim as string summary = what & " finished: " & j.errors & " error(s), " & j.warnings & " warning(s)  (" & format(secs, "0.00") & " s)"
	if code <> 0 andalso j.errors = 0 then
		j.errors = 1
		summary = what & " failed (kbc exit code " & code & ")"
	end if
	log_add(summary)
	log_sync()
	msg_add(iif(j.errors, "error", "ok"), "", 0, summary)
	msgs_rebuild()
	set_status(summary, 6)
	if j.errors then
		bottom_tab = BT_MESSAGES
		show_bottom = true
		'' put the caret on the first error
		for i as integer = 0 to nmsgs - 1
			if msgs(i).kind = "error" andalso msgs(i).ln > 0 then
				app_jump_message(i)
				msg_list.sel = i
				exit for
			end if
		next
		return
	end if
	select case j.then_
	case ACT_RUN
		run_start(j.exe, j.rundir)
	case ACT_DEBUG, ACT_TRACE, ACT_STEP, ACT_CURSOR
		debug_start(j)
	end select
end sub

'' read what each child process wrote, called from app_tick
private sub job_poll(byref j as Job)
	if j.h = 0 then return
	dim as string s = plat_proc_read(j.h)
	if len(s) then
		j.partial &= s
		do
			dim as integer nl = instr(j.partial, chr(10))
			if nl = 0 then exit do
			job_line(j, left(j.partial, nl - 1))
			j.partial = mid(j.partial, nl + 1)
		loop
		if j.kind <> JOB_BGCHECK then log_sync()
		plat_invalidate()
	end if
	dim as integer code
	if plat_proc_done(j.h, code) then
		'' whatever is still in the pipe
		dim as string rest = plat_proc_read(j.h)
		j.partial &= rest
		if len(j.partial) then
			dim as string ls()
			dim as integer n
			split_lines(j.partial, ls(), n)
			for i as integer = 0 to n - 1
				if len(ls(i)) then job_line(j, ls(i))
			next
			j.partial = ""
		end if
		plat_proc_close(j.h)
		j.h = 0
		job_finish(j, code)
		plat_invalidate()
	end if
end sub

sub jobs_poll()
	job_poll(job)
	job_poll(bgjob)
	if runjob.h <> 0 then
		dim as integer code
		if plat_proc_done(runjob.h, code) then
			plat_proc_close(runjob.h)
			runjob.h = 0
			dim as string meaning = ""
			select case code
			case 0 : meaning = ""
			case 2 : meaning = "  (a leave was not trapped)"
			case 3 : meaning = "  (panic)"
			end select
			log_add(path_file(runjob.exe) & " ended with exit code " & code & meaning & "  (" & format(plat_ticks() - runjob.t0, "0.0") & " s)")
			log_sync()
			set_status(path_file(runjob.exe) & " ended, exit code " & code)
			read_report(runjob.report, runjob.rundir, runjob.exe)
			plat_invalidate()
		end if
	end if
end sub

sub build_clean()
	dim as string main, exe, objdir, rundir
	if not build_target(main, exe, objdir, rundir, proj.isopen andalso proj.config = CFG_DEBUG) then return
	dim as integer removed = 0
	for pass as integer = 0 to 1
		dim as string od = objdir
		if proj.isopen then
			dim as integer save_cfg = proj.config
			proj.config = pass
			od = proj_obj_dir(proj)
			if plat_delete_file(proj_exe_path(proj)) then removed += 1
			proj.config = save_cfg
		elseif pass = 1 then
			exit for
		end if
		dim as string names()
		dim as boolean isdir()
		dim as integer n = plat_list_dir(od, names(), isdir())
		for i as integer = 0 to n - 1
			if not isdir(i) then
				if plat_delete_file(path_join(od, names(i))) then removed += 1
			end if
		next
	next
	log_add("Clean: " & removed & " file(s) removed")
	log_sync()
	set_status("Clean: " & removed & " file(s) removed")
end sub
