'' widgets.bi - one-line text fields, list boxes and the dialog engine.
''
'' A dialog is a box of controls placed on the cell grid.  The engine does
'' focus, hot keys, the default button and drawing; what a dialog means is
'' decided by the application in dlg_pressed() and dlg_changed().

#pragma once
#include once "gfx.bi"

dim shared caret_on as boolean = true

'' ------------------------------------------------------------ text field

type TextField
	text as string
	cur as integer           '' caret, in code points
	anchor as integer
	scroll as integer
	password as boolean
end type

sub tf_set(byref f as TextField, byref s as const string)
	f.text = s
	f.cur = u8_len(s)
	f.anchor = 0             '' everything selected, so typing replaces it
	f.scroll = 0
end sub

function tf_has_sel(byref f as TextField) as boolean
	return f.cur <> f.anchor
end function

private sub tf_del_sel(byref f as TextField)
	dim as integer a = f.anchor, b = f.cur
	if a > b then swap a, b
	f.text = u8_mid(f.text, 0, a) & u8_mid(f.text, b)
	f.cur = a : f.anchor = a
end sub

sub tf_insert(byref f as TextField, byref s as const string)
	if tf_has_sel(f) then tf_del_sel(f)
	dim as string t = str_replace(str_replace(s, chr(13), ""), chr(10), " ")
	f.text = u8_mid(f.text, 0, f.cur) & t & u8_mid(f.text, f.cur)
	f.cur += u8_len(t)
	f.anchor = f.cur
end sub

'' returns true when the text changed
function tf_key(byref f as TextField, byval k as integer, byval mods as integer) as boolean
	dim as integer L = u8_len(f.text)
	dim as boolean sh = (mods and M_SHIFT) <> 0
	dim as string before = f.text
	select case k
	case K_LEFT
		if f.cur > 0 then f.cur -= 1
		if (mods and M_CTRL) then
			while f.cur > 0 andalso not is_ident_cp(u8_at(f.text, f.cur - 1)) : f.cur -= 1 : wend
			while f.cur > 0 andalso is_ident_cp(u8_at(f.text, f.cur - 1)) : f.cur -= 1 : wend
		end if
		if not sh then f.anchor = f.cur
	case K_RIGHT
		if f.cur < L then f.cur += 1
		if (mods and M_CTRL) then
			while f.cur < L andalso is_ident_cp(u8_at(f.text, f.cur)) : f.cur += 1 : wend
			while f.cur < L andalso not is_ident_cp(u8_at(f.text, f.cur)) : f.cur += 1 : wend
		end if
		if not sh then f.anchor = f.cur
	case K_HOME
		f.cur = 0 : if not sh then f.anchor = 0
	case K_END
		f.cur = L : if not sh then f.anchor = L
	case K_BACK
		if tf_has_sel(f) then
			tf_del_sel(f)
		elseif f.cur > 0 then
			f.text = u8_mid(f.text, 0, f.cur - 1) & u8_mid(f.text, f.cur)
			f.cur -= 1 : f.anchor = f.cur
		end if
	case K_DEL
		if tf_has_sel(f) then
			if sh then plat_clipboard_set(u8_mid(f.text, iif(f.anchor < f.cur, f.anchor, f.cur), abs(f.cur - f.anchor)))
			tf_del_sel(f)
		elseif f.cur < L then
			f.text = u8_mid(f.text, 0, f.cur) & u8_mid(f.text, f.cur + 1)
		end if
	case K_INS
		if sh then tf_insert(f, plat_clipboard_get())
		if (mods and M_CTRL) andalso tf_has_sel(f) then plat_clipboard_set(u8_mid(f.text, iif(f.anchor < f.cur, f.anchor, f.cur), abs(f.cur - f.anchor)))
	case asc("A")
		if (mods and M_CTRL) then f.anchor = 0 : f.cur = L
	case asc("C"), asc("X")
		if (mods and M_CTRL) andalso tf_has_sel(f) then
			plat_clipboard_set(u8_mid(f.text, iif(f.anchor < f.cur, f.anchor, f.cur), abs(f.cur - f.anchor)))
			if k = asc("X") then tf_del_sel(f)
		end if
	case asc("V")
		if (mods and M_CTRL) then tf_insert(f, plat_clipboard_get())
	end select
	return f.text <> before
end function

sub tf_char(byref f as TextField, byval cp as ulong)
	if cp < 32 then return
	tf_insert(f, u8_chr(cp))
