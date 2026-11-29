'' textdoc.bi - the text of one open document, with undo.
''
'' A document is an array of lines without their line ends.  Positions are
'' (line, column) with the column counted in code points.  Every change goes
'' through doc_insert and doc_delete, which record it for undo; the per-line
'' marks (breakpoints, bookmarks, message markers) move with the lines.

#pragma once
#include once "u8.bi"

const MARK_BREAK    = 1
const MARK_BOOKMARK = 2
const MARK_ERROR    = 4
const MARK_WARNING  = 8
const MARK_BREAKOFF = 16       '' breakpoint present but disabled

type TPos
	ln as integer
	col as integer
end type

function mkpos(byval l as integer, byval c as integer) as TPos
	dim as TPos p
	p.ln = l : p.col = c
	return p
end function

function pos_lt(byref a as const TPos, byref b as const TPos) as boolean
	return a.ln < b.ln orelse (a.ln = b.ln andalso a.col < b.col)
end function

function pos_eq(byref a as const TPos, byref b as const TPos) as boolean
	return a.ln = b.ln andalso a.col = b.col
end function

const UNDO_INS = 1
const UNDO_DEL = 2

type UndoRec
	kind as integer
	at as TPos
	text as string
	group as integer
	caret as TPos              '' caret before the change
end type

type TextDoc
	lines(any) as string
	marks(any) as ubyte
	nlines as integer

	path as string             '' full path, empty for an untitled document
	title as string            '' what the tab shows
	crlf as boolean
	had_bom as boolean
	tabs_expanded as integer   '' tabs replaced while loading
	readonly as boolean

	undo(any) as UndoRec
	nundo as integer
	upos as integer            '' records currently applied
	save_upos as integer
	group as integer
	last_kind as integer       '' 1 typing, 2 deleting, other: anything else
	gen as integer             '' bumped on every change (outline cache key)

	'' view state, kept here so that switching tabs restores it
	cur as TPos
	anchor as TPos
	top as integer
	leftcol as integer
	want_col as integer
end type

declare sub doc_init(byref d as TextDoc)

sub doc_init(byref d as TextDoc)
	redim d.lines(63)
	redim d.marks(63)
	d.nlines = 1
	d.lines(0) = ""
	d.marks(0) = 0
	d.nundo = 0 : d.upos = 0 : d.save_upos = 0
	redim d.undo(63)
	d.group = 1
	d.cur = mkpos(0, 0) : d.anchor = d.cur
	d.top = 0 : d.leftcol = 0 : d.want_col = 0
	d.crlf = true
	d.had_bom = false
	d.gen += 1
end sub

function doc_modified(byref d as TextDoc) as boolean
	return d.upos <> d.save_upos
end function

function doc_line_len(byref d as TextDoc, byval ln as integer) as integer
	if ln < 0 orelse ln >= d.nlines then return 0
	return u8_len(d.lines(ln))
end function

function doc_clamp(byref d as TextDoc, byval p as TPos) as TPos
	if p.ln < 0 then p.ln = 0
	if p.ln >= d.nlines then p.ln = d.nlines - 1
	if p.col < 0 then p.col = 0
	dim as integer L = doc_line_len(d, p.ln)
	if p.col > L then p.col = L
	return p
end function

function doc_end_pos(byref d as TextDoc) as TPos
	return mkpos(d.nlines - 1, doc_line_len(d, d.nlines - 1))
end function

private sub ensure_lines(byref d as TextDoc, byval n as integer)
	if n <= ubound(d.lines) + 1 then return
	dim as integer cap = ubound(d.lines) + 1
	while cap < n : cap *= 2 : wend
	redim preserve d.lines(cap - 1)
	redim preserve d.marks(cap - 1)
end sub

'' the text between two positions, lines joined with LF
function doc_get_text(byref d as TextDoc, byval a as TPos, byval b as TPos) as string
	if pos_lt(b, a) then swap a, b
	a = doc_clamp(d, a) : b = doc_clamp(d, b)
	if a.ln = b.ln then return u8_mid(d.lines(a.ln), a.col, b.col - a.col)
	dim as string r = u8_mid(d.lines(a.ln), a.col)
	for l as integer = a.ln + 1 to b.ln - 1
		r &= chr(10) & d.lines(l)
	next
	r &= chr(10) & u8_mid(d.lines(b.ln), 0, b.col)
	return r
