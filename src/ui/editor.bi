'' editor.bi - the edit window.
''
'' A double frame when active, the file name in the top edge, line:column in
'' the bottom edge and the scroll bars sitting on the frame.  The caret is
'' an underline in insert mode and a block in overwrite mode.

#pragma once
#include once "../app/state.bi"

'' frame of the edit window, and the text area inside it
dim shared as integer ed_x, ed_y, ed_w, ed_h
dim shared as integer ed_tx, ed_ty, ed_tw, ed_th, ed_gw

'' the debugger's current line and the line of the last message jumped to
dim shared dbg_file as string
dim shared dbg_line as integer = -1          '' 0-based, -1 none

'' completion list
dim shared ac_open as boolean
dim shared ac_list as ListBox
dim shared ac_col as integer                 '' where the word being completed starts
dim shared ac_kinds(any) as integer          '' 0 keyword 1 command 2 function 3 user name

'' code tips
dim shared tip_popup as boolean
dim shared tip_text as string
dim shared as integer tip_a, tip_b        '' the current parameter, in code points of tip_text

dim shared drag_select as boolean
dim shared drag_scroll as integer             '' 1 vertical thumb

declare sub ed_codetip_update()
declare sub app_toggle_breakpoint(byval ln as integer)
declare sub app_open_completion_sources(byref ol as Outline)

function ed_gutter_width() as integer
	if not have_doc() then return 1
	dim as integer w = 1
	if line_numbers then
		dim as integer digits = len(str(docs(cur_doc).nlines))
		if digits < 3 then digits = 3
		w += digits + 1
	end if
	return w
end function

sub ed_layout(byval x as integer, byval y as integer, byval w as integer, byval h as integer)
	ed_x = x : ed_y = y : ed_w = w : ed_h = h
	ed_gw = ed_gutter_width()
	ed_tx = x + 1 + ed_gw
	ed_ty = y + 1
	ed_tw = w - 2 - ed_gw
	ed_th = h - 2
	if ed_tw < 1 then ed_tw = 1
	if ed_th < 1 then ed_th = 1
end sub

function ed_has_sel() as boolean
	if not have_doc() then return false
	return not pos_eq(docs(cur_doc).cur, docs(cur_doc).anchor)
end function

sub ed_sel_range(byref a as TPos, byref b as TPos)
	a = docs(cur_doc).anchor : b = docs(cur_doc).cur
	if pos_lt(b, a) then swap a, b
end sub

sub ed_ensure_visible()
	if not have_doc() then return
	with docs(cur_doc)
		if .cur.ln < .top then .top = .cur.ln
		if .cur.ln >= .top + ed_th then .top = .cur.ln - ed_th + 1
		if .top < 0 then .top = 0
		if .cur.col < .leftcol then .leftcol = .cur.col - 4
		if .cur.col >= .leftcol + ed_tw then .leftcol = .cur.col - ed_tw + 8
		if .leftcol < 0 then .leftcol = 0
	end with
end sub

'' move the caret; extend keeps the anchor where it is
sub ed_move(byval p as TPos, byval extend as boolean, byval keep_col as boolean = false)
	with docs(cur_doc)
		.cur = doc_clamp(docs(cur_doc), p)
		if not extend then .anchor = .cur
		if not keep_col then .want_col = .cur.col
	end with
	ed_ensure_visible()
	doc_new_group(docs(cur_doc))
end sub

sub ed_goto(byval ln as integer, byval col as integer, byval sel_len as integer = 0)
	if not have_doc() then return
	with docs(cur_doc)
		.anchor = doc_clamp(docs(cur_doc), mkpos(ln, col))
		.cur = doc_clamp(docs(cur_doc), mkpos(ln, col + sel_len))
		.want_col = .cur.col
		'' put the line a third of the way down, so what follows it shows
		if .cur.ln < .top orelse .cur.ln >= .top + ed_th then
			.top = .cur.ln - ed_th \ 3
			if .top < 0 then .top = 0
		end if
	end with
	ed_ensure_visible()
end sub

function ed_sel_text() as string
	if not ed_has_sel() then return ""
	dim as TPos a, b
	ed_sel_range(a, b)
	return doc_get_text(docs(cur_doc), a, b)
end function

sub ed_delete_sel()
	if not ed_has_sel() then return
	dim as TPos a, b
	ed_sel_range(a, b)
	doc_delete(docs(cur_doc), a, b)
	docs(cur_doc).cur = a : docs(cur_doc).anchor = a
end sub

'' type or paste text at the caret, replacing the selection
sub ed_insert(byref t as const string, byval kind as integer = 0)
	if not have_doc() orelse docs(cur_doc).readonly then plat_beep() : return
	with docs(cur_doc)
		if kind <> .last_kind then doc_new_group(docs(cur_doc))
		.last_kind = kind
		if ed_has_sel() then
			doc_new_group(docs(cur_doc))
			ed_delete_sel()
		elseif overwrite_mode andalso kind = 1 andalso instr(t, chr(10)) = 0 then
			dim as integer L = doc_line_len(docs(cur_doc), .cur.ln)
			dim as integer n = u8_len(t)
			if .cur.col < L then
				dim as integer e = .cur.col + n
				if e > L then e = L
				doc_delete(docs(cur_doc), .cur, mkpos(.cur.ln, e))
			end if
		end if
		.cur = doc_insert(docs(cur_doc), .cur, t)
		.anchor = .cur
		.want_col = .cur.col
	end with
	ed_ensure_visible()
end sub

function line_indent(byref s as const string) as integer
	dim as integer n = 0
	while n < len(s) andalso s[n] = 32 : n += 1 : wend
	return n
end function

