'' panels.bi - the side window (Project, Outline) and the message window
'' (Messages, Build log, Debug, GDB) under the editor.

#pragma once
#include once "editor.bi"

const ST_PROJECT = 0, ST_OUTLINE = 1
const BT_MESSAGES = 0, BT_BUILD = 1, BT_DEBUG = 2, BT_GDB = 3

dim shared as integer sp_x, sp_y, sp_w, sp_h          '' side window frame
dim shared as integer bp_x, bp_y, bp_w, bp_h          '' bottom window frame
dim shared side_tab as integer = ST_PROJECT
dim shared bottom_tab as integer = BT_MESSAGES
dim shared side_list as ListBox
dim shared msg_list as ListBox
dim shared log_list as ListBox
dim shared stack_list as ListBox
dim shared var_list as ListBox
dim shared gdb_list as ListBox
dim shared gdb_field as TextField
dim shared debug_pane as integer          '' 0 stack, 1 variables (which list has the keys)
dim shared gdb_input_focus as boolean

'' what an item of the side list stands for
const SI_NONE = 0, SI_SOURCE = 1, SI_DOC = 2, SI_LINE = 3, SI_OPENDOC = 4, SI_INCLUDE = 5
dim shared side_kind(any) as integer
dim shared side_path(any) as string
dim shared side_line(any) as integer

declare sub app_open_file(byref path as const string, byval ln as integer = -1)
declare sub app_jump_message(byval i as integer)
declare sub app_gdb_console(byref cmd as const string)
declare sub app_frame_select(byval i as integer)

private sub side_add(byref text as const string, byval kind as integer, byref path as const string, byval ln as integer, byval c as ulong = 0)
	lb_add(side_list, text, side_list.n, c)
	dim as integer i = side_list.n - 1
	if i > ubound(side_kind) then
		redim preserve side_kind(i * 2 + 16) : redim preserve side_path(i * 2 + 16) : redim preserve side_line(i * 2 + 16)
	end if
	side_kind(i) = kind : side_path(i) = path : side_line(i) = ln
end sub

