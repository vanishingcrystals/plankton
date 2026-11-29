'' help.bi - the help window.
''
'' Help comes from docs\plankton.hlp, which tools\mkhelp.py builds out of the
'' kalkulBASIC manual, the command reference, the runtime notes and the
'' Plankton guide.  Links are highlighted; Tab moves between them, Enter
'' follows one, Alt+F1 goes back,
'' Shift+F1 shows the index and F1 on a word in the editor looks it up.
''
'' File format: lines "@topic id", "@title text", "@keys A|B", then the
'' body.  In the body {text|id} is a link, `x` is code, a line starting
'' with # is a heading and a line starting with a tab is program text.

#pragma once
#include once "state.bi"

type HelpTopic
	id as string
	title as string
	first as integer
	count as integer
end type

dim shared help_topics(any) as HelpTopic
dim shared nhelp as integer
dim shared help_lines(any) as string
dim shared nhelp_lines as integer
dim shared help_ids as StrMap         '' upper id -> topic
dim shared help_keys as StrMap        '' upper key word -> topic

dim shared help_open as boolean
dim shared help_index_mode as boolean
dim shared help_topic as integer
dim shared help_top as integer
dim shared help_link as integer = -1  '' selected link, counted through the topic
dim shared help_hist(31) as integer
dim shared help_hist_top(31) as integer
dim shared help_nhist as integer
dim shared help_toc as ListBox
dim shared as integer hw_x, hw_y, hw_w, hw_h

sub help_load(byref path as const string)
	dim as string text
	nhelp = 0 : nhelp_lines = 0
	smap_init(help_ids, 512) : smap_init(help_keys, 1024)
	if not plat_read_file(path, text) then return
	dim as string ls()
	dim as integer n
	split_lines(text, ls(), n)
	redim help_lines(n)
	redim help_topics(255)
	for i as integer = 0 to n - 1
		dim as string l = ls(i)
		if left(l, 7) = "@topic " then
			if nhelp > ubound(help_topics) then redim preserve help_topics(nhelp * 2)
			help_topics(nhelp).id = mid(l, 8)
			help_topics(nhelp).title = mid(l, 8)
			help_topics(nhelp).first = nhelp_lines
			help_topics(nhelp).count = 0
			smap_put(help_ids, ascii_upper(mid(l, 8)), nhelp)
			nhelp += 1
		elseif left(l, 7) = "@title " andalso nhelp > 0 then
			help_topics(nhelp - 1).title = mid(l, 8)
		elseif left(l, 6) = "@keys " andalso nhelp > 0 then
			dim as string ks = mid(l, 7) & "|"
			dim as integer p = 1
			do
				dim as integer k = instr(p, ks, "|")
				if k = 0 then exit do
				dim as string w = ascii_upper(mid(ks, p, k - p))
				if len(w) andalso smap_get(help_keys, w) < 0 then smap_put(help_keys, w, nhelp - 1)
				p = k + 1
			loop
		elseif nhelp > 0 then
			help_lines(nhelp_lines) = l
			nhelp_lines += 1
			help_topics(nhelp - 1).count += 1
		end if
	next
	lb_clear(help_toc)
	'' the index: every topic by title, sorted
	dim as integer order(any)
	redim order(nhelp)
	for i as integer = 0 to nhelp - 1
		order(i) = i
	next
	for i as integer = 1 to nhelp - 1
		dim as integer j = i
		while j > 0 andalso ascii_upper(help_topics(order(j - 1)).title) > ascii_upper(help_topics(order(j)).title)
			swap order(j - 1), order(j)
			j -= 1
		wend
	next
	for i as integer = 0 to nhelp - 1
		lb_add(help_toc, help_topics(order(i)).title, order(i))
	next
end sub

function help_find(byref word as const string) as integer
	dim as string u = ascii_upper(str_trim(word))
	if len(u) = 0 then return -1
	dim as integer t = smap_get(help_keys, u)
	if t >= 0 then return t
	t = smap_get(help_ids, u)
	if t >= 0 then return t
	if right(u, 1) = "$" then return help_find(left(u, len(u) - 1))
	return -1
end function

sub help_show(byval t as integer)
	if nhelp = 0 then
		set_status("The help file " & path_short(path_help, 40) & " is missing")
		return
	end if
	if t < 0 orelse t >= nhelp then t = 0
	if help_open andalso not help_index_mode andalso help_topic <> t then
		if help_nhist = 32 then
			for i as integer = 1 to 31
				help_hist(i - 1) = help_hist(i) : help_hist_top(i - 1) = help_hist_top(i)
			next
			help_nhist = 31
		end if
		help_hist(help_nhist) = help_topic
		help_hist_top(help_nhist) = help_top
		help_nhist += 1
	end if
	help_open = true
	help_index_mode = false
	help_topic = t
	help_top = 0
	help_link = -1
	plat_invalidate()
end sub