end function

function doc_all_text(byref d as TextDoc, byref nl as const string = chr(10)) as string
	dim as integer total = 0
	for l as integer = 0 to d.nlines - 1
		total += len(d.lines(l)) + len(nl)
	next
	dim as string r = space(total)
	dim as integer p = 0
	for l as integer = 0 to d.nlines - 1
		dim as integer n = len(d.lines(l))
		if n then fb_memcopy(r[p], d.lines(l)[0], n)
		p += n
		if l < d.nlines - 1 then
			fb_memcopy(r[p], nl[0], len(nl))
			p += len(nl)
		end if
	next
	return left(r, p)
end function

'' insert without recording; returns the position after the text
function doc_insert_raw(byref d as TextDoc, byval at as TPos, byref text as const string) as TPos
	at = doc_clamp(d, at)
	dim as string head = u8_mid(d.lines(at.ln), 0, at.col)
	dim as string tail = u8_mid(d.lines(at.ln), at.col)
	dim as integer nl = instr(text, chr(10))
	d.gen += 1
	if nl = 0 then
		d.lines(at.ln) = head & text & tail
		return mkpos(at.ln, at.col + u8_len(text))
	end if
	'' several lines: split the text, then open a gap in the arrays
	dim as string parts()
	dim as integer np
	split_lines(text, parts(), np)
	dim as integer extra = np - 1
	ensure_lines(d, d.nlines + extra)
	for l as integer = d.nlines - 1 to at.ln + 1 step -1
		swap d.lines(l + extra), d.lines(l)
		d.marks(l + extra) = d.marks(l)
	next
	for l as integer = at.ln + 1 to at.ln + extra
		d.marks(l) = 0
	next
	d.nlines += extra
	d.lines(at.ln) = head & parts(0)
	for k as integer = 1 to np - 2
		d.lines(at.ln + k) = parts(k)
	next
	d.lines(at.ln + extra) = parts(np - 1) & tail
	'' a mark on a line split at its start belongs to the text that moved down
	if at.col = 0 andalso len(head) = 0 andalso extra > 0 then
		d.marks(at.ln + extra) = d.marks(at.ln)
		d.marks(at.ln) = 0
	end if
	return mkpos(at.ln + extra, u8_len(parts(np - 1)))
end function

'' delete without recording; returns the deleted text
function doc_delete_raw(byref d as TextDoc, byval a as TPos, byval b as TPos) as string
	if pos_lt(b, a) then swap a, b
	a = doc_clamp(d, a) : b = doc_clamp(d, b)
	if pos_eq(a, b) then return ""
	dim as string gone = doc_get_text(d, a, b)
	d.gen += 1
	dim as string head = u8_mid(d.lines(a.ln), 0, a.col)
	dim as string tail = u8_mid(d.lines(b.ln), b.col)
	d.lines(a.ln) = head & tail
	dim as integer removed = b.ln - a.ln
	if removed > 0 then
		'' a breakpoint on the joined line survives if either half had one
		d.marks(a.ln) or= d.marks(b.ln) and (MARK_BREAK or MARK_BOOKMARK)
		for l as integer = b.ln + 1 to d.nlines - 1
			swap d.lines(l - removed), d.lines(l)
			d.marks(l - removed) = d.marks(l)
		next
		for l as integer = d.nlines - removed to d.nlines - 1
			d.lines(l) = ""
		next
		d.nlines -= removed
	end if
	return gone
end function

private sub push_undo(byref d as TextDoc, byval kind as integer, byval at as TPos, byref text as const string, byval caret as TPos)
	'' a new change forgets everything that was undone
	d.nundo = d.upos
	if d.save_upos > d.nundo then d.save_upos = -1
	'' typing merges into the previous record when it continues it
	if kind = UNDO_INS andalso d.nundo > 0 then
		with d.undo(d.nundo - 1)
			if .kind = UNDO_INS andalso .group = d.group andalso instr(text, chr(10)) = 0 then
				dim as TPos e = .at
				if instr(.text, chr(10)) = 0 then e.col += u8_len(.text)
				if pos_eq(e, at) andalso instr(.text, chr(10)) = 0 then
					.text &= text
					return
				end if
			end if
		end with
	end if
	if d.nundo > ubound(d.undo) then redim preserve d.undo((ubound(d.undo) + 1) * 2 - 1)
	with d.undo(d.nundo)
		.kind = kind
		.at = at
		.text = text
		.group = d.group
		.caret = caret
	end with
	d.nundo += 1
	d.upos = d.nundo
