'' gfx.bi - colours and drawing on the character grid.
''
'' Plankton lays everything out in cells of the Courier font and draws its
'' frames as lines through the middle of the cells.  There are three fixed
'' colour sets and no colour editor: Plankton, Classic (the sixteen text
'' colours throughout) and Daylight (black on white).

#pragma once
#include once "../plat/plat.bi"
#include once "../core/lang.bi"

type Theme
	name as string
	desk as ulong
	as ulong title_top, title_bot, title_fg, title_dim
	as ulong navi_bg, navi_fg, tab_bg, tab_fg, tab_act_bg, tab_act_fg
	as ulong menu_bg, menu_fg, menu_hot, menu_sel_bg, menu_sel_fg, menu_dis
	as ulong tool_bg, tool_fg
	as ulong edit_bg, cur_line, sel_bg, sel_fg
	as ulong gutter_bg, gutter_fg
	tk(TK_COUNT - 1) as ulong
	tk_bold(TK_COUNT - 1) as ubyte
	as ulong frame, frame_act
	as ulong ptab_bg, ptab_fg, pframe_act    '' panel tabs; the active frame of a light panel
	as ulong panel_bg, panel_fg, panel_sel_bg, panel_sel_fg, panel_dim
	as ulong out_bg, out_fg, err_fg, warn_fg, ok_fg
	as ulong dlg_bg, dlg_fg, dlg_frame, dlg_title_bg, dlg_title_fg
	as ulong field_bg, field_fg, field_sel
	as ulong btn_bg, btn_fg, btn_def, btn_hot, btn_focus
	shadow as ulong
	shade as integer               '' how much of what lies under a shadow shows (of 256)
	as ulong status_bg, status_fg, status_key
	as ulong soft_top, soft_bot, soft_fg
	as ulong scroll_bg, scroll_fg, scroll_arrow
	as ulong tip_bg, tip_fg, tip_hi
	as ulong exec_bg, exec_fg, break_bg, break_fg
	as ulong note_top, note_bot, note_fg
	err_ul as ulong
	flat_title as boolean          '' no gradients
	bevel_buttons as boolean       '' raised 3D buttons instead of shadowed blocks
	underline_hot as boolean       '' hot letters underlined rather than coloured
end type

dim shared themes(2) as Theme
dim shared th as Theme
dim shared theme_index as integer

private sub editor_blue(byref t as Theme)
	t.edit_bg = &h0000AA : t.cur_line = &h0000BE
	t.sel_bg = &hAAAAAA : t.sel_fg = &h000000
	t.gutter_bg = &h000088 : t.gutter_fg = &h8C8CD8
	t.tk(TK_TEXT) = &hFFFF55
	t.tk(TK_KEYWORD) = &hFFFFFF : t.tk_bold(TK_KEYWORD) = 1
	t.tk(TK_COMMAND) = &h55FFFF
	t.tk(TK_TYPE) = &h55FF55
	t.tk(TK_CONST) = &hFF55FF
	t.tk(TK_ZUSE) = &hFF7B5C
	t.tk(TK_NUMBER) = &hFFB060
	t.tk(TK_STRING) = &hD2D2D2
	t.tk(TK_COMMENT) = &h9C9CD6
	t.tk(TK_OP) = &hFFFF55
	t.tk(TK_PREPROC) = &h55FFAA
	t.tk(TK_FIELD) = &hFFFFB4
	t.exec_bg = &h00AA00 : t.exec_fg = &hFFFFFF
	t.break_bg = &hAA0000 : t.break_fg = &hFFFFFF
	t.err_ul = &hFF5555
end sub

