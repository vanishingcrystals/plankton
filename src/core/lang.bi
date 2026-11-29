'' lang.bi - what Plankton knows about kalkulBASIC: the keyword file, the
'' colouring of a line, and the outline of a source file.
''
'' The keyword file is the one kbc writes with -keywords, one entry a line:
'' NAME=helpfile=parameters.  Entries whose parameters read *keyword* are
'' language keywords; the rest are commands, or functions when the
'' parameters start with a bracket.

#pragma once
#include once "u8.bi"
#include once "strmap.bi"
#include once "textdoc.bi"

'' ------------------------------------------------------------ keyword file

const KW_KEYWORD = 0
const KW_STMT    = 1
const KW_FUNC    = 2
const KW_TYPE    = 3

type KwEntry
	name as string          '' as written, upper case, words separated by one space
	params as string
	help as string
	kind as integer
	words as integer
end type

dim shared kw() as KwEntry
dim shared nkw as integer
dim shared kwmap as StrMap        '' upper name (with and without $) -> index
dim shared kwfirst as StrMap      '' first word of a multi-word command -> longest word count

const TYPE_WORDS = " INTEGER REAL DOUBLE BOOLEAN STRING BIT BITS TBUF S0 "

function word_count(byref s as const string) as integer
	dim as integer n = 1
	for i as integer = 0 to len(s) - 1
		if s[i] = 32 then n += 1
	next
	return n
end function

sub kw_add(byref nm as const string, byref help as const string, byref params as const string)
	dim as string u = ascii_upper(str_trim(nm))
	if len(u) = 0 then return
	if smap_get(kwmap, u) >= 0 then return
	if nkw > ubound(kw) then redim preserve kw(iif(ubound(kw) < 0, 255, (ubound(kw) + 1) * 2 - 1))
	with kw(nkw)
		.name = u
		.params = params
		.help = help
		.words = word_count(u)
		if params = "*keyword*" then
			.kind = iif(instr(TYPE_WORDS, " " & u & " "), KW_TYPE, KW_KEYWORD)
		elseif left(params, 1) = "(" then
			.kind = KW_FUNC
		else
			.kind = KW_STMT
		end if
	end with
	smap_put(kwmap, u, nkw)
	if right(u, 1) = "$" then smap_put(kwmap, left(u, len(u) - 1), nkw)
	if kw(nkw).words > 1 then
		dim as string w1 = left(u, instr(u, " ") - 1)
		if smap_get(kwfirst, w1, 0) < kw(nkw).words then smap_put(kwfirst, w1, kw(nkw).words)
	end if
	nkw += 1
end sub

sub kw_load_text(byref text as const string)
	smap_init(kwmap, 512)
	smap_init(kwfirst, 64)
	nkw = 0
	dim as string ls()
	dim as integer n
	split_lines(text, ls(), n)
	for i as integer = 0 to n - 1
		dim as string l = ls(i)
		if len(l) = 0 orelse l[0] = asc(";") then continue for
		dim as integer e1 = instr(l, "=")
		if e1 = 0 then continue for
		dim as integer e2 = instr(e1 + 1, l, "=")
		if e2 = 0 then continue for
		kw_add(left(l, e1 - 1), mid(l, e1 + 1, e2 - e1 - 1), mid(l, e2 + 1))
	next
end sub

'' the keywords file does not list a few words that only appear inside
'' statements; they are added here so that they are coloured
sub kw_add_extras()
	dim as string extras = "S0 REM"
	dim as integer i = 1
	do
		dim as integer k = instr(i, extras, " ")
		dim as string w = iif(k, mid(extras, i, k - i), mid(extras, i))
		if len(w) andalso smap_get(kwmap, w) < 0 then kw_add(w, "kb\keywords.htm", "*keyword*")
		if k = 0 then exit do
		i = k + 1
	loop
end sub

function kw_find(byref name_ as const string) as integer
	return smap_get(kwmap, ascii_upper(name_))