end sub

function doc_insert(byref d as TextDoc, byval at as TPos, byref text as const string) as TPos
	if len(text) = 0 then return doc_clamp(d, at)
	at = doc_clamp(d, at)
	push_undo(d, UNDO_INS, at, text, d.cur)
	return doc_insert_raw(d, at, text)
end function

function doc_delete(byref d as TextDoc, byval a as TPos, byval b as TPos) as string
	if pos_lt(b, a) then swap a, b
	a = doc_clamp(d, a) : b = doc_clamp(d, b)
	if pos_eq(a, b) then return ""
	dim as string t = doc_get_text(d, a, b)
	push_undo(d, UNDO_DEL, a, t, d.cur)
	doc_delete_raw(d, a, b)
	return t
end function

'' the end of a piece of text inserted at p
function text_end(byval p as TPos, byref t as const string) as TPos
	dim as integer k = instrrev(t, chr(10))
	if k = 0 then return mkpos(p.ln, p.col + u8_len(t))
	dim as integer nls = 0
	for i as integer = 0 to len(t) - 1
		if t[i] = 10 then nls += 1
	next
	return mkpos(p.ln + nls, u8_len(mid(t, k + 1)))
end function

sub doc_new_group(byref d as TextDoc)
	d.group += 1
	d.last_kind = 0
end sub

function doc_undo(byref d as TextDoc) as boolean
	if d.upos = 0 then return false
	dim as integer g = d.undo(d.upos - 1).group
	while d.upos > 0 andalso d.undo(d.upos - 1).group = g
		d.upos -= 1
		with d.undo(d.upos)
			if .kind = UNDO_INS then
				doc_delete_raw(d, .at, text_end(.at, .text))
			else
				doc_insert_raw(d, .at, .text)
			end if
			d.cur = .caret
		end with
	wend
	d.anchor = d.cur
	d.group += 1
	return true
end function

function doc_redo(byref d as TextDoc) as boolean
	if d.upos >= d.nundo then return false
	dim as integer g = d.undo(d.upos).group
	while d.upos < d.nundo andalso d.undo(d.upos).group = g
		with d.undo(d.upos)
			if .kind = UNDO_INS then
				d.cur = doc_insert_raw(d, .at, .text)
			else
				doc_delete_raw(d, .at, text_end(.at, .text))
				d.cur = .at
			end if
		end with
		d.upos += 1
	wend
	d.anchor = d.cur
	d.group += 1
	return true
end function

sub doc_mark_saved(byref d as TextDoc)
	d.save_upos = d.upos
end sub

'' replace the whole text (loading); forgets undo
sub doc_set_text(byref d as TextDoc, byref text as const string)
	dim as string t = text
	d.had_bom = false
	if len(t) >= 3 andalso t[0] = &hEF andalso t[1] = &hBB andalso t[2] = &hBF then
		t = mid(t, 4)
		d.had_bom = true
	end if
	d.crlf = (instr(t, chr(13, 10)) > 0) orelse (instr(t, chr(10)) = 0)
	'' ZUSE rows are aligned by character, and kbc refuses tabs inside them,
	'' so Plankton keeps no tabs at all: they become spaces to the next stop
	d.tabs_expanded = 0
	if instr(t, chr(9)) then
		dim as string r
		dim as integer col = 0
		for i as integer = 0 to len(t) - 1
			dim as ubyte c = t[i]
			if c = 9 then
				dim as integer n = 4 - (col mod 4)
				r &= space(n)
				col += n
				d.tabs_expanded += 1
			else
				r &= chr(c)
				if c = 10 then
					col = 0
				elseif (c and &hC0) <> &h80 then
					col += 1
				end if
			end if
		next
		t = r
	end if
	dim as string ls()
	dim as integer n
	split_lines(t, ls(), n)
	redim d.lines(iif(n < 64, 63, n - 1))
	redim d.marks(ubound(d.lines))
	for i as integer = 0 to n - 1
		d.lines(i) = ls(i)
	next
	d.nlines = n
	d.nundo = 0 : d.upos = 0 : d.save_upos = 0
	d.cur = mkpos(0, 0) : d.anchor = d.cur
	d.top = 0 : d.leftcol = 0
	d.gen += 1