sub themes_init()
	'' ---------------------------------------------------- Plankton
	with themes(0)
		.name = "Plankton"
		.desk = &h0B2E44
		.title_top = &h0E4C72 : .title_bot = &h1B7FAE : .title_fg = &hFFFFFF : .title_dim = &hB4DCF0
		.navi_bg = &hC8DCE8 : .navi_fg = &h103850 : .tab_bg = &h9DBBCD : .tab_fg = &h103850 : .tab_act_bg = &hFFFFFF : .tab_act_fg = &h0A2A40
		.menu_bg = &hC0C0C0 : .menu_fg = &h000000 : .menu_hot = &hA80000 : .menu_sel_bg = &h0E6A96 : .menu_sel_fg = &hFFFFFF : .menu_dis = &h808080
		.tool_bg = &hD4D0C8 : .tool_fg = &h000000
		editor_blue(themes(0))
		.frame = &h2A4A60 : .frame_act = &hFFFFFF
		.ptab_bg = &h9DBBCD : .ptab_fg = &h103850 : .pframe_act = &h0E6A96
		.panel_bg = &hE6EEF3 : .panel_fg = &h102030 : .panel_sel_bg = &h0E6A96 : .panel_sel_fg = &hFFFFFF : .panel_dim = &h6A8090
		.out_bg = &h00AAAA : .out_fg = &h000000 : .err_fg = &hAA0000 : .warn_fg = &h5A3C00 : .ok_fg = &h004400
		.dlg_bg = &hC0C0C0 : .dlg_fg = &h000000 : .dlg_frame = &hFFFFFF : .dlg_title_bg = &h0E4C72 : .dlg_title_fg = &hFFFFFF
		.field_bg = &h0000AA : .field_fg = &hFFFF55 : .field_sel = &h00AAAA
		.btn_bg = &h00AA00 : .btn_fg = &h000000 : .btn_def = &h55FF55 : .btn_hot = &hFFFF55 : .btn_focus = &hFFFFFF
		.shadow = &h202020
		.shade = 72
		.status_bg = &hC0C0C0 : .status_fg = &h000000 : .status_key = &hA80000
		.soft_top = &h1B7FAE : .soft_bot = &h0E4C72 : .soft_fg = &hFFFFFF
		.scroll_bg = &h00AAAA : .scroll_fg = &h0000AA : .scroll_arrow = &h0000AA
		.tip_bg = &hFFFFE1 : .tip_fg = &h000000 : .tip_hi = &hA80000
		.note_top = &hF2F8FB : .note_bot = &hBFD9E8 : .note_fg = &h0A2A40
		.flat_title = false : .bevel_buttons = false : .underline_hot = false
	end with
	'' ---------------------------------------------------- Classic
	with themes(1)
		.name = "Classic"
		.desk = &h0000AA
		.title_top = &hAAAAAA : .title_bot = &hAAAAAA : .title_fg = &h000000 : .title_dim = &h0000AA
		.navi_bg = &hAAAAAA : .navi_fg = &h000000 : .tab_bg = &h00AAAA : .tab_fg = &h000000 : .tab_act_bg = &hFFFFFF : .tab_act_fg = &h0000AA
		.menu_bg = &hAAAAAA : .menu_fg = &h000000 : .menu_hot = &hAA0000 : .menu_sel_bg = &h00AA00 : .menu_sel_fg = &h000000 : .menu_dis = &h555555
		.tool_bg = &hAAAAAA : .tool_fg = &h000000
		editor_blue(themes(1))
		'' the active window is told by its double line, not a colour
		.frame = &hFFFFFF : .frame_act = &hFFFFFF
		.ptab_bg = &hAAAAAA : .ptab_fg = &h000000 : .pframe_act = &hFFFFFF
		.panel_bg = &h00AAAA : .panel_fg = &h000000 : .panel_sel_bg = &h00AA00 : .panel_sel_fg = &hFFFFFF : .panel_dim = &h004848
		.out_bg = &h00AAAA : .out_fg = &h000000 : .err_fg = &hAA0000 : .warn_fg = &h550000 : .ok_fg = &hFFFFFF
		.dlg_bg = &hAAAAAA : .dlg_fg = &h000000 : .dlg_frame = &hFFFFFF : .dlg_title_bg = &hAAAAAA : .dlg_title_fg = &hFFFFFF
		.field_bg = &h0000AA : .field_fg = &hFFFFFF : .field_sel = &h00AA00
		.btn_bg = &h00AA00 : .btn_fg = &h000000 : .btn_def = &h55FF55 : .btn_hot = &hFFFF55 : .btn_focus = &hFFFFFF
		.shadow = &h000000
		.shade = 64
		.status_bg = &hAAAAAA : .status_fg = &h000000 : .status_key = &hAA0000
		.soft_top = &hAAAAAA : .soft_bot = &hAAAAAA : .soft_fg = &h000000
		.scroll_bg = &h00AAAA : .scroll_fg = &h0000AA : .scroll_arrow = &h0000AA
		.tip_bg = &h00AAAA : .tip_fg = &h000000 : .tip_hi = &hFFFFFF
		.note_top = &hAAAAAA : .note_bot = &hAAAAAA : .note_fg = &h000000
		.flat_title = true : .bevel_buttons = false : .underline_hot = false
	end with
	'' ---------------------------------------------------- Daylight
	with themes(2)
		.name = "Daylight"
		.desk = &hECE9D8
		.title_top = &h0A246A : .title_bot = &h3A6EA5 : .title_fg = &hFFFFFF : .title_dim = &hC6D3F7
		.navi_bg = &hECE9D8 : .navi_fg = &h000000 : .tab_bg = &hDCD8C8 : .tab_fg = &h404040 : .tab_act_bg = &hFFFFFF : .tab_act_fg = &h000000
		.menu_bg = &hF1EFE2 : .menu_fg = &h000000 : .menu_hot = &h000000 : .menu_sel_bg = &h316AC5 : .menu_sel_fg = &hFFFFFF : .menu_dis = &hACA899
		.tool_bg = &hECE9D8 : .tool_fg = &h000000
		.edit_bg = &hFFFFFF : .cur_line = &hE8F2FE : .sel_bg = &h316AC5 : .sel_fg = &hFFFFFF
		.gutter_bg = &hF2F2F2 : .gutter_fg = &h787878
		.tk(TK_TEXT) = &h000000
		.tk(TK_KEYWORD) = &h7F0055 : .tk_bold(TK_KEYWORD) = 1
		.tk(TK_COMMAND) = &h0000C0
		.tk(TK_TYPE) = &h005A32 : .tk_bold(TK_TYPE) = 1
		.tk(TK_CONST) = &h7A007A
		.tk(TK_ZUSE) = &hB00000
		.tk(TK_NUMBER) = &h7F6000
		.tk(TK_STRING) = &h2A00FF
		.tk(TK_COMMENT) = &h3F7F5F
		.tk(TK_OP) = &h000000
		.tk(TK_PREPROC) = &h7F0055
		.tk(TK_FIELD) = &h0000C0
		.exec_bg = &hC6E7B5 : .exec_fg = &h000000
		.break_bg = &hF7C6C6 : .break_fg = &h000000
		.err_ul = &hFF0000
		.frame = &h7F9DB9 : .frame_act = &h316AC5
		.ptab_bg = &hDCD8C8 : .ptab_fg = &h404040 : .pframe_act = &h316AC5
		.panel_bg = &hFFFFFF : .panel_fg = &h000000 : .panel_sel_bg = &h316AC5 : .panel_sel_fg = &hFFFFFF : .panel_dim = &h808080
		.out_bg = &hFFFFFF : .out_fg = &h000000 : .err_fg = &hC00000 : .warn_fg = &h8A6000 : .ok_fg = &h006000
		.dlg_bg = &hECE9D8 : .dlg_fg = &h000000 : .dlg_frame = &h0A246A : .dlg_title_bg = &h0A246A : .dlg_title_fg = &hFFFFFF
		.field_bg = &hFFFFFF : .field_fg = &h000000 : .field_sel = &h316AC5
		.btn_bg = &hECE9D8 : .btn_fg = &h000000 : .btn_def = &h000000 : .btn_hot = &h000000 : .btn_focus = &h316AC5
		.shadow = &hACA899
		.shade = 176
		.status_bg = &hECE9D8 : .status_fg = &h000000 : .status_key = &h0A246A
		.soft_top = &h3A6EA5 : .soft_bot = &h0A246A : .soft_fg = &hFFFFFF
		.scroll_bg = &hEEEDE5 : .scroll_fg = &hC1D2EE : .scroll_arrow = &h4D6185
		.tip_bg = &hFFFFE1 : .tip_fg = &h000000 : .tip_hi = &h0000C0
		.note_top = &hFFFFFF : .note_bot = &hD6DFF7 : .note_fg = &h000000
		.flat_title = false : .bevel_buttons = true : .underline_hot = true
	end with
	th = themes(0)