end sub

sub tf_draw(byref f as TextField, byval col as integer, byval row as integer, byval w as integer, byval focused as boolean)
	if f.cur < f.scroll then f.scroll = f.cur
	if f.cur > f.scroll + w - 1 then f.scroll = f.cur - w + 1
	if f.scroll < 0 then f.scroll = 0
	dim as string vis = u8_mid(f.text, f.scroll, w)
	if f.password then vis = string(u8_len(vis), "*")
	cfill(col, row, w, 1, th.field_bg)
	ctext(col, row, vis, th.field_fg, th.field_bg)
	if focused andalso tf_has_sel(f) then
		dim as integer a = f.anchor, b = f.cur
		if a > b then swap a, b
		a = iif(a < f.scroll, f.scroll, a) : b = iif(b > f.scroll + w, f.scroll + w, b)
		if b > a then ctext(col + a - f.scroll, row, u8_mid(f.text, a, b - a), th.field_bg, th.field_sel)
	end if
	if focused andalso caret_on then
		gx_fill((col + f.cur - f.scroll) * CELLW, row * CELLH + CELLH - 2 * lw() - 1, CELLW, 2 * lw(), th.field_fg)
	end if
end sub

sub tf_click(byref f as TextField, byval cell as integer)
	f.cur = f.scroll + cell
	if f.cur > u8_len(f.text) then f.cur = u8_len(f.text)
	if f.cur < 0 then f.cur = 0
	f.anchor = f.cur
end sub

'' ------------------------------------------------------------ list box

type ListBox
	items(any) as string
	tags(any) as integer      '' free use: an index, a line number
	colors(any) as ulong      '' 0: the normal colour
	n as integer
	sel as integer
	top as integer
end type

sub lb_clear(byref l as ListBox)
	l.n = 0 : l.sel = 0 : l.top = 0
end sub

sub lb_add(byref l as ListBox, byref s as const string, byval tag as integer = 0, byval c as ulong = 0)
	if l.n > ubound(l.items) then
		dim as integer cap = iif(ubound(l.items) < 0, 31, (ubound(l.items) + 1) * 2 - 1)
		redim preserve l.items(cap) : redim preserve l.tags(cap) : redim preserve l.colors(cap)
	end if
	l.items(l.n) = s : l.tags(l.n) = tag : l.colors(l.n) = c
	l.n += 1
end sub

sub lb_keep_visible(byref l as ListBox, byval h as integer)
	if l.sel >= l.n then l.sel = l.n - 1
	if l.sel < 0 then l.sel = 0
	if l.sel < l.top then l.top = l.sel
	if l.sel >= l.top + h then l.top = l.sel - h + 1
	if l.top > l.n - h then l.top = l.n - h
	if l.top < 0 then l.top = 0
end sub

'' true when the selection moved
function lb_key(byref l as ListBox, byval k as integer, byval h as integer) as boolean
	dim as integer old = l.sel
	select case k
	case K_UP : l.sel -= 1
	case K_DOWN : l.sel += 1
	case K_PGUP : l.sel -= h - 1
	case K_PGDN : l.sel += h - 1
	case K_HOME : l.sel = 0
	case K_END : l.sel = l.n - 1
	case else : return false
	end select
	lb_keep_visible(l, h)
	return l.sel <> old
end function

'' type-ahead: jump to the next item starting with a letter
function lb_seek(byref l as ListBox, byval cp as ulong, byval h as integer) as boolean
	dim as string c = ascii_upper(u8_chr(cp))
	for k as integer = 1 to l.n
		dim as integer i = (l.sel + k) mod l.n
		dim as string t = ascii_upper(ltrim(hot_strip(l.items(i)), any " +-[]" & u8_chr(&h25BA) & u8_chr(&h25BC)))
		if left(t, len(c)) = c then
			l.sel = i
			lb_keep_visible(l, h)
			return true
		end if
	next
	return false
end function

