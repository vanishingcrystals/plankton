'' menu.bi - the pull-down menu bar and the "Options" pop-up.
''
'' Items name a command number; app_cmd() carries it out and
'' app_cmd_state() says whether it is enabled or ticked.

#pragma once
#include once "gfx.bi"

const MI_SEP = 1, MI_CHECK = 2, MI_RADIO = 4

type MenuItem
	text as string           '' with ~ before the hot letter
	keys as string           '' shortcut shown on the right
	cmd as integer
	flags as integer
end type

type Menu
	title as string
	col as integer           '' where it sits on the bar
	first as integer
	count as integer
end type

const MAX_MENUS = 12
const MAX_ITEMS = 220

dim shared menus(MAX_MENUS - 1) as Menu
dim shared nmenus as integer
dim shared mitems(MAX_ITEMS - 1) as MenuItem
dim shared nmitems as integer

dim shared menu_open as integer = -1      '' open menu, -1 none
dim shared menu_sel as integer             '' item index within the open menu
dim shared menu_bar_hot as boolean         '' F10 or Alt pressed: the bar is active
dim shared menu_row as integer = 3         '' where the bar is drawn

'' the Options list (left soft key): a single column of commands
dim shared opt_open as boolean
dim shared opt_items(31) as MenuItem
dim shared opt_n as integer
dim shared opt_sel as integer

declare sub app_cmd(byval cmd as integer)
'' bit 0: enabled, bit 1: checked
declare function app_cmd_state(byval cmd as integer) as integer

sub m_begin(byref title as const string)
	with menus(nmenus)
		.title = title
		.first = nmitems
		.count = 0
	end with
	nmenus += 1
end sub

sub m_item(byref text as const string, byref keys as const string, byval cmd as integer, byval flags as integer = 0)
	if nmitems >= MAX_ITEMS then return
	with mitems(nmitems)
		.text = text : .keys = keys : .cmd = cmd : .flags = flags
	end with
	nmitems += 1
	menus(nmenus - 1).count += 1
end sub

sub m_sep()
	m_item("", "", 0, MI_SEP)
end sub

'' items whose text changes while Plankton runs (recent files, the window
'' list) are made once; this sets the text of one, or hides it when empty
sub m_set_slot(byval cmd as integer, byref text as const string)
	for i as integer = 0 to nmitems - 1
		if mitems(i).cmd = cmd then
			mitems(i).text = text
			if len(text) then mitems(i).flags and= not 8 else mitems(i).flags or= 8
			return
		end if
	next
end sub

sub menus_layout()
	dim as integer c = 1
	for m as integer = 0 to nmenus - 1
		menus(m).col = c
		c += u8_len(hot_strip(menus(m).title)) + 2
	next
end sub

private function item_hidden(byval i as integer) as boolean
	return (mitems(i).flags and 8) <> 0
end function

private function menu_width(byval m as integer) as integer
	dim as integer w = 10
	for i as integer = menus(m).first to menus(m).first + menus(m).count - 1
		if item_hidden(i) then continue for
		dim as integer t = u8_len(hot_strip(mitems(i).text)) + u8_len(mitems(i).keys) + 7
		if t > w then w = t
	next
	return w
end function

private function visible_items(byval m as integer) as integer
	dim as integer n = 0
	for i as integer = menus(m).first to menus(m).first + menus(m).count - 1
		if not item_hidden(i) then n += 1
	next
	return n
end function

sub menubar_draw(byval row as integer)
	menu_row = row
	cfill(0, row, COLS, 1, th.menu_bg)
	for m as integer = 0 to nmenus - 1
		dim as boolean sel = (m = menu_open) orelse (menu_bar_hot andalso menu_open < 0 andalso m = menu_sel)
		dim as ulong bg = iif(sel, th.menu_sel_bg, th.menu_bg)
		dim as ulong fg = iif(sel, th.menu_sel_fg, th.menu_fg)
		cfill(menus(m).col - 1, row, u8_len(hot_strip(menus(m).title)) + 2, 1, bg)
		ctext_hot(menus(m).col, row, menus(m).title, fg, iif(sel, th.menu_sel_fg, th.menu_hot), bg)
	next
end sub

private function sel_ok(byval i as integer) as boolean
	if (mitems(i).flags and MI_SEP) then return false
	return (app_cmd_state(mitems(i).cmd) and 1) <> 0
end function

sub menu_open_at(byval m as integer)
	if m < 0 then m = nmenus - 1
	if m >= nmenus then m = 0
	menu_open = m
	menu_sel = 0
	dim as integer cnt = menus(m).count
	for k as integer = 0 to cnt - 1
		if sel_ok(menus(m).first + k) then menu_sel = k : exit for
	next
	plat_invalidate()
end sub

sub menu_close()
	menu_open = -1
	menu_bar_hot = false
	plat_invalidate()
end sub