end function

'' ------------------------------------------------------------ colouring

const TK_TEXT    = 0
const TK_KEYWORD = 1
const TK_COMMAND = 2
const TK_TYPE    = 3
const TK_CONST   = 4
const TK_ZUSE    = 5
const TK_NUMBER  = 6
const TK_STRING  = 7
const TK_COMMENT = 8
const TK_OP      = 9
const TK_PREPROC = 10
const TK_FIELD   = 11
const TK_COUNT   = 12

const LS_NORMAL  = 0
const LS_COMMENT = 1     '' inside /' ... '/
const LS_ZUSE    = 2     '' inside ZUSE ... END ZUSE

private function cp_upper(byval c as ulong) as boolean
	return c >= 65 andalso c <= 90
end function
private function cp_lower(byval c as ulong) as boolean
	return c >= 97 andalso c <= 122
end function
private function cp_digit(byval c as ulong) as boolean
	return c >= 48 andalso c <= 57
end function
private function cp_space(byval c as ulong) as boolean
	return c = 32 orelse c = 9
end function

private function is_op_cp(byval c as ulong) as boolean
	select case c
	case asc("+"), asc("-"), asc("*"), asc("/"), asc("\"), asc("^"), asc("&"), asc("="), asc("<"), asc(">"), _
	     asc("("), asc(")"), asc(","), asc(":"), asc(";"), asc("{"), asc("}"), asc("["), asc("]"), asc("."), asc("?"), asc("|")
		return true
	case &h21D2, &h2192, &hD7, &hB7, &h2260, &h2264, &h2265, &hAC, &h2227, &h2228, &h2208, &h2200, &h2203, &hB5, &h3BC
		return true                  '' Zuse's symbols: => -> x . <> <= >= not and or in all any mu
	end select
	return false
end function

private function lex_ident(byval c as ulong) as boolean
	return is_ident_cp(c) andalso not is_op_cp(c)
end function

'' classify one identifier (already read) by kalkulBASIC's naming rules
private function name_kind(cps() as ulong, byval a as integer, byval b as integer, byref word as const string) as integer
	dim as integer n = b - a
	dim as ulong c0 = cps(a), c1 = iif(n > 1, cps(a + 1), 0)
	'' lower case followed by upper case is never a keyword (iCount, aName)
	if cp_lower(c0) andalso cp_upper(c1) then
		if c0 = asc("i") then return TK_FIELD
		return TK_TEXT
	end if
	dim as integer k = smap_get(kwmap, ascii_upper(word))
	if k >= 0 then
		select case kw(k).kind
		case KW_TYPE : return TK_TYPE
		case KW_KEYWORD : return TK_KEYWORD
		case else : return TK_COMMAND
		end select
	end if
	if n >= 2 andalso cp_upper(c1) then
		select case c0
		case asc("T"), asc("C"), asc("R"), asc("M") : return TK_TYPE
		case asc("K"), asc("E") : return TK_CONST
		end select
	end if
	if n >= 2 andalso (c0 = asc("V") orelse c0 = asc("Z") orelse c0 = asc("R")) then
		dim as boolean digits = true
		for i as integer = a + 1 to b - 1
			if not cp_digit(cps(i)) then digits = false : exit for
		next
		if digits then return TK_ZUSE
	end if
	return TK_TEXT
end function

'' Colour one line.  kinds(i) receives the class of code point i; the state
'' at the start of the next line is returned.  cps() is scratch space.
function lex_line(byref s as const string, byval state as integer, kinds() as ubyte, cps() as ulong) as integer
	'' decode
	dim as integer n = 0, bi = 0, L = len(s)
	if ubound(cps) < L then redim cps(L + 16)
	while bi < L
		cps(n) = u8_next(s, bi)
		n += 1
	wend
	if ubound(kinds) < n then redim kinds(n + 16)
	for i as integer = 0 to n - 1
		kinds(i) = TK_TEXT
	next

	dim as integer i = 0
	'' trimmed upper text, for the ZUSE / END ZUSE lines
	dim as string tu = ascii_upper(str_trim(s))

	if state = LS_ZUSE then
		if left(tu, 8) = "END ZUSE" then
			for j as integer = 0 to n - 1
				if not cp_space(cps(j)) then kinds(j) = TK_KEYWORD
			next
			return LS_NORMAL
		end if
		'' label | content
		dim as integer bar = -1
		for j as integer = 0 to n - 1
			if cps(j) = asc("|") then bar = j : exit for
		next
		if bar < 0 then return LS_ZUSE
		dim as string lab = ""
		for j as integer = 0 to bar - 1
			kinds(j) = TK_ZUSE
			if not cp_space(cps(j)) then lab &= chr(cps(j))
		next
		kinds(bar) = TK_OP
		lab = ascii_upper(lab)
		if len(lab) then
			for j as integer = bar + 1 to n - 1
				kinds(j) = TK_ZUSE
			next
			return LS_ZUSE
		end if
		i = bar + 1
		'' an expression row: carry on below with single V Z R letters marked
	end if

	if state = LS_COMMENT then
		while i < n
			if cps(i) = asc("'") andalso i + 1 < n andalso cps(i + 1) = asc("/") then
				kinds(i) = TK_COMMENT : kinds(i + 1) = TK_COMMENT
				i += 2
				state = LS_NORMAL
				exit while
			end if
			kinds(i) = TK_COMMENT
			i += 1
		wend
		if state = LS_COMMENT then return LS_COMMENT
	end if

	dim as integer next_state = iif(state = LS_ZUSE, LS_ZUSE, LS_NORMAL)
	if state <> LS_ZUSE andalso tu = "ZUSE" then
		for j as integer = 0 to n - 1
			if not cp_space(cps(j)) then kinds(j) = TK_KEYWORD
		next
		return LS_ZUSE
	end if

	dim as boolean stmt_start = true
	'' preprocessor line
	scope
		dim as integer j = i
		while j < n andalso cp_space(cps(j)) : j += 1 : wend
		if j < n andalso cps(j) = asc("#") then
			for k as integer = j to n - 1
				kinds(k) = TK_PREPROC
			next
			'' the file name of #INCLUDE stays a string
			for k as integer = j to n - 1
				if cps(k) = asc("""") then
					for m as integer = k to n - 1
						kinds(m) = TK_STRING
					next
					exit for
				end if
			next
			return next_state
		end if
	end scope

	while i < n
		dim as ulong c = cps(i)
		if cp_space(c) then
			i += 1
			continue while
		end if
		'' comments
		if c = asc("'") then
			for k as integer = i to n - 1 : kinds(k) = TK_COMMENT : next
			return next_state
		end if
		if c = asc("/") andalso i + 1 < n andalso cps(i + 1) = asc("'") then
			dim as integer k = i + 2
			kinds(i) = TK_COMMENT : kinds(i + 1) = TK_COMMENT
			do
				if k >= n then return LS_COMMENT
				kinds(k) = TK_COMMENT
				if cps(k) = asc("'") andalso k + 1 < n andalso cps(k + 1) = asc("/") then
					kinds(k + 1) = TK_COMMENT
					k += 2
					exit do
				end if
				k += 1
			loop
			i = k
			continue while
		end if
		'' strings: "..."  !"..."  $"..."
		if c = asc("""") orelse ((c = asc("!") orelse c = asc("$")) andalso i + 1 < n andalso cps(i + 1) = asc("""")) then
			dim as boolean esc = (c = asc("!"))
			dim as integer k = i
			if c <> asc("""") then kinds(k) = TK_STRING : k += 1
			kinds(k) = TK_STRING : k += 1
			while k < n
				kinds(k) = TK_STRING
				if esc andalso cps(k) = asc("\") andalso k + 1 < n then
					kinds(k + 1) = TK_STRING
					k += 2
					continue while
				end if
				if cps(k) = asc("""") then
					if k + 1 < n andalso cps(k + 1) = asc("""") andalso not esc then
						kinds(k + 1) = TK_STRING
						k += 2
						continue while
					end if
					k += 1
					exit while
				end if
				k += 1
			wend
			i = k
			stmt_start = false
			continue while
		end if
		'' numbers, including &H &O &B and Zuse's &Z
		if cp_digit(c) orelse (c = asc(".") andalso i + 1 < n andalso cp_digit(cps(i + 1))) then
			dim as integer k = i
			while k < n andalso (cp_digit(cps(k)) orelse cps(k) = asc("."))
				k += 1
			wend
			if k < n andalso (cps(k) = asc("e") orelse cps(k) = asc("E")) then
				dim as integer m = k + 1
				if m < n andalso (cps(m) = asc("+") orelse cps(m) = asc("-")) then m += 1
				if m < n andalso cp_digit(cps(m)) then
					k = m
					while k < n andalso cp_digit(cps(k)) : k += 1 : wend
				end if
			end if
			for m as integer = i to k - 1 : kinds(m) = TK_NUMBER : next
			i = k
			stmt_start = false
			continue while
		end if
		if c = asc("&") andalso i + 1 < n then
			dim as ulong p = cps(i + 1) or 32
			if p = asc("h") orelse p = asc("o") orelse p = asc("b") orelse p = asc("z") then
				dim as integer k = i + 2
				while k < n
					dim as ulong q = cps(k)
					if cp_digit(q) orelse (p = asc("h") andalso ((q or 32) >= asc("a") andalso (q or 32) <= asc("f"))) _
					   orelse (p = asc("z") andalso q = asc("L")) then
						k += 1
					else
						exit while
					end if
				wend
				if k > i + 2 then
					for m as integer = i to k - 1 : kinds(m) = TK_NUMBER : next
					i = k
					continue while
				end if
			end if
		end if
		'' names, keywords and multi-word commands
		if lex_ident(c) andalso not cp_digit(c) then
			dim as integer k = i
			dim as string word = ""
			while k < n andalso lex_ident(cps(k))
				word &= u8_chr(cps(k))
				k += 1
			wend
			if k < n andalso (cps(k) = asc("$") orelse cps(k) = asc("#") orelse cps(k) = asc("%")) then
				word &= chr(cps(k))
				k += 1
			end if
			dim as string wu = ascii_upper(word)
			if wu = "REM" andalso stmt_start then
				for m as integer = i to n - 1 : kinds(m) = TK_COMMENT : next
				return next_state
			end if
			'' the longest run of words that names a command
			dim as integer maxw = smap_get(kwfirst, wu, 0)
			dim as integer cmd_end = -1
			if maxw > 1 then
				dim as string phrase = wu
				dim as integer m = k, words = 1
				while words < maxw
					dim as integer g = m
					while g < n andalso cps(g) = 32 : g += 1 : wend
					if g = m orelse g >= n orelse not lex_ident(cps(g)) then exit while
					dim as string w2 = ""
					dim as integer h = g
					while h < n andalso lex_ident(cps(h))
						w2 &= u8_chr(cps(h))
						h += 1
					wend
					phrase &= " " & ascii_upper(w2)
					words += 1
					m = h
					dim as integer idx = smap_get(kwmap, phrase)
					if idx >= 0 andalso kw(idx).kind <> KW_KEYWORD andalso kw(idx).kind <> KW_TYPE then cmd_end = m
				wend
			end if
			if cmd_end > 0 then
				for m as integer = i to cmd_end - 1 : kinds(m) = TK_COMMAND : next
				i = cmd_end
			else
				dim as integer nk = name_kind(cps(), i, k, word)
				'' S1.n is Zuse's n-bit type
				if wu = "S1" andalso k + 1 < n andalso cps(k) = asc(".") andalso cp_digit(cps(k + 1)) then
					nk = TK_TYPE
					k += 1
					while k < n andalso cp_digit(cps(k)) : k += 1 : wend
				end if
				'' single capital V Z R in a ZUSE expression row are variables
				if state = LS_ZUSE andalso k - i = 1 andalso (c = asc("V") orelse c = asc("Z") orelse c = asc("R")) then nk = TK_ZUSE
				for m as integer = i to k - 1 : kinds(m) = nk : next
				i = k
			end if
			stmt_start = false
			continue while
		end if
		if is_op_cp(c) then
			kinds(i) = TK_OP
			if c = asc(":") then stmt_start = true
			i += 1
			continue while
		end if
		i += 1
	wend
	return next_state
end function

'' ------------------------------------------------------------ outline

const OL_SUB = 1, OL_FUNCTION = 2, OL_PLAN = 3, OL_TYPE = 4, OL_ENUM = 5, OL_METHOD = 6
const OL_CONST = 7, OL_LIT = 8, OL_SHARED = 9, OL_DTOR = 10, OL_DECLARE = 11, OL_DIM = 12

type OutlineItem
	kind as integer
	name as string
	sig as string           '' parameters as written, for codetips
	owner as string         '' type name for methods
	ln as integer
	file as string          '' full path of the file it came from
end type

type Outline
	items(any) as OutlineItem
	n as integer
end type

sub ol_add(byref o as Outline, byval kind as integer, byref nm as const string, byref sig as const string, _
           byref owner as const string, byval ln as integer, byref file as const string)
	if o.n > ubound(o.items) then redim preserve o.items(iif(ubound(o.items) < 0, 63, (ubound(o.items) + 1) * 2 - 1))
	with o.items(o.n)
		.kind = kind : .name = nm : .sig = sig : .owner = owner : .ln = ln : .file = file
	end with
	o.n += 1
end sub

'' the name at the start of s and the rest after it
private function take_name(byref s as const string, byref rest as string) as string
	dim as integer i = 0
	dim as string t = ltrim(s)
	dim as integer bi = 0
	dim as string nm = ""
	while bi < len(t)
		dim as integer save = bi
		dim as ulong c = u8_next(t, bi)
		if is_ident_cp(c) orelse c = asc("$") orelse c = asc("#") orelse c = asc("%") then
			nm &= u8_chr(c)
		else
			bi = save
			exit while
		end if
	wend
	rest = mid(t, bi + 1)
	return nm
end function

'' strip a trailing comment from a line of code (strings respected)
function code_part(byref s as const string) as string
	dim as boolean instr_ = false
	for i as integer = 0 to len(s) - 1
		dim as ubyte c = s[i]
		if c = 34 then instr_ = not instr_
		if not instr_ andalso c = 39 then return left(s, i)
	next
	return s
end function

'' Scan the lines of a document; states() holds the colouring state at the
'' start of each line (so that commented-out code is not listed).
sub outline_scan(byref d as TextDoc, states() as ubyte, byref o as Outline, byref file as const string, byval with_dims as boolean)
	dim as string owner = ""
	for l as integer = 0 to d.nlines - 1
		if l <= ubound(states) andalso states(l) <> LS_NORMAL then continue for
		dim as string raw = str_trim(code_part(d.lines(l)))
		if len(raw) = 0 then continue for
		dim as string u = ascii_upper(raw)
		dim as string rest, nm
		if left(u, 4) = "SUB " then
			nm = take_name(mid(raw, 5), rest)
			ol_add(o, iif(len(owner), OL_METHOD, OL_SUB), nm, str_trim(rest), owner, l, file)
		elseif left(u, 9) = "FUNCTION " then
			nm = take_name(mid(raw, 10), rest)
			ol_add(o, iif(len(owner), OL_METHOD, OL_FUNCTION), nm, str_trim(rest), owner, l, file)
		elseif left(u, 5) = "PLAN " then
			nm = take_name(mid(raw, 6), rest)
			ol_add(o, OL_PLAN, nm, str_trim(rest), "", l, file)
		elseif left(u, 5) = "TYPE " then
			nm = take_name(mid(raw, 6), rest)
			ol_add(o, OL_TYPE, nm, str_trim(rest), "", l, file)
			owner = nm
		elseif left(u, 8) = "END TYPE" then
			owner = ""
		elseif left(u, 5) = "ENUM " then
			nm = take_name(mid(raw, 6), rest)
			ol_add(o, OL_ENUM, nm, "", "", l, file)
		elseif left(u, 10) = "DESTRUCTOR" andalso len(owner) then
			ol_add(o, OL_DTOR, "Destructor", "", owner, l, file)
		elseif left(u, 12) = "DECLARE SUB " andalso len(owner) then
			nm = take_name(mid(raw, 13), rest)
			ol_add(o, OL_DECLARE, nm, str_trim(rest), owner, l, file)
		elseif left(u, 17) = "DECLARE FUNCTION " andalso len(owner) then
			nm = take_name(mid(raw, 18), rest)
			ol_add(o, OL_DECLARE, nm, str_trim(rest), owner, l, file)
		elseif left(u, 6) = "CONST " orelse left(u, 5) = "_LIT " then
			dim as integer isl = (left(u, 5) = "_LIT ")
			nm = take_name(mid(raw, iif(isl, 6, 7)), rest)
			ol_add(o, iif(isl, OL_LIT, OL_CONST), nm, str_trim(rest), "", l, file)
		elseif left(u, 11) = "DIM SHARED " then
			nm = take_name(mid(raw, 12), rest)
			ol_add(o, OL_SHARED, nm, str_trim(rest), "", l, file)
		elseif with_dims andalso left(u, 4) = "DIM " then
			'' every name of a DIM line, for completion
			dim as string t = mid(raw, 5)
			if starts_with_ci(t, "AS ") then
				'' DIM AS INTEGER x, y
				dim as integer sp = instr(4, t, " ")
				if sp then t = mid(t, sp + 1)
			end if
			do
				nm = take_name(t, rest)
				if len(nm) = 0 then exit do
				if kw_find(nm) < 0 then ol_add(o, OL_DIM, nm, "", "", l, file)
				'' skip to the next comma at bracket depth 0
				dim as integer depth = 0, k = 1, found = 0
				while k <= len(rest)
					dim as string ch = mid(rest, k, 1)
					if ch = "(" then depth += 1
					if ch = ")" then depth -= 1
					if ch = """" then
						k = instr(k + 1, rest, """")
						if k = 0 then exit while
					end if
					if ch = "," andalso depth = 0 then found = k : exit while
					k += 1
				wend
				if found = 0 then exit do
				t = mid(rest, found + 1)
			loop
		end if
	next
end sub

function ol_kind_name(byval k as integer) as string
	select case k
	case OL_SUB : return "SUB"
	case OL_FUNCTION : return "FUNCTION"
	case OL_PLAN : return "PLAN"
	case OL_TYPE : return "TYPE"
	case OL_ENUM : return "ENUM"
	case OL_METHOD : return "method"
	case OL_CONST : return "CONST"
	case OL_LIT : return "_LIT"
	case OL_SHARED : return "SHARED"
	case OL_DTOR : return "DESTRUCTOR"
	case OL_DECLARE : return "DECLARE"
	case OL_DIM : return "DIM"
	end select
	return ""
end function

'' the kind of TYPE from the first letter of its name
function type_letter_name(byref nm as const string) as string
	select case left(nm, 1)
	case "T" : return "T type (value)"
	case "C" : return "C class (heap object)"
	case "R" : return "R handle"
	case "M" : return "M interface"
	end select
	return "type"
end function