sub lb_draw(byref l as ListBox, byval col as integer, byval row as integer, byval w as integer, byval h as integer, _
            byval focused as boolean, byval bg as ulong, byval fg as ulong, byval sbg as ulong, byval sfg as ulong)
	if l.top > l.n - h then l.top = l.n - h
	if l.top < 0 then l.top = 0
	dim as boolean bar = l.n > h
	dim as integer tw = iif(bar, w - 1, w)
	for r as integer = 0 to h - 1
		dim as integer i = l.top + r
		dim as ulong b = bg, f = fg
		if i < l.n andalso l.colors(i) then f = l.colors(i)
		dim as boolean ghost = false
		if i = l.sel andalso i < l.n then
			if focused then
				b = sbg : f = sfg
			else
				ghost = true
			end if
		end if
		cfill(col, row + r, tw, 1, b)
		if i < l.n then ctext(col, row + r, fit(" " & l.items(i), tw), f, b)
		'' without the focus the selection is only a dotted outline in the
		'' text colour; the text keeps its own colour
		if ghost then
			dim as integer x0 = col * CELLW, y0 = (row + r) * CELLH, x1 = (col + tw) * CELLW - 1, y1 = y0 + CELLH - 1
			for x as integer = x0 to x1 step 2
				gx_fill(x, y0, 1, 1, fg) : gx_fill(x, y1, 1, 1, fg)
			next
			for y as integer = y0 to y1 step 2
				gx_fill(x0, y, 1, 1, fg) : gx_fill(x1, y, 1, 1, fg)
			next
		end if
	next
	if bar then cvscroll(col + w - 1, row, h, l.top, l.n, h)
end sub

'' ------------------------------------------------------------ dialogs

const CT_LABEL = 1, CT_FIELD = 2, CT_CHECK = 3, CT_RADIO = 4, CT_BUTTON = 5, CT_LIST = 6, CT_TEXT = 7, CT_FRAME = 8

const ID_OK = 1, ID_CANCEL = 2, ID_YES = 3, ID_NO = 4, ID_HELP = 5

type Ctl
	kind as integer
	as integer x, y, w, h
	text as string
	id as integer
	value as integer
	group as integer
	is_default as boolean
	disabled as boolean
	fld as TextField
	lst as ListBox
end type

const MAX_CTL = 40

type Dialog
	kind as integer
	title as string
	as integer x, y, w, h
	ctl(MAX_CTL - 1) as Ctl
	nctl as integer
	focus as integer
	active as boolean
	pressed as integer         '' button drawn pressed while the mouse holds it
	tag as integer
	tag_s as string
end type

declare sub dlg_pressed(byref d as Dialog, byval id as integer)
declare sub dlg_changed(byref d as Dialog, byval index as integer)
declare sub dlg_list_activate(byref d as Dialog, byval index as integer)

sub dlg_begin(byref d as Dialog, byval kind as integer, byref title as const string, byval w as integer, byval h as integer)
	d.kind = kind
	d.title = title
	d.w = w : d.h = h
	d.x = (COLS - w) \ 2
	d.y = (ROWS - h) \ 2 - 1
	if d.y < 1 then d.y = 1
	if d.x < 0 then d.x = 0
	d.nctl = 0
	d.focus = -1
	d.active = true
	d.pressed = -1
	d.tag = 0 : d.tag_s = ""
end sub

function dlg_add(byref d as Dialog, byval kind as integer, byval x as integer, byval y as integer, byval w as integer, _
                 byval h as integer, byref text as const string, byval id as integer = 0) as integer
	if d.nctl >= MAX_CTL then return -1
	with d.ctl(d.nctl)
		.kind = kind : .x = x : .y = y : .w = w : .h = h
		.text = text : .id = id : .value = 0 : .group = 0
		.is_default = false : .disabled = false
		.fld.text = "" : .fld.cur = 0 : .fld.anchor = 0 : .fld.scroll = 0 : .fld.password = false
		lb_clear(.lst)
	end with
	d.nctl += 1
	if d.focus < 0 andalso kind <> CT_LABEL andalso kind <> CT_TEXT andalso kind <> CT_FRAME then d.focus = d.nctl - 1
	return d.nctl - 1
end function

function dlg_button(byref d as Dialog, byval x as integer, byval y as integer, byval w as integer, byref text as const string, _
                    byval id as integer, byval is_default as boolean = false) as integer
	dim as integer i = dlg_add(d, CT_BUTTON, x, y, w, 1, text, id)
	if i >= 0 then d.ctl(i).is_default = is_default
	return i
end function

function dlg_find(byref d as Dialog, byval id as integer) as integer
	for i as integer = 0 to d.nctl - 1
		if d.ctl(i).id = id then return i
	next
	return -1
end function

private function focusable(byref c as Ctl) as boolean
	if c.disabled then return false
	select case c.kind
	case CT_FIELD, CT_CHECK, CT_RADIO, CT_BUTTON, CT_LIST : return true
	end select
	return false
