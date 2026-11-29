'' main.bi - Plankton: layout, painting, input and the commands.

#pragma once
#include once "dialogs.bi"

dim shared doc_mtime(MAX_DOCS - 1) as double
dim shared untitled_no as integer
dim shared single_cfg as integer = CFG_DEBUG       '' configuration for files without a project
dim shared drag_split as integer                    '' 1 side width, 2 message window height
dim shared hover_tool as integer = -1
dim shared last_check_files as double
dim shared mouse_col as integer, mouse_row as integer
dim shared body_top as integer, body_bot as integer
dim shared discard_ok(MAX_DOCS - 1) as boolean
dim shared quitting as boolean

'' ------------------------------------------------------------ toolbar

type ToolButton
	img as integer
	cmd as integer
	tip as string
	label as string            '' drawn when the picture is missing
end type
dim shared tools(23) as ToolButton
dim shared ntools as integer

private sub tool_add(byval img as integer, byval cmd as integer, byref tip as const string, byref label as const string)
	with tools(ntools)
		.img = img : .cmd = cmd : .tip = tip : .label = label
	end with
	ntools += 1
end sub

sub tools_init()
	ntools = 0
	tool_add(0, CMD_NEW, "New file (Ctrl+N)", "Nw")
	tool_add(1, CMD_OPEN, "Open a file (F3)", "Op")
	tool_add(2, CMD_SAVE, "Save (F2)", "Sv")
	tool_add(3, CMD_SAVEALL, "Save all (Ctrl+Shift+S)", "SA")
	tool_add(-1, 0, "", "")
	tool_add(4, CMD_CUT, "Cut (Shift+Del)", "Ct")
	tool_add(5, CMD_COPY, "Copy (Ctrl+Ins)", "Cp")
	tool_add(6, CMD_PASTE, "Paste (Shift+Ins)", "Ps")
	tool_add(7, CMD_UNDO, "Undo (Alt+Backspace)", "Un")
	tool_add(8, CMD_REDO, "Redo (Ctrl+Y)", "Re")
	tool_add(9, CMD_FIND, "Find (Ctrl+F)", "Fd")
	tool_add(-1, 0, "", "")
	tool_add(10, CMD_COMPILE, "Check syntax and rules (Alt+F9)", "Ck")
	tool_add(11, CMD_MAKE, "Make: build what changed (F9)", "Mk")
	tool_add(12, CMD_RUN, "Run (Ctrl+F9)", "Rn")
	tool_add(13, CMD_DEBUG, "Debug with GDB (F11)", "Db")
	tool_add(14, CMD_RESET, "Program reset (Ctrl+F2)", "St")
	tool_add(-1, 0, "", "")
	tool_add(15, CMD_TRACE, "Trace into (F7)", "Ti")
	tool_add(16, CMD_STEP, "Step over (F8)", "So")
	tool_add(17, CMD_STEPOUT, "Step out (Shift+F8)", "Su")
	tool_add(18, CMD_BREAK, "Toggle breakpoint (Ctrl+F8)", "Bp")
	tool_add(-1, 0, "", "")
	tool_add(19, CMD_HELP, "Help on the word at the caret (F1)", "?")
end sub

function tool_width() as integer
	'' a button is as wide as its picture plus a few pixels, in whole cells
	dim as integer w = gx_image_w(IMG_TOOL0)
	if w <= 0 then return 3
	return (w + 6 + CELLW - 1) \ CELLW
end function

function tool_at(byval col as integer) as integer
	dim as integer x = 1, tw = tool_width()
	for i as integer = 0 to ntools - 1
		dim as integer w = iif(tools(i).img < 0, 1, tw)
		if x + w > COLS - 1 then return -1
		if col >= x andalso col < x + w then return iif(tools(i).img < 0, -1, i)
		x += w
	next
	return -1
end function

'' the toolbar takes two rows of the grid, room for 24-pixel pictures
sub toolbar_draw(byval row as integer)
	dim as integer y0 = row * CELLH, hh = 2 * CELLH
	gx_fill(0, y0, SCR_W, hh, th.tool_bg)
	gx_fill(0, y0, SCR_W, 1, &hFFFFFF)
	gx_fill(0, y0 + hh - 1, SCR_W, 1, &h808080)
	dim as integer x = 1, tw = tool_width()
	for i as integer = 0 to ntools - 1
		'' in a narrow window the buttons that would not fit whole are left off
		if x + iif(tools(i).img < 0, 1, tw) > COLS - 1 then exit for
		if tools(i).img < 0 then
			gx_fill(x * CELLW + CELLW \ 2 - 1, y0 + 4, 1, hh - 8, &h808080)
			gx_fill(x * CELLW + CELLW \ 2, y0 + 4, 1, hh - 8, &hFFFFFF)
			x += 1
			continue for
		end if
		dim as boolean en = (app_cmd_state(tools(i).cmd) and 1) <> 0
		dim as integer bx = x * CELLW, bw = tw * CELLW
		if i = hover_tool andalso en then bevel(bx, y0 + 1, bw, hh - 2, false)
		dim as integer iw = gx_image_w(IMG_TOOL0 + tools(i).img), ih = gx_image_h(IMG_TOOL0 + tools(i).img)
		if iw > 0 then
			gx_image(IMG_TOOL0 + tools(i).img + iif(en, 0, 50), bx + (bw - iw) \ 2, y0 + (hh - ih) \ 2)
		else
			ctext(x, row, tools(i).label, iif(en, th.tool_fg, th.menu_dis), th.tool_bg, 0)
		end if
		x += tw
	next
end sub

'' ------------------------------------------------------------ settings

sub settings_load()
	dim as string t
	ini.n = 0
	if plat_read_file(ini_path, t) then ini_parse(ini, t)
	theme_select(ini_get_int(ini, "display", "theme", 0))
	font_pt = ini_get_int(ini, "display", "font", 10)
	if font_pt <> 8 andalso font_pt <> 10 andalso font_pt <> 12 andalso font_pt <> 14 then font_pt = 10
	font_smooth = ini_get_int(ini, "display", "smooth", 0) <> 0
	show_toolbar = ini_get_int(ini, "display", "toolbar", 1) <> 0
	show_side = ini_get_int(ini, "display", "side", 1) <> 0
	show_bottom = ini_get_int(ini, "display", "messages", 1) <> 0
	side_w = ini_get_int(ini, "display", "side_width", 26)
	bottom_h = ini_get_int(ini, "display", "messages_height", 9)
	show_splash = ini_get_int(ini, "display", "splash", 1) <> 0
	line_numbers = ini_get_int(ini, "editor", "line_numbers", 1) <> 0
	auto_indent = ini_get_int(ini, "editor", "auto_indent", 1) <> 0
	smart_indent = ini_get_int(ini, "editor", "smart_indent", 1) <> 0
	auto_complete = ini_get_int(ini, "editor", "auto_complete", 1) <> 0
	code_tips = ini_get_int(ini, "editor", "code_tips", 1) <> 0
	make_backups = ini_get_int(ini, "editor", "backups", 1) <> 0
	save_before_build = ini_get_int(ini, "build", "save_first", 1) <> 0
	single_cfg = iif(ini_get(ini, "build", "config", "debug") = "release", CFG_RELEASE, CFG_DEBUG)
	last_dir = ini_get(ini, "paths", "last", "")
	for i as integer = 0 to 5
		recent(i) = ini_get(ini, "recent", str(i + 1), "")
	next
	find_case = ini_get_int(ini, "find", "case", 0) <> 0
	find_whole = ini_get_int(ini, "find", "whole", 0) <> 0
end sub

sub settings_save()
	ini_set(ini, "display", "theme", str(theme_index))
	ini_set(ini, "display", "font", str(font_pt))
	ini_set(ini, "display", "smooth", iif(font_smooth, "1", "0"))
	ini_set(ini, "display", "toolbar", iif(show_toolbar, "1", "0"))
	ini_set(ini, "display", "side", iif(show_side, "1", "0"))
	ini_set(ini, "display", "messages", iif(show_bottom, "1", "0"))
	ini_set(ini, "display", "side_width", str(side_w))
	ini_set(ini, "display", "messages_height", str(bottom_h))
	ini_set(ini, "display", "splash", iif(show_splash, "1", "0"))
	ini_set(ini, "editor", "line_numbers", iif(line_numbers, "1", "0"))
	ini_set(ini, "editor", "auto_indent", iif(auto_indent, "1", "0"))
	ini_set(ini, "editor", "smart_indent", iif(smart_indent, "1", "0"))
	ini_set(ini, "editor", "auto_complete", iif(auto_complete, "1", "0"))
	ini_set(ini, "editor", "code_tips", iif(code_tips, "1", "0"))
	ini_set(ini, "editor", "backups", iif(make_backups, "1", "0"))
	ini_set(ini, "build", "save_first", iif(save_before_build, "1", "0"))
	ini_set(ini, "build", "config", iif(single_cfg = CFG_RELEASE, "release", "debug"))
	ini_set(ini, "paths", "last", last_dir)
	for i as integer = 0 to 5
		ini_set(ini, "recent", str(i + 1), recent(i))
	next
	ini_set(ini, "find", "case", iif(find_case, "1", "0"))
	ini_set(ini, "find", "whole", iif(find_whole, "1", "0"))
	plat_mkdir_all(path_dir(ini_path))
	plat_write_file(ini_path, ini_text(ini))
end sub

sub recent_add(byref path as const string)
	dim as integer k = 5
	for i as integer = 0 to 5
		if lcase(recent(i)) = lcase(path) then k = i : exit for
	next
	for i as integer = k to 1 step -1
		recent(i) = recent(i - 1)
	next
	recent(0) = path
end sub

sub menus_refresh()
	for i as integer = 0 to 5
		m_set_slot(CMD_RECENT0 + i, iif(len(recent(i)), "~" & (i + 1) & " " & path_short(recent(i), 40), ""))
	next
	for i as integer = 0 to MAX_DOCS - 1
		if i < ndocs then
			m_set_slot(CMD_WIN0 + i, "~" & (i + 1) & " " & doc_display_name(i) & iif(doc_modified(docs(i)), " *", ""))
		else
			m_set_slot(CMD_WIN0 + i, "")
		end if
	next
end sub

'' ------------------------------------------------------------ menus