end sub

sub theme_select(byval i as integer)
	if i < 0 orelse i > 2 then i = 0
	theme_index = i
	th = themes(i)
end sub

'' ------------------------------------------------------------ the grid

dim shared as integer COLS = 80, ROWS = 30

function px(byval col as integer) as integer
	return col * CELLW
end function
function py(byval row as integer) as integer
	return row * CELLH
end function

sub cfill(byval col as integer, byval row as integer, byval w as integer, byval h as integer, byval c as ulong)
	if w <= 0 orelse h <= 0 then return
	gx_fill(col * CELLW, row * CELLH, w * CELLW, h * CELLH, c)
end sub

sub ctext(byval col as integer, byval row as integer, byref s as const string, byval fg as ulong, byval bg as ulong, byval flags as integer = GX_OPAQUE)
	if len(s) = 0 then return
	gx_text(col * CELLW, row * CELLH, s, fg, bg, flags)
end sub

'' text cut or padded to exactly w cells
function fit(byref s as const string, byval w as integer) as string
	if w <= 0 then return ""
	dim as integer n = u8_len(s)
	if n = w then return s
	if n < w then return s & space(w - n)
	if w <= 1 then return u8_mid(s, 0, w)
	return u8_mid(s, 0, w - 1) & u8_chr(&h2026)