sub side_rebuild()
	dim as integer keep_sel = side_list.sel, keep_top = side_list.top
	lb_clear(side_list)
	if side_tab = ST_PROJECT then
		if proj.isopen then
			side_add(u8_chr(&h25BC) & " " & proj.name, SI_NONE, "", -1, th.panel_fg)
			side_add("  " & u8_chr(&h25BC) & " Sources", SI_NONE, "", -1)
			for i as integer = 0 to proj.nsources - 1
				dim as string full = proj_source_full(proj, i)
				dim as string mark = iif(i = 0, u8_chr(&h25BA), " ")
				dim as string open_ = iif(find_doc(full) >= 0, "", "")
				side_add("    " & mark & " " & proj.sources(i), SI_SOURCE, full, -1, iif(plat_exists(full), 0, th.err_fg))
			next
			if proj.nincludes then
				side_add("  " & u8_chr(&h25BC) & " Include paths", SI_NONE, "", -1)
				for i as integer = 0 to proj.nincludes - 1
					side_add("      " & proj.includes(i), SI_INCLUDE, path_join(proj.folder, proj.includes(i)), -1)
				next
			end if
			if proj.ndocs then
				side_add("  " & u8_chr(&h25BC) & " Documents", SI_NONE, "", -1)
				for i as integer = 0 to proj.ndocs - 1
					side_add("      " & proj.docs(i), SI_DOC, path_join(proj.folder, proj.docs(i)), -1)
				next
			end if
			side_add("  " & u8_chr(&h25BC) & " Output", SI_NONE, "", -1)
			side_add("      bin\" & proj_cfg_dir(proj) & "\" & proj.target, SI_NONE, "", -1, th.panel_dim)
		else
			side_add("No project open", SI_NONE, "", -1, th.panel_dim)
			side_add("", SI_NONE, "", -1)
			side_add(u8_chr(&h25BC) & " Open documents", SI_NONE, "", -1)
			for i as integer = 0 to ndocs - 1
				side_add("    " & doc_display_name(i) & iif(doc_modified(docs(i)), " *", ""), SI_OPENDOC, docs(i).path, i)
			next
		end if
	else
		if have_doc() then
			doc_outline(cur_doc)
			with dcache(cur_doc).ol
				dim as integer count = 0
				for i as integer = 0 to .n - 1
					dim as OutlineItem it = .items(i)
					if it.kind = OL_DIM then continue for
					dim as string t
					dim as ulong c = 0
					select case it.kind
					case OL_TYPE : t = u8_chr(&h25A0) & " " & it.name : c = th.tk(TK_TYPE)
					case OL_METHOD, OL_DECLARE, OL_DTOR : t = "    " & it.name & "()"
					case OL_SUB : t = "S " & it.name
					case OL_FUNCTION : t = "F " & it.name
					case OL_PLAN : t = "P " & it.name
					case OL_ENUM : t = "E " & it.name
					case OL_CONST, OL_LIT : t = "K " & it.name
					case OL_SHARED : t = "V " & it.name
					end select
					if (it.kind = OL_METHOD orelse it.kind = OL_DECLARE orelse it.kind = OL_DTOR) = false andalso it.kind <> OL_TYPE then c = 0
					side_add(t, SI_LINE, it.file, it.ln, iif(th.panel_bg = &hFFFFFF orelse th.panel_bg = &hE6EEF3, 0, c))
					count += 1
				next
				if count = 0 then side_add("(no declarations)", SI_NONE, "", -1, th.panel_dim)
			end with
		else
			side_add("(no document)", SI_NONE, "", -1, th.panel_dim)
		end if
	end if
	side_list.sel = keep_sel : side_list.top = keep_top
end sub

sub side_activate()
	dim as integer i = side_list.sel
	if i < 0 orelse i >= side_list.n then return
	select case side_kind(i)
	case SI_SOURCE, SI_DOC
		app_open_file(side_path(i))
	case SI_OPENDOC
		cur_doc = side_line(i)
	case SI_LINE
		if len(side_path(i)) = 0 orelse (have_doc() andalso lcase(side_path(i)) = lcase(docs(cur_doc).path)) then
			ed_goto(side_line(i), 0)
			focus = FOCUS_EDITOR
		else
			app_open_file(side_path(i), side_line(i))
		end if
	end select
	plat_invalidate()
end sub

sub msgs_rebuild()
	lb_clear(msg_list)
	for i as integer = 0 to nmsgs - 1
		with msgs(i)
			dim as string where_ = ""
			if len(.file) then where_ = path_file(.file) & iif(.ln > 0, "(" & .ln & ")", "") & " "
			dim as ulong c = 0
			select case .kind
			case "error", "panic", "leave" : c = th.err_fg
			case "warning" : c = th.warn_fg
			case "ok" : c = th.ok_fg
			end select
			dim as string k = .kind
			if k = "ok" orelse k = "info" then k = "" else k = ucase(left(k, 1)) & mid(k, 2) & ": "
			lb_add(msg_list, where_ & k & .text, i, c)
		end with
	next
	if msg_list.n then msg_list.sel = 0
end sub

sub log_sync()
	for i as integer = log_list.n to nbuild_log - 1
		lb_add(log_list, build_log(i), i)
	next
	log_list.sel = log_list.n - 1
end sub

function panel_tabs(byval x as integer, byval y as integer, byref labels as const string, byval act as integer, byval active as boolean) as integer
	'' tabs written into the top edge of a frame: | Project | Outline |
	dim as integer c = x + 2, i = 0, p = 1
	do
		dim as integer k = instr(p, labels, "|")
		dim as string t = iif(k, mid(labels, p, k - p), mid(labels, p))
		dim as boolean sel = (i = act)
		dim as ulong bg = iif(sel, iif(active, th.menu_sel_bg, th.tab_act_bg), th.ptab_bg)
		dim as ulong fg = iif(sel, iif(active, th.menu_sel_fg, th.tab_act_fg), th.ptab_fg)
		ctext(c, y, " " & t & " ", fg, bg)
		c += u8_len(t) + 3
		i += 1
		if k = 0 then exit do
		p = k + 1
	loop
	return c
end function

'' which tab of a tab row was clicked; -1 none
function panel_tab_hit(byval x as integer, byref labels as const string, byval col as integer) as integer
	dim as integer c = x + 2, i = 0, p = 1
	do
		dim as integer k = instr(p, labels, "|")
		dim as string t = iif(k, mid(labels, p, k - p), mid(labels, p))
		if col >= c andalso col < c + u8_len(t) + 2 then return i
		c += u8_len(t) + 3
		i += 1
		if k = 0 then exit do
		p = k + 1
	loop
	return -1
end function

const SIDE_TABS = "Project|Outline"
const BOTTOM_TABS = "Messages|Build|Debug|GDB"

sub side_draw(byval active as boolean)
	cfill(sp_x, sp_y, sp_w, sp_h, th.panel_bg)
	cframe(sp_x, sp_y, sp_x + sp_w - 1, sp_y + sp_h - 1, iif(active, th.pframe_act, th.frame), active)
	panel_tabs(sp_x, sp_y, SIDE_TABS, side_tab, active)
	lb_draw(side_list, sp_x + 1, sp_y + 1, sp_w - 2, sp_h - 2, active, th.panel_bg, th.panel_fg, th.panel_sel_bg, th.panel_sel_fg)
end sub

sub bottom_draw(byval active as boolean)
	cfill(bp_x, bp_y, bp_w, bp_h, th.out_bg)
	cframe(bp_x, bp_y, bp_x + bp_w - 1, bp_y + bp_h - 1, iif(active, th.frame_act, th.frame), active)
	dim as integer e = panel_tabs(bp_x, bp_y, BOTTOM_TABS, bottom_tab, active)
	dim as integer ix = bp_x + 1, iy = bp_y + 1, iw = bp_w - 2, ih = bp_h - 2
	select case bottom_tab
	case BT_MESSAGES
		if msg_list.n = 0 then
			ctext(ix + 1, iy, "No messages.", th.out_fg, th.out_bg)
		else
			lb_draw(msg_list, ix, iy, iw, ih, active, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
		end if
	case BT_BUILD
		lb_draw(log_list, ix, iy, iw, ih, active, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
	case BT_DEBUG
		dim as integer lw_ = iw \ 2
		ctext(ix + 1, iy, "Call stack", th.out_fg, th.out_bg, GX_OPAQUE or GX_BOLD)
		ctext(ix + lw_ + 2, iy, "Variables and watches", th.out_fg, th.out_bg, GX_OPAQUE or GX_BOLD)
		lb_draw(stack_list, ix, iy + 1, lw_, ih - 1, active andalso debug_pane = 0, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
		thick_vline((ix + lw_) * CELLW + CELLW \ 2, (iy) * CELLH, (iy + ih) * CELLH - 1, th.frame)
		lb_draw(var_list, ix + lw_ + 1, iy + 1, iw - lw_ - 1, ih - 1, active andalso debug_pane = 1, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
	case BT_GDB
		lb_draw(gdb_list, ix, iy, iw, ih - 1, false, th.out_bg, th.out_fg, th.panel_sel_bg, th.panel_sel_fg)
		ctext(ix, iy + ih - 1, "(gdb)", th.out_fg, th.out_bg)
		tf_draw(gdb_field, ix + 6, iy + ih - 1, iw - 6, active)
	end select
end sub

sub side_key(byval k as integer, byval mods as integer)
	if k = K_ENTER then side_activate() : return
	if k = K_LEFT orelse k = K_RIGHT then
		side_tab = iif(side_tab = ST_PROJECT, ST_OUTLINE, ST_PROJECT)
		side_list.sel = 0 : side_list.top = 0
		side_rebuild()
		return
	end if
	lb_key(side_list, k, sp_h - 2)
end sub

sub bottom_key(byval k as integer, byval mods as integer)
	select case bottom_tab
	case BT_MESSAGES
		if k = K_ENTER then app_jump_message(msg_list.tags(msg_list.sel)) : return
		lb_key(msg_list, k, bp_h - 2)
	case BT_BUILD
		lb_key(log_list, k, bp_h - 2)
	case BT_DEBUG
		if k = K_LEFT then debug_pane = 0 : return
		if k = K_RIGHT then debug_pane = 1 : return
		if debug_pane = 0 then
			if lb_key(stack_list, k, bp_h - 3) orelse k = K_ENTER then app_frame_select(stack_list.sel)
		else
			lb_key(var_list, k, bp_h - 3)
		end if
	case BT_GDB
		if k = K_ENTER then
			dim as string c = gdb_field.text
			gdb_field.text = "" : gdb_field.cur = 0 : gdb_field.anchor = 0
			if len(c) then app_gdb_console(c)
			return
		end if
		if k = K_UP orelse k = K_DOWN orelse k = K_PGUP orelse k = K_PGDN then
			lb_key(gdb_list, k, bp_h - 3)
			return
		end if
		tf_key(gdb_field, k, mods)
	end select
end sub

sub bottom_char(byval cp as ulong)
	if bottom_tab = BT_GDB then tf_char(gdb_field, cp)
end sub

sub panel_list_click(byref l as ListBox, byval row0 as integer, byval h as integer, byval col as integer, byval right_col as integer, byval row as integer)
	if l.n > h andalso col = right_col then
		if row = row0 then
			l.top -= 1
		elseif row = row0 + h - 1 then
			l.top += 1
		elseif row - row0 < h \ 2 then
			l.top -= h - 1
		else
			l.top += h - 1
		end if
		if l.top > l.n - h then l.top = l.n - h
		if l.top < 0 then l.top = 0
		return
	end if
	dim as integer i = l.top + (row - row0)
	if i >= 0 andalso i < l.n then l.sel = i
end sub

sub side_mouse(byval ev as integer, byval col as integer, byval row as integer)
	if row = sp_y andalso ev = MS_DOWN then
		dim as integer t = panel_tab_hit(sp_x, SIDE_TABS, col)
		if t >= 0 then side_tab = t : side_list.sel = 0 : side_list.top = 0 : side_rebuild()
		return
	end if
	if row <= sp_y orelse row >= sp_y + sp_h - 1 then return
	if ev = MS_DOWN orelse ev = MS_DBL then
		panel_list_click(side_list, sp_y + 1, sp_h - 2, col, sp_x + sp_w - 2, row)
		if ev = MS_DBL then side_activate()
	end if
end sub

sub bottom_mouse(byval ev as integer, byval col as integer, byval row as integer)
	if row = bp_y andalso ev = MS_DOWN then
		dim as integer t = panel_tab_hit(bp_x, BOTTOM_TABS, col)
		if t >= 0 then bottom_tab = t
		return
	end if
	if row <= bp_y orelse row >= bp_y + bp_h - 1 then return
	if ev <> MS_DOWN andalso ev <> MS_DBL then return
	dim as integer ih = bp_h - 2
	select case bottom_tab
	case BT_MESSAGES
		panel_list_click(msg_list, bp_y + 1, ih, col, bp_x + bp_w - 2, row)
		if ev = MS_DBL andalso msg_list.n then app_jump_message(msg_list.tags(msg_list.sel))
	case BT_BUILD
		panel_list_click(log_list, bp_y + 1, ih, col, bp_x + bp_w - 2, row)
	case BT_DEBUG
		dim as integer lw_ = (bp_w - 2) \ 2
		if col <= bp_x + lw_ then
			debug_pane = 0
			panel_list_click(stack_list, bp_y + 2, ih - 1, col, bp_x + lw_, row)
			if ev = MS_DBL then app_frame_select(stack_list.sel)
		else
			debug_pane = 1
			panel_list_click(var_list, bp_y + 2, ih - 1, col, bp_x + bp_w - 2, row)
		end if
	case BT_GDB
		if row = bp_y + bp_h - 2 then
			tf_click(gdb_field, col - (bp_x + 7))
		else
			panel_list_click(gdb_list, bp_y + 1, ih - 1, col, bp_x + bp_w - 2, row)
		end if
	end select
end sub

sub panel_wheel(byref l as ListBox, byval n as integer, byval h as integer)
	l.top -= n
	if l.top > l.n - h then l.top = l.n - h
	if l.top < 0 then l.top = 0
end sub