'' does a line open a block, so that the next line goes one stop further in?
function opens_block(byref s as const string) as boolean
	dim as string u = ascii_upper(str_trim(code_part(s)))
	if len(u) = 0 then return false
	dim as string w = u
	dim as integer sp = instr(u, " ")
	if sp then w = left(u, sp - 1)
	select case w
	case "SUB", "FUNCTION", "PLAN", "FOR", "DO", "SELECT", "CASE", "ELSE", "ELSEIF", "TRAP", "TRAPD", "ENUM", "DESTRUCTOR", "REPEAT"
		return true
	case "WHILE"
		return true
	case "TYPE"
		'' TYPE TName EXTENDS ... opens; TYPE x AS ... (an alias) would not
		return instr(u, " AS ") = 0
	case "IF"
		return right(u, 4) = "THEN"
	case "W", "W0", "W1", "W2", "W3", "W4", "W5"
		return true
	end select
	return false
end function

'' does a line close a block (so it belongs one stop further out)?
function closes_block(byref s as const string) as boolean
	dim as string u = ascii_upper(str_trim(s))
	dim as string w = u
	dim as integer sp = instr(u, " ")
	if sp then w = left(u, sp - 1)
	select case w
	case "END", "NEXT", "LOOP", "WEND", "UNTIL", "ELSE", "ELSEIF", "ENDIF", "ENDWHILE", "ENDSUB", "ENDFUNCTION", "ENDTYPE"
		return true
	end select
	return false
end function

sub ed_newline()
	with docs(cur_doc)
		doc_new_group(docs(cur_doc))
		dim as string ln = .lines(.cur.ln)
		dim as integer ind = 0
		if auto_indent then ind = line_indent(ln)
		if ind > .cur.col then ind = .cur.col
		if smart_indent andalso closes_block(ln) andalso .cur.ln > 0 then
			'' END SUB typed at the indent of the body moves out one stop
			dim as integer prev = line_indent(.lines(.cur.ln - 1))
			dim as integer mine = line_indent(ln)
			if mine >= prev andalso mine >= tab_width andalso not opens_block(.lines(.cur.ln - 1)) then
				doc_delete(docs(cur_doc), mkpos(.cur.ln, 0), mkpos(.cur.ln, tab_width))
				.cur.col -= tab_width
				if .cur.col < 0 then .cur.col = 0
				ind = mine - tab_width
				ln = .lines(.cur.ln)
			end if
		end if
		if smart_indent andalso opens_block(ln) andalso .cur.col >= len(rtrim(ln)) then ind += tab_width
		.anchor = .cur
		ed_insert(chr(10) & space(ind), 3)
		doc_new_group(docs(cur_doc))
	end with
end sub

'' Tab: spaces to the next stop, or indent every selected line
sub ed_indent(byval outdent as boolean)
	if not have_doc() then return
	doc_new_group(docs(cur_doc))
	with docs(cur_doc)
		if not ed_has_sel() andalso not outdent then
			dim as integer n = tab_width - (.cur.col mod tab_width)
			ed_insert(space(n), 1)
			return
		end if
		dim as TPos a, b
		ed_sel_range(a, b)
		dim as integer l1 = b.ln
		if b.col = 0 andalso b.ln > a.ln then l1 -= 1
		for l as integer = a.ln to l1
			if outdent then
				dim as integer k = line_indent(.lines(l))
				if k > tab_width then k = tab_width
				if k then doc_delete(docs(cur_doc), mkpos(l, 0), mkpos(l, k))
			elseif len(.lines(l)) then
				doc_insert(docs(cur_doc), mkpos(l, 0), space(tab_width))
			end if
		next
		.anchor = mkpos(a.ln, 0)
		.cur = mkpos(l1, doc_line_len(docs(cur_doc), l1))
		if ed_has_sel() = false andalso outdent then .cur = doc_clamp(docs(cur_doc), .cur)
	end with
	doc_new_group(docs(cur_doc))
end sub

sub ed_toggle_comment()
	if not have_doc() then return
	doc_new_group(docs(cur_doc))
	with docs(cur_doc)
		dim as TPos a, b
		ed_sel_range(a, b)
		dim as integer l1 = b.ln
		if b.col = 0 andalso b.ln > a.ln then l1 -= 1
		'' comment out unless every line already is
		dim as boolean all_c = true
		dim as integer ind = 9999
		for l as integer = a.ln to l1
			dim as string t = ltrim(.lines(l))
			if len(t) = 0 then continue for
			if left(t, 1) <> "'" then all_c = false
			if line_indent(.lines(l)) < ind then ind = line_indent(.lines(l))
		next
		if ind = 9999 then ind = 0
		for l as integer = a.ln to l1
			dim as string t = .lines(l)
			if len(ltrim(t)) = 0 then continue for
			if all_c then
				dim as integer k = line_indent(t)
				dim as integer n = iif(mid(t, k + 2, 1) = " ", 2, 1)
				doc_delete(docs(cur_doc), mkpos(l, k), mkpos(l, k + n))
			else
				doc_insert(docs(cur_doc), mkpos(l, ind), "' ")
			end if
		next
		.anchor = doc_clamp(docs(cur_doc), mkpos(a.ln, 0))
		.cur = doc_clamp(docs(cur_doc), mkpos(l1, doc_line_len(docs(cur_doc), l1)))
	end with
	doc_new_group(docs(cur_doc))
end sub

sub ed_duplicate_line()
	with docs(cur_doc)
		doc_new_group(docs(cur_doc))
		dim as string t = .lines(.cur.ln)
		doc_insert(docs(cur_doc), mkpos(.cur.ln, doc_line_len(docs(cur_doc), .cur.ln)), chr(10) & t)
		.cur.ln += 1 : .anchor = .cur
		doc_new_group(docs(cur_doc))
	end with
	ed_ensure_visible()
end sub

sub ed_delete_line()
	with docs(cur_doc)
		doc_new_group(docs(cur_doc))
		if .cur.ln < .nlines - 1 then
			doc_delete(docs(cur_doc), mkpos(.cur.ln, 0), mkpos(.cur.ln + 1, 0))
		else
			doc_delete(docs(cur_doc), mkpos(.cur.ln, 0), mkpos(.cur.ln, doc_line_len(docs(cur_doc), .cur.ln)))
		end if
		.cur = doc_clamp(docs(cur_doc), mkpos(.cur.ln, .want_col)) : .anchor = .cur
		doc_new_group(docs(cur_doc))
	end with