sub menus_init()
	nmenus = 0 : nmitems = 0
	m_begin(u8_chr(&h2261))
	m_item("~About Plankton...", "", CMD_ABOUT)
	m_item("~Repaint desktop", "", CMD_REPAINT)
	m_begin("~File")
	m_item("~New", "Ctrl+N", CMD_NEW)
	m_item("New ~project...", "Ctrl+Shift+N", CMD_NEWPROJ)
	m_item("~Open...", "F3", CMD_OPEN)
	m_item("Open pro~ject...", "Ctrl+Shift+O", CMD_OPENPROJ)
	m_sep()
	m_item("~Save", "F2", CMD_SAVE)
	m_item("Save ~as...", "", CMD_SAVEAS)
	m_item("Save a~ll", "Ctrl+Shift+S", CMD_SAVEALL)
	m_sep()
	m_item("~Close", "Alt+F3", CMD_CLOSE)
	m_item("Close projec~t", "", CMD_CLOSEPROJ)
	m_sep()
	for i as integer = 0 to 5
		m_item("", "", CMD_RECENT0 + i)
	next
	m_sep()
	m_item("E~xit", "Alt+X", CMD_EXIT)
	m_begin("~Edit")
	m_item("~Undo", "Alt+BkSp", CMD_UNDO)
	m_item("~Redo", "Ctrl+Y", CMD_REDO)
	m_sep()
	m_item("Cu~t", "Shift+Del", CMD_CUT)
	m_item("~Copy", "Ctrl+Ins", CMD_COPY)
	m_item("~Paste", "Shift+Ins", CMD_PASTE)
	m_item("C~lear", "Ctrl+Del", CMD_CLEAR)
	m_item("Select ~all", "Ctrl+A", CMD_SELALL)
	m_sep()
	m_item("~Indent", "Tab", CMD_INDENT)
	m_item("~Outdent", "Shift+Tab", CMD_OUTDENT)
	m_item("Co~mment lines", "Ctrl+K", CMD_COMMENT)
	m_item("~Duplicate line", "Ctrl+D", CMD_DUPLINE)
	m_item("Delete li~ne", "Ctrl+Shift+L", CMD_DELLINE)
	m_sep()
	m_item("Complete ~word", "Ctrl+Space", CMD_COMPLETE)
	m_item("Code ~tip", "Ctrl+Shift+Space", CMD_CODETIP)
	m_item("O~verwrite mode", "Ins", CMD_OVERWRITE, MI_CHECK)
	m_begin("~Search")
	m_item("~Find...", "Ctrl+F", CMD_FIND)
	m_item("~Replace...", "Ctrl+R", CMD_REPLACE)
	m_item("~Search again", "Ctrl+L", CMD_FINDNEXT)
	m_item("Find in f~iles...", "Ctrl+Shift+F", CMD_FINDFILES)
	m_sep()
	m_item("~Go to line number...", "Ctrl+G", CMD_GOTO)
	m_item("Go to ~declaration", "F12", CMD_GOTODEF)
	m_item("Open #INCLUDE ~file", "Ctrl+Enter", CMD_OPENSEL)
	m_sep()
	m_item("Toggle ~bookmark", "Ctrl+B", CMD_BOOKMARK)
	m_item("Next boo~kmark", "Shift+F2", CMD_NEXTBM)
	m_item("~Previous error", "Alt+F7", CMD_PREVERR)
	m_item("~Next error", "Alt+F8", CMD_NEXTERR)
	m_begin("~Run")
	m_item("~Run", "Ctrl+F9", CMD_RUN)
	m_item("~Program reset", "Ctrl+F2", CMD_RESET)
	m_item("~Go to cursor", "F4", CMD_GOTOCURSOR)
	m_item("~Trace into", "F7", CMD_TRACE)
	m_item("~Step over", "F8", CMD_STEP)
	m_item("Step o~ut", "Shift+F8", CMD_STEPOUT)
	m_sep()
	m_item("~Arguments...", "", CMD_ARGS)
	m_begin("~Build")
	m_item("~Check", "Alt+F9", CMD_COMPILE)
	m_item("~Make", "F9", CMD_MAKE)
	m_item("~Build all", "Shift+F9", CMD_BUILDALL)
	m_item("C~lean", "", CMD_CLEAN)
	m_sep()
	m_item("~Debug", "", CMD_CFG_DEBUG, MI_RADIO)
	m_item("~Release", "", CMD_CFG_RELEASE, MI_RADIO)
	m_begin("~Debug")
	m_item("Start ~debugging", "F11", CMD_DEBUG)
	m_item("~Pause", "Ctrl+Break", CMD_PAUSE)
	m_item("~Stop debugging", "Ctrl+F2", CMD_RESET)
	m_sep()
	m_item("Toggle ~breakpoint", "Ctrl+F8", CMD_BREAK)
	m_item("Breakpoints ~list...", "", CMD_BPLIST)
	m_item("~Clear breakpoints", "", CMD_BPCLEAR)
	m_sep()
	m_item("Add ~watch...", "Ctrl+F7", CMD_WATCH)
	m_item("~Evaluate...", "Ctrl+F4", CMD_EVAL)
	m_item("Call s~tack", "Ctrl+F3", CMD_CALLSTACK)
	m_item("GDB ~console", "", CMD_GDBCMD)
	m_begin("~Project")
	m_item("~Open project...", "", CMD_OPENPROJ)
	m_item("~New file in project...", "", CMD_ADDNEW)
	m_item("~Add file...", "", CMD_ADDITEM)
	m_item("~Remove file", "", CMD_REMITEM)
	m_item("Set as ~main program", "", CMD_SETMAIN)
	m_sep()
	m_item("~Options...", "", CMD_PROJOPTS)
	m_item("Show ~folder", "", CMD_PROJFOLDER)
	m_begin("~Options")
	m_item("~Environment...", "", CMD_ENV)
	m_item("~Directories...", "", CMD_DIRS)
	m_sep()
	m_item("~Plankton colours", "", CMD_THEME0, MI_RADIO)
	m_item("~Classic colours", "", CMD_THEME1, MI_RADIO)
	m_item("~Daylight colours", "", CMD_THEME2, MI_RADIO)
	m_begin("~Window")
	m_item("~Next", "F6", CMD_FOCUSNEXT)
	m_item("Next ~document", "Ctrl+Tab", CMD_NEXTWIN)
	m_item("~Previous document", "Ctrl+Shift+Tab", CMD_PREVWIN)
	m_item("~Zoom", "F5", CMD_ZOOM, MI_CHECK)
	m_sep()
	m_item("Pro~ject window", "", CMD_TOGGLESIDE, MI_CHECK)
	m_item("~Message window", "", CMD_TOGGLEBOTTOM, MI_CHECK)
	m_item("~Toolbar", "", CMD_TOGGLETOOL, MI_CHECK)
	m_sep()
	for i as integer = 0 to MAX_DOCS - 1
		m_item("", "", CMD_WIN0 + i)
	next
	m_begin("~Help")
	m_item("~Contents", "", CMD_HELPCONTENTS)
	m_item("~Index", "Shift+F1", CMD_HELPINDEX)
	m_item("~Topic search", "Ctrl+F1", CMD_HELPSEARCH)
	m_item("~Keys", "", CMD_HELP_KEYS)
	m_sep()
	m_item("kalk" & u8_chr(&hFC) & "lBASIC ~manual", "", CMD_HELP_MANUAL)
	m_item("~Command reference", "", CMD_HELP_COMMANDS)
	m_item("~Runtime library", "", CMD_HELP_RUNTIME)
	m_item("~Zelle class library", "", CMD_HELP_ZELLE)
	m_item("~Using Plankton", "", CMD_HELP_PLANKTON)
	m_sep()
	m_item("~About...", "", CMD_ABOUT)
	menus_layout()
	menus_refresh()
end sub

'' ------------------------------------------------------------ layout

sub app_layout()
	COLS = SCR_W \ CELLW
	ROWS = SCR_H \ CELLH
	if COLS < 40 then COLS = 40
	if ROWS < 16 then ROWS = 16
	body_top = 4 + iif(show_toolbar, 2, 0)
	body_bot = ROWS - 3
	dim as integer avail = body_bot - body_top + 1
	if zoomed then
		ed_layout(0, body_top, COLS, avail)
		sp_w = 0 : bp_h = 0
		return
	end if
	dim as integer area_bot = body_bot
	if show_bottom then
		'' the stored height is kept; what shows is at most a third of the
		'' body, so a small window still leaves the editor most of the room
		dim as integer bh = bottom_h
		if bh < 5 then bh = 5
		if bh > avail \ 3 then bh = avail \ 3
		if bh < 4 then bh = 4
		bp_x = 0 : bp_w = COLS : bp_h = bh
		bp_y = body_bot - bp_h + 1
		area_bot = bp_y - 1
	else
		bp_h = 0
	end if
	dim as integer area_h = area_bot - body_top + 1
	dim as integer sw = 0
	if show_side then
		sw = side_w
		if sw > COLS \ 3 then sw = COLS \ 3
		if sw < 16 then sw = 16
		sp_x = 0 : sp_y = body_top : sp_w = sw : sp_h = area_h
	else
		sp_w = 0
	end if
	ed_layout(sw, body_top, COLS - sw, area_h)
end sub

sub app_resize()
	app_layout()
	plat_invalidate()
end sub

sub app_metrics_changed()
	app_layout()
	plat_invalidate()
end sub

function app_font_points() as integer
	return font_pt
end function

function app_font_smooth() as boolean
	return font_smooth
end function

'' ------------------------------------------------------------ files

function new_doc_slot() as integer
	if ndocs >= MAX_DOCS then
		show_note("Plankton", "Cannot open more than " & MAX_DOCS & " documents." & chr(10) & "Close one first.")
		return -1
	end if
	dim as integer i = ndocs
	doc_init(docs(i))
	dcache(i).gen = -1 : dcache(i).ol_gen = -1
	discard_ok(i) = false
	ndocs += 1
	return i
end function

sub doc_restore_marks(byval i as integer)
	'' breakpoints and bookmarks of a file are kept in the settings
	for k as integer = 0 to ini.n - 1
		if ini.sec(k) = "breakpoints" orelse ini.sec(k) = "bookmarks" then
			dim as string v = ini.value(k)
			dim as integer c = instrrev(v, ":")
			if c > 2 andalso lcase(left(v, c - 1)) = lcase(docs(i).path) then
				dim as integer l = valint(mid(v, c + 1)) - 1
				if l >= 0 andalso l < docs(i).nlines then docs(i).marks(l) or= iif(ini.sec(k) = "breakpoints", MARK_BREAK, MARK_BOOKMARK)
			end if
		end if
	next
end sub

sub marks_to_ini()
	'' keep the marks of closed files, replace those of open ones
	dim as IniFile keep
	for k as integer = 0 to ini.n - 1
		if ini.sec(k) = "breakpoints" orelse ini.sec(k) = "bookmarks" then
			dim as string v = ini.value(k)
			dim as integer c = instrrev(v, ":")
			if c > 2 andalso find_doc(left(v, c - 1)) < 0 then ini_set(keep, ini.sec(k), str(keep.n), v)
		end if
	next
	ini_remove_section(ini, "breakpoints")
	ini_remove_section(ini, "bookmarks")
	dim as integer nb = 0, nm = 0
	for k as integer = 0 to keep.n - 1
		if keep.sec(k) = "breakpoints" then nb += 1 : ini_set(ini, "breakpoints", str(nb), keep.value(k))
		if keep.sec(k) = "bookmarks" then nm += 1 : ini_set(ini, "bookmarks", str(nm), keep.value(k))
	next
	for i as integer = 0 to ndocs - 1
		if len(docs(i).path) = 0 then continue for
		for l as integer = 0 to docs(i).nlines - 1
			if (docs(i).marks(l) and MARK_BREAK) then nb += 1 : ini_set(ini, "breakpoints", str(nb), docs(i).path & ":" & (l + 1))
			if (docs(i).marks(l) and MARK_BOOKMARK) then nm += 1 : ini_set(ini, "bookmarks", str(nm), docs(i).path & ":" & (l + 1))
		next
	next
end sub