end function

sub dlg_focus_next(byref d as Dialog, byval dir_ as integer)
	if d.nctl = 0 then return
	dim as integer i = d.focus
	for k as integer = 1 to d.nctl
		i = (i + dir_ + d.nctl) mod d.nctl
		if focusable(d.ctl(i)) then
			'' within a radio group only the checked button takes Tab focus
			if d.ctl(i).kind = CT_RADIO andalso d.ctl(i).value = 0 then
				dim as boolean other = false
				for j as integer = 0 to d.nctl - 1
					if j <> i andalso d.ctl(j).kind = CT_RADIO andalso d.ctl(j).group = d.ctl(i).group andalso d.ctl(j).value then other = true
				next
				if other then continue for
			end if
			d.focus = i
			if d.ctl(i).kind = CT_FIELD then d.ctl(i).fld.anchor = 0 : d.ctl(i).fld.cur = u8_len(d.ctl(i).fld.text)
			return
		end if
	next
end sub

private sub radio_set(byref d as Dialog, byval i as integer)
	for j as integer = 0 to d.nctl - 1
		if d.ctl(j).kind = CT_RADIO andalso d.ctl(j).group = d.ctl(i).group then d.ctl(j).value = 0
	next
	d.ctl(i).value = 1
	dlg_changed(d, i)
end sub

private sub activate(byref d as Dialog, byval i as integer)
	if i < 0 orelse i >= d.nctl then return
	with d.ctl(i)
		if .disabled then return
		select case .kind
		case CT_CHECK
			.value = iif(.value, 0, 1)
			dlg_changed(d, i)
		case CT_RADIO
			radio_set(d, i)
		case CT_BUTTON
			dlg_pressed(d, .id)
		end select
	end with
end sub

private function default_button(byref d as Dialog) as integer
	for i as integer = 0 to d.nctl - 1
		if d.ctl(i).kind = CT_BUTTON andalso d.ctl(i).is_default then return i
	next
	return -1
end function

'' the control a label names: the one just after it on the same row, or else
'' the one starting under it on the next row
function label_buddy(byref d as Dialog, byval i as integer) as integer
	dim as integer best = -1
	with d.ctl(i)
		for j as integer = 0 to d.nctl - 1
			if j = i orelse not focusable(d.ctl(j)) then continue for
			if d.ctl(j).y = .y andalso d.ctl(j).x > .x andalso d.ctl(j).x <= .x + .w + 2 then
				if best < 0 orelse d.ctl(best).y <> .y orelse d.ctl(j).x < d.ctl(best).x then best = j
			elseif d.ctl(j).y = .y + 1 andalso abs(d.ctl(j).x - .x) <= 2 then
				if best < 0 then best = j
			end if
		next
	end with
	return best
end function