end sub

private function word_left(byval p as TPos) as TPos
	with docs(cur_doc)
		if p.col = 0 then
			if p.ln > 0 then return mkpos(p.ln - 1, doc_line_len(docs(cur_doc), p.ln - 1))
			return p
		end if
		dim as string s = .lines(p.ln)
		dim as integer c = p.col
		while c > 0 andalso not is_ident_cp(u8_at(s, c - 1)) : c -= 1 : wend
		while c > 0 andalso is_ident_cp(u8_at(s, c - 1)) : c -= 1 : wend
		return mkpos(p.ln, c)
	end with
end function

private function word_right(byval p as TPos) as TPos
	with docs(cur_doc)
		dim as integer L = doc_line_len(docs(cur_doc), p.ln)
		if p.col >= L then
			if p.ln < .nlines - 1 then return mkpos(p.ln + 1, 0)
			return p
		end if
		dim as string s = .lines(p.ln)
		dim as integer c = p.col
		while c < L andalso is_ident_cp(u8_at(s, c)) : c += 1 : wend
		while c < L andalso not is_ident_cp(u8_at(s, c)) : c += 1 : wend
		return mkpos(p.ln, c)
	end with
end function

'' ------------------------------------------------------------ completion

declare sub ac_close()

sub ac_build(byref prefix as const string)
	lb_clear(ac_list)
	redim ac_kinds(-1 to -1)
	dim as string pu = ascii_upper(prefix)
	dim as integer pl = len(pu)
	dim as StrMap seen
	smap_init(seen, 256)
	'' the programmer's own names first: they are what is typed most
	dim as Outline ol
	app_open_completion_sources(ol)
	for i as integer = 0 to ol.n - 1
		dim as string nm = ol.items(i).name
		if ol.items(i).kind = OL_DTOR then continue for
		if len(nm) < pl orelse ascii_upper(left(nm, pl)) <> pu then continue for
		if smap_get(seen, ascii_upper(nm)) >= 0 then continue for
		smap_put(seen, ascii_upper(nm), 1)
		dim as string show = nm
		lb_add(ac_list, show, i, 3)
	next
	for i as integer = 0 to nkw - 1
		dim as string nm = kw(i).name
		if len(nm) < pl orelse left(nm, pl) <> pu then continue for
		if smap_get(seen, nm) >= 0 then continue for
		smap_put(seen, nm, 1)
		lb_add(ac_list, nm, -1 - i, iif(kw(i).kind = KW_KEYWORD orelse kw(i).kind = KW_TYPE, 0, iif(kw(i).kind = KW_FUNC, 2, 1)))
	next
	'' sort by name, the user's names and the keywords mixed
	for i as integer = 1 to ac_list.n - 1
		dim as integer j = i
		while j > 0 andalso ascii_upper(ac_list.items(j - 1)) > ascii_upper(ac_list.items(j))
			swap ac_list.items(j - 1), ac_list.items(j)
			swap ac_list.tags(j - 1), ac_list.tags(j)
			swap ac_list.colors(j - 1), ac_list.colors(j)
			j -= 1
		wend
	next
	'' an exact match goes to the top of the selection
	ac_list.sel = 0
	for i as integer = 0 to ac_list.n - 1
		if ascii_upper(ac_list.items(i)) = pu then ac_list.sel = i : exit for
	next
end sub

'' multi-word commands: "WRITE MEMB" offers WRITE MEMBLOCK BYTE and the others
'' starting with those words; returns the number offered
function ac_phrases(byval stmt_col as integer, byref phrase as const string) as integer
	lb_clear(ac_list)
	dim as string pu = ascii_upper(phrase)
	'' runs of spaces count as one, as kbc reads them
	while instr(pu, "  ") : pu = str_replace(pu, "  ", " ") : wend
	if instr(pu, " ") = 0 then return 0
	for i as integer = 0 to nkw - 1
		if kw(i).words > 1 andalso left(kw(i).name, len(pu)) = pu andalso kw(i).kind <> KW_KEYWORD then
			lb_add(ac_list, kw(i).name, -1 - i, iif(kw(i).kind = KW_FUNC, 2, 1))
		end if
	next
	if ac_list.n then ac_col = stmt_col
	return ac_list.n
end function

