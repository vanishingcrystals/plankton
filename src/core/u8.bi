'' u8.bi - UTF-8 helpers.
''
'' Plankton keeps every piece of text as UTF-8 in an ordinary String.
'' Columns in the editor are counted in code points, so these routines
'' convert between a code point index and a byte offset.  Lines of program
'' text are nearly always plain ASCII, and that case is checked first.

#pragma once

function u8_is_ascii(byref s as const string) as boolean
	dim as const ubyte ptr p = cast(const ubyte ptr, strptr(s))
	for i as integer = 0 to len(s) - 1
		if p[i] >= 128 then return false
	next
	return true
end function

'' number of code points
function u8_len(byref s as const string) as integer
	dim as const ubyte ptr p = cast(const ubyte ptr, strptr(s))
	dim as integer n = 0
	for i as integer = 0 to len(s) - 1
		if (p[i] and &hC0) <> &h80 then n += 1
	next
	return n
end function

'' byte offset (0-based) of code point number cp (0-based); len(s) past the end
function u8_ofs(byref s as const string, byval cp as integer) as integer
	if cp <= 0 then return 0
	dim as const ubyte ptr p = cast(const ubyte ptr, strptr(s))
	dim as integer n = 0, L = len(s)
	for i as integer = 0 to L - 1
		if (p[i] and &hC0) <> &h80 then
			if n = cp then return i
			n += 1
		end if
	next
	return L
end function

'' code point index of byte offset b
function u8_cp_of(byref s as const string, byval b as integer) as integer
	dim as const ubyte ptr p = cast(const ubyte ptr, strptr(s))
	dim as integer n = 0
	if b > len(s) then b = len(s)
	for i as integer = 0 to b - 1
		if (p[i] and &hC0) <> &h80 then n += 1
	next
	return n
end function

'' substring by code points: start is 0-based, count may run past the end
function u8_mid(byref s as const string, byval start as integer, byval count as integer = -1) as string
	dim as integer a = u8_ofs(s, start)
	if count < 0 then return mid(s, a + 1)
	dim as integer b = u8_ofs(s, start + count)
	return mid(s, a + 1, b - a)
end function

'' decode the code point at byte offset i (0-based); i moves past it
function u8_next(byref s as const string, byref i as integer) as ulong
	dim as const ubyte ptr p = cast(const ubyte ptr, strptr(s))
	dim as integer L = len(s)
	if i >= L then return 0
	dim as ulong c = p[i]
	i += 1
	if c < &h80 then return c
	dim as integer more
	if (c and &hE0) = &hC0 then
		c and= &h1F : more = 1
	elseif (c and &hF0) = &hE0 then
		c and= &h0F : more = 2
	elseif (c and &hF8) = &hF0 then
		c and= &h07 : more = 3
	else
		return &hFFFD
	end if
	for k as integer = 1 to more
		if i >= L orelse (p[i] and &hC0) <> &h80 then return &hFFFD
		c = (c shl 6) or (p[i] and &h3F)
		i += 1
	next
	return c
end function

function u8_chr(byval c as ulong) as string
	if c < &h80 then
		return chr(c)
	elseif c < &h800 then
		return chr(&hC0 or (c shr 6), &h80 or (c and &h3F))
	elseif c < &h10000 then
		return chr(&hE0 or (c shr 12), &h80 or ((c shr 6) and &h3F), &h80 or (c and &h3F))
	else
		return chr(&hF0 or (c shr 18), &h80 or ((c shr 12) and &h3F), &h80 or ((c shr 6) and &h3F), &h80 or (c and &h3F))
	end if
end function

'' code point at index cp (0-based), 0 past the end
function u8_at(byref s as const string, byval cp as integer) as ulong
	dim as integer i = u8_ofs(s, cp)
	return u8_next(s, i)
end function

'' upper case for ASCII letters only; keywords are ASCII
function ascii_upper(byref s as const string) as string
	dim as string r = s
	for i as integer = 0 to len(r) - 1
		if r[i] >= 97 andalso r[i] <= 122 then r[i] -= 32
	next
	return r
end function

function is_ident_cp(byval c as ulong) as boolean
	if c >= 128 then return true          '' letters outside ASCII may be in names
	if c >= asc("a") andalso c <= asc("z") then return true
	if c >= asc("A") andalso c <= asc("Z") then return true
	if c >= asc("0") andalso c <= asc("9") then return true
	return c = asc("_")
end function