end function

'' text with a leading ~ marking its hot letter: "~File", "Save ~as..."
function hot_strip(byref s as const string) as string
	return str_replace(s, "~", "")
end function

function hot_letter(byref s as const string) as string
	dim as integer k = instr(s, "~")
	if k = 0 orelse k = len(s) then return ""
	return ascii_upper(mid(s, k + 1, 1))
end function

'' draw a label with its hot letter picked out
sub ctext_hot(byval col as integer, byval row as integer, byref s as const string, byval fg as ulong, byval hot as ulong, byval bg as ulong)
	dim as integer k = instr(s, "~")
	dim as string plain = hot_strip(s)
	ctext(col, row, plain, fg, bg)
	if k > 0 andalso k < len(s) then
		dim as integer at = u8_cp_of(s, k - 1)
		if th.underline_hot then
			gx_text((col + at) * CELLW, row * CELLH, mid(s, k + 1, 1), fg, bg, GX_ULINE)
		else
			gx_text((col + at) * CELLW, row * CELLH, mid(s, k + 1, 1), hot, bg, GX_OPAQUE)
		end if
	end if
end sub

'' one pixel of line weight per 100 % of scaling, so frames stay visible on
'' high-resolution screens
function lw() as integer
	dim as integer w = SCALE_PCT \ 100
	if w < 1 then w = 1
	return w
end function

sub thick_hline(byval x1 as integer, byval x2 as integer, byval y as integer, byval c as ulong)
	gx_fill(x1, y, x2 - x1 + 1, lw(), c)
end sub
sub thick_vline(byval x as integer, byval y1 as integer, byval y2 as integer, byval c as ulong)
	gx_fill(x, y1, lw(), y2 - y1 + 1, c)
end sub