sub ac_start(byval asked as boolean)
	if not have_doc() then return
	dim as integer a, b
	dim as string w = doc_word_at(docs(cur_doc), docs(cur_doc).cur, a, b)
	'' complete what is left of the caret only
	dim as string ln = docs(cur_doc).lines(docs(cur_doc).cur.ln)
	w = u8_mid(ln, a, docs(cur_doc).cur.col - a)
	if not asked andalso u8_len(w) < 3 then ac_close() : return
	'' the words since the start of the statement, for multi-word commands
	dim as integer st = a
	while st > 0
		dim as ulong c = u8_at(ln, st - 1)
		if c = asc(":") orelse c = asc(">") orelse c = asc("(") orelse c = asc(",") orelse c = asc("=") then exit while
		st -= 1
	wend
	while st < a andalso u8_at(ln, st) = 32 : st += 1 : wend
	if st < a andalso ac_phrases(st, u8_mid(ln, st, docs(cur_doc).cur.col - st)) > 0 then
		ac_open = true
		return
	end if
	ac_col = a
	ac_build(w)
	if ac_list.n = 0 orelse (not asked andalso ac_list.n = 1 andalso ascii_upper(ac_list.items(0)) = ascii_upper(w)) then
		ac_close()
		if asked then set_status("No completion for " & iif(len(w), """" & w & """", "an empty word"))
		return
	end if
	ac_open = true
	'' one match and asked for: insert it straight away
	if asked andalso ac_list.n = 1 then
		dim as string t = ac_list.items(0)
		ac_close()
		docs(cur_doc).anchor = mkpos(docs(cur_doc).cur.ln, a)
		ed_insert(t, 0)
	end if
end sub

sub ac_close()
	ac_open = false
end sub

sub ac_accept()
	if not ac_open orelse ac_list.n = 0 then ac_close() : return
	dim as string t = ac_list.items(ac_list.sel)
	dim as integer tag = ac_list.tags(ac_list.sel)
	ac_close()
	with docs(cur_doc)
		.anchor = mkpos(.cur.ln, ac_col)
		'' keywords are written in upper case, names as declared
		ed_insert(t, 0)
		if tag < 0 then
			dim as integer k = -1 - tag
			if kw(k).kind = KW_FUNC andalso kw(k).params <> "()" then
				ed_insert("(", 0)
				tip_popup = code_tips
			elseif kw(k).kind = KW_FUNC then
				ed_insert("()", 0)
			elseif kw(k).kind = KW_STMT andalso kw(k).params <> "*no parameters*" then
				ed_insert(" ", 0)
				tip_popup = code_tips
			end if
		end if
		doc_new_group(docs(cur_doc))
	end with
	ed_codetip_update()
end sub

'' ------------------------------------------------------------ code tips
''
'' The parameters of the command or routine the caret is in.  For a call
'' with brackets, the innermost open bracket is found; for a statement such
'' as WRITE MEMBLOCK BYTE 1, 0, 255 the command at the start is used.

private function routine_sig(byref nm as const string, byref found as boolean) as string
	dim as Outline ol
	app_open_completion_sources(ol)
	dim as string u = ascii_upper(nm)
	for i as integer = 0 to ol.n - 1
		select case ol.items(i).kind
		case OL_SUB, OL_FUNCTION, OL_PLAN, OL_METHOD, OL_DECLARE
			if ascii_upper(ol.items(i).name) = u then
				found = true
				return ol.items(i).name & " " & ol.items(i).sig
			end if
		end select
	next
	found = false
	return ""
end function

sub ed_codetip_update()
	tip_text = "" : tip_a = 0 : tip_b = 0
	if not have_doc() orelse not code_tips then return
	dim as string ln = docs(cur_doc).lines(docs(cur_doc).cur.ln)
	dim as string lt = u8_mid(ln, 0, docs(cur_doc).cur.col)
	'' skip strings when counting brackets and commas
	dim as integer depth = 0, commas = 0
	dim as integer n = u8_len(lt)
	dim as integer open_at = -1
	dim as boolean in_s = false
	dim as integer cps_commas(31)
	for i as integer = n - 1 to 0 step -1
		dim as ulong c = u8_at(lt, i)
		if c = 34 then in_s = not in_s
		if in_s then continue for
		if c = asc(")") then depth += 1
		if c = asc("(") then
			if depth = 0 then open_at = i : exit for
			depth -= 1
		end if
		if c = asc(",") andalso depth = 0 then commas += 1
	next
	dim as string head, params, nm
	dim as integer k = -1
	if open_at >= 0 then
		'' the name in front of the bracket, possibly several words
		dim as string before = rtrim(u8_mid(lt, 0, open_at))
		dim as integer a = u8_len(before)
		while a > 0 andalso (is_ident_cp(u8_at(before, a - 1)) orelse u8_at(before, a - 1) = asc("$") orelse u8_at(before, a - 1) = 32)
			a -= 1
		wend
		dim as string phrase = str_trim(u8_mid(before, a))
		'' try the longest run of words that is a command, then shorter ones
		do while len(phrase)
			k = kw_find(phrase)
			if k >= 0 andalso (kw(k).kind = KW_FUNC orelse kw(k).kind = KW_STMT) then exit do
			k = -1
			dim as boolean found
			dim as string sig = routine_sig(phrase, found)
			if found then
				head = sig
				exit do
			end if
			dim as integer sp = instr(phrase, " ")
			if sp = 0 then exit do
			phrase = mid(phrase, sp + 1)
		loop
		if k >= 0 then
			head = kw(k).name & iif(kw(k).kind = KW_STMT, " ", "") & kw(k).params
		end if
	else
		'' a statement command at the start of the line
		dim as string t = ascii_upper(ltrim(lt))
		dim as integer best = -1, bestlen = 0
		dim as integer maxw = smap_get(kwfirst, left(t, instr(t & " ", " ") - 1), 1)
		dim as string phrase = ""
		dim as integer i = 1
		for w as integer = 1 to iif(maxw < 1, 1, maxw)
			dim as integer sp = instr(i, t, " ")
			phrase = iif(sp, left(t, sp - 1), t)
			dim as integer kk = kw_find(phrase)
			if kk >= 0 andalso kw(kk).kind = KW_STMT andalso len(t) > len(phrase) then best = kk : bestlen = len(phrase)
			if sp = 0 then exit for
			i = sp + 1
		next
		if best >= 0 andalso kw(best).params <> "*no parameters*" then
			k = best
			head = kw(k).name & " " & kw(k).params
			commas = 0
			dim as string args = mid(t, bestlen + 1)
			dim as boolean q = false
			for j as integer = 0 to len(args) - 1
				if args[j] = 34 then q = not q
				if args[j] = asc(",") andalso not q then commas += 1
			next
		end if
	end if
	if len(head) = 0 then return
	tip_text = head
	'' pick out parameter number `commas`
	dim as integer o = instr(tip_text, "(")
	dim as integer start = iif(o, o, iif(k >= 0, len(kw(k).name) + 1, 0))
	dim as integer idx = 0, p = start
	dim as integer a = start, d = 0
	for j as integer = start to len(tip_text) - 1
		dim as ubyte c = tip_text[j]
		if c = asc("(") then d += 1
		if c = asc(")") then d -= 1
		if (c = asc(",") andalso d <= 1 andalso o) orelse (c = asc(",") andalso o = 0) then
			if idx = commas then exit for
			idx += 1
			a = j + 1
		end if
		p = j + 1
	next
	if idx = commas then
		dim as integer b = instr(a + 1, tip_text, ",")
		dim as integer cb = instr(a + 1, tip_text, ")")
		if b = 0 orelse (cb > 0 andalso cb < b) then b = cb
		if b = 0 then b = len(tip_text) + 1
		tip_a = u8_cp_of(tip_text, a)
		tip_b = u8_cp_of(tip_text, b - 1)
		while tip_a < tip_b andalso u8_at(tip_text, tip_a) = 32 : tip_a += 1 : wend
	end if
end sub

'' ------------------------------------------------------------ keys

function ed_key(byval k as integer, byval mods as integer) as boolean
	if not have_doc() then return false
	dim as boolean sh = (mods and M_SHIFT) <> 0, ctl = (mods and M_CTRL) <> 0
	'' the completion list takes the arrows while it is open
	if ac_open then
		select case k
		case K_UP, K_DOWN, K_PGUP, K_PGDN
			lb_key(ac_list, k, 8)
			return true
		case K_ENTER, K_TAB
			ac_accept()
			return true
		case K_ESC
			ac_close()
			return true
		case K_LEFT, K_RIGHT, K_HOME, K_END
			ac_close()
		end select
	end if
	if tip_popup andalso k = K_ESC then tip_popup = false : return true
	with docs(cur_doc)
		dim as TPos p = .cur
		select case k
		case K_LEFT
			if ed_has_sel() andalso not sh then
				dim as TPos a, b : ed_sel_range(a, b) : ed_move(a, false)
			elseif ctl then
				ed_move(word_left(p), sh)
			elseif p.col > 0 then
				ed_move(mkpos(p.ln, p.col - 1), sh)
			elseif p.ln > 0 then
				ed_move(mkpos(p.ln - 1, doc_line_len(docs(cur_doc), p.ln - 1)), sh)
			end if
		case K_RIGHT
			if ed_has_sel() andalso not sh then
				dim as TPos a, b : ed_sel_range(a, b) : ed_move(b, false)
			elseif ctl then
				ed_move(word_right(p), sh)
			elseif p.col < doc_line_len(docs(cur_doc), p.ln) then
				ed_move(mkpos(p.ln, p.col + 1), sh)
			elseif p.ln < .nlines - 1 then
				ed_move(mkpos(p.ln + 1, 0), sh)
			end if
		case K_UP
			if ctl then
				if .top > 0 then .top -= 1
				if .cur.ln >= .top + ed_th then ed_move(mkpos(.top + ed_th - 1, .want_col), false, true)
			elseif p.ln > 0 then
				ed_move(mkpos(p.ln - 1, .want_col), sh, true)
			end if
		case K_DOWN
			if ctl then
				if .top < .nlines - 1 then .top += 1
				if .cur.ln < .top then ed_move(mkpos(.top, .want_col), false, true)
			elseif p.ln < .nlines - 1 then
				ed_move(mkpos(p.ln + 1, .want_col), sh, true)
			end if
		case K_PGUP
			if ctl then
				ed_move(mkpos(.top, .want_col), sh, true)
			else
				.top -= ed_th - 1 : if .top < 0 then .top = 0
				ed_move(mkpos(p.ln - (ed_th - 1), .want_col), sh, true)
			end if
		case K_PGDN
			if ctl then
				ed_move(mkpos(.top + ed_th - 1, .want_col), sh, true)
			else
				.top += ed_th - 1
				if .top > .nlines - 1 then .top = .nlines - 1
				ed_move(mkpos(p.ln + (ed_th - 1), .want_col), sh, true)
			end if
		case K_HOME
			if ctl then
				ed_move(mkpos(0, 0), sh)
			else
				'' first press: start of the text; second: column 0
				dim as integer ind = line_indent(.lines(p.ln))
				ed_move(mkpos(p.ln, iif(p.col = ind, 0, ind)), sh)
			end if
		case K_END
			if ctl then
				ed_move(doc_end_pos(docs(cur_doc)), sh)
			else
				ed_move(mkpos(p.ln, doc_line_len(docs(cur_doc), p.ln)), sh)
			end if
		case K_ENTER
			if .readonly then plat_beep() : return true
			if ed_has_sel() then ed_delete_sel()
			ed_newline()
		case K_BACK
			if .readonly then plat_beep() : return true
			if (mods and M_ALT) then
				'' Alt+Backspace, the old way to undo
				if doc_undo(docs(cur_doc)) then ed_ensure_visible()
				return true
			end if
			if ed_has_sel() then
				doc_new_group(docs(cur_doc)) : ed_delete_sel()
			elseif ctl then
				dim as TPos a = word_left(p)
				doc_new_group(docs(cur_doc))
				doc_delete(docs(cur_doc), a, p)
				.cur = a
			elseif p.col > 0 then
				if .last_kind <> 2 then doc_new_group(docs(cur_doc))
				.last_kind = 2
				'' inside the indent, back up to the previous stop
				dim as integer ind = line_indent(.lines(p.ln))
				dim as integer n = 1
				if p.col <= ind andalso p.col > 0 then
					n = p.col mod tab_width
					if n = 0 then n = tab_width
				end if
				doc_delete(docs(cur_doc), mkpos(p.ln, p.col - n), p)
				.cur = mkpos(p.ln, p.col - n)
			elseif p.ln > 0 then
				doc_new_group(docs(cur_doc))
				dim as TPos a = mkpos(p.ln - 1, doc_line_len(docs(cur_doc), p.ln - 1))
				doc_delete(docs(cur_doc), a, p)
				.cur = a
			end if
			.anchor = .cur : .want_col = .cur.col
			ed_ensure_visible()
			if ac_open then ac_start(false)
		case K_DEL
			if .readonly then plat_beep() : return true
			if sh andalso ed_has_sel() then
				plat_clipboard_set(str_replace(ed_sel_text(), chr(10), chr(13, 10)))
				doc_new_group(docs(cur_doc)) : ed_delete_sel()
			elseif ed_has_sel() then
				doc_new_group(docs(cur_doc)) : ed_delete_sel()
			elseif ctl then
				doc_new_group(docs(cur_doc)) : doc_delete(docs(cur_doc), p, word_right(p))
			elseif p.col < doc_line_len(docs(cur_doc), p.ln) then
				if .last_kind <> 2 then doc_new_group(docs(cur_doc))
				.last_kind = 2
				doc_delete(docs(cur_doc), p, mkpos(p.ln, p.col + 1))
			elseif p.ln < .nlines - 1 then
				doc_new_group(docs(cur_doc))
				doc_delete(docs(cur_doc), p, mkpos(p.ln + 1, 0))
			end if
			.anchor = .cur
		case K_TAB
			if .readonly then plat_beep() : return true
			ed_indent(sh)
		case K_INS
			if sh then
				app_cmd(CMD_PASTE)
			elseif ctl then
				app_cmd(CMD_COPY)
			else
				overwrite_mode = not overwrite_mode
			end if
		case K_SPACE
			if ctl andalso sh then
				tip_popup = true : ed_codetip_update()
				if len(tip_text) = 0 then set_status("No parameters to show here")
			elseif ctl then
				ac_start(true)
			else
				return false
			end if
		case else
			return false
		end select
	end with
	ed_codetip_update()
	return true
end function

sub ed_char(byval cp as ulong)
	if not have_doc() then return
	if docs(cur_doc).readonly then plat_beep() : return
	ed_insert(u8_chr(cp), 1)
	'' auto-complete after three letters of a name
	if is_ident_cp(cp) then
		if ac_open orelse auto_complete then ac_start(false)
	else
		if ac_open then ac_close()
	end if
	if cp = asc("(") orelse cp = asc(",") then tip_popup = code_tips
	if cp = asc(")") then tip_popup = false
	ed_codetip_update()
	if len(tip_text) = 0 then tip_popup = false
end sub

'' ------------------------------------------------------------ mouse

function ed_pos_at(byval col as integer, byval row as integer) as TPos
	with docs(cur_doc)
		dim as integer ln = .top + (row - ed_ty)
		if ln < 0 then ln = 0
		if ln >= .nlines then ln = .nlines - 1
		dim as integer c = .leftcol + (col - ed_tx)
		if c < 0 then c = 0
		return doc_clamp(docs(cur_doc), mkpos(ln, c))
	end with
end function

sub ed_mouse(byval ev as integer, byval col as integer, byval row as integer, byval mods as integer)
	if not have_doc() then return
	with docs(cur_doc)
		if ev = MS_UP then drag_select = false : drag_scroll = 0 : return
		if ev = MS_MOVE then
			if drag_scroll = 1 then
				dim as integer track = ed_th - 2
				if track > 0 then
					.top = ((row - ed_ty - 1) * .nlines) \ track
					if .top > .nlines - 1 then .top = .nlines - 1
					if .top < 0 then .top = 0
				end if
				return
			end if
			if drag_select then
				if row < ed_ty andalso .top > 0 then .top -= 1
				if row >= ed_ty + ed_th andalso .top < .nlines - 1 then .top += 1
				.cur = ed_pos_at(col, row)
				.want_col = .cur.col
				ed_ensure_visible()
			end if
			return
		end if
		'' vertical scroll bar on the right edge of the frame
		if col = ed_x + ed_w - 1 andalso row >= ed_ty andalso row < ed_ty + ed_th andalso ev = MS_DOWN then
			if row = ed_ty then
				if .top > 0 then .top -= 1
			elseif row = ed_ty + ed_th - 1 then
				if .top < .nlines - 1 then .top += 1
			else
				drag_scroll = 1
				dim as integer track = ed_th - 2
				if track > 0 then .top = ((row - ed_ty - 1) * .nlines) \ track
				if .top > .nlines - 1 then .top = .nlines - 1
			end if
			return
		end if
		'' horizontal scroll bar on the bottom edge
		dim as integer hs = ed_x + 14, he = ed_x + ed_w - 3
		if row = ed_y + ed_h - 1 andalso col >= hs andalso col <= he andalso ev = MS_DOWN then
			if col = hs then
				.leftcol -= 4
			elseif col = he then
				.leftcol += 4
			else
				.leftcol = ((col - hs - 1) * 200) \ iif(he - hs - 1 > 0, he - hs - 1, 1)
			end if
			if .leftcol < 0 then .leftcol = 0
			return
		end if
		if row < ed_ty orelse row >= ed_ty + ed_th then return
		'' the gutter: a click sets or clears a breakpoint
		if col < ed_tx andalso col > ed_x then
			if ev = MS_DOWN then
				dim as integer ln = .top + (row - ed_ty)
				if ln < .nlines then app_toggle_breakpoint(ln)
			end if
			return
		end if
		ac_close()
		dim as TPos p = ed_pos_at(col, row)
		if ev = MS_DBL then
			dim as integer a, b
			doc_word_at(docs(cur_doc), p, a, b)
			.anchor = mkpos(p.ln, a)
			.cur = mkpos(p.ln, b)
			.want_col = .cur.col
			return
		end if
		if ev = MS_DOWN then
			.cur = p
			if (mods and M_SHIFT) = 0 then .anchor = p
			.want_col = p.col
			drag_select = true
			doc_new_group(docs(cur_doc))
			ed_codetip_update()
		end if
	end with
end sub

sub ed_wheel(byval n as integer)
	if not have_doc() then return
	with docs(cur_doc)
		.top -= n
		if .top > .nlines - 1 then .top = .nlines - 1
		if .top < 0 then .top = 0
	end with
end sub

'' ------------------------------------------------------------ drawing

dim shared ed_kinds() as ubyte
dim shared ed_cps() as ulong
dim shared cell_fg() as ulong
dim shared cell_bg() as ulong
dim shared cell_b() as ubyte

sub ed_draw(byval active as boolean, byval win_no as integer)
	dim as ulong fr = iif(active, th.frame_act, th.frame)
	cfill(ed_x, ed_y, ed_w, ed_h, th.edit_bg)
	cframe(ed_x, ed_y, ed_x + ed_w - 1, ed_y + ed_h - 1, fr, active)
	if not have_doc() then
		ctext(ed_x + 3, ed_y + ed_h \ 2 - 1, "No document open.", th.tk(TK_COMMENT), th.edit_bg)
		ctext(ed_x + 3, ed_y + ed_h \ 2, "F3 opens a file, Ctrl+N starts a new one.", th.tk(TK_COMMENT), th.edit_bg)
		return
	end if
	ed_layout(ed_x, ed_y, ed_w, ed_h)
	doc_states(cur_doc)
	with docs(cur_doc)
		'' title in the top edge, the close box and the window number
		dim as string title = doc_display_name(cur_doc)
		if len(.path) andalso len(title) < ed_w - 20 then
			dim as string full = .path
			if u8_len(full) <= ed_w - 16 then title = full
		end if
		cframe_title(ed_x, ed_x + ed_w - 1, ed_y, title, iif(active, th.frame_act, th.frame), th.edit_bg)
		if active then ctext(ed_x + 2, ed_y, "[" & u8_chr(&h25A0) & "]", fr, th.edit_bg)
		ctext(ed_x + ed_w - 6, ed_y, str(win_no) & "=[" & u8_chr(&h2195) & "]", fr, th.edit_bg)

		dim as TPos sa, sb
		dim as boolean has_sel = ed_has_sel()
		ed_sel_range(sa, sb)
		dim as boolean is_dbg_doc = (dbg_line >= 0) andalso len(.path) andalso lcase(.path) = lcase(dbg_file)
		if ubound(cell_fg) < ed_tw then redim cell_fg(ed_tw + 8) : redim cell_bg(ed_tw + 8) : redim cell_b(ed_tw + 8)

		for r as integer = 0 to ed_th - 1
			dim as integer ln = .top + r
			dim as integer row = ed_ty + r
			'' gutter, from just inside the frame line to the text
			gx_fill(ed_x * CELLW + CELLW \ 2 + 4, row * CELLH, (ed_gw + 1) * CELLW - CELLW \ 2 - 4, CELLH, th.gutter_bg)
			if ln >= .nlines then
				cfill(ed_tx, row, ed_tw, 1, th.edit_bg)
				continue for
			end if
			dim as ubyte mk = .marks(ln)
			if line_numbers then
				dim as string num = str(ln + 1)
				ctext(ed_x + 1 + ed_gw - 1 - len(num), row, num, th.gutter_fg, th.gutter_bg)
			end if
			dim as ulong linebg = th.edit_bg
			if is_dbg_doc andalso ln = dbg_line then
				linebg = th.exec_bg
			elseif (mk and MARK_BREAK) then
				linebg = th.break_bg
			elseif ln = .cur.ln andalso not has_sel andalso active then
				linebg = th.cur_line
			end if
			'' markers: breakpoint, execution point, bookmark, message
			dim as string mark = ""
			dim as ulong mfg = th.gutter_fg
			if is_dbg_doc andalso ln = dbg_line then
				mark = u8_chr(&h25BA) : mfg = &h55FF55
			elseif (mk and MARK_BREAK) then
				mark = u8_chr(&h25CF) : mfg = &hFF5555
			elseif (mk and MARK_ERROR) then
				mark = "!" : mfg = &hFF5555
			elseif (mk and MARK_WARNING) then
				mark = "?" : mfg = &hFFFF55
			elseif (mk and MARK_BOOKMARK) then
				mark = u8_chr(&h25A0) : mfg = &h55FFFF
			end if
			if len(mark) then ctext(ed_x + 1, row, mark, mfg, th.gutter_bg)

			'' colours of each visible cell
			lex_line(.lines(ln), dcache(cur_doc).states(ln), ed_kinds(), ed_cps())
			dim as integer L = u8_len(.lines(ln))
			dim as boolean in_exec = is_dbg_doc andalso ln = dbg_line
			for c as integer = 0 to ed_tw - 1
				dim as integer col = .leftcol + c
				dim as ulong fg, bg = linebg
				dim as ubyte b = 0
				if col < L then
					dim as integer tk = ed_kinds(col)
					fg = th.tk(tk) : b = th.tk_bold(tk)
					if in_exec orelse ((mk and MARK_BREAK) andalso not is_dbg_doc) then fg = iif(in_exec, th.exec_fg, th.break_fg)
				else
					fg = th.tk(TK_TEXT)
				end if
				if has_sel then
					dim as TPos here = mkpos(ln, col)
					if not pos_lt(here, sa) andalso pos_lt(here, sb) then
						bg = th.sel_bg : fg = th.sel_fg
					elseif col >= L andalso ln >= sa.ln andalso ln < sb.ln andalso col = L then
						'' the line end inside the selection
						bg = th.sel_bg
					end if
				end if
				cell_fg(c) = fg : cell_bg(c) = bg : cell_b(c) = b
			next
			'' draw runs of equal colour
			dim as integer c0 = 0
			while c0 < ed_tw
				dim as integer c1 = c0 + 1
				while c1 < ed_tw andalso cell_fg(c1) = cell_fg(c0) andalso cell_bg(c1) = cell_bg(c0) andalso cell_b(c1) = cell_b(c0)
					c1 += 1
				wend
				dim as string seg = ""
				dim as integer a = .leftcol + c0, e = .leftcol + c1
				if a < L then
					dim as integer bi0 = u8_ofs(.lines(ln), a)
					dim as integer bi1 = u8_ofs(.lines(ln), iif(e < L, e, L))
					seg = mid(.lines(ln), bi0 + 1, bi1 - bi0)
				end if
				cfill(ed_tx + c0, row, c1 - c0, 1, cell_bg(c0))
				if len(seg) then ctext(ed_tx + c0, row, seg, cell_fg(c0), cell_bg(c0), GX_OPAQUE or iif(cell_b(c0), GX_BOLD, 0))
				c0 = c1
			wend
			'' a wavy underline under a line with an error
			if (mk and (MARK_ERROR or MARK_WARNING)) andalso L > .leftcol then
				dim as integer x0 = ed_tx * CELLW, y0 = (row + 1) * CELLH - 2
				dim as integer n = (iif(L - .leftcol > ed_tw, ed_tw, L - .leftcol)) * CELLW
				dim as ulong uc = iif(mk and MARK_ERROR, th.err_ul, &hC0A000)
				for x as integer = 0 to n - 1 step 2
					gx_fill(x0 + x, y0 + iif((x \ 2) mod 2, 0, 1), 2, 1, uc)
				next
			end if
		next

		'' caret: an underline in insert mode, a block in overwrite mode
		if active andalso caret_on then
			dim as integer cr = .cur.ln - .top, cc = .cur.col - .leftcol
			if cr >= 0 andalso cr < ed_th andalso cc >= 0 andalso cc < ed_tw then
				dim as integer x = (ed_tx + cc) * CELLW, y = (ed_ty + cr) * CELLH
				if overwrite_mode then
					gx_fill(x, y, CELLW, CELLH, th.tk(TK_TEXT))
					dim as string ch = u8_mid(.lines(.cur.ln), .cur.col, 1)
					if len(ch) then gx_text(x, y, ch, th.edit_bg, th.tk(TK_TEXT), GX_OPAQUE)
				else
					dim as integer t = iif(CELLH >= 24, 3, 2)
					gx_fill(x, y + CELLH - t - 1, CELLW, t, th.tk(TK_TEXT))
				end if
			end if
		end if

		'' frame decorations: line:col and modified mark in the bottom edge
		dim as string where = " " & str(.cur.ln + 1) & ":" & str(.cur.col + 1) & " "
		ctext(ed_x + 2, ed_y + ed_h - 1, where, fr, th.edit_bg)
		if doc_modified(docs(cur_doc)) then ctext(ed_x + 1, ed_y + ed_h - 1, "*", fr, th.edit_bg)
		cvscroll(ed_x + ed_w - 1, ed_ty, ed_th, .top, .nlines + ed_th - 1, ed_th)
		dim as integer hs = ed_x + 14
		if ed_x + ed_w - 2 - hs > 8 then chscroll(hs, ed_y + ed_h - 1, ed_x + ed_w - 2 - hs, .leftcol, 200 + ed_tw, ed_tw)
	end with
end sub

'' the completion list and the code tip pop-up, drawn over everything else
sub ed_draw_popups()
	if not have_doc() then return
	dim as integer cr = docs(cur_doc).cur.ln - docs(cur_doc).top, cc = docs(cur_doc).cur.col - docs(cur_doc).leftcol
	if cr < 0 orelse cr >= ed_th then return
	if ac_open andalso ac_list.n > 0 then
		dim as integer w = 20
		for i as integer = 0 to ac_list.n - 1
			if u8_len(ac_list.items(i)) + 9 > w then w = u8_len(ac_list.items(i)) + 9
		next
		if w > 50 then w = 50
		dim as integer h = iif(ac_list.n < 8, ac_list.n, 8)
		dim as integer x = ed_tx + (ac_col - docs(cur_doc).leftcol), y = ed_ty + cr + 1
		if y + h + 2 > ROWS - 2 then y = ed_ty + cr - h - 2
		if x + w > COLS then x = COLS - w
		if x < 0 then x = 0
		cshadow(x, y, w, h + 2)
		cfill(x, y, w, h + 2, th.menu_bg)
		cframe(x, y, x + w - 1, y + h + 1, th.menu_fg, false)
		lb_keep_visible(ac_list, h)
		for r as integer = 0 to h - 1
			dim as integer i = ac_list.top + r
			if i >= ac_list.n then exit for
			dim as boolean sel = (i = ac_list.sel)
			dim as ulong bg = iif(sel, th.menu_sel_bg, th.menu_bg), fg = iif(sel, th.menu_sel_fg, th.menu_fg)
			cfill(x + 1, y + 1 + r, w - 2, 1, bg)
			dim as string kind_s
			select case ac_list.colors(i)
			case 0 : kind_s = "kw"
			case 1 : kind_s = "cmd"
			case 2 : kind_s = "fn"
			case else : kind_s = ""
			end select
			ctext(x + 2, y + 1 + r, fit(ac_list.items(i), w - 8), fg, bg)
			if len(kind_s) then ctext(x + w - 5, y + 1 + r, kind_s, iif(sel, fg, th.menu_dis), bg)
		next
		if ac_list.n > h then cvscroll(x + w - 1, y + 1, h, ac_list.top, ac_list.n, h)
	end if
	if tip_popup andalso len(tip_text) andalso not ac_open then
		dim as integer w = u8_len(tip_text) + 2
		if w > COLS - 2 then w = COLS - 2
		dim as integer x = ed_tx + cc - 2, y = ed_ty + cr + 1
		if y >= ROWS - 3 then y = ed_ty + cr - 1
		if x + w > COLS then x = COLS - w
		if x < 0 then x = 0
		cfill(x, y, w, 1, th.tip_bg)
		gx_fill(x * CELLW, y * CELLH, w * CELLW, 1, &h000000)
		gx_fill(x * CELLW, (y + 1) * CELLH - 1, w * CELLW, 1, &h000000)
		gx_fill(x * CELLW, y * CELLH, 1, CELLH, &h000000)
		gx_fill((x + w) * CELLW - 1, y * CELLH, 1, CELLH, &h000000)
		dim as string t = fit(tip_text, w - 2)
		ctext(x + 1, y, t, th.tip_fg, th.tip_bg)
		if tip_b > tip_a andalso tip_b <= w - 2 then
			gx_text((x + 1 + tip_a) * CELLW, y * CELLH, u8_mid(tip_text, tip_a, tip_b - tip_a), th.tip_hi, th.tip_bg, GX_OPAQUE or GX_BOLD)
		end if
	end if
end sub
