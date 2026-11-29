'' mi.bi - reading GDB's machine interface (GDB/MI) output.
''
'' Each line GDB writes in -i=mi2 mode is one record:
''     ^done,bkpt={number="1",file="hello.kb",line="12"}
''     *stopped,reason="end-stepping-range",frame={...}
''     ~"text for the console\n"
'' A record is parsed into a small tree of nodes: constants (c-strings),
'' tuples {...} and lists [...].  mi_find walks it with dotted names.

#pragma once
#include once "u8.bi"

const MI_CONST = 0
const MI_TUPLE = 1
const MI_LIST  = 2

type MiNode
	kind as integer
	name as string
	value as string
	first as integer       '' first child, -1 if none
	nxt as integer         '' next sibling, -1 if none
end type

type MiRec
	rclass as string          '' "^" result, "*" exec async, "+" status, "=" notify, "~" console, "@" target, "&" log
	token as integer
	what as string         '' done, running, stopped, error, breakpoint-modified ...
	text as string         '' for stream records: the decoded text
	nodes(any) as MiNode
	nn as integer
	root as integer        '' a tuple holding the results
end type

private function mi_new(byref r as MiRec, byval kind as integer, byref nm as const string) as integer
	if r.nn > ubound(r.nodes) then redim preserve r.nodes(iif(ubound(r.nodes) < 0, 31, (ubound(r.nodes) + 1) * 2 - 1))
	with r.nodes(r.nn)
		.kind = kind : .name = nm : .value = "" : .first = -1 : .nxt = -1
	end with
	r.nn += 1
	return r.nn - 1
end function

