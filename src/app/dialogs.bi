'' dialogs.bi - Plankton's dialogs.
''
'' Each dialog is built from the generic controls in widgets.bi; what its
'' buttons do is decided in dlg_pressed below.  The file dialogs are drawn
'' on the grid like everything else, not the Windows common dialogs.

#pragma once
#include once "debug.bi"
#include once "help.bi"

enum
	DLG_MSG = 1, DLG_OPEN, DLG_SAVEAS, DLG_OPENPROJ, DLG_ADDITEM, DLG_ADDNEW, DLG_SEARCH, DLG_REPLACE, DLG_GOTO
	DLG_NEWPROJ, DLG_PROJOPTS, DLG_ENV, DLG_DIRS, DLG_ABOUT, DLG_ARGS, DLG_WATCH, DLG_EVAL, DLG_FINDFILES, DLG_BPLIST
end enum

'' what a message box answer leads to
enum
	ASK_NONE = 0, ASK_CLOSE, ASK_EXIT, ASK_OVERWRITE, ASK_RELOAD, ASK_CLOSEPROJ, ASK_REPLACE_ONE
end enum

const MAX_DLG = 3
dim shared dlgs(MAX_DLG - 1) as Dialog
dim shared ndlg as integer

'' find/replace settings, kept between uses
dim shared as string find_text, replace_text
dim shared as boolean find_case, find_whole, find_back, find_global

declare sub app_msg_result(byval ask as integer, byval id as integer, byval tag as integer, byref tag_s as const string)
declare sub app_file_chosen(byval kind as integer, byref path as const string, byval tag as integer)
declare sub app_new_project(byref name_ as const string, byref folder as const string, byval template as integer)
declare sub app_find_next(byval show_fail as boolean)
declare sub app_replace_all()
declare sub app_find_in_files(byref what as const string)
declare sub app_apply_env()
declare sub session_save()

function dlg_top() byref as Dialog
	return dlgs(ndlg - 1)
end function

function dlg_new(byval kind as integer, byref title as const string, byval w as integer, byval h as integer) byref as Dialog
	if ndlg >= MAX_DLG then ndlg = MAX_DLG - 1
	ndlg += 1
	if w > COLS - 2 then w = COLS - 2
	if h > ROWS - 4 then h = ROWS - 4
	dlg_begin(dlgs(ndlg - 1), kind, title, w, h)
	plat_invalidate()
	return dlgs(ndlg - 1)
end function

sub dlg_close()
	if ndlg > 0 then ndlg -= 1
	plat_invalidate()
end sub

'' ------------------------------------------------------------ message box

'' buttons: "YN" yes/no, "YNC" yes/no/cancel, "O" ok, "OC" ok/cancel
sub msgbox(byref title as const string, byref text as const string, byref buttons as const string, _
           byval ask as integer = ASK_NONE, byval tag as integer = 0, byref tag_s as const string = "")
	dim as string ls()
	dim as integer n
	split_lines(text, ls(), n)
	dim as integer w = 34
	for i as integer = 0 to n - 1
		if u8_len(ls(i)) + 6 > w then w = u8_len(ls(i)) + 6
	next
	if w < len(buttons) * 12 + 6 then w = len(buttons) * 12 + 6
	if w > 70 then w = 70
	dim as integer h = n + 5
	dim byref as Dialog d = dlg_new(DLG_MSG, title, w, h)
	d.tag = ask
	d.tag_s = tag_s
	d.ctl(0).value = 0
	dlg_add(d, CT_TEXT, 2, 1, w - 6, n, text)
	dim as integer nb = len(buttons)
	dim as integer bw = 10, total = nb * bw + (nb - 1) * 2
	dim as integer x = (w - 2 - total) \ 2
	for i as integer = 0 to nb - 1
		dim as string b = mid(buttons, i + 1, 1)
		select case b
		case "Y" : dlg_button(d, x, h - 3, bw, "~Yes", ID_YES, i = 0)
		case "N" : dlg_button(d, x, h - 3, bw, "~No", ID_NO)
		case "C" : dlg_button(d, x, h - 3, bw, "Cancel", ID_CANCEL)
		case "O" : dlg_button(d, x, h - 3, bw, "OK", ID_OK, true)
		end select
		x += bw + 2
	next
	'' message boxes keep the number of the thing they ask about
	d.ctl(0).group = tag
	d.focus = 1
	dlg_fit(d)
end sub

'' ------------------------------------------------------------ file dialog

const FD_NAME = 0, FD_FILES = 2, FD_DIR = 3, FD_INFO = 4