'' a frame through the middle of the border cells; dbl draws two lines,
'' for the active window
sub cframe(byval c1 as integer, byval r1 as integer, byval c2 as integer, byval r2 as integer, byval c as ulong, byval dbl as boolean)
	dim as integer x1 = c1 * CELLW + CELLW \ 2, x2 = c2 * CELLW + CELLW \ 2
	dim as integer y1 = r1 * CELLH + CELLH \ 2, y2 = r2 * CELLH + CELLH \ 2
	if dbl then
		dim as integer g = iif(CELLW >= 12, 3, 2) * lw() \ 1
		thick_hline(x1 - g, x2 + g, y1 - g, c) : thick_hline(x1 + g, x2 - g, y1 + g, c)
		thick_hline(x1 - g, x2 + g, y2 + g, c) : thick_hline(x1 + g, x2 - g, y2 - g, c)
		thick_vline(x1 - g, y1 - g, y2 + g, c) : thick_vline(x1 + g, y1 + g, y2 - g, c)
		thick_vline(x2 + g, y1 - g, y2 + g, c) : thick_vline(x2 - g, y1 + g, y2 - g, c)
	else
		thick_hline(x1, x2, y1, c) : thick_hline(x1, x2, y2, c)
		thick_vline(x1, y1, y2, c) : thick_vline(x2, y1, y2, c)
	end if
end sub

'' a title sitting on the top line of a frame, centred
sub cframe_title(byval c1 as integer, byval c2 as integer, byval r as integer, byref t as const string, byval fg as ulong, byval bg as ulong)
	dim as string s = " " & t & " "
	dim as integer w = u8_len(s)
	if w > c2 - c1 - 3 then s = fit(s, c2 - c1 - 3) : w = u8_len(s)
	ctext(c1 + (c2 - c1 + 1 - w) \ 2, r, s, fg, bg)
end sub

'' the shadow dialogs and menus cast, two cells right and one down; what
'' lies under it stays readable, only dimmed
sub cshadow(byval col as integer, byval row as integer, byval w as integer, byval h as integer)
	gx_shade((col + w) * CELLW, (row + 1) * CELLH, 2 * CELLW, h * CELLH, th.shade)
	gx_shade((col + 2) * CELLW, (row + h) * CELLH, (w - 2) * CELLW, CELLH, th.shade)
end sub

'' a raised or sunken edge (Daylight colours)
sub bevel(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval sunken as boolean)
	dim as ulong hi = &hFFFFFF, lo = &h808080, dk = &h404040
	if sunken then swap hi, dk
	gx_fill(x, y, w, 1, hi) : gx_fill(x, y, 1, h, hi)
	gx_fill(x, y + h - 1, w, 1, dk) : gx_fill(x + w - 1, y, 1, h, dk)
	gx_fill(x + 1, y + h - 2, w - 2, 1, lo) : gx_fill(x + w - 2, y + 1, 1, h - 2, lo)
end sub

'' the dotted track of a scroll bar, like the shaded character of a text screen
sub scroll_track(byval x as integer, byval y as integer, byval w as integer, byval h as integer)
	gx_fill(x, y, w, h, th.scroll_bg)
	for yy as integer = 0 to h - 1 step 2
		for xx as integer = (yy \ 2) mod 2 to w - 1 step 2
			gx_fill(x + xx, y + yy, 1, 1, th.scroll_fg)
		next
	next
end sub

'' the thumb: a plain block outlined in the track colour, so it stands out
'' from the dotted track rather than reading as a hole in it
sub scroll_thumb(byval x as integer, byval y as integer, byval w as integer, byval h as integer)
	gx_fill(x, y, w, h, th.scroll_fg)
	gx_fill(x + 1, y + 1, w - 2, h - 2, th.scroll_bg)
end sub