sub app_open_file(byref path0 as const string, byval ln as integer = -1)
	dim as string path = plat_full_path(path0)
	if path_ext(path) = "KBP" then
		app_file_chosen(DLG_OPENPROJ, path, 0)
		return
	end if
	dim as integer i = find_doc(path)
	if i < 0 then
		dim as string text
		if not plat_read_file(path, text) then
			show_note("Open", "Cannot read " & path_file(path))
			return
		end if
		i = new_doc_slot()
		if i < 0 then return
		doc_set_text(docs(i), text)
		docs(i).path = path
		docs(i).title = path_file(path)
		doc_mtime(i) = plat_file_time(path)
		doc_restore_marks(i)
		if docs(i).tabs_expanded then
			log_add("note: " & docs(i).tabs_expanded & " tab(s) in " & path_file(path) & " were changed to spaces (ZUSE rows need spaces)")
			log_sync()
		end if
		recent_add(path)
		menus_refresh()
		last_dir = path_dir(path)
	end if
	cur_doc = i
	focus = FOCUS_EDITOR
	if ln >= 0 then ed_goto(ln, 0)
	side_rebuild()
	plat_invalidate()
end sub

sub app_new_doc()
	dim as integer i = new_doc_slot()
	if i < 0 then return
	untitled_no += 1
	docs(i).title = "NONAME" & right("0" & untitled_no, 2) & ".KB"
	cur_doc = i
	focus = FOCUS_EDITOR
	menus_refresh()
	side_rebuild()
end sub

function write_doc(byval i as integer, byref path as const string) as boolean
	with docs(i)
		if make_backups andalso plat_exists(path) then
			dim as string old
			if plat_read_file(path, old) then plat_write_file(path_noext(path) & ".bak", old)
		end if
		dim as string text = doc_all_text(docs(i), iif(.crlf, chr(13, 10), chr(10)))
		if .had_bom then text = chr(&hEF, &hBB, &hBF) & text
		'' files end with a line end, as kbc and most editors expect
		if len(.lines(.nlines - 1)) then text &= iif(.crlf, chr(13, 10), chr(10))
		if not plat_write_file(path, text) then
			show_note("Save", "Cannot write " & path_file(path) & chr(10) & "The file may be read-only or in use.")
			return false
		end if
		.path = path
		.title = path_file(path)
		doc_mark_saved(docs(i))
		doc_mtime(i) = plat_file_time(path)
	end with
	return true
end function

'' pending command after a Save As finishes (build, close, exit)
dim shared save_then as integer

sub app_save_doc(byval i as integer, byval ask_name as boolean, byval then_cmd as integer)
	if i < 0 orelse i >= ndocs then return
	if ask_name orelse len(docs(i).path) = 0 then
		save_then = then_cmd
		file_dialog(DLG_SAVEAS, "Save file as", "*.kb", iif(len(docs(i).path), path_dir(docs(i).path), iif(proj.isopen, proj.folder, last_dir)), _
		            iif(len(docs(i).path), path_file(docs(i).path), ""), i)
		return
	end if
	if write_doc(i, docs(i).path) then
		set_status("Saved " & docs(i).path)
		recent_add(docs(i).path)
		menus_refresh()
		side_rebuild()
		if proj.isopen andalso proj.checkonsave then bgcheck_start()
		if not proj.isopen andalso path_ext(docs(i).path) = "KB" then bgcheck_start()
		if then_cmd then app_cmd(then_cmd)
	end if
end sub

function app_save_all_for_build() as boolean
	for i as integer = 0 to ndocs - 1
		if doc_modified(docs(i)) then
			if len(docs(i).path) = 0 then
				if i = cur_doc then app_save_doc(i, true, CMD_MAKE) : return false
				continue for
			end if
			if not write_doc(i, docs(i).path) then return false
		end if
	next
	menus_refresh()
	return true
end function

sub close_doc_now(byval i as integer)
	if i < 0 orelse i >= ndocs then return
	marks_to_ini()
	for k as integer = i to ndocs - 2
		swap docs(k), docs(k + 1)
		swap dcache(k), dcache(k + 1)
		swap doc_mtime(k), doc_mtime(k + 1)
		swap discard_ok(k), discard_ok(k + 1)
	next
	ndocs -= 1
	if cur_doc >= ndocs then cur_doc = ndocs - 1
	if cur_doc > i then cur_doc -= 1
	ac_close() : tip_popup = false
	menus_refresh()
	side_rebuild()
	plat_invalidate()
end sub

sub app_close_doc(byval i as integer)
	if i < 0 orelse i >= ndocs then return
	if doc_modified(docs(i)) andalso not discard_ok(i) then
		cur_doc = i
		msgbox("Close", doc_display_name(i) & " has been modified." & chr(10) & "Save it?", "YNC", ASK_CLOSE, i)
		return
	end if
	close_doc_now(i)
end sub

sub app_reload_doc(byval i as integer)
	dim as string text
	if not plat_read_file(docs(i).path, text) then return
	dim as TPos keep = docs(i).cur
	dim as integer top = docs(i).top
	doc_set_text(docs(i), text)
	docs(i).cur = doc_clamp(docs(i), keep) : docs(i).anchor = docs(i).cur
	docs(i).top = top
	doc_mtime(i) = plat_file_time(docs(i).path)
	doc_restore_marks(i)
	set_status("Reloaded " & path_file(docs(i).path) & ": it was changed outside Plankton")
end sub

sub check_files_changed()
	for i as integer = 0 to ndocs - 1
		if len(docs(i).path) = 0 orelse doc_mtime(i) = 0 then continue for
		dim as double t = plat_file_time(docs(i).path)
		if t > doc_mtime(i) + 1 / 86400 then
			doc_mtime(i) = t
			if doc_modified(docs(i)) then
				msgbox("File changed", path_file(docs(i).path) & " was changed by another program." & chr(10) & "Load it again and lose your changes?", "YN", ASK_RELOAD, i)
			else
				app_reload_doc(i)
			end if
		end if
	next
end sub

'' ------------------------------------------------------------ projects

sub project_close()
	if not proj.isopen then return
	if proj.dirty then plat_write_file(proj.path, proj_text(proj))
	proj_reset(proj)
	side_tab = ST_PROJECT
	side_rebuild()
	plat_invalidate()
end sub

sub project_open(byref path as const string)
	dim as string t
	if not plat_read_file(path, t) then show_note("Project", "Cannot read " & path_file(path)) : return
	project_close()
	proj_parse(proj, t, path)
	ini_set(ini, "session", "project", path)
	recent_add(path)
	menus_refresh()
	last_dir = proj.folder
	if proj.nsources > 0 andalso plat_exists(proj_source_full(proj, 0)) then app_open_file(proj_source_full(proj, 0))
	side_tab = ST_PROJECT
	side_rebuild()
	set_status("Project " & proj.name & ": " & proj.nsources & " source file(s)")
end sub

function template_text(byval t as integer, byref name_ as const string) as string
	dim as string files(4) = {"console.kb", "zuse.kb", "active.kb", "zelle.kb", "empty.kb"}
	dim as string text
	if not plat_read_file(path_join(path_join(dir_app, "templates"), files(t)), text) then
		text = "' " & name_ & chr(10) & chr(10) & "PRINT ""Hello from " & name_ & """" & chr(10)
	end if
	text = str_replace(text, "%NAME%", name_)
	text = str_replace(text, "%DATE%", date)
	return text
end function

sub app_new_project(byref name_ as const string, byref folder as const string, byval template as integer)
	dim as string dir_ = path_join(folder, name_)
	if plat_exists(path_join(dir_, name_ & ".kbp")) then
		show_note("New project", name_ & ".kbp already exists in" & chr(10) & dir_)
		return
	end if
	if not plat_mkdir_all(dir_) then show_note("New project", "Cannot make the folder" & chr(10) & dir_) : return
	dim as string main = lcase(name_) & ".kb"
	dim as string nl = chr(13, 10)
	dim as string src = str_replace(template_text(template, name_), chr(10), nl)
	src = str_replace(src, chr(13, 13, 10), nl)
	plat_write_file(path_join(dir_, main), src)
	dim as Project p
	proj_reset(p)
	p.name = name_
	p.target = lcase(name_) & ".exe"
	p.nsources = 0
	redim p.sources(3)
	p.sources(0) = main : p.nsources = 1
	if template = 4 then p.ndocs = 0
	dim as string kbp = path_join(dir_, name_ & ".kbp")
	plat_write_file(kbp, proj_text(p))
	project_open(kbp)
	set_status("New project " & name_ & " in " & dir_)
end sub

'' ------------------------------------------------------------ completion sources

dim shared all_ol as Outline
dim shared all_ol_key as string
dim shared proj_ol as Outline
dim shared proj_ol_key as string

sub app_open_completion_sources(byref ol as Outline)
	'' the key says which document versions and project went into the list
	dim as string key = iif(proj.isopen, proj.path, "") & "|"
	for i as integer = 0 to ndocs - 1
		key &= docs(i).gen & ","
	next
	if key <> all_ol_key then
		all_ol.n = 0
		for i as integer = 0 to ndocs - 1
			doc_outline(i)
			with dcache(i).ol
				for k as integer = 0 to .n - 1
					'' DIMs only from the document being edited
					if .items(k).kind = OL_DIM andalso i <> cur_doc then continue for
					ol_add(all_ol, .items(k).kind, .items(k).name, .items(k).sig, .items(k).owner, .items(k).ln, .items(k).file)
				next
			end with
		next
		'' project files that are not open, read from disk once
		dim as string pkey = iif(proj.isopen, proj.path & proj.nsources, "")
		if pkey <> proj_ol_key then
			proj_ol.n = 0
			proj_ol_key = pkey
			if proj.isopen then
				for s as integer = 0 to proj.nsources - 1
					dim as string full = proj_source_full(proj, s)
					dim as string t
					if plat_read_file(full, t) then
						dim as TextDoc td
						doc_init(td)
						doc_set_text(td, t)
						dim as ubyte st()
						redim st(td.nlines)
						dim as ubyte kk()
						dim as ulong cc()
						dim as integer ls_ = LS_NORMAL
						for l as integer = 0 to td.nlines - 1
							st(l) = ls_
							ls_ = lex_line(td.lines(l), ls_, kk(), cc())
						next
						outline_scan(td, st(), proj_ol, full, false)
					end if
				next
			end if
		end if
		for k as integer = 0 to proj_ol.n - 1
			if find_doc(proj_ol.items(k).file) >= 0 then continue for
			with proj_ol.items(k)
				ol_add(all_ol, .kind, .name, .sig, .owner, .ln, .file)
			end with
		next
		all_ol_key = key
	end if
	ol.n = 0
	redim ol.items(iif(all_ol.n > 0, all_ol.n - 1, 0))
	for k as integer = 0 to all_ol.n - 1
		ol.items(k) = all_ol.items(k)
	next
	ol.n = all_ol.n
end sub

'' ------------------------------------------------------------ editing commands

sub app_toggle_breakpoint(byval ln as integer)
	'' ln < 0 encodes doc * 1000000 + line, from the breakpoints list
	dim as integer d = cur_doc
	if ln < 0 then
		dim as integer code = -1 - ln
		d = code \ 1000000
		ln = code mod 1000000
	end if
	if d < 0 orelse d >= ndocs orelse ln >= docs(d).nlines then return
	docs(d).marks(ln) xor= MARK_BREAK
	dim as boolean on_ = (docs(d).marks(ln) and MARK_BREAK) <> 0
	if len(docs(d).path) then
		debug_breakpoint_changed(docs(d).path, ln, on_)
	elseif on_ then
		set_status("Save the file to use the breakpoint")
	end if
	marks_to_ini()
	plat_invalidate()
end sub

sub app_find_next(byval show_fail as boolean)
	if not have_doc() orelse len(find_text) = 0 then return
	dim as TPos a, b
	dim as TPos start = docs(cur_doc).cur
	if find_back andalso ed_has_sel() then
		dim as TPos sa, sb : ed_sel_range(sa, sb) : start = sa
	end if
	if doc_find(docs(cur_doc), find_text, start, not find_back, find_case, find_whole, true, a, b) then
		docs(cur_doc).anchor = a
		docs(cur_doc).cur = b
		docs(cur_doc).want_col = b.col
		if a.ln < docs(cur_doc).top orelse a.ln >= docs(cur_doc).top + ed_th then
			docs(cur_doc).top = a.ln - ed_th \ 3
			if docs(cur_doc).top < 0 then docs(cur_doc).top = 0
		end if
		ed_ensure_visible()
		focus = FOCUS_EDITOR
	elseif show_fail then
		show_note("Search", """" & find_text & """ not found.", 2.5)
	end if