'' a C string at s[i] (i at the opening quote); i moves past it
function mi_cstring(byref s as const string, byref i as integer) as string
	dim as string r
	i += 1
	while i < len(s)
		dim as ubyte c = s[i]
		if c = 34 then i += 1 : return r
		if c = 92 andalso i + 1 < len(s) then
			i += 1
			dim as ubyte e = s[i]
			select case e
			case asc("n") : r &= chr(10)
			case asc("t") : r &= chr(9)
			case asc("r") : r &= chr(13)
			case asc("\") : r &= "\"
			case 34 : r &= chr(34)
			case asc("0") to asc("7")
				'' octal: GDB writes bytes above 127 this way
				dim as integer v = 0, k = 0
				while k < 3 andalso i < len(s) andalso s[i] >= asc("0") andalso s[i] <= asc("7")
					v = v * 8 + (s[i] - asc("0"))
					i += 1 : k += 1
				wend
				r &= chr(v)
				continue while
			case else : r &= chr(e)
			end select
			i += 1
			continue while
		end if
		r &= chr(c)
		i += 1
	wend
	return r
end function

private sub mi_link(byref r as MiRec, byval parent as integer, byval child as integer, byref last as integer)
	if last < 0 then
		r.nodes(parent).first = child
	else
		r.nodes(last).nxt = child
	end if
	last = child
end sub

declare function mi_value(byref r as MiRec, byref s as const string, byref i as integer, byref nm as const string) as integer

'' name=value pairs or bare values up to the closing bracket
private sub mi_items(byref r as MiRec, byref s as const string, byref i as integer, byval parent as integer, byval closer as ubyte)
	dim as integer last = -1
	while i < len(s)
		if s[i] = closer then i += 1 : return
		if s[i] = asc(",") then i += 1 : continue while
		dim as string nm = ""
		if s[i] <> 34 andalso s[i] <> asc("{") andalso s[i] <> asc("[") then
			dim as integer st = i
			while i < len(s) andalso s[i] <> asc("=") andalso s[i] <> asc(",") andalso s[i] <> closer
				i += 1
			wend
			nm = mid(s, st + 1, i - st)
			if i < len(s) andalso s[i] = asc("=") then i += 1
		end if
		dim as integer v = mi_value(r, s, i, nm)
		if v < 0 then return
		mi_link(r, parent, v, last)
	wend
end sub

function mi_value(byref r as MiRec, byref s as const string, byref i as integer, byref nm as const string) as integer
	if i >= len(s) then return -1
	dim as ubyte c = s[i]
	if c = 34 then
		dim as integer n = mi_new(r, MI_CONST, nm)
		r.nodes(n).value = mi_cstring(s, i)
		return n
	elseif c = asc("{") then
		dim as integer n = mi_new(r, MI_TUPLE, nm)
		i += 1
		mi_items(r, s, i, n, asc("}"))
		return n
	elseif c = asc("[") then
		dim as integer n = mi_new(r, MI_LIST, nm)
		i += 1
		mi_items(r, s, i, n, asc("]"))
		return n
	end if
	return -1
end function

function mi_parse(byref line_ as const string, byref r as MiRec) as boolean
	r.nn = 0
	r.rclass = "" : r.what = "" : r.text = "" : r.token = -1
	dim as string s = line_
	if len(s) andalso s[len(s) - 1] = 13 then s = left(s, len(s) - 1)
	if len(s) = 0 then return false
	if left(s, 5) = "(gdb)" then return false
	dim as integer i = 0
	'' optional token
	if s[0] >= asc("0") andalso s[0] <= asc("9") then
		dim as integer v = 0
		while i < len(s) andalso s[i] >= asc("0") andalso s[i] <= asc("9")
			v = v * 10 + (s[i] - asc("0"))
			i += 1
		wend
		r.token = v
	end if
	if i >= len(s) then return false
	r.rclass = chr(s[i])
	i += 1
	r.root = mi_new(r, MI_TUPLE, "")
	select case r.rclass
	case "~", "@", "&"
		if i < len(s) andalso s[i] = 34 then r.text = mi_cstring(s, i)
		return true
	case "^", "*", "+", "="
		dim as integer st = i
		while i < len(s) andalso s[i] <> asc(",") : i += 1 : wend
		r.what = mid(s, st + 1, i - st)
		if i < len(s) then
			i += 1
			mi_items(r, s, i, r.root, 0)
		end if
		return true
	end select
	'' not MI at all: the inferior's own output, or a GDB warning
	r.rclass = "?"
	r.text = line_
	return true
end function

'' child of node n called nm
function mi_child(byref r as MiRec, byval n as integer, byref nm as const string) as integer
	if n < 0 then return -1
	dim as integer k = r.nodes(n).first
	while k >= 0
		if r.nodes(k).name = nm then return k
		k = r.nodes(k).nxt
	wend
	return -1
end function

'' "frame.line" -> node, from the root
function mi_find(byref r as MiRec, byref path as const string, byval from_ as integer = -2) as integer
	dim as integer n = iif(from_ = -2, r.root, from_)
	dim as integer i = 1
	do
		dim as integer d = instr(i, path, ".")
		dim as string part = iif(d, mid(path, i, d - i), mid(path, i))
		n = mi_child(r, n, part)
		if n < 0 orelse d = 0 then return n
		i = d + 1
	loop
end function

function mi_str(byref r as MiRec, byref path as const string, byval from_ as integer = -2) as string
	dim as integer n = mi_find(r, path, from_)
	if n < 0 then return ""
	return r.nodes(n).value
end function

function mi_first(byref r as MiRec, byval n as integer) as integer
	if n < 0 then return -1
	return r.nodes(n).first
end function

function mi_next(byref r as MiRec, byval n as integer) as integer
	if n < 0 then return -1
	return r.nodes(n).nxt
end function

'' a string for an MI command: quoted, with backslashes and quotes escaped
function mi_quote(byref s as const string) as string
	dim as string r = """"
	for i as integer = 0 to len(s) - 1
		dim as ubyte c = s[i]
		if c = 34 orelse c = 92 then r &= "\"
		r &= chr(c)
	next
	return r & """"
end function

'' ------------------------------------------------------------ names
''
'' kbc gives kalkulBASIC names fixed prefixes in C: v_ for locals, kbarg_
'' for parameters, g_ for shared variables, f_ for fields.  These turn C
'' names back into the names the programmer wrote and hide kbc's own.


'' undo kbc's mangle(): "__" is "_", "_S" "$", "_R" "#", "_I" "%", "_xHH" a byte
function kb_unmangle(byref s as const string) as string
	dim as string r
	dim as integer i = 0
	while i < len(s)
		dim as ubyte c = s[i]
		if c = asc("_") andalso i + 1 < len(s) then
			dim as ubyte e = s[i + 1]
			select case e
			case asc("_") : r &= "_" : i += 2 : continue while
			case asc("S") : r &= "$" : i += 2 : continue while
			case asc("R") : r &= "#" : i += 2 : continue while
			case asc("I") : r &= "%" : i += 2 : continue while
			case asc("x")
				if i + 3 < len(s) then
					r &= chr(valint("&h" & mid(s, i + 3, 2)))
					i += 4
					continue while
				end if
			end select
		end if
		r &= chr(c)
		i += 1
	wend
	return r
end function

function kb_demangle(byref c as const string, byref is_internal as boolean) as string
	is_internal = false
	if left(c, 2) = "v_" then return kb_unmangle(mid(c, 3))
	if left(c, 6) = "kbarg_" then return kb_unmangle(mid(c, 7))
	if left(c, 2) = "g_" then return kb_unmangle(mid(c, 3))
	if left(c, 2) = "f_" then return kb_unmangle(mid(c, 3))
	if left(c, 4) = "kbrs" then return "R" & mid(c, 5)
	if c = "this_" then return "THIS"
	is_internal = true
	return c
end function

'' function names: kbf_Name, kbm_Class_Name, kbdb_Class, kb_main
function kb_func_name(byref c as const string) as string
	if c = "kb_main" then return "(main program)"
	if left(c, 4) = "kbf_" then return kb_unmangle(mid(c, 5))
	if left(c, 5) = "kbdb_" then return kb_unmangle(mid(c, 6)) & ".Destructor"
	if left(c, 4) = "kbm_" then
		dim as string t = mid(c, 5)
		'' the class name ends at the first single underscore
		for i as integer = 0 to len(t) - 2
			if t[i] = asc("_") then
				if t[i + 1] = asc("_") then
					i += 1
				else
					return kb_unmangle(left(t, i)) & "." & kb_unmangle(mid(t, i + 2))
				end if
			end if
		next
		return kb_unmangle(t)
	end if
	return c
end function