sub menu_draw()
	if menu_open < 0 then return
	dim as integer m = menu_open
	dim as integer w = menu_width(m), h = visible_items(m) + 2
	dim as integer x = menus(m).col - 1, y = menu_row + 1
	if x + w > COLS then x = COLS - w
	if x < 0 then x = 0
	cshadow(x, y, w, h)
	cfill(x, y, w, h, th.menu_bg)
	cframe(x, y, x + w - 1, y + h - 1, th.menu_fg, false)
	dim as integer r = y + 1
	for k as integer = 0 to menus(m).count - 1
		dim as integer i = menus(m).first + k
		if item_hidden(i) then continue for
		if (mitems(i).flags and MI_SEP) then
			thick_hline(x * CELLW + CELLW \ 2, (x + w - 1) * CELLW + CELLW \ 2, r * CELLH + CELLH \ 2, th.menu_fg)
		else
			dim as integer st = app_cmd_state(mitems(i).cmd)
			dim as boolean en = (st and 1) <> 0
			dim as boolean sel = (k = menu_sel)
			dim as ulong bg = iif(sel, th.menu_sel_bg, th.menu_bg)
			dim as ulong fg = iif(en, iif(sel, th.menu_sel_fg, th.menu_fg), th.menu_dis)
			cfill(x + 1, r, w - 2, 1, bg)
			if (st and 2) then
				dim as string mark = iif(mitems(i).flags and MI_RADIO, u8_chr(&h2022), u8_chr(&h221A))
				ctext(x + 1, r, mark, fg, bg)
			end if
			if en then
				ctext_hot(x + 2, r, mitems(i).text, fg, iif(sel, th.menu_sel_fg, th.menu_hot), bg)
			else
				ctext(x + 2, r, hot_strip(mitems(i).text), fg, bg)
			end if
			if len(mitems(i).keys) then ctext(x + w - 2 - u8_len(mitems(i).keys), r, mitems(i).keys, fg, bg)
		end if
		r += 1
	next
end sub

'' the item list row of the open menu -> item index, or -1
private function menu_item_at_row(byval r as integer) as integer
	dim as integer m = menu_open, rr = menu_row + 2
	for k as integer = 0 to menus(m).count - 1
		dim as integer i = menus(m).first + k
		if item_hidden(i) then continue for
		if rr = r then return k
		rr += 1
	next
	return -1
end function

private sub menu_choose()
	dim as integer i = menus(menu_open).first + menu_sel
	if not sel_ok(i) then return
	dim as integer cmd = mitems(i).cmd
	menu_close()
	app_cmd(cmd)
end sub

private sub menu_move(byval dir_ as integer)
	dim as integer m = menu_open, n = menus(m).count
	dim as integer k = menu_sel
	for t as integer = 1 to n
		k = (k + dir_ + n) mod n
		dim as integer i = menus(m).first + k
		if not item_hidden(i) andalso (mitems(i).flags and MI_SEP) = 0 then menu_sel = k : exit for
	next
end sub

'' keyboard while the bar or a menu is active; true when used
function menu_key(byval k as integer, byval mods as integer) as boolean
	if menu_open < 0 andalso not menu_bar_hot then return false
	if menu_open < 0 then
		'' the bar is highlighted but nothing is open yet
		select case k
		case K_LEFT : menu_sel = (menu_sel - 1 + nmenus) mod nmenus
		case K_RIGHT : menu_sel = (menu_sel + 1) mod nmenus
		case K_DOWN, K_ENTER : menu_open_at(menu_sel)
		case K_ESC, K_F1 + 9 : menu_close()
		case else
			for m as integer = 0 to nmenus - 1
				if k < 256 andalso hot_letter(menus(m).title) = ascii_upper(chr(k)) then menu_open_at(m) : return true
			next
			menu_close()
		end select
		plat_invalidate()
		return true
	end if
	select case k
	case K_ESC
		menu_close()
	case K_F1 + 9
		menu_close()
	case K_LEFT
		menu_open_at(menu_open - 1)
	case K_RIGHT
		menu_open_at(menu_open + 1)
	case K_UP
		menu_move(-1)
	case K_DOWN
		menu_move(1)
	case K_HOME
		menu_sel = menus(menu_open).count - 1 : menu_move(1)
	case K_END
		menu_sel = 0 : menu_move(-1)
	case K_ENTER
		menu_choose()
		return true
	case else
		if (mods and M_ALT) andalso k < 256 then
			for m as integer = 0 to nmenus - 1
				if hot_letter(menus(m).title) = ascii_upper(chr(k)) then menu_open_at(m) : return true
			next
		end if
		if k < 256 then
			dim as integer m = menu_open
			for kk as integer = 0 to menus(m).count - 1
				dim as integer i = menus(m).first + kk
				if not item_hidden(i) andalso hot_letter(mitems(i).text) = ascii_upper(chr(k)) andalso sel_ok(i) then
					menu_sel = kk
					menu_choose()
					return true
				end if
			next
		end if
	end select
	plat_invalidate()
	return true
end function