sub dlg_key(byref d as Dialog, byval k as integer, byval mods as integer)
	dim as integer f = d.focus
	if k = K_ESC then dlg_pressed(d, ID_CANCEL) : return
	if k = K_TAB then dlg_focus_next(d, iif(mods and M_SHIFT, -1, 1)) : return
	if k = K_F1 then dlg_pressed(d, ID_HELP) : return
	'' Alt+letter, or a plain letter when the focus is not in a text field
	if k >= asc("A") andalso k <= asc("Z") andalso (mods and M_CTRL) = 0 then
		dim as boolean typing = f >= 0 andalso (d.ctl(f).kind = CT_FIELD)
		if (mods and M_ALT) orelse not typing then
			for i as integer = 0 to d.nctl - 1
				if hot_letter(d.ctl(i).text) = chr(k) andalso not d.ctl(i).disabled then
					'' a label's hot key moves to the control it names
					dim as integer t = i
					if d.ctl(i).kind = CT_LABEL then t = label_buddy(d, i)
					if t < 0 then return
					if focusable(d.ctl(t)) then d.focus = t
					if d.ctl(t).kind <> CT_FIELD andalso d.ctl(t).kind <> CT_LIST then activate(d, t)
					return
				end if
			next
			if (mods and M_ALT) then return
		end if
	end if
	if f >= 0 then
		with d.ctl(f)
			select case .kind
			case CT_FIELD
				if k = K_ENTER then
					dim as integer b = default_button(d)
					if b >= 0 then activate(d, b)
					return
				end if
				if k = K_UP orelse k = K_DOWN then
					'' a list right after a field moves with the arrows (file dialogs)
					if f + 1 < d.nctl andalso d.ctl(f + 1).kind = CT_LIST then
						if lb_key(d.ctl(f + 1).lst, k, d.ctl(f + 1).h) then dlg_changed(d, f + 1)
					end if
					return
				end if
				if tf_key(.fld, k, mods) then dlg_changed(d, f)
				return
			case CT_LIST
				if k = K_ENTER then dlg_list_activate(d, f) : return
				if lb_key(.lst, k, .h) then dlg_changed(d, f)
				return
			case CT_RADIO
				if k = K_UP orelse k = K_DOWN orelse k = K_LEFT orelse k = K_RIGHT then
					dim as integer dir_ = iif(k = K_UP orelse k = K_LEFT, -1, 1)
					dim as integer j = f
					for n as integer = 1 to d.nctl
						j = (j + dir_ + d.nctl) mod d.nctl
						if d.ctl(j).kind = CT_RADIO andalso d.ctl(j).group = .group andalso not d.ctl(j).disabled then
							d.focus = j
							radio_set(d, j)
							exit for
						end if
					next
					return
				end if
				if k = K_SPACE then activate(d, f) : return
			case CT_CHECK, CT_BUTTON
				if k = K_SPACE then activate(d, f) : return
				if k = K_ENTER andalso .kind = CT_BUTTON then activate(d, f) : return
			end select
		end with
	end if
	if k = K_ENTER then
		dim as integer b = default_button(d)
		if b >= 0 then activate(d, b)
	elseif k = K_LEFT orelse k = K_UP then
		dlg_focus_next(d, -1)
	elseif k = K_RIGHT orelse k = K_DOWN then
		dlg_focus_next(d, 1)
	end if
end sub

sub dlg_char(byref d as Dialog, byval cp as ulong)
	dim as integer f = d.focus
	if f < 0 then return
	if d.ctl(f).kind = CT_FIELD then
		tf_char(d.ctl(f).fld, cp)
		dlg_changed(d, f)
	elseif d.ctl(f).kind = CT_LIST then
		if lb_seek(d.ctl(f).lst, cp, d.ctl(f).h) then dlg_changed(d, f)
	elseif cp = 32 then
		activate(d, f)
	else
		dim as string c = ascii_upper(u8_chr(cp))
		if len(c) = 1 andalso c >= "A" andalso c <= "Z" then dlg_key(d, asc(c), 0)
	end if
end sub

'' which control is under cell (col, row), or -1
function dlg_hit(byref d as Dialog, byval col as integer, byval row as integer) as integer
	dim as integer cx = col - d.x - 1, cy = row - d.y - 1
	for i as integer = d.nctl - 1 to 0 step -1
		with d.ctl(i)
			if cx >= .x andalso cx < .x + .w andalso cy >= .y andalso cy < .y + iif(.h < 1, 1, .h) then return i
		end with
	next
	return -1
end function

sub dlg_mouse(byref d as Dialog, byval ev as integer, byval col as integer, byval row as integer)
	dim as integer i = dlg_hit(d, col, row)
	if ev = MS_UP then
		dim as integer p = d.pressed
		d.pressed = -1
		if p >= 0 andalso p = i then activate(d, i)
		return
	end if
	if ev <> MS_DOWN andalso ev <> MS_DBL then return
	if i < 0 then return
	with d.ctl(i)
		if .disabled then return
		select case .kind
		case CT_BUTTON
			d.focus = i
			d.pressed = i
		case CT_CHECK, CT_RADIO
			d.focus = i
			activate(d, i)
		case CT_FIELD
			d.focus = i
			tf_click(.fld, col - (d.x + 1 + .x))
		case CT_LIST
			d.focus = i
			dim as integer r = row - (d.y + 1 + .y)
			if .lst.n > .h andalso col = d.x + 1 + .x + .w - 1 then
				'' the scroll bar
				if r = 0 then
					.lst.top -= 1
				elseif r = .h - 1 then
					.lst.top += 1
				elseif r < .h \ 2 then
					.lst.top -= .h - 1
				else
					.lst.top += .h - 1
				end if
				if .lst.top < 0 then .lst.top = 0
				if .lst.top > .lst.n - .h then .lst.top = .lst.n - .h
				return
			end if
			if .lst.top + r < .lst.n then
				.lst.sel = .lst.top + r
				dlg_changed(d, i)
				if ev = MS_DBL then dlg_list_activate(d, i)
			end if
		end select
	end with