sub fd_fill(byref d as Dialog)
	dim as string folder = d.tag_s
	dim as string filter = d.ctl(FD_NAME).fld.text
	if instr(filter, "*") = 0 andalso instr(filter, "?") = 0 then filter = d.ctl(FD_DIR).text
	with d.ctl(FD_FILES)
		lb_clear(.lst)
		dim as string names()
		dim as boolean isdir()
		dim as integer n = plat_list_dir(folder, names(), isdir())
		'' folders first, then files that match, both sorted
		dim as string dirs_(any), files_(any)
		dim as integer nd = 0, nf = 0
		redim dirs_(n) : redim files_(n)
		dim as string pats = ascii_upper(filter) & ";"
		for i as integer = 0 to n - 1
			if isdir(i) then
				if names(i) <> "." andalso names(i) <> ".." then dirs_(nd) = names(i) : nd += 1
			else
				'' *.kb;*.kbi style patterns, matched on the extension only
				dim as boolean ok = false
				dim as integer p = 1
				do
					dim as integer k = instr(p, pats, ";")
					if k = 0 then exit do
					dim as string pat = str_trim(mid(pats, p, k - p))
					if pat = "*.*" orelse pat = "*" then
						ok = true
					elseif left(pat, 2) = "*." then
						ok = ok orelse path_ext(names(i)) = mid(pat, 3)
					else
						ok = ok orelse ascii_upper(names(i)) = pat
					end if
					p = k + 1
				loop
				if ok then files_(nf) = names(i) : nf += 1
			end if
		next
		for a as integer = 1 to nd - 1
			for b as integer = a to 1 step -1
				if lcase(dirs_(b - 1)) > lcase(dirs_(b)) then swap dirs_(b - 1), dirs_(b) else exit for
			next
		next
		for a as integer = 1 to nf - 1
			for b as integer = a to 1 step -1
				if lcase(files_(b - 1)) > lcase(files_(b)) then swap files_(b - 1), files_(b) else exit for
			next
		next
		for i as integer = 0 to nf - 1
			lb_add(.lst, files_(i), 0)
		next
		if len(path_dir(folder)) andalso len(folder) > 3 then lb_add(.lst, ".." & PATH_SEP, 1)
		for i as integer = 0 to nd - 1
			lb_add(.lst, dirs_(i) & PATH_SEP, 1)
		next
		dim as string drives = plat_drives()
		dim as integer p = 1
		do
			dim as integer k = instr(p, drives, "|")
			if k = 0 then exit do
			lb_add(.lst, "[" & left(mid(drives, p, k - p), 2) & "]", 2)
			p = k + 1
		loop
		.lst.sel = 0 : .lst.top = 0
	end with
	'' the folder and filter, shortened from the left so the end shows
	d.ctl(FD_INFO).text = path_short(path_join(folder, filter), d.ctl(FD_INFO).w)
end sub

'' kind: DLG_OPEN, DLG_SAVEAS, DLG_OPENPROJ, DLG_ADDITEM
sub file_dialog(byval kind as integer, byref title as const string, byref filter as const string, byref folder as const string, _
                byref name_ as const string = "", byval tag as integer = 0)
	dim byref as Dialog d = dlg_new(kind, title, 60, 20)
	dlg_add(d, CT_FIELD, 2, 2, 40, 1, "")                     '' FD_NAME
	dlg_add(d, CT_LABEL, 2, 1, 10, 1, "~Name")
	dlg_add(d, CT_LIST, 2, 5, 40, 10, "")                     '' FD_FILES
	dlg_add(d, CT_LABEL, 2, 4, 0, 1, "")                      '' FD_DIR: holds the filter, not drawn
	dlg_add(d, CT_LABEL, 2, 16, 54, 1, "")                    '' FD_INFO
	dlg_add(d, CT_LABEL, 2, 4, 10, 1, "~Files")
	dim as string verb = iif(kind = DLG_SAVEAS, "~Save", iif(kind = DLG_ADDITEM, "~Add", "~Open"))
	dlg_button(d, 45, 2, 11, verb, ID_OK, true)
	dlg_button(d, 45, 4, 11, "Cancel", ID_CANCEL)
	dlg_button(d, 45, 6, 11, "Help", ID_HELP)
	d.ctl(FD_DIR).text = filter
	d.tag = tag
	dim as string f = folder
	if len(f) = 0 orelse not plat_is_dir(f) then f = plat_cwd()
	d.tag_s = f
	tf_set(d.ctl(FD_NAME).fld, iif(len(name_), name_, filter))
	d.focus = FD_NAME
	fd_fill(d)
	dlg_fit(d)
end sub