'' text with every character that is not printable ASCII replaced; used
'' only where a byte string must be shown and its encoding is unknown
function u8_sanitize(byref s as const string) as string
	dim as string r
	dim as integer i = 0
	while i < len(s)
		dim as ulong c = u8_next(s, i)
		if c < 32 then
			r &= " "
		else
			r &= u8_chr(c)
		end if
	wend
	return r
end function

'' split on LF; a trailing CR on each line is dropped
sub split_lines(byref text as const string, lines() as string, byref n as integer)
	n = 0
	dim as integer start = 1, L = len(text)
	dim as integer cap = ubound(lines) + 1
	if cap < 64 then cap = 64 : redim lines(cap - 1)
	do
		dim as integer nl = instr(start, text, chr(10))
		dim as string ln
		if nl = 0 then
			ln = mid(text, start)
		else
			ln = mid(text, start, nl - start)
		end if
		if len(ln) andalso ln[len(ln) - 1] = 13 then ln = left(ln, len(ln) - 1)
		if n >= cap then cap *= 2 : redim preserve lines(cap - 1)
		lines(n) = ln
		n += 1
		if nl = 0 then exit do
		start = nl + 1
	loop
end sub

function str_replace(byref s as const string, byref a as const string, byref b as const string) as string
	if len(a) = 0 then return s
	dim as string r
	dim as integer i = 1
	do
		dim as integer k = instr(i, s, a)
		if k = 0 then r &= mid(s, i) : exit do
		r &= mid(s, i, k - i) & b
		i = k + len(a)
	loop
	return r
end function

function str_trim(byref s as const string) as string
	return trim(s, any !" \t\r\n")
end function

function starts_with_ci(byref s as const string, byref p as const string) as boolean
	if len(s) < len(p) then return false
	return ascii_upper(left(s, len(p))) = ascii_upper(p)
end function

function path_dir(byref p as const string) as string
	for i as integer = len(p) - 1 to 0 step -1
		if p[i] = asc("\") orelse p[i] = asc("/") then return left(p, i)
	next
	return ""
end function

function path_file(byref p as const string) as string
	for i as integer = len(p) - 1 to 0 step -1
		if p[i] = asc("\") orelse p[i] = asc("/") then return mid(p, i + 2)
	next
	return p
end function

function path_noext(byref p as const string) as string
	dim as string f = path_file(p)
	dim as integer d = instrrev(f, ".")
	if d <= 1 then return p
	return left(p, len(p) - (len(f) - d + 1))
end function

function path_ext(byref p as const string) as string
	dim as string f = path_file(p)
	dim as integer d = instrrev(f, ".")
	if d <= 1 then return ""
	return ascii_upper(mid(f, d + 1))
end function

#ifdef __FB_WIN32__
	const PATH_SEP = "\"
#else
	const PATH_SEP = "/"
#endif

function path_join(byref a as const string, byref b as const string) as string
	if len(a) = 0 then return b
	if len(b) = 0 then return a
	if b[0] = asc("\") orelse b[0] = asc("/") orelse (len(b) > 1 andalso b[1] = asc(":")) then return b
	dim as ubyte last = a[len(a) - 1]
	if last = asc("\") orelse last = asc("/") then return a & b
	return a & PATH_SEP & b
end function

'' a path relative to base when it lies below it, otherwise unchanged
function path_relative(byref p as const string, byref basedir as const string) as string
	if len(basedir) = 0 then return p
	dim as string b = basedir
	dim as ubyte last = b[len(b) - 1]
	if last <> asc("\") andalso last <> asc("/") then b &= PATH_SEP
	#ifdef __FB_WIN32__
	if len(p) > len(b) andalso lcase(left(p, len(b))) = lcase(b) then return mid(p, len(b) + 1)
	#else
	if len(p) > len(b) andalso left(p, len(b)) = b then return mid(p, len(b) + 1)
	#endif
	return p
end function

'' FNV-1a, for cache names
function hash_str(byref s as const string) as ulongint
	dim as ulongint h = 14695981039346656037ull
	for i as integer = 0 to len(s) - 1
		h xor= s[i]
		h *= 1099511628211ull
	next
	return h
end function

'' a long path shortened from the left: ...\examples\objects\cleanup.kb
function path_short(byref p as const string, byval n as integer) as string
	if u8_len(p) <= n then return p
	dim as string f = path_file(p)
	if u8_len(f) + 4 >= n then return u8_mid(f, 0, n)
	dim as string r = f
	dim as string d = path_dir(p)
	do while len(d)
		dim as string part = path_file(d)
		if u8_len(r) + u8_len(part) + 5 > n then exit do
		r = part & PATH_SEP & r
		d = path_dir(d)
	loop
	return "..." & PATH_SEP & r
end function