end sub

sub app_replace_all()
	if not have_doc() orelse len(find_text) = 0 then return
	dim as integer n = 0
	dim as TPos p = mkpos(0, 0), a, b
	doc_new_group(docs(cur_doc))
	do
		if not doc_find(docs(cur_doc), find_text, p, true, find_case, find_whole, false, a, b) then exit do
		doc_delete(docs(cur_doc), a, b)
		p = doc_insert(docs(cur_doc), a, replace_text)
		n += 1
		if n > 100000 then exit do
	loop
	doc_new_group(docs(cur_doc))
	docs(cur_doc).cur = doc_clamp(docs(cur_doc), docs(cur_doc).cur)
	docs(cur_doc).anchor = docs(cur_doc).cur
	set_status(n & " occurrence(s) replaced")
end sub

sub app_find_in_files(byref what as const string)
	nmsgs = 0
	dim as integer hits = 0
	'' open documents as they are in the editor, other project files from disk
	dim as string done = "|"
	for i as integer = 0 to ndocs - 1
		dim as TPos p = mkpos(0, 0), a, b
		do
			if not doc_find(docs(i), what, p, true, find_case, find_whole, false, a, b) then exit do
			msg_add("info", iif(len(docs(i).path), docs(i).path, docs(i).title), a.ln + 1, str_trim(docs(i).lines(a.ln)))
			hits += 1
			p = mkpos(a.ln + 1, 0)
			if p.ln >= docs(i).nlines orelse hits > 2000 then exit do
		loop
		done &= lcase(docs(i).path) & "|"
	next
	if proj.isopen then
		for s as integer = 0 to proj.nsources - 1
			dim as string full = proj_source_full(proj, s)
			if instr(done, "|" & lcase(full) & "|") then continue for
			dim as string t
			if not plat_read_file(full, t) then continue for
			dim as TextDoc td
			doc_init(td)
			doc_set_text(td, t)
			dim as TPos p = mkpos(0, 0), a, b
			do
				if not doc_find(td, what, p, true, find_case, find_whole, false, a, b) then exit do
				msg_add("info", full, a.ln + 1, str_trim(td.lines(a.ln)))
				hits += 1
				p = mkpos(a.ln + 1, 0)
				if p.ln >= td.nlines orelse hits > 2000 then exit do
			loop
		next
	end if
	msg_add("ok", "", 0, hits & " line(s) with """ & what & """")
	msgs_rebuild()
	bottom_tab = BT_MESSAGES
	show_bottom = true
	focus = FOCUS_BOTTOM
	app_layout()
end sub

sub app_jump_message(byval i as integer)
	if i < 0 orelse i >= nmsgs then return
	with msgs(i)
		if len(.file) = 0 orelse .ln <= 0 then return
		dim as integer d = find_doc(.file)
		if d < 0 then
			'' an untitled document is found by its title
			for k as integer = 0 to ndocs - 1
				if docs(k).title = .file then d = k
			next
		end if
		if d >= 0 then
			cur_doc = d
			ed_goto(.ln - 1, 0)
		else
			app_open_file(.file, .ln - 1)
		end if
		focus = FOCUS_EDITOR
		set_status(.text, 8)
	end with
	plat_invalidate()
end sub

sub app_next_error(byval dir_ as integer)
	if nmsgs = 0 then return
	dim as integer i = msg_list.sel
	for k as integer = 1 to nmsgs
		i = (i + dir_ + nmsgs) mod nmsgs
		if msgs(i).ln > 0 then
			msg_list.sel = i
			lb_keep_visible(msg_list, bp_h - 2)
			app_jump_message(i)
			return
		end if
	next
end sub

'' the word or multi-word command at the caret, for F1
function context_word() as string
	if not have_doc() then return ""
	with docs(cur_doc)
		doc_states(cur_doc)
		static as ubyte kinds()
		static as ulong cps()
		lex_line(.lines(.cur.ln), dcache(cur_doc).states(.cur.ln), kinds(), cps())
		dim as integer L = u8_len(.lines(.cur.ln)), c = .cur.col
		if c >= L andalso c > 0 then c -= 1
		if c < L andalso kinds(c) = TK_COMMAND then
			dim as integer a = c, b = c
			while a > 0 andalso kinds(a - 1) = TK_COMMAND : a -= 1 : wend
			while b < L andalso kinds(b) = TK_COMMAND : b += 1 : wend
			'' one command span may hold several commands; take the run of words
			return str_trim(u8_mid(.lines(.cur.ln), a, b - a))
		end if
		dim as integer a, b
		return doc_word_at(docs(cur_doc), mkpos(.cur.ln, c), a, b)
	end with
end function

sub app_help_context()
	dim as string w = context_word()
	dim as integer t = help_find(w)
	if t < 0 andalso instr(w, " ") then
		'' a command phrase that runs into the next command: drop words
		dim as string p = w
		while t < 0 andalso instr(p, " ")
			p = left(p, instrrev(p, " ") - 1)
			t = help_find(p)
		wend
	end if
	if t < 0 then
		if len(w) then set_status("No help for " & w & "; the index is on Shift+F1")
		t = help_find("PLANKTON-HELP")
	end if
	help_show(t)
end sub

sub app_goto_declaration()
	dim as string w = context_word()
	if len(w) = 0 then return
	dim as Outline ol
	app_open_completion_sources(ol)
	for i as integer = 0 to ol.n - 1
		if ascii_upper(ol.items(i).name) = ascii_upper(w) andalso ol.items(i).kind <> OL_DIM then
			app_open_file(ol.items(i).file, ol.items(i).ln)
			return
		end if
	next
	for i as integer = 0 to ol.n - 1
		if ascii_upper(ol.items(i).name) = ascii_upper(w) then
			app_open_file(ol.items(i).file, ol.items(i).ln)
			return
		end if
	next
	set_status("No declaration of " & w & " in the open files or the project")
end sub

sub app_open_include()
	if not have_doc() then return
	dim as string l = docs(cur_doc).lines(docs(cur_doc).cur.ln)
	dim as integer q1 = instr(l, """"), q2 = instr(q1 + 1, l, """")
	if instr(ascii_upper(l), "#INCLUDE") = 0 orelse q1 = 0 orelse q2 = 0 then set_status("Not an #INCLUDE line") : return
	dim as string nm = mid(l, q1 + 1, q2 - q1 - 1)
	dim as string tries(9)
	dim as integer n = 0
	if len(docs(cur_doc).path) then tries(n) = path_join(path_dir(docs(cur_doc).path), nm) : n += 1
	if proj.isopen then
		for i as integer = 0 to proj.nincludes - 1
			if n < 9 then tries(n) = path_join(path_join(proj.folder, proj.includes(i)), nm) : n += 1
		next
	end if
	tries(n) = path_join(dir_zelle, nm) : n += 1
	for i as integer = 0 to n - 1
		if plat_exists(tries(i)) then app_open_file(tries(i)) : return
	next
	show_note("Open", "Cannot find " & nm)
end sub

sub app_apply_env()
	settings_save()
	plat_fonts_changed()
	app_metrics_changed()
	menus_refresh()
	side_rebuild()
	msgs_rebuild()
	plat_invalidate()
end sub

'' ------------------------------------------------------------ session

sub session_save()
	marks_to_ini()
	ini_remove_section(ini, "session")
	if proj.isopen then ini_set(ini, "session", "project", proj.path)
	dim as integer n = 0
	for i as integer = 0 to ndocs - 1
		if len(docs(i).path) then
			n += 1
			ini_set(ini, "session", "file" & n, docs(i).path & "|" & (docs(i).cur.ln + 1) & "|" & docs(i).top)
			if i = cur_doc then ini_set(ini, "session", "current", str(n))
		end if
	next
	ini_remove_section(ini, "watches")
	for i as integer = 0 to nwatches - 1
		ini_set(ini, "watches", str(i + 1), watches(i))
	next
	settings_save()
end sub

sub session_restore()
	dim as string pj = ini_get(ini, "session", "project", "")
	if len(pj) andalso plat_exists(pj) then
		dim as string t
		if plat_read_file(pj, t) then proj_parse(proj, t, pj)
	end if
	dim as integer want = ini_get_int(ini, "session", "current", 1)
	for n as integer = 1 to MAX_DOCS
		dim as string v = ini_get(ini, "session", "file" & n, "")
		if len(v) = 0 then exit for
		dim as integer b1 = instr(v, "|"), b2 = instr(b1 + 1, v, "|")
		dim as string p = iif(b1, left(v, b1 - 1), v)
		if not plat_exists(p) then continue for
		app_open_file(p)
		if have_doc() andalso b1 then
			ed_goto(valint(mid(v, b1 + 1)) - 1, 0)
			if b2 then docs(cur_doc).top = valint(mid(v, b2 + 1))
		end if
		if n = want then want = cur_doc
	next
	if want >= 0 andalso want < ndocs then cur_doc = want
	nwatches = 0
	for n as integer = 1 to 32
		dim as string v = ini_get(ini, "watches", str(n), "")
		if len(v) = 0 then exit for
		watches(nwatches) = v : nwatches += 1
	next
end sub

'' ------------------------------------------------------------ init

sub app_init(byref cmdline as const string)
	themes_init()
	dir_app = plat_exe_dir()
	dir_bin = path_join(dir_app, "bin")
	dir_tcc = path_join(dir_app, "tcc")
	dir_gdb = path_join(dir_app, "gdb")
	dir_zelle = path_join(dir_app, "zelle")
	dir_docs = path_join(dir_app, "docs")
	dir_examples = path_join(dir_app, "examples")
	#ifdef __FB_WIN32__
		path_kbc = path_join(dir_bin, "kbc.exe")
		path_kbrun = path_join(dir_bin, "kbrun.exe")
		path_tcc = path_join(dir_tcc, "tcc.exe")
		path_gdb = path_join(dir_gdb, "gdb.exe")
	#else
		path_kbc = path_join(dir_bin, "kbc")
		path_kbrun = path_join(dir_bin, "kbrun")
		path_tcc = path_join(dir_tcc, "tcc")
		path_gdb = "gdb"
	#endif
	path_help = path_join(dir_docs, "plankton.hlp")
	path_keywords = path_join(dir_docs, "keywords.ini")
	'' a plankton.ini next to plankton.exe makes the installation portable
	if plat_exists(path_join(dir_app, "plankton.ini")) then
		ini_path = path_join(dir_app, "plankton.ini")
	else
		ini_path = path_join(plat_config_dir(), "plankton.ini")
	end if
	settings_load()
	dim as string kwt
	if plat_read_file(path_keywords, kwt) then
		kw_load_text(kwt)
	else
		smap_init(kwmap, 64) : smap_init(kwfirst, 16)
	end if
	kw_add_extras()
	help_load(path_help)
	menus_init()
	tools_init()
	app_layout()
	if len(str_trim(cmdline)) then
		dim as string a = str_trim(cmdline)
		if left(a, 1) = """" then a = mid(a, 2, instr(2, a, """") - 2)
		if path_ext(a) = "KBP" then project_open(plat_full_path(a)) else app_open_file(a)
	else
		session_restore()
	end if
	if ndocs = 0 then
		if not proj.isopen then
			'' the first start: show where to begin
			dim as string hello = path_join(dir_examples, "basics" & PATH_SEP & "hello.kb")
			if ini_get(ini, "session", "seen", "") = "" andalso plat_exists(hello) then app_open_file(hello)
		end if
	end if
	ini_set(ini, "session", "seen", "1")
	if ndocs = 0 then app_new_doc()
	side_rebuild()
	msgs_rebuild()
	log_add("Plankton " & PLANKTON_BUILD & " for kalk" & u8_chr(&hFC) & "lBASIC")
	log_add("kbc:    " & path_kbc & iif(plat_exists(path_kbc), "", "   (missing)"))
	log_add("TinyCC: " & path_tcc & iif(plat_exists(path_tcc), "", "   (missing)"))
	log_add("GDB:    " & path_gdb)
	log_add(nkw & " keywords and commands from " & path_file(path_keywords) & ", " & nhelp & " help topics")
	log_sync()
	set_status("Plankton " & PLANKTON_VERSION & ": F1 help, F10 menu, F9 make, Ctrl+F9 run", 6)
end sub

sub app_shutdown()
	session_save()
end sub

function app_close_request() as boolean
	app_cmd(CMD_EXIT)
	return quitting
end function

sub app_drop_file(byref path as const string)
	app_open_file(path)
end sub

'' ------------------------------------------------------------ commands

function app_cmd_state(byval cmd as integer) as integer
	dim as boolean hd = have_doc()
	dim as boolean sel = hd andalso ed_has_sel()
	dim as boolean busy = is_busy()
	dim as boolean stopped = dbg_state = DS_STOPPED
	select case cmd
	case CMD_SAVE, CMD_SAVEAS, CMD_CLOSE, CMD_SELALL, CMD_INDENT, CMD_OUTDENT, CMD_COMMENT, CMD_DUPLINE, CMD_DELLINE, _
	     CMD_FIND, CMD_REPLACE, CMD_GOTO, CMD_BOOKMARK, CMD_NEXTBM, CMD_COMPLETE, CMD_CODETIP, CMD_GOTODEF, CMD_OPENSEL
		return iif(hd, 1, 0)
	case CMD_PASTE : return iif(hd, 1, 0)
	case CMD_FINDNEXT : return iif(hd andalso len(find_text) > 0, 1, 0)
	case CMD_UNDO : return iif(hd andalso docs(cur_doc).upos > 0, 1, 0)
	case CMD_REDO : return iif(hd andalso docs(cur_doc).upos < docs(cur_doc).nundo, 1, 0)
	case CMD_CUT, CMD_COPY, CMD_CLEAR : return iif(sel, 1, 0)
	case CMD_OVERWRITE : return 1 or iif(overwrite_mode, 2, 0)
	case CMD_SAVEALL
		for i as integer = 0 to ndocs - 1
			if doc_modified(docs(i)) then return 1
		next
		return 0
	case CMD_CLOSEPROJ, CMD_ADDITEM, CMD_ADDNEW, CMD_PROJOPTS, CMD_PROJFOLDER : return iif(proj.isopen, 1, 0)
	case CMD_REMITEM, CMD_SETMAIN
		return iif(proj.isopen andalso hd andalso proj_has_source(proj, docs(cur_doc).path) >= 0, 1, 0)
	case CMD_RECENT0 to CMD_RECENT5 : return iif(len(recent(cmd - CMD_RECENT0)), 1, 0)
	case CMD_WIN0 to CMD_WIN7 : return iif(cmd - CMD_WIN0 < ndocs, 1, 0) or iif(cmd - CMD_WIN0 = cur_doc, 2, 0)
	case CMD_COMPILE, CMD_MAKE, CMD_BUILDALL, CMD_CLEAN : return iif(not busy andalso not dbg_active() andalso (hd orelse proj.isopen), 1, 0)
	case CMD_RUN : return iif(not busy andalso (hd orelse proj.isopen) andalso (dbg_state = DS_NONE orelse stopped), 1, 0)
	case CMD_DEBUG : return iif(not busy andalso (hd orelse proj.isopen) andalso (dbg_state = DS_NONE orelse stopped), 1, 0)
	case CMD_TRACE, CMD_STEP, CMD_GOTOCURSOR : return iif(not busy andalso (hd orelse proj.isopen) andalso (dbg_state = DS_NONE orelse stopped), 1, 0)
	case CMD_STEPOUT : return iif(stopped, 1, 0)
	case CMD_RESET : return iif(dbg_active() orelse runjob.h <> 0 orelse busy, 1, 0)
	case CMD_PAUSE : return iif(dbg_state = DS_RUNNING, 1, 0)
	case CMD_EVAL, CMD_CALLSTACK : return iif(stopped, 1, 0)
	case CMD_BREAK : return iif(hd, 1, 0)
	case CMD_CFG_DEBUG
		return 1 or iif(iif(proj.isopen, proj.config, single_cfg) = CFG_DEBUG, 2, 0)
	case CMD_CFG_RELEASE
		return 1 or iif(iif(proj.isopen, proj.config, single_cfg) = CFG_RELEASE, 2, 0)
	case CMD_THEME0 to CMD_THEME2 : return 1 or iif(theme_index = cmd - CMD_THEME0, 2, 0)
	case CMD_ZOOM : return 1 or iif(zoomed, 2, 0)
	case CMD_TOGGLESIDE : return 1 or iif(show_side, 2, 0)
	case CMD_TOGGLEBOTTOM : return 1 or iif(show_bottom, 2, 0)
	case CMD_TOGGLETOOL : return 1 or iif(show_toolbar, 2, 0)
	case CMD_NEXTWIN, CMD_PREVWIN : return iif(ndocs > 1, 1, 0)
	case CMD_PREVERR, CMD_NEXTERR : return iif(nmsgs > 0, 1, 0)
	end select
	return 1
end function

sub show_options_popup()
	'' what the left soft key offers depends on where the focus is
	opt_begin()
	if dbg_state = DS_STOPPED then
		opt_add("Continue", CMD_RUN)
		opt_add("Step over", CMD_STEP)
		opt_add("Trace into", CMD_TRACE)
		opt_add("Step out", CMD_STEPOUT)
		opt_add("Evaluate...", CMD_EVAL)
		opt_add("Add watch...", CMD_WATCH)
		opt_add("Stop debugging", CMD_RESET)
	elseif focus = FOCUS_EDITOR then
		opt_add("Make", CMD_MAKE)
		opt_add("Run", CMD_RUN)
		opt_add("Debug", CMD_DEBUG)
		opt_add("Check", CMD_COMPILE)
		opt_add("Find...", CMD_FIND)
		opt_add("Go to line...", CMD_GOTO)
		opt_add("Toggle breakpoint", CMD_BREAK)
		opt_add("Complete word", CMD_COMPLETE)
		opt_add("Help on word", CMD_HELP)
		opt_add("Save", CMD_SAVE)
		opt_add("Close", CMD_CLOSE)
	elseif focus = FOCUS_SIDE then
		opt_add("Open", CMD_OPENSEL)
		opt_add("New file in project...", CMD_ADDNEW)
		opt_add("Add file...", CMD_ADDITEM)
		opt_add("Project options...", CMD_PROJOPTS)
		opt_add("Open project...", CMD_OPENPROJ)
	else
		opt_add("Next error", CMD_NEXTERR)
		opt_add("Previous error", CMD_PREVERR)
		opt_add("Make", CMD_MAKE)
	end if
	opt_add("Environment...", CMD_ENV)
	opt_add("Exit", CMD_EXIT)
	opt_show()
end sub

sub start_run_or_continue(byval act as integer)
	if dbg_state = DS_STOPPED then
		select case act
		case ACT_RUN, ACT_DEBUG : debug_continue()
		case ACT_TRACE : debug_step(true)
		case ACT_STEP : debug_step(false)
		case ACT_CURSOR
			if have_doc() andalso len(docs(cur_doc).path) then debug_run_to(docs(cur_doc).path, docs(cur_doc).cur.ln + 1)
		end select
		return
	end if
	if act = ACT_RUN then
		'' Run uses the debugger only when there are breakpoints to stop at
		dim as boolean any_bp = false
		for d as integer = 0 to ndocs - 1
			for l as integer = 0 to docs(d).nlines - 1
				if (docs(d).marks(l) and MARK_BREAK) then any_bp = true : exit for
			next
			if any_bp then exit for
		next
		if any_bp then act = ACT_DEBUG
	end if
	if act = ACT_CURSOR then
		if not have_doc() orelse len(docs(cur_doc).path) = 0 then return
		job.cursor_file = docs(cur_doc).path
		job.cursor_line = docs(cur_doc).cur.ln + 1
	end if
	build_start(false, act)
end sub

sub app_cmd(byval cmd as integer)
	menu_close()
	opt_open = false
	select case cmd
	case CMD_ABOUT : about_dialog()
	case CMD_REPAINT : app_metrics_changed()
	case CMD_NEW : app_new_doc()
	case CMD_NEWPROJ : newproj_dialog()
	case CMD_OPEN
		file_dialog(DLG_OPEN, "Open a file", "*.kb;*.kbi;*.txt;*.md;*.kbp", iif(have_doc() andalso len(docs(cur_doc).path), path_dir(docs(cur_doc).path), iif(proj.isopen, proj.folder, last_dir)))
	case CMD_OPENPROJ
		file_dialog(DLG_OPENPROJ, "Open a project", "*.kbp", iif(proj.isopen, path_dir(proj.folder), last_dir))
	case CMD_SAVE : if have_doc() then app_save_doc(cur_doc, false, 0)
	case CMD_SAVEAS : if have_doc() then app_save_doc(cur_doc, true, 0)
	case CMD_SAVEALL
		for i as integer = 0 to ndocs - 1
			if doc_modified(docs(i)) andalso len(docs(i).path) then write_doc(i, docs(i).path)
		next
		menus_refresh()
		set_status("All files saved")
	case CMD_CLOSE : if have_doc() then app_close_doc(cur_doc)
	case CMD_CLOSEPROJ : project_close()
	case CMD_EXIT
		'' ask about each modified document in turn
		for i as integer = 0 to ndocs - 1
			if doc_modified(docs(i)) andalso not discard_ok(i) then
				cur_doc = i
				msgbox("Exit", doc_display_name(i) & " has been modified." & chr(10) & "Save it before leaving?", "YNC", ASK_EXIT, i)
				return
			end if
		next
		if dbg_active() then debug_stop()
		quitting = true
		app_shutdown()
		plat_quit()
	case CMD_RECENT0 to CMD_RECENT5
		dim as string p = recent(cmd - CMD_RECENT0)
		if path_ext(p) = "KBP" then project_open(p) else app_open_file(p)
	case CMD_UNDO
		if have_doc() andalso doc_undo(docs(cur_doc)) then ed_ensure_visible()
	case CMD_REDO
		if have_doc() andalso doc_redo(docs(cur_doc)) then ed_ensure_visible()
	case CMD_CUT
		if ed_has_sel() then
			plat_clipboard_set(str_replace(ed_sel_text(), chr(10), chr(13, 10)))
			doc_new_group(docs(cur_doc)) : ed_delete_sel() : doc_new_group(docs(cur_doc))
		end if
	case CMD_COPY
		if ed_has_sel() then plat_clipboard_set(str_replace(ed_sel_text(), chr(10), chr(13, 10)))
	case CMD_PASTE
		if have_doc() then
			dim as string t = str_replace(plat_clipboard_get(), chr(13, 10), chr(10))
			t = str_replace(t, chr(13), chr(10))
			t = str_replace(t, chr(9), space(tab_width))
			doc_new_group(docs(cur_doc))
			ed_insert(t, 3)
			doc_new_group(docs(cur_doc))
		end if
	case CMD_CLEAR
		if ed_has_sel() then doc_new_group(docs(cur_doc)) : ed_delete_sel()
	case CMD_SELALL
		if have_doc() then docs(cur_doc).anchor = mkpos(0, 0) : docs(cur_doc).cur = doc_end_pos(docs(cur_doc))
	case CMD_INDENT : if have_doc() then ed_indent(false)
	case CMD_OUTDENT : if have_doc() then ed_indent(true)
	case CMD_COMMENT : ed_toggle_comment()
	case CMD_DUPLINE : if have_doc() then ed_duplicate_line()
	case CMD_DELLINE : if have_doc() then ed_delete_line()
	case CMD_COMPLETE : focus = FOCUS_EDITOR : ac_start(true)
	case CMD_CODETIP
		focus = FOCUS_EDITOR : tip_popup = true : ed_codetip_update()
	case CMD_OVERWRITE : overwrite_mode = not overwrite_mode
	case CMD_FIND : find_dialog(false)
	case CMD_REPLACE : find_dialog(true)
	case CMD_FINDNEXT : app_find_next(true)
	case CMD_FINDFILES
		dim as string seed = ed_sel_text()
		if len(seed) = 0 orelse instr(seed, chr(10)) then seed = context_word()
		findfiles_dialog(seed)
	case CMD_GOTO : goto_dialog()
	case CMD_GOTODEF : app_goto_declaration()
	case CMD_OPENSEL
		if focus = FOCUS_SIDE then side_activate() else app_open_include()
	case CMD_BOOKMARK
		if have_doc() then
			docs(cur_doc).marks(docs(cur_doc).cur.ln) xor= MARK_BOOKMARK
			marks_to_ini()
		end if
	case CMD_NEXTBM
		if have_doc() then
			with docs(cur_doc)
				for k as integer = 1 to .nlines
					dim as integer l = (.cur.ln + k) mod .nlines
					if (.marks(l) and MARK_BOOKMARK) then ed_goto(l, 0) : exit for
				next
			end with
		end if
	case CMD_PREVERR : app_next_error(-1)
	case CMD_NEXTERR : app_next_error(1)
	case CMD_RUN : start_run_or_continue(ACT_RUN)
	case CMD_DEBUG : start_run_or_continue(ACT_DEBUG)
	case CMD_TRACE : start_run_or_continue(ACT_TRACE)
	case CMD_STEP : start_run_or_continue(ACT_STEP)
	case CMD_GOTOCURSOR : start_run_or_continue(ACT_CURSOR)
	case CMD_STEPOUT : debug_step_out()
	case CMD_RESET
		if dbg_active() then debug_stop()
		if job.h then plat_proc_kill(job.h) : log_add("Build stopped")
		if runjob.h then plat_proc_kill(runjob.h)
		set_status("Program reset")
	case CMD_PAUSE : debug_pause()
	case CMD_ARGS
		simple_field_dialog(DLG_ARGS, "Program arguments", "~Arguments passed to the program", iif(proj.isopen, proj.args, ini_get(ini, "run", "args", "")))
	case CMD_COMPILE : build_start(true, ACT_NONE)
	case CMD_MAKE : build_start(false, ACT_NONE)
	case CMD_BUILDALL : build_start(false, ACT_NONE, true)
	case CMD_CLEAN : build_clean()
	case CMD_CFG_DEBUG, CMD_CFG_RELEASE
		dim as integer c = iif(cmd = CMD_CFG_DEBUG, CFG_DEBUG, CFG_RELEASE)
		if proj.isopen then
			proj.config = c
			plat_write_file(proj.path, proj_text(proj))
			side_rebuild()
		else
			single_cfg = c
		end if
	case CMD_BREAK
		if have_doc() then app_toggle_breakpoint(docs(cur_doc).cur.ln)
	case CMD_BPLIST : bplist_dialog()
	case CMD_BPCLEAR
		for d as integer = 0 to ndocs - 1
			for l as integer = 0 to docs(d).nlines - 1
				if (docs(d).marks(l) and MARK_BREAK) then app_toggle_breakpoint(-1 - (d * 1000000 + l))
			next
		next
		ini_remove_section(ini, "breakpoints")
	case CMD_WATCH
		simple_field_dialog(DLG_WATCH, "Add watch", "~Watch expression (kalk" & u8_chr(&hFC) & "lBASIC names)", context_word())
	case CMD_EVAL : eval_dialog(iif(ed_has_sel(), ed_sel_text(), context_word()))
	case CMD_CALLSTACK : bottom_tab = BT_DEBUG : show_bottom = true : focus = FOCUS_BOTTOM : debug_pane = 0 : app_layout()
	case CMD_GDBCMD : bottom_tab = BT_GDB : show_bottom = true : focus = FOCUS_BOTTOM : app_layout()
	case CMD_ADDITEM
		file_dialog(DLG_ADDITEM, "Add a file to " & proj.name, "*.kb;*.kbi;*.txt", proj.folder)
	case CMD_ADDNEW
		simple_field_dialog(DLG_ADDNEW, "New file in " & proj.name, "~Name of the new source file", "module.kb")
	case CMD_REMITEM
		dim as integer k = proj_has_source(proj, docs(cur_doc).path)
		if k = 0 then
			show_note("Project", "The main program cannot be removed." & chr(10) & "Set another file as the main program first.")
		elseif k > 0 then
			proj_remove_source(k, proj)
			plat_write_file(proj.path, proj_text(proj))
			side_rebuild()
		end if
	case CMD_SETMAIN
		dim as integer k = proj_has_source(proj, docs(cur_doc).path)
		if k > 0 then
			swap proj.sources(0), proj.sources(k)
			plat_write_file(proj.path, proj_text(proj))
			side_rebuild()
			set_status(path_file(docs(cur_doc).path) & " is now the main program")
		end if
	case CMD_PROJOPTS : projopts_dialog()
	case CMD_PROJFOLDER : plat_shell_open(proj.folder)
	case CMD_ENV : env_dialog()
	case CMD_DIRS : dirs_dialog()
	case CMD_THEME0 to CMD_THEME2
		theme_select(cmd - CMD_THEME0)
		app_apply_env()
	case CMD_FOCUSNEXT
		do
			focus = (focus + 1) mod 3
		loop until (focus = FOCUS_EDITOR) orelse (focus = FOCUS_SIDE andalso show_side andalso not zoomed) orelse (focus = FOCUS_BOTTOM andalso show_bottom andalso not zoomed)
	case CMD_NEXTWIN : if ndocs > 1 then cur_doc = (cur_doc + 1) mod ndocs : side_rebuild()
	case CMD_PREVWIN : if ndocs > 1 then cur_doc = (cur_doc - 1 + ndocs) mod ndocs : side_rebuild()
	case CMD_WIN0 to CMD_WIN7
		if cmd - CMD_WIN0 < ndocs then cur_doc = cmd - CMD_WIN0 : focus = FOCUS_EDITOR : side_rebuild()
	case CMD_ZOOM : zoomed = not zoomed : app_layout()
	case CMD_TOGGLESIDE : show_side = not show_side : zoomed = false : app_layout()
	case CMD_TOGGLEBOTTOM : show_bottom = not show_bottom : zoomed = false : app_layout()
	case CMD_TOGGLETOOL : show_toolbar = not show_toolbar : app_layout()
	case CMD_HELP
		if focus = FOCUS_EDITOR then app_help_context() else help_show(help_find("PLANKTON-HELP"))
	case CMD_HELPINDEX : help_show_index()
	case CMD_HELPSEARCH : app_help_context()
	case CMD_HELPCONTENTS : help_show(help_find("CONTENTS"))
	case CMD_HELP_KEYS : help_show(help_find("PLANKTON-KEYS"))
	case CMD_HELP_MANUAL : help_show(help_find("MANUAL"))
	case CMD_HELP_COMMANDS : help_show(help_find("COMMANDS"))
	case CMD_HELP_RUNTIME : help_show(help_find("RUNTIME"))
	case CMD_HELP_ZELLE : help_show(help_find("ZELLE"))
	case CMD_HELP_PLANKTON : help_show(help_find("PLANKTON-HELP"))
	case CMD_OPTIONS : show_options_popup()
	case CMD_BACK
		if help_open then
			help_open = false
		elseif ndlg > 0 then
			dlg_pressed(dlgs(ndlg - 1), ID_CANCEL)
		elseif dbg_active() then
			debug_stop()
		else
			app_cmd(CMD_EXIT)
		end if
	end select
	plat_invalidate()
end sub

sub app_msg_result(byval ask as integer, byval id as integer, byval tag as integer, byref tag_s as const string)
	select case ask
	case ASK_CLOSE, ASK_EXIT
		if id = ID_CANCEL then return
		if id = ID_YES then
			if len(docs(tag).path) = 0 then
				app_save_doc(tag, true, iif(ask = ASK_EXIT, CMD_EXIT, CMD_CLOSE))
				return
			end if
			if not write_doc(tag, docs(tag).path) then return
		else
			discard_ok(tag) = true
		end if
		if ask = ASK_CLOSE then close_doc_now(tag) else app_cmd(CMD_EXIT)
	case ASK_RELOAD
		if id = ID_YES then app_reload_doc(tag)
	case ASK_REPLACE_ONE
		if id = ID_YES andalso ed_has_sel() then
			doc_new_group(docs(cur_doc))
			ed_insert(replace_text, 3)
			doc_new_group(docs(cur_doc))
		end if
		if id <> ID_CANCEL then
			app_find_next(false)
			if ed_has_sel() then msgbox("Replace", "Replace this occurrence?", "YNC", ASK_REPLACE_ONE)
		end if
	end select
end sub

sub app_file_chosen(byval kind as integer, byref path as const string, byval tag as integer)
	select case kind
	case DLG_OPEN : app_open_file(path)
	case DLG_OPENPROJ : project_open(path)
	case DLG_SAVEAS
		if tag >= 0 andalso tag < ndocs then
			if write_doc(tag, path) then
				recent_add(path)
				menus_refresh()
				side_rebuild()
				set_status("Saved " & path)
				dim as integer then_ = save_then
				save_then = 0
				if then_ = CMD_CLOSE then
					close_doc_now(tag)
				elseif then_ then
					app_cmd(then_)
				end if
			end if
		end if
	case DLG_ADDITEM
		proj_add_source(proj, path)
		plat_write_file(proj.path, proj_text(proj))
		side_rebuild()
		app_open_file(path)
	case DLG_ADDNEW
		if not plat_exists(path) then
			plat_write_file(path, "' " & path_file(path) & ", part of " & proj.name & chr(13, 10) & chr(13, 10))
		end if
		proj_add_source(proj, path)
		plat_write_file(proj.path, proj_text(proj))
		side_rebuild()
		app_open_file(path)
		set_status("Remember to #INCLUDE """ & path_file(path) & """ in the main program")
	end select
end sub

'' ------------------------------------------------------------ painting

'' the title pane: the mascot, the program and what is open in it
sub title_draw()
	dim as integer hh = 2 * CELLH
	if th.flat_title then
		gx_fill(0, 0, SCR_W, hh, th.title_top)
	else
		gx_vgrad(0, 0, SCR_W, hh, th.title_top, th.title_bot)
	end if
	dim as integer x = 1
	dim as integer iw = gx_image_w(IMG_MASCOT), ih = gx_image_h(IMG_MASCOT)
	if iw > 0 then
		gx_image(IMG_MASCOT, CELLW, (hh - ih) \ 2)
		x = (CELLW + iw + CELLW - 1) \ CELLW + 1
	end if
	'' two lines of text in the pane, the first a pixel off the top edge
	dim as integer y1 = 1, y2 = CELLH
	gx_text(x * CELLW, y1, "Plankton", th.title_fg, 0, GX_BOLD)
	dim as string sub_ = ""
	if proj.isopen then sub_ = proj.name & ": "
	if have_doc() then sub_ &= doc_display_name(cur_doc)
	gx_text(x * CELLW, y2, fit(sub_, COLS - x - 30), th.title_dim, 0, 0)
	dim as string state = ""
	if dbg_state = DS_RUNNING then state = "running"
	if dbg_state = DS_STOPPED then state = "stopped"
	if job.h then state = "building"
	if runjob.h then state = "running"
	'' on the right: what is going on, and the build configuration under it
	if len(state) then gx_text((COLS - 3 - len(state)) * CELLW, y1, "[" & state & "]", th.title_fg, 0, 0)
	dim as string cfg = iif(iif(proj.isopen, proj.config, single_cfg) = CFG_RELEASE, "Release", "Debug")
	cfg &= "  " & iif(proj.isopen andalso proj.compiler = "GCC", "GCC", "TinyCC") & "  x64"
	gx_text((COLS - 1 - u8_len(cfg)) * CELLW, y2, cfg, th.title_dim, 0, 0)
end sub

sub navi_draw()
	cfill(0, 2, COLS, 1, th.navi_bg)
	dim as integer x = 1
	ctext(0, 2, u8_chr(&h25C4), th.navi_fg, th.navi_bg)
	for i as integer = 0 to ndocs - 1
		dim as string t = " " & (i + 1) & ":" & doc_display_name(i) & iif(doc_modified(docs(i)), "*", "") & " "
		dim as integer w = u8_len(t)
		if x + w >= COLS - 1 then exit for
		dim as boolean act = (i = cur_doc)
		dim as ulong bg = iif(act, th.tab_act_bg, th.tab_bg), fg = iif(act, th.tab_act_fg, th.tab_fg)
		ctext(x, 2, t, fg, bg, GX_OPAQUE or iif(act, GX_BOLD, 0))
		x += w + 1
	next
	ctext(COLS - 1, 2, u8_chr(&h25BA), th.navi_fg, th.navi_bg)
end sub

function navi_hit(byval col as integer) as integer
	dim as integer x = 1
	for i as integer = 0 to ndocs - 1
		dim as integer w = u8_len(" " & (i + 1) & ":" & doc_display_name(i) & iif(doc_modified(docs(i)), "*", "") & " ")
		if col >= x andalso col < x + w then return i
		x += w + 1
	next
	return -1
end function

sub status_draw()
	dim as integer r = ROWS - 2
	cfill(0, r, COLS, 1, th.status_bg)
	dim as string right_ = ""
	if have_doc() then
		with docs(cur_doc)
			right_ = " Ln " & (.cur.ln + 1) & " Col " & (.cur.col + 1) & "  " & iif(overwrite_mode, "OVR", "INS") _
			         & "  UTF-8 " & iif(.crlf, "CRLF", "LF") & " "
		end with
	end if
	dim as integer rw = u8_len(right_)
	ctext(COLS - rw, r, right_, th.status_fg, th.status_bg)
	dim as integer w = COLS - rw - 1
	if plat_ticks() < status_until andalso len(status_msg) then
		ctext(1, r, fit(status_msg, w - 1), th.status_fg, th.status_bg)
	elseif hover_tool >= 0 andalso hover_tool < ntools then
		ctext(1, r, fit(tools(hover_tool).tip, w - 1), th.status_fg, th.status_bg)
	elseif len(tip_text) andalso focus = FOCUS_EDITOR then
		'' the parameters stay on the status line while the call is typed
		dim as string t = fit(tip_text, w - 1)
		ctext(1, r, t, th.status_fg, th.status_bg)
		if tip_b > tip_a andalso tip_b <= w - 1 then
			ctext(1 + tip_a, r, u8_mid(tip_text, tip_a, tip_b - tip_a), th.status_key, th.status_bg, GX_OPAQUE or GX_BOLD)
		end if
	else
		dim as string hint
		select case focus
		case FOCUS_SIDE : hint = "Enter: open   " & u8_chr(&h2190) & u8_chr(&h2192) & ": Project/Outline   F6: next window"
		case FOCUS_BOTTOM : hint = "Enter: go to message   Alt+F7/Alt+F8: previous/next error   F6: next window"
		case else : hint = "Ctrl+Space: complete   F1: help on word   Ctrl+F8: breakpoint   F6: next window"
		end select
		ctext(1, r, fit(hint, w - 1), th.status_fg, th.status_bg)
	end if
end sub

sub softkeys_draw()
	dim as integer r = ROWS - 1
	if th.flat_title then
		cfill(0, r, COLS, 1, th.soft_top)
	else
		gx_vgrad(0, r * CELLH, SCR_W, CELLH, th.soft_top, th.soft_bot)
	end if
	ctext(1, r, "Options", th.soft_fg, 0, GX_BOLD)
	dim as string rk = "Exit"
	if help_open orelse ndlg > 0 orelse menu_open >= 0 orelse opt_open then
		rk = "Back"
	elseif dbg_active() then
		rk = "Stop"
	end if
	ctext(COLS - 1 - len(rk), r, rk, th.soft_fg, 0, GX_BOLD)
	'' the key line between the soft keys
	dim as string keys(6) = {"F1", "F2", "F3", "Alt+F9", "F9", "Ctrl+F9", "F10"}
	dim as string what(6) = {"Help", "Save", "Open", "Check", "Make", "Run", "Menu"}
	dim as integer x = 10, limit = COLS - 8
	for i as integer = 0 to 6
		dim as integer n = len(keys(i)) + len(what(i)) + 3
		if x + n > limit then exit for
		ctext(x, r, keys(i), iif(th.flat_title, th.status_key, th.soft_fg), 0, GX_BOLD)
		ctext(x + len(keys(i)) + 1, r, what(i), iif(th.flat_title, th.soft_fg, th.title_dim), 0, 0)
		x += n
	next
end sub

sub note_draw()
	if len(note_text) = 0 then return
	if plat_ticks() > note_until then note_text = "" : return
	dim as string ls()
	dim as integer n
	split_lines(note_text, ls(), n)
	dim as integer w = u8_len(note_title) + 10
	for i as integer = 0 to n - 1
		if u8_len(ls(i)) + 10 > w then w = u8_len(ls(i)) + 10
	next
	if w > COLS - 4 then w = COLS - 4
	dim as integer h = n + 4
	dim as integer x = (COLS - w) \ 2, y = (ROWS - h) \ 2
	cshadow(x, y, w, h)
	if th.flat_title then
		cfill(x, y, w, h, th.note_top)
	else
		gx_vgrad(x * CELLW, y * CELLH, w * CELLW, h * CELLH, th.note_top, th.note_bot)
	end if
	cframe(x, y, x + w - 1, y + h - 1, th.frame, false)
	'' the information icon of a note
	dim as integer cx = (x + 2) * CELLW + CELLW \ 2, cy = (y + 1) * CELLH + CELLH \ 2, rr = CELLH \ 2 - 1
	for yy as integer = -rr to rr
		dim as integer hw = int(sqr(rr * rr - yy * yy))
		gx_fill(cx - hw, cy + yy, hw * 2 + 1, 1, th.menu_sel_bg)
	next
	gx_text(cx - CELLW \ 2, cy - CELLH \ 2, "i", &hFFFFFF, 0, GX_BOLD)
	ctext(x + 5, y + 1, fit(note_title, w - 7), th.note_fg, 0, GX_BOLD)
	for i as integer = 0 to n - 1
		ctext(x + 5, y + 2 + i, fit(ls(i), w - 7), th.note_fg, 0, 0)
	next
end sub

sub app_paint()
	caret_on = (int(plat_ticks() * 1.9) mod 2) = 0
	gx_fill(0, 0, SCR_W, SCR_H, th.desk)
	app_layout()
	title_draw()
	navi_draw()
	menubar_draw(3)
	if show_toolbar then toolbar_draw(4)
	dim as boolean modal = ndlg > 0 orelse help_open orelse menu_open >= 0 orelse opt_open
	if not zoomed then
		if show_side then side_draw(focus = FOCUS_SIDE andalso not modal)
		if show_bottom then bottom_draw(focus = FOCUS_BOTTOM andalso not modal)
	end if
	ed_draw(focus = FOCUS_EDITOR andalso not modal, cur_doc + 1)
	status_draw()
	softkeys_draw()
	if focus = FOCUS_EDITOR andalso not modal then ed_draw_popups()
	menu_draw()
	opt_draw(ROWS - 1)
	help_draw()
	dlg_draw_all()
	note_draw()
end sub

'' ------------------------------------------------------------ input

function shortcut(byval k as integer, byval mods as integer) as integer
	dim as boolean c = (mods and M_CTRL) <> 0, s = (mods and M_SHIFT) <> 0, a = (mods and M_ALT) <> 0
	select case k
	case K_F1 : return iif(s, CMD_HELPINDEX, iif(c, CMD_HELPSEARCH, CMD_HELP))
	case K_F1 + 1 : return iif(c, CMD_RESET, iif(s, CMD_NEXTBM, CMD_SAVE))
	case K_F1 + 2 : return iif(c, CMD_CALLSTACK, iif(a, CMD_CLOSE, iif(s, CMD_FINDNEXT, CMD_OPEN)))
	case K_F1 + 3 : return iif(c, CMD_EVAL, CMD_GOTOCURSOR)
	case K_F1 + 4 : return CMD_ZOOM
	case K_F1 + 5 : return CMD_FOCUSNEXT
	case K_F1 + 6 : return iif(c, CMD_WATCH, iif(a, CMD_PREVERR, CMD_TRACE))
	case K_F1 + 7 : return iif(c, CMD_BREAK, iif(a, CMD_NEXTERR, iif(s, CMD_STEPOUT, CMD_STEP)))
	case K_F1 + 8 : return iif(c, CMD_RUN, iif(a, CMD_COMPILE, iif(s, CMD_BUILDALL, CMD_MAKE)))
	case K_F1 + 10 : return iif(c, CMD_RUN, CMD_DEBUG)
	case K_F1 + 11 : return CMD_GOTODEF
	case K_APPS : return CMD_OPTIONS
	end select
	if c then
		select case k
		case asc("N") : return iif(s, CMD_NEWPROJ, CMD_NEW)
		case asc("O") : return iif(s, CMD_OPENPROJ, CMD_OPEN)
		case asc("S") : return iif(s, CMD_SAVEALL, CMD_SAVE)
		case asc("W") : return CMD_CLOSE
		case asc("Z") : return CMD_UNDO
		case asc("Y") : return CMD_REDO
		case asc("X") : return CMD_CUT
		case asc("C") : return CMD_COPY
		case asc("V") : return CMD_PASTE
		case asc("A") : return CMD_SELALL
		case asc("F") : return iif(s, CMD_FINDFILES, CMD_FIND)
		case asc("R"), asc("H") : return CMD_REPLACE
		case asc("L") : return iif(s, CMD_DELLINE, CMD_FINDNEXT)
		case asc("G") : return CMD_GOTO
		case asc("D") : return CMD_DUPLINE
		case asc("K") : return CMD_COMMENT
		case asc("B") : return CMD_BOOKMARK
		case K_TAB : return iif(s, CMD_PREVWIN, CMD_NEXTWIN)
		case K_ENTER : return CMD_OPENSEL
		end select
	end if
	if a andalso not c then
		select case k
		case asc("X") : return CMD_EXIT
		case asc("1") to asc("8") : return CMD_WIN0 + (k - asc("1"))
		end select
	end if
	return CMD_NONE
end function

sub app_key(byval k as integer, byval mods as integer)
	'' printable keys arrive again as characters; they are handled there
	dim as boolean printable = (k >= 32 andalso k < 256) andalso (mods and (M_CTRL or M_ALT)) = 0
	if len(note_text) andalso plat_ticks() < note_until then
		note_text = ""
		plat_invalidate()
		if k = K_ESC orelse k = K_ENTER orelse printable then return
	end if
	if help_open then
		if printable then return
		if help_keydown(k, mods) then return
	end if
	if ndlg > 0 then
		if printable then return
		dlg_key(dlgs(ndlg - 1), k, mods)
		plat_invalidate()
		return
	end if
	if opt_open then
		if printable then return
		opt_key(k)
		return
	end if
	if menu_open >= 0 orelse menu_bar_hot then
		if printable then return
		if menu_key(k, mods) then return
	end if
	if k = K_F1 + 9 andalso (mods and M_SHIFT) = 0 then
		menu_bar_hot = true
		menu_sel = 0
		plat_invalidate()
		return
	end if
	if k = K_F1 + 9 andalso (mods and M_SHIFT) then app_cmd(CMD_OPTIONS) : return
	'' Alt+letter opens a menu, unless it is a shortcut of its own
	dim as integer cmd = shortcut(k, mods)
	if cmd = CMD_NONE andalso (mods and M_ALT) andalso (mods and M_CTRL) = 0 andalso k < 256 then
		if menu_alt_letter(k) then return
	end if
	if cmd <> CMD_NONE then
		'' Tab, Enter and Ctrl+Space belong to the editor first
		app_cmd(cmd)
		return
	end if
	if printable then return
	select case focus
	case FOCUS_EDITOR
		if k = K_ESC then
			ac_close() : tip_popup = false
		else
			ed_key(k, mods)
		end if
	case FOCUS_SIDE
		if k = K_ESC then focus = FOCUS_EDITOR else side_key(k, mods)
	case FOCUS_BOTTOM
		if k = K_ESC then focus = FOCUS_EDITOR else bottom_key(k, mods)
	end select
	plat_invalidate()
end sub

sub app_char(byval cp as ulong)
	if len(note_text) andalso plat_ticks() < note_until then note_text = "" : plat_invalidate() : return
	if help_open then help_char(cp) : plat_invalidate() : return
	if ndlg > 0 then dlg_char(dlgs(ndlg - 1), cp) : plat_invalidate() : return
	dim as string u = ascii_upper(u8_chr(cp))
	if opt_open then
		if len(u) = 1 then opt_key(asc(u))
		return
	end if
	if menu_open >= 0 orelse menu_bar_hot then
		if len(u) = 1 then menu_key(asc(u), 0)
		return
	end if
	select case focus
	case FOCUS_EDITOR : ed_char(cp)
	case FOCUS_SIDE : lb_seek(side_list, cp, sp_h - 2)
	case FOCUS_BOTTOM : bottom_char(cp)
	end select
	plat_invalidate()
end sub

sub app_mouse(byval ev as integer, byval x as integer, byval y as integer, byval mods as integer)
	dim as integer col = x \ CELLW, row = y \ CELLH
	mouse_col = col : mouse_row = row
	if len(note_text) andalso plat_ticks() < note_until then
		if ev = MS_DOWN then note_text = "" : plat_invalidate()
		return
	end if
	'' the right button opens the Options list, as the left soft key does
	if ev = MS_RDOWN andalso ndlg = 0 andalso not help_open then
		menu_close()
		if row > body_top andalso col >= ed_x andalso col < ed_x + ed_w then focus = FOCUS_EDITOR
		app_cmd(CMD_OPTIONS)
		return
	end if
	if ndlg > 0 then
		dlg_mouse(dlgs(ndlg - 1), ev, col, row)
		plat_invalidate()
		return
	end if
	if help_open then
		help_mouse(ev, col, row)
		plat_invalidate()
		return
	end if
	if opt_open then
		opt_mouse(ev, col, row, ROWS - 1)
		return
	end if
	if menu_open >= 0 orelse (row = menu_row andalso ev = MS_DOWN) then
		if menu_mouse(ev, col, row) then plat_invalidate() : return
	end if
	'' toolbar hover and clicks
	dim as integer old_hover = hover_tool
	hover_tool = -1
	if show_toolbar andalso (row = 4 orelse row = 5) then
		hover_tool = tool_at(col)
		if ev = MS_DOWN andalso hover_tool >= 0 then
			if (app_cmd_state(tools(hover_tool).cmd) and 1) then app_cmd(tools(hover_tool).cmd)
		end if
		if hover_tool <> old_hover then plat_invalidate()
		return
	end if
	if hover_tool <> old_hover then plat_invalidate()
	'' document tabs in the navigation pane
	if row = 2 andalso ev = MS_DOWN then
		dim as integer t = navi_hit(col)
		if t >= 0 then cur_doc = t : focus = FOCUS_EDITOR : side_rebuild() : plat_invalidate()
		if col = 0 then app_cmd(CMD_PREVWIN)
		if col = COLS - 1 then app_cmd(CMD_NEXTWIN)
		return
	end if
	'' soft keys
	if row = ROWS - 1 andalso ev = MS_DOWN then
		if col < 9 then app_cmd(CMD_OPTIONS)
		if col >= COLS - 6 then app_cmd(CMD_BACK)
		return
	end if
	'' the splitters between the windows
	if ev = MS_UP then
		if drag_split then drag_split = 0 : settings_save()
		ed_mouse(ev, col, row, mods)
		return
	end if
	if ev = MS_MOVE andalso drag_split then
		'' held to what the layout will show, so a drag never stores more
		if drag_split = 1 then side_w = iif(col + 1 > COLS \ 3, COLS \ 3, iif(col + 1 < 16, 16, col + 1))
		if drag_split = 2 then
			dim as integer most = (body_bot - body_top + 1) \ 3
			bottom_h = body_bot - row + 1
			if bottom_h > most then bottom_h = most
			if bottom_h < 4 then bottom_h = 4
		end if
		app_layout()
		plat_invalidate()
		return
	end if
	if ev = MS_DOWN andalso not zoomed then
		if show_side andalso col = sp_x + sp_w - 1 andalso row > sp_y andalso row < sp_y + sp_h - 1 then drag_split = 1 : return
		if show_bottom andalso row = bp_y andalso panel_tab_hit(bp_x, BOTTOM_TABS, col) < 0 then drag_split = 2 : return
	end if
	if ev = MS_MOVE then
		if focus = FOCUS_EDITOR then ed_mouse(ev, col, row, mods) : plat_invalidate()
		return
	end if
	if not zoomed andalso show_side andalso col >= sp_x andalso col < sp_x + sp_w andalso row >= sp_y andalso row < sp_y + sp_h then
		focus = FOCUS_SIDE
		side_mouse(ev, col, row)
	elseif not zoomed andalso show_bottom andalso row >= bp_y andalso row < bp_y + bp_h then
		focus = FOCUS_BOTTOM
		bottom_mouse(ev, col, row)
	elseif col >= ed_x andalso col < ed_x + ed_w andalso row >= ed_y andalso row < ed_y + ed_h then
		'' the close box and the zoom box on the frame
		if row = ed_y andalso ev = MS_DOWN then
			if col >= ed_x + 2 andalso col <= ed_x + 4 then app_cmd(CMD_CLOSE) : return
			if col >= ed_x + ed_w - 4 andalso col <= ed_x + ed_w - 2 then app_cmd(CMD_ZOOM) : return
		end if
		focus = FOCUS_EDITOR
		ed_mouse(ev, col, row, mods)
	end if
	plat_invalidate()
end sub

sub app_wheel(byval lines_ as integer, byval x as integer, byval y as integer, byval mods as integer)
	dim as integer col = x \ CELLW, row = y \ CELLH
	if help_open then help_wheel(lines_) : plat_invalidate() : return
	if ndlg > 0 then
		dim as integer f = dlg_hit(dlgs(ndlg - 1), col, row)
		if f >= 0 andalso dlgs(ndlg - 1).ctl(f).kind = CT_LIST then panel_wheel(dlgs(ndlg - 1).ctl(f).lst, lines_, dlgs(ndlg - 1).ctl(f).h)
		plat_invalidate()
		return
	end if
	if not zoomed andalso show_side andalso col < sp_x + sp_w andalso row >= sp_y andalso row < sp_y + sp_h then
		panel_wheel(side_list, lines_, sp_h - 2)
	elseif not zoomed andalso show_bottom andalso row >= bp_y then
		select case bottom_tab
		case BT_MESSAGES : panel_wheel(msg_list, lines_, bp_h - 2)
		case BT_BUILD : panel_wheel(log_list, lines_, bp_h - 2)
		case BT_DEBUG
			if debug_pane = 0 then panel_wheel(stack_list, lines_, bp_h - 3) else panel_wheel(var_list, lines_, bp_h - 3)
		case BT_GDB : panel_wheel(gdb_list, lines_, bp_h - 3)
		end select
	else
		ed_wheel(lines_)
	end if
	plat_invalidate()
end sub

sub app_tick()
	static as double last_blink
	jobs_poll()
	debug_poll()
	dim as double t = plat_ticks()
	if t - last_blink > 0.26 then
		last_blink = t
		plat_invalidate()          '' the caret blinks, notes expire
	end if
	if t - last_check_files > 2 andalso ndlg = 0 then
		last_check_files = t
		check_files_changed()
	end if
end sub