private sub fd_enter(byref d as Dialog, byref nm0 as const string)
	dim as string nm = str_trim(nm0)
	if len(nm) = 0 then return
	if instr(nm, "*") orelse instr(nm, "?") then
		'' a new filter
		d.ctl(FD_DIR).text = nm
		fd_fill(d)
		return
	end if
	if left(nm, 1) = "[" andalso right(nm, 1) = "]" then
		d.tag_s = mid(nm, 2, 2) & PATH_SEP
		tf_set(d.ctl(FD_NAME).fld, d.ctl(FD_DIR).text)
		fd_fill(d)
		return
	end if
	dim as string full
	if nm = ".." & PATH_SEP orelse nm = ".." then
		full = path_dir(d.tag_s)
		if len(full) = 2 andalso mid(full, 2, 1) = ":" then full &= PATH_SEP
	else
		if right(nm, 1) = PATH_SEP then nm = left(nm, len(nm) - 1)
		full = plat_full_path(path_join(d.tag_s, nm))
	end if
	if plat_is_dir(full) then
		d.tag_s = full
		tf_set(d.ctl(FD_NAME).fld, d.ctl(FD_DIR).text)
		fd_fill(d)
		return
	end if
	dim as integer kind = d.kind, tag = d.tag
	if kind = DLG_SAVEAS then
		'' add the extension of the filter when none was typed
		if path_ext(full) = "" then
			dim as string ext = d.ctl(FD_DIR).text
			if left(ext, 2) = "*." then
				dim as integer sc = instr(ext, ";")
				full &= mid(ext, 2, iif(sc, sc - 2, len(ext)))
			end if
		end if
		if plat_exists(full) then
			msgbox("Save as", path_file(full) & " already exists." & chr(10) & "Replace it?", "YN", ASK_OVERWRITE, tag, full)
			dlgs(ndlg - 1).ctl(0).value = kind
			return
		end if
	elseif not plat_exists(full) then
		show_note("Open", "Cannot find " & path_file(full))
		return
	end if
	last_dir = path_dir(full)
	dlg_close()
	app_file_chosen(kind, full, tag)
end sub

'' ------------------------------------------------------------ the others