'' Alt+letter from anywhere opens the menu with that hot letter
function menu_alt_letter(byval k as integer) as boolean
	if k >= 256 then return false
	for m as integer = 0 to nmenus - 1
		if hot_letter(menus(m).title) = ascii_upper(chr(k)) then
			menu_open_at(m)
			return true
		end if
	next
	return false
end function

function menu_mouse(byval ev as integer, byval col as integer, byval row as integer) as boolean
	'' clicks on the bar
	if row = menu_row andalso (ev = MS_DOWN orelse (ev = MS_MOVE andalso menu_open >= 0)) then
		for m as integer = 0 to nmenus - 1
			dim as integer w = u8_len(hot_strip(menus(m).title)) + 2
			if col >= menus(m).col - 1 andalso col < menus(m).col - 1 + w then
				if ev = MS_DOWN andalso menu_open = m then
					menu_close()
				elseif menu_open <> m then
					menu_open_at(m)
				end if
				return true
			end if
		next
		if ev = MS_DOWN then menu_close()
		return ev = MS_DOWN
	end if
	if menu_open < 0 then return false
	dim as integer m = menu_open
	dim as integer w = menu_width(m)
	dim as integer x = menus(m).col - 1
	if x + w > COLS then x = COLS - w
	if x < 0 then x = 0
	dim as boolean inside = col > x andalso col < x + w - 1
	dim as integer k = iif(inside, menu_item_at_row(row), -1)
	if ev = MS_MOVE then
		if k >= 0 andalso sel_ok(menus(m).first + k) then menu_sel = k : plat_invalidate()
		return true
	end if
	if ev = MS_UP then
		if k >= 0 andalso sel_ok(menus(m).first + k) then
			menu_sel = k
			menu_choose()
		end if
		return true
	end if
	if ev = MS_DOWN then
		if k < 0 andalso not (inside andalso row > menu_row) then menu_close()
		return true
	end if
	return true
end function

'' ------------------------------------------------------------ Options pop-up

sub opt_begin()
	opt_n = 0
	opt_sel = 0
end sub

sub opt_add(byref text as const string, byval cmd as integer)
	if opt_n > 31 then return
	if (app_cmd_state(cmd) and 1) = 0 then return
	opt_items(opt_n).text = text
	opt_items(opt_n).cmd = cmd
	opt_n += 1
end sub

sub opt_show()
	opt_open = opt_n > 0
	plat_invalidate()
end sub

'' drawn above the left soft key
sub opt_draw(byval bottom_row as integer)
	if not opt_open then return
	dim as integer w = 14
	for i as integer = 0 to opt_n - 1
		if u8_len(hot_strip(opt_items(i).text)) + 4 > w then w = u8_len(hot_strip(opt_items(i).text)) + 4
	next
	dim as integer h = opt_n + 2
	dim as integer x = 1, y = bottom_row - h - 1
	if y < 1 then y = 1
	'' it sits on the status line, so only its right side casts a shadow
	gx_shade((x + w) * CELLW, (y + 1) * CELLH, 2 * CELLW, (h - 1) * CELLH, th.shade)
	gx_vgrad(x * CELLW, y * CELLH, w * CELLW, h * CELLH, th.note_top, th.note_bot)
	cframe(x, y, x + w - 1, y + h - 1, th.frame, false)
	for i as integer = 0 to opt_n - 1
		dim as boolean sel = (i = opt_sel)
		if sel then cfill(x + 1, y + 1 + i, w - 2, 1, th.menu_sel_bg)
		ctext(x + 2, y + 1 + i, hot_strip(opt_items(i).text), iif(sel, th.menu_sel_fg, th.note_fg), 0, 0)
	next
end sub

function opt_key(byval k as integer) as boolean
	if not opt_open then return false
	select case k
	case K_UP : opt_sel = (opt_sel - 1 + opt_n) mod opt_n
	case K_DOWN : opt_sel = (opt_sel + 1) mod opt_n
	case K_ENTER, K_F1 + 9
		opt_open = false
		app_cmd(opt_items(opt_sel).cmd)
	case K_ESC
		opt_open = false
	case else
		if k < 256 then
			for i as integer = 0 to opt_n - 1
				if ascii_upper(left(hot_strip(opt_items(i).text), 1)) = ascii_upper(chr(k)) then
					opt_open = false
					app_cmd(opt_items(i).cmd)
					exit for
				end if
			next
		end if
	end select
	plat_invalidate()
	return true
end function

function opt_mouse(byval ev as integer, byval col as integer, byval row as integer, byval bottom_row as integer) as boolean
	if not opt_open then return false
	dim as integer h = opt_n + 2
	dim as integer y = bottom_row - h - 1
	if y < 1 then y = 1
	dim as integer i = row - y - 1
	if ev = MS_MOVE then
		if i >= 0 andalso i < opt_n then opt_sel = i : plat_invalidate()
		return true
	end if
	if ev = MS_DOWN then
		if i >= 0 andalso i < opt_n andalso col < 40 then
			opt_open = false
			app_cmd(opt_items(i).cmd)
		else
			opt_open = false
		end if
		plat_invalidate()
		return true
	end if
	return true
end function