sub help_show_index()
	if nhelp = 0 then help_show(0) : return
	help_open = true
	help_index_mode = true
	plat_invalidate()
end sub

sub help_back()
	if help_nhist = 0 then help_open = false : return
	help_nhist -= 1
	help_topic = help_hist(help_nhist)
	help_top = help_hist_top(help_nhist)
	help_index_mode = false
	help_link = -1
end sub

'' the links of the current topic, in reading order
type HelpLink
	ln as integer
	col as integer
	length as integer
	target as string
end type
dim shared hlinks(any) as HelpLink
dim shared nhlinks as integer

'' one body line rendered: plain text, and a colour class per cell
'' (0 text, 1 link, 2 code, 3 heading)
private sub help_render_line(byref src as const string, byref out_ as string, hcls() as ubyte, byval ln as integer, byval collect as boolean)
	out_ = ""
	dim as integer n = 0
	dim as string s = src
	dim as ubyte base_cls = 0
	if left(s, 1) = "#" then
		base_cls = 3
		s = ltrim(s, "#")
		s = ltrim(s)
	elseif left(s, 1) = chr(9) then
		base_cls = 2
		s = "    " & mid(s, 2)
	end if
	if ubound(hcls) < len(s) + 2 then redim hcls(len(s) + 16)
	dim as integer i = 0
	dim as boolean in_code = false
	while i < len(s)
		dim as ubyte c = s[i]
		if base_cls <> 2 andalso c = asc("{") then
			dim as integer bar = instr(i + 2, s, "|"), close_ = instr(i + 2, s, "}")
			if bar andalso close_ > bar then
				dim as string lbl = mid(s, i + 2, bar - i - 2)
				dim as string target = mid(s, bar + 1, close_ - bar - 1)
				if collect then
					if nhlinks > ubound(hlinks) then redim preserve hlinks(nhlinks * 2 + 16)
					hlinks(nhlinks).ln = ln : hlinks(nhlinks).col = n
					hlinks(nhlinks).length = u8_len(lbl) : hlinks(nhlinks).target = target
					nhlinks += 1
				end if
				out_ &= lbl
				for k as integer = 1 to u8_len(lbl)
					hcls(n) = 1 : n += 1
				next
				i = close_
				continue while
			end if
		end if
		if base_cls <> 2 andalso c = asc("`") then
			in_code = not in_code
			i += 1
			continue while
		end if
		'' copy one code point
		dim as integer j = i
		dim as ulong cp = u8_next(s, j)
		out_ &= mid(s, i + 1, j - i)
		hcls(n) = iif(in_code, 2, base_cls)
		n += 1
		i = j
	wend
end sub

sub help_collect_links()
	nhlinks = 0
	dim as string o
	dim as ubyte hcls()
	with help_topics(help_topic)
		for l as integer = 0 to .count - 1
			help_render_line(help_lines(.first + l), o, hcls(), l, true)
		next
	end with
end sub