end sub

'' -------------------------------------------------------------- searching

function find_ci(byref hay as const string, byref needle as const string, byval start as integer, byval case_sens as boolean) as integer
	if case_sens then return instr(start, hay, needle)
	return instr(start, ascii_upper(hay), ascii_upper(needle))
end function

function is_word_boundary(byref s as const string, byval b0 as integer, byval b1 as integer) as boolean
	'' b0, b1: 0-based byte range of a match
	if b0 > 0 then
		dim as integer i = b0 - 1
		while i > 0 andalso (s[i] and &hC0) = &h80 : i -= 1 : wend
		dim as ulong c = u8_next(s, i)
		if is_ident_cp(c) then return false
	end if
	if b1 < len(s) then
		dim as integer i = b1
		if is_ident_cp(u8_next(s, i)) then return false
	end if
	return true
end function

'' search forward (or backward) from p; returns true and the match range
function doc_find(byref d as TextDoc, byref what as const string, byval p as TPos, byval forward as boolean, _
                  byval case_sens as boolean, byval whole as boolean, byval wrap as boolean, _
                  byref ra as TPos, byref rb as TPos) as boolean
	if len(what) = 0 orelse instr(what, chr(10)) then return false
	p = doc_clamp(d, p)
	dim as integer passes = iif(wrap, 2, 1)
	for pass as integer = 1 to passes
		if forward then
			dim as integer l0 = iif(pass = 1, p.ln, 0)
			dim as integer l1 = iif(pass = 1, d.nlines - 1, p.ln)
			for l as integer = l0 to l1
				dim as string s = d.lines(l)
				dim as integer start = 1
				if pass = 1 andalso l = p.ln then start = u8_ofs(s, p.col) + 1
				do
					dim as integer k = find_ci(s, what, start, case_sens)
					if k = 0 then exit do
					if (not whole) orelse is_word_boundary(s, k - 1, k - 1 + len(what)) then
						ra = mkpos(l, u8_cp_of(s, k - 1))
						rb = mkpos(l, u8_cp_of(s, k - 1 + len(what)))
						return true
					end if
					start = k + 1
				loop
			next
		else
			dim as integer l0 = iif(pass = 1, p.ln, d.nlines - 1)
			dim as integer l1 = iif(pass = 1, 0, p.ln)
			for l as integer = l0 to l1 step -1
				dim as string s = d.lines(l)
				dim as integer limit = len(s)
				if pass = 1 andalso l = p.ln then limit = u8_ofs(s, p.col)
				dim as integer best = 0, start = 1
				do
					dim as integer k = find_ci(s, what, start, case_sens)
					if k = 0 orelse k - 1 + len(what) > limit then exit do
					if (not whole) orelse is_word_boundary(s, k - 1, k - 1 + len(what)) then best = k
					start = k + 1
				loop
				if best then
					ra = mkpos(l, u8_cp_of(s, best - 1))
					rb = mkpos(l, u8_cp_of(s, best - 1 + len(what)))
					return true
				end if
			next
		end if
	next
	return false
end function

'' the identifier around a position, and where it starts
function doc_word_at(byref d as TextDoc, byval p as TPos, byref wstart as integer, byref wend_ as integer) as string
	p = doc_clamp(d, p)
	dim as string s = d.lines(p.ln)
	dim as integer L = u8_len(s)
	dim as integer a = p.col, b = p.col
	while a > 0 andalso is_ident_cp(u8_at(s, a - 1)) : a -= 1 : wend
	while b < L andalso is_ident_cp(u8_at(s, b)) : b += 1 : wend
	'' $ # % belong to the name in front of them
	if b < L then
		dim as ulong c = u8_at(s, b)
		if c = asc("$") orelse c = asc("#") orelse c = asc("%") then b += 1
	end if
	wstart = a : wend_ = b
	return u8_mid(s, a, b - a)
end function