end sub

sub dlg_draw(byref d as Dialog)
	cshadow(d.x, d.y, d.w, d.h)
	cfill(d.x, d.y, d.w, d.h, th.dlg_bg)
	if th.flat_title then
		cframe(d.x, d.y, d.x + d.w - 1, d.y + d.h - 1, th.dlg_frame, true)
		cframe_title(d.x, d.x + d.w - 1, d.y, d.title, th.dlg_title_fg, th.dlg_bg)
	else
		'' a title band on the top row, between the frame lines
		cframe(d.x, d.y, d.x + d.w - 1, d.y + d.h - 1, th.dlg_frame, false)
		dim as integer bx0 = d.x * CELLW + CELLW \ 2, bx1 = (d.x + d.w - 1) * CELLW + CELLW \ 2 + lw()
		gx_vgrad(bx0, d.y * CELLH + CELLH \ 2, bx1 - bx0, CELLH - CELLH \ 2, th.title_top, th.title_bot)
		gx_vgrad(bx0, d.y * CELLH, bx1 - bx0, CELLH \ 2, th.title_bot, th.title_top)
		ctext(d.x + 1, d.y, fit(d.title, d.w - 2), th.dlg_title_fg, 0, GX_BOLD)
	end if
	dim as integer ox = d.x + 1, oy = d.y + 1
	for i as integer = 0 to d.nctl - 1
		with d.ctl(i)
			dim as boolean foc = (i = d.focus)
			dim as ulong fg = iif(.disabled, th.menu_dis, th.dlg_fg)
			select case .kind
			case CT_FRAME
				cframe(ox + .x, oy + .y, ox + .x + .w - 1, oy + .y + .h - 1, th.dlg_fg, false)
				if len(.text) then ctext(ox + .x + 2, oy + .y, " " & .text & " ", th.dlg_fg, th.dlg_bg)
			case CT_LABEL
				'' a label no cells wide only carries a value for the dialog
				if .w > 0 then ctext_hot(ox + .x, oy + .y, .text, fg, th.menu_hot, th.dlg_bg)
			case CT_TEXT
				'' several lines separated by LF
				dim as string ls()
				dim as integer n
				split_lines(.text, ls(), n)
				for r as integer = 0 to iif(n < .h, n, .h) - 1
					ctext(ox + .x, oy + .y + r, fit(ls(r), .w), fg, th.dlg_bg)
				next
			case CT_FIELD
				tf_draw(.fld, ox + .x, oy + .y, .w, foc)
				if foc then ctext(ox + .x + .w, oy + .y, u8_chr(&h25C4), th.dlg_fg, th.dlg_bg)
			case CT_CHECK
				dim as string box_ = "[" & iif(.value, "X", " ") & "] "
				ctext(ox + .x, oy + .y, box_, iif(foc, th.menu_sel_bg, fg), th.dlg_bg)
				ctext_hot(ox + .x + 4, oy + .y, .text, fg, th.menu_hot, th.dlg_bg)
			case CT_RADIO
				dim as string box_ = "(" & iif(.value, u8_chr(&h2022), " ") & ") "
				ctext(ox + .x, oy + .y, box_, iif(foc, th.menu_sel_bg, fg), th.dlg_bg)
				ctext_hot(ox + .x + 4, oy + .y, .text, fg, th.menu_hot, th.dlg_bg)
			case CT_BUTTON
				cbutton(ox + .x, oy + .y, .w, .text, foc, .is_default, d.pressed = i)
			case CT_LIST
				lb_draw(.lst, ox + .x, oy + .y, .w, .h, foc, th.field_bg, th.field_fg, th.menu_sel_bg, th.menu_sel_fg)
			end select
		end with
	next
end sub

'' make the box just tall enough for its controls (one free row under the
'' lowest, then the frame) and centre it again
sub dlg_fit(byref d as Dialog)
	dim as integer bottom = 0
	for i as integer = 0 to d.nctl - 1
		dim as integer e = d.ctl(i).y + iif(d.ctl(i).h < 1, 1, d.ctl(i).h)
		if e > bottom then bottom = e
	next
	d.h = bottom + 3
	d.y = (ROWS - d.h) \ 2 - 1
	if d.y < 1 then d.y = 1
end sub

function dlg_field(byref d as Dialog, byval index as integer) as string
	if index < 0 orelse index >= d.nctl then return ""
	return d.ctl(index).fld.text
end function