sub find_dialog(byval with_replace as boolean)
	dim byref as Dialog d = dlg_new(iif(with_replace, DLG_REPLACE, DLG_SEARCH), iif(with_replace, "Replace", "Find"), 58, iif(with_replace, 16, 14))
	dim as integer y = 1
	dlg_add(d, CT_LABEL, 2, y, 20, 1, "~Text to find")
	dim as integer f = dlg_add(d, CT_FIELD, 2, y + 1, 52, 1, "", 10)
	dim as string seed = ed_sel_text()
	if len(seed) = 0 andalso have_doc() then
		dim as integer a, b
		seed = doc_word_at(docs(cur_doc), docs(cur_doc).cur, a, b)
	end if
	if len(seed) = 0 orelse instr(seed, chr(10)) then seed = find_text
	tf_set(d.ctl(f).fld, seed)
	y += 3
	if with_replace then
		dlg_add(d, CT_LABEL, 2, y, 20, 1, "~New text")
		dim as integer r = dlg_add(d, CT_FIELD, 2, y + 1, 52, 1, "", 11)
		tf_set(d.ctl(r).fld, replace_text)
		y += 3
	end if
	dim as integer fr = dlg_add(d, CT_FRAME, 2, y, 25, 4, "Options")
	dim as integer c1 = dlg_add(d, CT_CHECK, 4, y + 1, 22, 1, "~Case sensitive", 20)
	dim as integer c2 = dlg_add(d, CT_CHECK, 4, y + 2, 22, 1, "~Whole words only", 21)
	d.ctl(c1).value = iif(find_case, 1, 0) : d.ctl(c2).value = iif(find_whole, 1, 0)
	dlg_add(d, CT_FRAME, 29, y, 25, 4, "Direction")
	dim as integer r1 = dlg_add(d, CT_RADIO, 31, y + 1, 20, 1, "For~ward", 30)
	dim as integer r2 = dlg_add(d, CT_RADIO, 31, y + 2, 20, 1, "~Backward", 31)
	d.ctl(r1).group = 1 : d.ctl(r2).group = 1
	d.ctl(iif(find_back, r2, r1)).value = 1
	y += 5
	'' the buttons centred under the boxes
	dlg_button(d, iif(with_replace, 7, 15), y, 10, "OK", ID_OK, true)
	if with_replace then dlg_button(d, 20, y, 14, "Change ~all", 40)
	dlg_button(d, iif(with_replace, 37, 29), y, 10, "Cancel", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub goto_dialog()
	dim byref as Dialog d = dlg_new(DLG_GOTO, "Go to line number", 36, 8)
	dlg_add(d, CT_LABEL, 2, 1, 30, 1, "Enter new ~line number")
	dim as integer f = dlg_add(d, CT_FIELD, 2, 2, 30, 1, "")
	if have_doc() then tf_set(d.ctl(f).fld, str(docs(cur_doc).cur.ln + 1))
	dlg_button(d, 4, 4, 10, "OK", ID_OK, true)
	dlg_button(d, 18, 4, 10, "Cancel", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub newproj_dialog()
	dim byref as Dialog d = dlg_new(DLG_NEWPROJ, "New project", 62, 19)
	dlg_add(d, CT_LABEL, 2, 1, 20, 1, "Project ~name")
	dim as integer f = dlg_add(d, CT_FIELD, 2, 2, 30, 1, "", 10)
	tf_set(d.ctl(f).fld, "Hello")
	dlg_add(d, CT_LABEL, 2, 4, 20, 1, "In ~folder")
	dim as integer g = dlg_add(d, CT_FIELD, 2, 5, 56, 1, "", 11)
	dim as string base_dir = ini_get(ini, "paths", "projects", "")
	if len(base_dir) = 0 then base_dir = path_join(plat_config_dir(), "Projects")
	tf_set(d.ctl(g).fld, base_dir)
	dlg_add(d, CT_FRAME, 2, 7, 56, 7, "Template")
	dim as integer t0 = dlg_add(d, CT_RADIO, 4, 8, 52, 1, "~Console program        PRINT, INPUT, TRAP", 20)
	dim as integer t1 = dlg_add(d, CT_RADIO, 4, 9, 52, 1, "~Zuse plans             PLAN, W loops, ZUSE rows", 21)
	dim as integer t2 = dlg_add(d, CT_RADIO, 4, 10, 52, 1, "~Active objects         CActive, the scheduler", 22)
	dim as integer t3 = dlg_add(d, CT_RADIO, 4, 11, 52, 1, "Zelle ~text UI          menus and soft keys", 23)
	dim as integer t4 = dlg_add(d, CT_RADIO, 4, 12, 52, 1, "~Empty                  a project file and a blank source", 24)
	for i as integer = t0 to t4 : d.ctl(i).group = 1 : next
	d.ctl(t0).value = 1
	dlg_button(d, 14, 15, 12, "~Create", ID_OK, true)
	dlg_button(d, 32, 15, 12, "Cancel", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub projopts_dialog()
	if not proj.isopen then return
	dim byref as Dialog d = dlg_new(DLG_PROJOPTS, "Project options: " & proj.name, 64, 21)
	dlg_add(d, CT_LABEL, 2, 1, 14, 1, "~Target")
	dim as integer f_t = dlg_add(d, CT_FIELD, 16, 1, 44, 1, "", 10) : tf_set(d.ctl(f_t).fld, proj.target)
	dlg_add(d, CT_LABEL, 2, 2, 14, 1, "~Macros")
	dim as string ms = ""
	for i as integer = 0 to proj.nmacros - 1 : ms &= iif(i, " ", "") & proj.macros(i) : next
	dim as integer f_m = dlg_add(d, CT_FIELD, 16, 2, 44, 1, "", 12) : tf_set(d.ctl(f_m).fld, ms)
	dlg_add(d, CT_LABEL, 2, 3, 14, 1, "~Includes")
	dim as string inc = ""
	for i as integer = 0 to proj.nincludes - 1 : inc &= iif(i, ";", "") & proj.includes(i) : next
	dim as integer f_i = dlg_add(d, CT_FIELD, 16, 3, 44, 1, "", 13) : tf_set(d.ctl(f_i).fld, inc)
	dlg_add(d, CT_LABEL, 2, 4, 14, 1, "A~rguments")
	dim as integer f_a = dlg_add(d, CT_FIELD, 16, 4, 44, 1, "", 14) : tf_set(d.ctl(f_a).fld, proj.args)
	dlg_add(d, CT_FRAME, 2, 6, 28, 5, "Compiler")
	dim as integer c0 = dlg_add(d, CT_RADIO, 4, 7, 24, 1, "Tiny~CC (bundled)", 20)
	dim as integer c1 = dlg_add(d, CT_RADIO, 4, 8, 24, 1, "~GCC on the PATH", 21)
	d.ctl(c0).group = 1 : d.ctl(c1).group = 1
	d.ctl(iif(proj.compiler = "GCC", c1, c0)).value = 1
	dlg_add(d, CT_FRAME, 32, 6, 28, 5, "Release optimisation")
	dim as integer o1 = dlg_add(d, CT_RADIO, 34, 7, 22, 1, "-O~1", 30)
	dim as integer o2 = dlg_add(d, CT_RADIO, 34, 8, 22, 1, "-O~2", 31)
	dim as integer o3 = dlg_add(d, CT_RADIO, 34, 9, 22, 1, "-O~3", 32)
	d.ctl(o1).group = 2 : d.ctl(o2).group = 2 : d.ctl(o3).group = 2
	d.ctl(iif(proj.optimise <= 1, o1, iif(proj.optimise = 2, o2, o3))).value = 1
	dim as integer k1 = dlg_add(d, CT_CHECK, 4, 12, 54, 1, "Build module by module (incremental, kbc -m~odules)", 40)
	dim as integer k2 = dlg_add(d, CT_CHECK, 4, 13, 54, 1, "Check the program when a file is ~saved", 41)
	d.ctl(k1).value = iif(proj.modules, 1, 0)
	d.ctl(k2).value = iif(proj.checkonsave, 1, 0)
	dlg_add(d, CT_LABEL, 2, 15, 58, 1, "TinyCC builds in a blink; GCC makes faster programs.")
	dlg_button(d, 16, 17, 10, "OK", ID_OK, true)
	dlg_button(d, 34, 17, 10, "Cancel", ID_CANCEL)
	d.focus = f_t
	dlg_fit(d)
end sub

sub env_dialog()
	dim byref as Dialog d = dlg_new(DLG_ENV, "Environment options", 64, 22)
	dlg_add(d, CT_FRAME, 2, 1, 28, 6, "Colours")
	for i as integer = 0 to 2
		dim as integer r = dlg_add(d, CT_RADIO, 4, 2 + i, 24, 1, iif(i = 0, "~Plankton", iif(i = 1, "T~urbo", "Car~bide")), 20 + i)
		d.ctl(r).group = 1
		d.ctl(r).value = iif(theme_index = i, 1, 0)
	next
	dlg_add(d, CT_FRAME, 32, 1, 28, 6, "Courier size")
	dim as integer sizes(3) = {8, 10, 12, 14}
	for i as integer = 0 to 3
		dim as integer r = dlg_add(d, CT_RADIO, 34, 2 + i, 22, 1, str(sizes(i)) & " ~points", 30 + i)
		d.ctl(r).text = str(sizes(i)) & " points"
		d.ctl(r).group = 2
		d.ctl(r).value = iif(font_pt = sizes(i), 1, 0)
	next
	dim as integer y = 8
	dim as string labels(10) = { "~Smooth (ClearType) Courier", "~Line numbers in the gutter", "~Auto indent", "Smart ~indent after SUB, FOR, W ...", _
		"Complete names after three ~letters", "~Code tips for parameters", "~Toolbar", "Keep a .bak of saved ~files", "Save ~before building", "Show the splash ~screen", "" }
	dim as boolean vals(10)
	vals(0) = font_smooth : vals(1) = line_numbers : vals(2) = auto_indent : vals(3) = smart_indent
	vals(4) = auto_complete : vals(5) = code_tips : vals(6) = show_toolbar : vals(7) = make_backups
	vals(8) = save_before_build : vals(9) = show_splash
	for i as integer = 0 to 9
		dim as integer c = dlg_add(d, CT_CHECK, 4, y + i, 50, 1, labels(i), 40 + i)
		d.ctl(c).value = iif(vals(i), 1, 0)
	next
	dlg_button(d, 16, y + 11, 10, "OK", ID_OK, true)
	dlg_button(d, 34, y + 11, 10, "Cancel", ID_CANCEL)
	d.focus = 0
	for i as integer = 0 to d.nctl - 1
		if d.ctl(i).kind = CT_RADIO andalso d.ctl(i).value then d.focus = i : exit for
	next
	dlg_fit(d)
end sub

sub dirs_dialog()
	dim as string t = "Plankton runs only the tools it was installed with:" & chr(10) & chr(10) _
		& "kbc      " & path_kbc & chr(10) _
		& "TinyCC   " & path_tcc & chr(10) _
		& "GDB      " & path_gdb & chr(10) _
		& "runner   " & path_kbrun & chr(10) _
		& "Zelle    " & dir_zelle & chr(10) _
		& "Help     " & path_help & chr(10) _
		& "Settings " & ini_path
	msgbox("Directories", t, "O")
end sub

sub about_dialog()
	dim byref as Dialog d = dlg_new(DLG_ABOUT, "About Plankton", 66, 19)
	dim as integer tx = 22
	dlg_add(d, CT_TEXT, tx, 1, 42, 14, _
		"Plankton " & PLANKTON_VERSION & chr(10) _
		& "for kalk" & u8_chr(&hFC) & "lBASIC" & chr(10) _
		& "by vsv " & u8_chr(&h2661) & chr(10) & chr(10) _
		& "Version " & PLANKTON_BUILD & ", built " & PLANKTON_DATE & chr(10) _
		& "Copyright " & u8_chr(&hA9) & " 2026 vanishingcrystals" & chr(10) & chr(10) _
		& "Comes with:" & chr(10) _
		& "  kbc 0.1.2" & chr(10) _
		& "  Tiny C Compiler 0.9.28rc" & chr(10) _
		& "  GNU gdb 16.3" & chr(10) _
		& "  Zelle 1.0" & chr(10) & chr(10) _
		& "Licences are in docs\licences.txt.")
	dlg_button(d, 26, 16, 10, "OK", ID_OK, true)
	d.focus = d.nctl - 1
	dlg_fit(d)
end sub

sub simple_field_dialog(byval kind as integer, byref title as const string, byref label as const string, byref value as const string, byval w as integer = 50)
	dim byref as Dialog d = dlg_new(kind, title, w, 8)
	'' two cells of margin each side; the field leaves room for its history mark
	dlg_add(d, CT_LABEL, 2, 1, w - 6, 1, label)
	dim as integer f = dlg_add(d, CT_FIELD, 2, 2, w - 7, 1, "")
	tf_set(d.ctl(f).fld, value)
	dim as integer bx = (w - 2 - 25) \ 2
	dlg_button(d, bx, 4, 10, "OK", ID_OK, true)
	dlg_button(d, bx + 14, 4, 10, "Cancel", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub findfiles_dialog(byref seed as const string)
	dim byref as Dialog d = dlg_new(DLG_FINDFILES, "Find in files", 58, 11)
	dlg_add(d, CT_LABEL, 2, 1, 50, 1, "~Text to find in the project and open files")
	dim as integer f = dlg_add(d, CT_FIELD, 2, 2, 52, 1, "")
	tf_set(d.ctl(f).fld, seed)
	dim as integer c1 = dlg_add(d, CT_CHECK, 2, 4, 24, 1, "~Case sensitive", 20)
	dim as integer c2 = dlg_add(d, CT_CHECK, 29, 4, 24, 1, "~Whole words only", 21)
	d.ctl(c1).value = iif(find_case, 1, 0) : d.ctl(c2).value = iif(find_whole, 1, 0)
	dlg_button(d, 15, 6, 10, "OK", ID_OK, true)
	dlg_button(d, 29, 6, 10, "Cancel", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub eval_dialog(byref seed as const string)
	dim byref as Dialog d = dlg_new(DLG_EVAL, "Evaluate", 60, 10)
	dlg_add(d, CT_LABEL, 2, 1, 40, 1, "~Expression (kalk" & u8_chr(&hFC) & "lBASIC names)")
	dim as integer f = dlg_add(d, CT_FIELD, 2, 2, 54, 1, "")
	tf_set(d.ctl(f).fld, seed)
	dlg_add(d, CT_LABEL, 2, 4, 10, 1, "Result")
	dlg_add(d, CT_TEXT, 10, 4, 46, 1, "")
	dlg_button(d, 13, 6, 12, "~Evaluate", ID_OK, true)
	dlg_button(d, 31, 6, 12, "Close", ID_CANCEL)
	d.focus = f
	dlg_fit(d)
end sub

sub dlg_eval_result(byref s as const string)
	for i as integer = 0 to ndlg - 1
		if dlgs(i).kind = DLG_EVAL then dlgs(i).ctl(3).text = s : plat_invalidate()
	next
end sub

sub bplist_fill(byref d as Dialog)
	with d.ctl(0)
		lb_clear(.lst)
		for di as integer = 0 to ndocs - 1
			for l as integer = 0 to docs(di).nlines - 1
				if (docs(di).marks(l) and MARK_BREAK) then
					lb_add(.lst, fit(doc_display_name(di) & "(" & (l + 1) & ")", 24) & " " & str_trim(docs(di).lines(l)), di * 1000000 + l)
				end if
			next
		next
		if .lst.n = 0 then lb_add(.lst, "(no breakpoints)", -1)
	end with
end sub

sub bplist_dialog()
	dim byref as Dialog d = dlg_new(DLG_BPLIST, "Breakpoints", 66, 18)
	dlg_add(d, CT_LIST, 2, 1, 46, 13, "")
	dlg_button(d, 50, 1, 12, "~Go to", ID_OK, true)
	dlg_button(d, 50, 3, 12, "~Delete", 50)
	dlg_button(d, 50, 5, 12, "Delete ~all", 51)
	dlg_button(d, 50, 7, 12, "Close", ID_CANCEL)
	bplist_fill(d)
	d.focus = 0
	dlg_fit(d)
end sub

'' ------------------------------------------------------------ results

sub dlg_list_activate(byref d as Dialog, byval index as integer)
	select case d.kind
	case DLG_OPEN, DLG_SAVEAS, DLG_OPENPROJ, DLG_ADDITEM
		with d.ctl(FD_FILES).lst
			if .n then fd_enter(d, .items(.sel))
		end with
	case DLG_BPLIST
		dlg_pressed(d, ID_OK)
	end select
end sub

sub dlg_changed(byref d as Dialog, byval index as integer)
	select case d.kind
	case DLG_OPEN, DLG_SAVEAS, DLG_OPENPROJ, DLG_ADDITEM
		if index = FD_FILES then
			with d.ctl(FD_FILES).lst
				if .n andalso .tags(.sel) = 0 then
					tf_set(d.ctl(FD_NAME).fld, .items(.sel))
					dim as string full = path_join(d.tag_s, .items(.sel))
					dim as double t = plat_file_time(full)
					d.ctl(FD_INFO).text = fit(full & iif(t > 0, "   " & format(t, "dd mmm yyyy hh:nn"), ""), d.w - 4)
				end if
			end with
		end if
	case DLG_ENV
		'' a new colour set is shown at once
		for i as integer = 0 to d.nctl - 1
			if d.ctl(i).id >= 20 andalso d.ctl(i).id <= 22 andalso d.ctl(i).value then theme_select(d.ctl(i).id - 20)
		next
	end select
end sub

function ctl_value(byref d as Dialog, byval id as integer) as integer
	dim as integer i = dlg_find(d, id)
	if i < 0 then return 0
	return d.ctl(i).value
end function

function ctl_text(byref d as Dialog, byval id as integer) as string
	dim as integer i = dlg_find(d, id)
	if i < 0 then return ""
	return d.ctl(i).fld.text
end function

sub dlg_pressed(byref d as Dialog, byval id as integer)
	if id = ID_HELP then
		dim as integer t = help_find("PLANKTON-DIALOGS")
		help_show(t)
		return
	end if
	select case d.kind
	case DLG_MSG
		dim as integer ask = d.tag, tag = d.ctl(0).group, extra = d.ctl(0).value
		dim as string tag_s = d.tag_s
		dlg_close()
		if ask = ASK_OVERWRITE then
			if id = ID_YES then
				'' the Save As dialog under this box is done too
				if ndlg > 0 then dlg_close()
				app_file_chosen(DLG_SAVEAS, tag_s, tag)
			end if
			return
		end if
		app_msg_result(ask, id, tag, tag_s)
	case DLG_OPEN, DLG_SAVEAS, DLG_OPENPROJ, DLG_ADDITEM
		if id = ID_CANCEL then dlg_close() : return
		if d.focus = FD_FILES andalso d.ctl(FD_FILES).lst.n then
			fd_enter(d, d.ctl(FD_FILES).lst.items(d.ctl(FD_FILES).lst.sel))
		else
			fd_enter(d, d.ctl(FD_NAME).fld.text)
		end if
	case DLG_SEARCH, DLG_REPLACE
		if id = ID_CANCEL then dlg_close() : return
		find_text = ctl_text(d, 10)
		if d.kind = DLG_REPLACE then replace_text = ctl_text(d, 11)
		find_case = ctl_value(d, 20) <> 0
		find_whole = ctl_value(d, 21) <> 0
		find_back = ctl_value(d, 31) <> 0
		dim as integer k = d.kind
		dlg_close()
		if len(find_text) = 0 then return
		if k = DLG_REPLACE then
			if id = 40 then
				app_replace_all()
			else
				app_find_next(true)
				if ed_has_sel() then
					msgbox("Replace", "Replace this occurrence?", "YNC", ASK_REPLACE_ONE)
				end if
			end if
		else
			app_find_next(true)
		end if
	case DLG_GOTO
		if id = ID_CANCEL then dlg_close() : return
		dim as integer n = valint(d.ctl(1).fld.text)
		dlg_close()
		if n > 0 andalso have_doc() then ed_goto(n - 1, 0) : focus = FOCUS_EDITOR
	case DLG_NEWPROJ
		if id = ID_CANCEL then dlg_close() : return
		dim as string nm = str_trim(ctl_text(d, 10)), folder = str_trim(ctl_text(d, 11))
		dim as integer t = 0
		for i as integer = 20 to 24
			if ctl_value(d, i) then t = i - 20
		next
		'' project names become file names and C identifiers
		dim as boolean ok = len(nm) > 0
		for i as integer = 0 to len(nm) - 1
			dim as ubyte c = nm[i]
			if not ((c >= 48 andalso c <= 57) orelse (c >= 65 andalso c <= 90) orelse (c >= 97 andalso c <= 122) orelse c = 95) then ok = false
		next
		if not ok then show_note("New project", "Use letters, digits and _ in the name.") : return
		dlg_close()
		ini_set(ini, "paths", "projects", folder)
		app_new_project(nm, folder, t)
	case DLG_PROJOPTS
		if id = ID_CANCEL then dlg_close() : return
		proj.target = str_trim(ctl_text(d, 10))
		if len(proj.target) = 0 then proj.target = lcase(proj.name) & ".exe"
		if path_ext(proj.target) = "" then proj.target &= ".exe"
		proj.nmacros = 0
		dim as string ms = str_trim(ctl_text(d, 12)) & " "
		dim as integer p = 1
		do
			dim as integer k = instr(p, ms, " ")
			if k = 0 then exit do
			if k > p then
				if proj.nmacros > ubound(proj.macros) then redim preserve proj.macros(proj.nmacros * 2 + 4)
				proj.macros(proj.nmacros) = mid(ms, p, k - p) : proj.nmacros += 1
			end if
			p = k + 1
		loop
		proj.nincludes = 0
		dim as string inc = str_trim(ctl_text(d, 13)) & ";"
		p = 1
		do
			dim as integer k = instr(p, inc, ";")
			if k = 0 then exit do
			dim as string one = str_trim(mid(inc, p, k - p))
			if len(one) then
				if proj.nincludes > ubound(proj.includes) then redim preserve proj.includes(proj.nincludes * 2 + 4)
				proj.includes(proj.nincludes) = one : proj.nincludes += 1
			end if
			p = k + 1
		loop
		proj.args = str_trim(ctl_text(d, 14))
		proj.compiler = iif(ctl_value(d, 21), "GCC", "TCC")
		proj.optimise = iif(ctl_value(d, 30), 1, iif(ctl_value(d, 32), 3, 2))
		proj.modules = ctl_value(d, 40) <> 0
		proj.checkonsave = ctl_value(d, 41) <> 0
		proj.dirty = true
		dlg_close()
		plat_write_file(proj.path, proj_text(proj))
		proj.dirty = false
		side_rebuild()
		set_status("Project options saved in " & path_file(proj.path))
	case DLG_ENV
		if id = ID_CANCEL then
			theme_select(valint(ini_get(ini, "display", "theme", "0")))
			dlg_close()
			return
		end if
		for i as integer = 20 to 22
			if ctl_value(d, i) then theme_select(i - 20)
		next
		dim as integer sizes(3) = {8, 10, 12, 14}
		for i as integer = 0 to 3
			if ctl_value(d, 30 + i) then font_pt = sizes(i)
		next
		font_smooth = ctl_value(d, 40) <> 0 : line_numbers = ctl_value(d, 41) <> 0
		auto_indent = ctl_value(d, 42) <> 0 : smart_indent = ctl_value(d, 43) <> 0
		auto_complete = ctl_value(d, 44) <> 0 : code_tips = ctl_value(d, 45) <> 0
		show_toolbar = ctl_value(d, 46) <> 0 : make_backups = ctl_value(d, 47) <> 0
		save_before_build = ctl_value(d, 48) <> 0 : show_splash = ctl_value(d, 49) <> 0
		dlg_close()
		app_apply_env()
	case DLG_ABOUT
		dlg_close()
	case DLG_ARGS
		if id = ID_OK then
			if proj.isopen then
				proj.args = d.ctl(1).fld.text
				plat_write_file(proj.path, proj_text(proj))
			else
				ini_set(ini, "run", "args", d.ctl(1).fld.text)
			end if
		end if
		dlg_close()
	case DLG_WATCH
		if id = ID_OK andalso len(str_trim(d.ctl(1).fld.text)) andalso nwatches < 32 then
			watches(nwatches) = str_trim(d.ctl(1).fld.text)
			nwatches += 1
			if dbg_state = DS_STOPPED then
				request_frame_info()
			else
				lb_add(var_list, u8_chr(&h25CF) & " " & watches(nwatches - 1) & " = (not running)", -1)
			end if
			bottom_tab = BT_DEBUG
		end if
		dlg_close()
	case DLG_EVAL
		if id = ID_OK then
			d.ctl(3).text = "..."
			debug_eval(d.ctl(1).fld.text)
		else
			dlg_close()
		end if
	case DLG_FINDFILES
		if id = ID_OK then
			find_case = ctl_value(d, 20) <> 0
			find_whole = ctl_value(d, 21) <> 0
			dim as string w = d.ctl(1).fld.text
			dlg_close()
			if len(w) then app_find_in_files(w)
		else
			dlg_close()
		end if
	case DLG_ADDNEW
		if id = ID_OK then
			dim as string nm = str_trim(d.ctl(1).fld.text)
			dlg_close()
			if len(nm) then
				if path_ext(nm) = "" then nm &= ".kb"
				app_file_chosen(DLG_ADDNEW, plat_full_path(path_join(path_join(proj.folder, proj.sourcepath), nm)), 0)
			end if
		else
			dlg_close()
		end if
	case DLG_BPLIST
		with d.ctl(0).lst
			dim as integer tag = iif(.n, .tags(.sel), -1)
			select case id
			case ID_OK
				dlg_close()
				if tag >= 0 then
					cur_doc = tag \ 1000000
					ed_goto(tag mod 1000000, 0)
					focus = FOCUS_EDITOR
				end if
			case 50
				if tag >= 0 then
					app_toggle_breakpoint(-1 - tag)
					bplist_fill(d)
				end if
			case 51
				for di as integer = 0 to ndocs - 1
					for l as integer = 0 to docs(di).nlines - 1
						if (docs(di).marks(l) and MARK_BREAK) then
							docs(di).marks(l) and= not MARK_BREAK
							if len(docs(di).path) then debug_breakpoint_changed(docs(di).path, l, false)
						end if
					next
				next
				ini_remove_section(ini, "breakpoints")
				bplist_fill(d)
			case else
				dlg_close()
			end select
		end with
	case else
		dlg_close()
	end select
end sub

sub dlg_draw_all()
	for i as integer = 0 to ndlg - 1
		dlg_draw(dlgs(i))
		if dlgs(i).kind = DLG_ABOUT then
			'' the mascot
			dim as integer w = gx_image_w(IMG_LOGO), h = gx_image_h(IMG_LOGO)
			'' centred in the space left of the text (21 cells by the 14 text lines)
			dim as integer x = (dlgs(i).x + 1) * CELLW + (21 * CELLW - w) \ 2
			dim as integer y = (dlgs(i).y + 2) * CELLH + (14 * CELLH - h) \ 2
			if w > 0 then
				gx_image(IMG_LOGO, x, y)
			end if
		end if
	next
end sub
