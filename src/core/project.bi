'' project.bi - Plankton project files (.kbp) and settings files (.ini).
''
'' One keyword per line, // and /* */ comments, paths relative to the
'' project file:
''
''     PROJECT     Hello
''     TARGET      hello.exe
''     SOURCEPATH  .
''     SOURCE      hello.kb         (the first SOURCE is the main program)
''     SOURCE      util.kb          (more files, #INCLUDEd by the main program)
''     USERINCLUDE inc
''     MACRO       TRACE            (#DEFINE for #IFDEF, like kbc -d)
''     DOCUMENT    readme.txt
''     OPTION      MODULES ON
''
'' Builds go next to the project file:
''     bin\debug\hello.exe       bin\release\hello.exe
''     obj\debug\               obj\release\           (module objects)
''
'' Lines Plankton does not know are kept as they are and written back.

#pragma once
#include once "u8.bi"

const CFG_DEBUG = 0
const CFG_RELEASE = 1

type Project
	path as string            '' the .kbp file
	folder as string
	name as string
	target as string
	sourcepath as string
	sources(any) as string    '' relative to sourcepath, as written
	nsources as integer
	includes(any) as string
	nincludes as integer
	macros(any) as string
	nmacros as integer
	docs(any) as string
	ndocs as integer
	args as string
	modules as boolean
	checkonsave as boolean
	optimise as integer       '' -O level for release builds
	compiler as string        '' TCC (bundled) or GCC (MinGW-w64 on the PATH)
	config as integer
	isopen as boolean
	dirty as boolean
	unknown(any) as string    '' lines Plankton does not understand, kept as they were
	nunknown as integer
end type

private sub push_str(a() as string, byref n as integer, byref s as const string)
	if n > ubound(a) then redim preserve a(iif(ubound(a) < 0, 7, (ubound(a) + 1) * 2 - 1))
	a(n) = s
	n += 1
end sub

sub proj_reset(byref p as Project)
	p.path = "" : p.folder = "" : p.name = "" : p.target = ""
	p.sourcepath = "."
	p.nsources = 0 : p.nincludes = 0 : p.nmacros = 0 : p.ndocs = 0 : p.nunknown = 0
	p.args = "" : p.modules = true : p.checkonsave = true : p.optimise = 2
	p.compiler = "TCC" : p.config = CFG_DEBUG
	p.isopen = false : p.dirty = false
end sub

private function unquote(byref s as const string) as string
	dim as string t = str_trim(s)
	if len(t) >= 2 andalso t[0] = 34 andalso t[len(t) - 1] = 34 then return mid(t, 2, len(t) - 2)
	return t
end function

private function quote_if(byref s as const string) as string
	if instr(s, " ") then return """" & s & """"
	return s
end function

'' parse project text; dir is the folder of the project file
sub proj_parse(byref p as Project, byref text as const string, byref file as const string)
	proj_reset(p)
	p.path = file
	p.folder = path_dir(file)
	p.name = path_file(path_noext(file))
	dim as string ls()
	dim as integer n
	split_lines(text, ls(), n)
	dim as boolean in_block = false
	for i as integer = 0 to n - 1
		dim as string raw = ls(i), l = raw
		'' /* ... */ comments
		if in_block then
			dim as integer e = instr(l, "*/")
			if e = 0 then continue for
			l = mid(l, e + 2)
			in_block = false
		end if
		dim as integer b = instr(l, "/*")
		if b then
			dim as integer e = instr(b + 2, l, "*/")
			if e then l = left(l, b - 1) & mid(l, e + 2) else l = left(l, b - 1) : in_block = true
		end if
		dim as integer c = instr(l, "//")
		if c then l = left(l, c - 1)
		l = str_trim(l)
		if len(l) = 0 then continue for
		dim as integer sp = instr(l, " ")
		dim as string key = ascii_upper(iif(sp, left(l, sp - 1), l))
		dim as string v = iif(sp, str_trim(mid(l, sp + 1)), "")
		select case key
		case "PROJECT" : p.name = unquote(v)
		case "TARGET" : p.target = unquote(v)
		case "SOURCEPATH" : p.sourcepath = unquote(v)
		case "SOURCE"
			'' several files may follow one SOURCE
			dim as string rest = v
			do
				rest = str_trim(rest)
				if len(rest) = 0 then exit do
				dim as string one
				if rest[0] = 34 then
					dim as integer q = instr(2, rest, """")
					if q = 0 then q = len(rest) + 1
					one = mid(rest, 2, q - 2) : rest = mid(rest, q + 1)
				else
					dim as integer q = instr(rest, " ")
					if q = 0 then one = rest : rest = "" else one = left(rest, q - 1) : rest = mid(rest, q + 1)
				end if
				push_str(p.sources(), p.nsources, one)
			loop
		case "USERINCLUDE", "SYSTEMINCLUDE" : push_str(p.includes(), p.nincludes, unquote(v))
		case "MACRO" : push_str(p.macros(), p.nmacros, v)
		case "DOCUMENT" : push_str(p.docs(), p.ndocs, unquote(v))
		case "ARGS" : p.args = v
		case "COMPILER" : p.compiler = ascii_upper(v)
		case "OPTIMISE", "OPTIMIZE" : p.optimise = valint(v)
		case "CONFIG" : p.config = iif(ascii_upper(v) = "RELEASE", CFG_RELEASE, CFG_DEBUG)
		case "OPTION"
			dim as string u = ascii_upper(v)
			dim as boolean on_ = right(u, 3) <> "OFF"
			if left(u, 7) = "MODULES" then
				p.modules = on_
			elseif left(u, 11) = "CHECKONSAVE" then
				p.checkonsave = on_
			else
				push_str(p.unknown(), p.nunknown, raw)
			end if
		case else
			push_str(p.unknown(), p.nunknown, raw)
		end select
	next
	if len(p.target) = 0 then p.target = lcase(p.name) & ".exe"
	p.isopen = true
end sub

function proj_text(byref p as Project) as string
	dim as string nl = chr(13, 10), r
	r = "// " & p.name & ".kbp - Plankton project file for kalkulBASIC" & nl
	r &= "// The first SOURCE is the main program; the others are #INCLUDEd by it." & nl & nl
	r &= "PROJECT       " & quote_if(p.name) & nl
	r &= "TARGET        " & quote_if(p.target) & nl
	r &= nl
	r &= "SOURCEPATH    " & quote_if(p.sourcepath) & nl
	for i as integer = 0 to p.nsources - 1
		r &= "SOURCE        " & quote_if(p.sources(i)) & nl
	next
	if p.nincludes then r &= nl
	for i as integer = 0 to p.nincludes - 1
		r &= "USERINCLUDE   " & quote_if(p.includes(i)) & nl
	next
	if p.nmacros then r &= nl
	for i as integer = 0 to p.nmacros - 1
		r &= "MACRO         " & p.macros(i) & nl
	next
	if p.ndocs then r &= nl
	for i as integer = 0 to p.ndocs - 1
		r &= "DOCUMENT      " & quote_if(p.docs(i)) & nl
	next
	r &= nl
	r &= "COMPILER      " & p.compiler & nl
	r &= "OPTIMISE      " & p.optimise & nl
	r &= "CONFIG        " & iif(p.config = CFG_RELEASE, "Release", "Debug") & nl
	r &= "OPTION        MODULES " & iif(p.modules, "ON", "OFF") & nl
	r &= "OPTION        CHECKONSAVE " & iif(p.checkonsave, "ON", "OFF") & nl
	if len(p.args) then r &= "ARGS          " & p.args & nl
	for i as integer = 0 to p.nunknown - 1
		if i = 0 then r &= nl
		r &= p.unknown(i) & nl
	next
	return r
end function

function proj_source_full(byref p as Project, byval i as integer) as string
	return path_join(path_join(p.folder, p.sourcepath), p.sources(i))
end function

function proj_cfg_dir(byref p as Project) as string
	return iif(p.config = CFG_RELEASE, "release", "debug")
end function

function proj_exe_path(byref p as Project) as string
	return path_join(p.folder, "bin" & PATH_SEP & proj_cfg_dir(p) & PATH_SEP & p.target)
end function

function proj_obj_dir(byref p as Project) as string
	return path_join(p.folder, "obj" & PATH_SEP & proj_cfg_dir(p))
end function

function proj_has_source(byref p as Project, byref full as const string) as integer
	for i as integer = 0 to p.nsources - 1
		if lcase(proj_source_full(p, i)) = lcase(full) then return i
	next
	return -1
end function

sub proj_add_source(byref p as Project, byref full as const string)
	if proj_has_source(p, full) >= 0 then return
	dim as string basedir = path_join(p.folder, p.sourcepath)
	push_str(p.sources(), p.nsources, path_relative(full, basedir))
	p.dirty = true
end sub

sub proj_remove_source(byval idx as integer, byref p as Project)
	if idx < 0 orelse idx >= p.nsources then return
	for i as integer = idx to p.nsources - 2
		p.sources(i) = p.sources(i + 1)
	next
	p.nsources -= 1
	p.dirty = true
end sub

'' --------------------------------------------------------------- .ini files

type IniFile
	sec(any) as string
	key(any) as string
	value(any) as string
	n as integer
end type

sub ini_parse(byref f as IniFile, byref text as const string)
	f.n = 0
	dim as string ls(), cur = ""
	dim as integer n
	split_lines(text, ls(), n)
	for i as integer = 0 to n - 1
		dim as string l = str_trim(ls(i))
		if len(l) = 0 orelse l[0] = asc(";") then continue for
		if l[0] = asc("[") then
			cur = lcase(str_trim(mid(l, 2, instr(l, "]") - 2)))
			continue for
		end if
		dim as integer e = instr(l, "=")
		if e = 0 then continue for
		if f.n > ubound(f.key) then
			dim as integer c = iif(ubound(f.key) < 0, 63, (ubound(f.key) + 1) * 2 - 1)
			redim preserve f.sec(c) : redim preserve f.key(c) : redim preserve f.value(c)
		end if
		f.sec(f.n) = cur
		f.key(f.n) = lcase(str_trim(left(l, e - 1)))
		f.value(f.n) = str_trim(mid(l, e + 1))
		f.n += 1
	next
end sub

function ini_get(byref f as IniFile, byref sec as const string, byref key as const string, byref dflt as const string = "") as string
	dim as string s = lcase(sec), k = lcase(key)
	for i as integer = 0 to f.n - 1
		if f.sec(i) = s andalso f.key(i) = k then return f.value(i)
	next
	return dflt
end function

function ini_get_int(byref f as IniFile, byref sec as const string, byref key as const string, byval dflt as integer) as integer
	dim as string v = ini_get(f, sec, key, "")
	if len(v) = 0 then return dflt
	return valint(v)
end function

sub ini_set(byref f as IniFile, byref sec as const string, byref key as const string, byref value as const string)
	dim as string s = lcase(sec), k = lcase(key)
	for i as integer = 0 to f.n - 1
		if f.sec(i) = s andalso f.key(i) = k then f.value(i) = value : return
	next
	if f.n > ubound(f.key) then
		dim as integer c = iif(ubound(f.key) < 0, 63, (ubound(f.key) + 1) * 2 - 1)
		redim preserve f.sec(c) : redim preserve f.key(c) : redim preserve f.value(c)
	end if
	f.sec(f.n) = s : f.key(f.n) = k : f.value(f.n) = value
	f.n += 1
end sub

sub ini_remove_section(byref f as IniFile, byref sec as const string)
	dim as string s = lcase(sec)
	dim as integer j = 0
	for i as integer = 0 to f.n - 1
		if f.sec(i) <> s then
			f.sec(j) = f.sec(i) : f.key(j) = f.key(i) : f.value(j) = f.value(i)
			j += 1
		end if
	next
	f.n = j
end sub

function ini_text(byref f as IniFile) as string
	dim as string nl = chr(13, 10), r = "; Plankton settings" & nl
	'' sections in order of first appearance
	dim as string done = "|"
	for i as integer = 0 to f.n - 1
		if instr(done, "|" & f.sec(i) & "|") then continue for
		done &= f.sec(i) & "|"
		r &= nl & "[" & f.sec(i) & "]" & nl
		for j as integer = i to f.n - 1
			if f.sec(j) = f.sec(i) then r &= f.key(j) & "=" & f.value(j) & nl
		next
	next
	return r
end function

'' --------------------------------------------------------------- compiler messages

type Diag
	file as string
	ln as integer             '' 1-based as kbc writes it; 0 when none
	kind as string            '' error, warning, panic, leave, note
	msg as string
end type

'' file.kb(12) error: message    (as kbc writes them)
function parse_diag(byref l as const string, byref d as Diag) as boolean
	dim as integer p = instr(l, ") ")
	while p
		dim as integer o = instrrev(l, "(", p)
		if o > 1 then
			dim as string num = mid(l, o + 1, p - o - 1)
			dim as string rest = mid(l, p + 2)
			dim as integer colon = instr(rest, ": ")
			if len(num) andalso str(valint(num)) = num andalso colon > 0 then
				dim as string kind = lcase(left(rest, colon - 1))
				select case kind
				case "error", "warning", "panic", "leave", "note"
					d.file = left(l, o - 1)
					d.ln = valint(num)
					d.kind = kind
					d.msg = mid(rest, colon + 2)
					return true
				end select
			end if
		end if
		p = instr(p + 1, l, ") ")
	wend
	return false
end function