sub help_draw()
	if not help_open then return
	hw_x = 2 : hw_y = 4 : hw_w = COLS - 4 : hw_h = ROWS - 7    '' under the menu bar
	if hw_w < 30 orelse hw_h < 6 then return
	cshadow(hw_x, hw_y, hw_w, hw_h)
	cfill(hw_x, hw_y, hw_w, hw_h, th.out_bg)
	cframe(hw_x, hw_y, hw_x + hw_w - 1, hw_y + hw_h - 1, th.frame_act, true)
	dim as integer ix = hw_x + 2, iy = hw_y + 1, iw = hw_w - 4, ih = hw_h - 2
	if help_index_mode then
		cframe_title(hw_x, hw_x + hw_w - 1, hw_y, "Help Index", th.frame_act, th.out_bg)
		lb_draw(help_toc, ix, iy, iw, ih, true, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
		ctext(hw_x + 2, hw_y + hw_h - 1, " Type to search  Enter: show  Esc: close ", th.frame_act, th.out_bg)
		return
	end if
	help_collect_links()
	with help_topics(help_topic)
		cframe_title(hw_x, hw_x + hw_w - 1, hw_y, "Help: " & .title, th.frame_act, th.out_bg)
		if help_top > .count - ih then help_top = .count - ih
		if help_top < 0 then help_top = 0
		dim as string o
		dim as ubyte hcls()
		for r as integer = 0 to ih - 1
			dim as integer l = help_top + r
			if l >= .count then exit for
			help_render_line(help_lines(.first + l), o, hcls(), l, false)
			dim as integer n = u8_len(o)
			if n > iw then n = iw
			'' draw runs of one class
			dim as integer a = 0
			while a < n
				dim as integer b = a + 1
				while b < n andalso hcls(b) = hcls(a) : b += 1 : wend
				dim as ulong fg = th.out_fg, bg = th.out_bg
				dim as integer fl = GX_OPAQUE
				select case hcls(a)
				case 1 : fg = iif(th.out_bg = &hFFFFFF, &h0000C0, &hFFFF55)
				case 2 : fg = iif(th.out_bg = &hFFFFFF, &h7F0055, &h0000AA)
				case 3 : fl or= GX_BOLD : fg = iif(th.out_bg = &hFFFFFF, &h0A246A, &hFFFFFF)
				end select
				ctext(ix + a, iy + r, u8_mid(o, a, b - a), fg, bg, fl)
				a = b
			wend
		next
		'' the selected link stands out
		if help_link >= 0 andalso help_link < nhlinks then
			with hlinks(help_link)
				dim as integer r = .ln - help_top
				if r >= 0 andalso r < ih then
					help_render_line(help_lines(help_topics(help_topic).first + .ln), o, hcls(), .ln, false)
					ctext(ix + .col, iy + r, u8_mid(o, .col, .length), th.panel_sel_fg, th.panel_sel_bg)
				end if
			end with
		end if
		cvscroll(hw_x + hw_w - 1, iy, ih, help_top, .count, ih)
	end with
	ctext(hw_x + 2, hw_y + hw_h - 1, " Tab: next link  Enter: follow  Alt+F1: back  Shift+F1: index  Esc: close ", th.frame_act, th.out_bg)
end sub

sub help_follow()
	if help_link < 0 orelse help_link >= nhlinks then return
	dim as string t = hlinks(help_link).target
	dim as integer k = smap_get(help_ids, ascii_upper(t))
	if k < 0 then k = help_find(t)
	if k >= 0 then
		help_show(k)
	else
		set_status("No help topic " & t)
	end if
end sub

function help_keydown(byval k as integer, byval mods as integer) as boolean
	if not help_open then return false
	dim as integer ih = hw_h - 2
	if help_index_mode then
		select case k
		case K_ESC : help_open = false
		case K_ENTER : help_show(help_toc.tags(help_toc.sel))
		case else : lb_key(help_toc, k, ih)
		end select
		plat_invalidate()
		return true
	end if
	select case k
	case K_ESC : help_open = false
	case K_UP : help_top -= 1
	case K_DOWN : help_top += 1
	case K_PGUP : help_top -= ih - 1
	case K_PGDN : help_top += ih - 1
	case K_HOME : help_top = 0
	case K_END : help_top = help_topics(help_topic).count
	case K_TAB
		help_collect_links()
		if nhlinks then
			if (mods and M_SHIFT) then
				help_link -= 1
				if help_link < 0 then help_link = nhlinks - 1
			else
				help_link += 1
				if help_link >= nhlinks then help_link = 0
			end if
			dim as integer l = hlinks(help_link).ln
			if l < help_top orelse l >= help_top + ih then help_top = l - ih \ 3
		end if
	case K_ENTER : help_follow()
	case K_BACK : help_back()
	case K_F1
		if (mods and M_ALT) then
			help_back()
		elseif (mods and M_SHIFT) then
			help_show_index()
		else
			dim as integer t = smap_get(help_ids, "PLANKTON-HELP")
			if t >= 0 then help_show(t)
		end if
	end select
	if help_top < 0 then help_top = 0
	plat_invalidate()
	return true
end function

sub help_char(byval cp as ulong)
	if help_open andalso help_index_mode then lb_seek(help_toc, cp, hw_h - 2)
end sub

function help_mouse(byval ev as integer, byval col as integer, byval row as integer) as boolean
	if not help_open then return false
	if col < hw_x orelse col >= hw_x + hw_w orelse row < hw_y orelse row >= hw_y + hw_h then
		if ev = MS_DOWN then help_open = false
		return true
	end if
	dim as integer ix = hw_x + 2, iy = hw_y + 1, ih = hw_h - 2
	if help_index_mode then
		if ev = MS_DOWN orelse ev = MS_DBL then
			dim as integer i = help_toc.top + (row - iy)
			if i >= 0 andalso i < help_toc.n then help_toc.sel = i
			if ev = MS_DBL then help_show(help_toc.tags(help_toc.sel))
		end if
		return true
	end if
	if ev = MS_DOWN orelse ev = MS_DBL then
		if col = hw_x + hw_w - 1 then
			if row < iy + ih \ 2 then help_top -= ih - 1 else help_top += ih - 1
			if help_top < 0 then help_top = 0
			return true
		end if
		help_collect_links()
		dim as integer l = help_top + (row - iy), c = col - ix
		for i as integer = 0 to nhlinks - 1
			if hlinks(i).ln = l andalso c >= hlinks(i).col andalso c < hlinks(i).col + hlinks(i).length then
				help_link = i
				help_follow()
				return true
			end if
		next
	end if
	return true
end function

sub help_wheel(byval n as integer)
	if help_index_mode then
		help_toc.top -= n
		if help_toc.top < 0 then help_toc.top = 0
	else
		help_top -= n
		if help_top < 0 then help_top = 0
	end if
end sub