'' vertical scroll bar in one column: arrows, track and thumb
sub cvscroll(byval col as integer, byval row as integer, byval h as integer, byval pos_ as integer, byval total as integer, byval page as integer)
	if h < 3 then return
	cfill(col, row, 1, 1, th.scroll_bg)
	cfill(col, row + h - 1, 1, 1, th.scroll_bg)
	ctext(col, row, u8_chr(&h25B2), th.scroll_arrow, th.scroll_bg)
	ctext(col, row + h - 1, u8_chr(&h25BC), th.scroll_arrow, th.scroll_bg)
	dim as integer track = h - 2
	scroll_track(col * CELLW, (row + 1) * CELLH, CELLW, track * CELLH)
	if track < 1 then return
	dim as integer t = 0
	if total > page then
		t = (pos_ * (track - 1)) \ iif(total - page > 0, total - page, 1)
		if t > track - 1 then t = track - 1
		if t < 0 then t = 0
	end if
	scroll_thumb(col * CELLW, (row + 1 + t) * CELLH, CELLW, CELLH)
end sub

sub chscroll(byval col as integer, byval row as integer, byval w as integer, byval pos_ as integer, byval total as integer, byval page as integer)
	if w < 3 then return
	cfill(col, row, 1, 1, th.scroll_bg)
	cfill(col + w - 1, row, 1, 1, th.scroll_bg)
	ctext(col, row, u8_chr(&h25C4), th.scroll_arrow, th.scroll_bg)
	ctext(col + w - 1, row, u8_chr(&h25BA), th.scroll_arrow, th.scroll_bg)
	dim as integer track = w - 2
	'' a whole cell high, like the vertical bar, so the arrows and the
	'' track line up
	dim as integer ty = row * CELLH
	scroll_track((col + 1) * CELLW, ty, track * CELLW, CELLH)
	if track < 1 then return
	dim as integer t = 0
	if total > page then
		t = (pos_ * (track - 1)) \ iif(total - page > 0, total - page, 1)
		if t > track - 1 then t = track - 1
		if t < 0 then t = 0
	end if
	scroll_thumb((col + 1 + t) * CELLW, ty, CELLW, CELLH)
end sub

'' a button: <  OK  > drawn as a block with a shadow, or a bevelled box
sub cbutton(byval col as integer, byval row as integer, byval w as integer, byref label as const string, _
            byval focused as boolean, byval is_default as boolean, byval pressed as boolean)
	dim as string t = hot_strip(label)
	dim as integer tl = u8_len(t)
	dim as integer lc = col + (w - tl) \ 2
	if th.bevel_buttons then
		gx_fill(col * CELLW, row * CELLH, w * CELLW, CELLH, th.btn_bg)
		bevel(col * CELLW, row * CELLH, w * CELLW, CELLH, pressed)
		if is_default then
			gx_fill(col * CELLW, row * CELLH, w * CELLW, 1, &h000000)
			gx_fill(col * CELLW, row * CELLH + CELLH - 1, w * CELLW, 1, &h000000)
		end if
		ctext_hot(lc, row, label, th.btn_fg, th.btn_hot, th.btn_bg)
		if focused then
			for x as integer = col * CELLW + 3 to (col + w) * CELLW - 4 step 2
				gx_fill(x, row * CELLH + 2, 1, 1, &h000000)
				gx_fill(x, row * CELLH + CELLH - 3, 1, 1, &h000000)
			next
		end if
	else
		dim as integer dx = iif(pressed, 1, 0)
		if not pressed then
			cfill(col + w, row, 1, 1, th.shadow)
			gx_fill((col + 1) * CELLW, (row + 1) * CELLH, w * CELLW, CELLH \ 3, th.shadow)
		end if
		cfill(col + dx, row, w, 1, th.btn_bg)
		dim as ulong fg = iif(focused, th.btn_focus, th.btn_fg)
		if is_default andalso not focused then fg = th.btn_def
		ctext_hot(lc + dx, row, label, fg, th.btn_hot, th.btn_bg)
		if focused then
			ctext(col + dx, row, u8_chr(&h25BA), th.btn_focus, th.btn_bg)
			ctext(col + dx + w - 1, row, u8_chr(&h25C4), th.btn_focus, th.btn_bg)
		end if
	end if
end sub
