'' state.bi - Plankton's global state: open documents, settings, commands.

#pragma once
#include once "vbcompat.bi"
#include once "../core/textdoc.bi"
#include once "../core/lang.bi"
#include once "../core/project.bi"
#include once "../core/mi.bi"
#include once "../ui/gfx.bi"
#include once "../ui/widgets.bi"
#include once "../ui/menu.bi"

const PLANKTON_VERSION = "1.0"
const PLANKTON_BUILD = "1.0.3"
const PLANKTON_DATE = __DATE_ISO__    '' the day this copy was compiled

'' ---------------------------------------------------------------- commands
enum
	CMD_NONE = 0
	CMD_ABOUT, CMD_REPAINT
	CMD_NEW, CMD_NEWPROJ, CMD_OPEN, CMD_OPENPROJ, CMD_SAVE, CMD_SAVEAS, CMD_SAVEALL, CMD_CLOSE, CMD_CLOSEPROJ, CMD_EXIT
	CMD_RECENT0, CMD_RECENT1, CMD_RECENT2, CMD_RECENT3, CMD_RECENT4, CMD_RECENT5
	CMD_UNDO, CMD_REDO, CMD_CUT, CMD_COPY, CMD_PASTE, CMD_CLEAR, CMD_SELALL
	CMD_INDENT, CMD_OUTDENT, CMD_COMMENT, CMD_DUPLINE, CMD_DELLINE, CMD_COMPLETE, CMD_CODETIP, CMD_OVERWRITE
	CMD_FIND, CMD_REPLACE, CMD_FINDNEXT, CMD_FINDFILES, CMD_GOTO, CMD_GOTODEF, CMD_BOOKMARK, CMD_NEXTBM, CMD_PREVERR, CMD_NEXTERR
	CMD_RUN, CMD_RESET, CMD_GOTOCURSOR, CMD_TRACE, CMD_STEP, CMD_STEPOUT, CMD_ARGS
	CMD_COMPILE, CMD_MAKE, CMD_BUILDALL, CMD_CLEAN, CMD_CFG_DEBUG, CMD_CFG_RELEASE
	CMD_DEBUG, CMD_BREAK, CMD_BPLIST, CMD_BPCLEAR, CMD_WATCH, CMD_EVAL, CMD_CALLSTACK, CMD_PAUSE, CMD_GDBCMD
	CMD_ADDITEM, CMD_ADDNEW, CMD_REMITEM, CMD_PROJOPTS, CMD_PROJFOLDER, CMD_SETMAIN
	CMD_ENV, CMD_DIRS, CMD_THEME0, CMD_THEME1, CMD_THEME2
	CMD_NEXTWIN, CMD_PREVWIN, CMD_TOGGLESIDE, CMD_TOGGLEBOTTOM, CMD_TOGGLETOOL, CMD_ZOOM, CMD_FOCUSNEXT
	CMD_WIN0, CMD_WIN1, CMD_WIN2, CMD_WIN3, CMD_WIN4, CMD_WIN5, CMD_WIN6, CMD_WIN7
	CMD_HELP, CMD_HELPINDEX, CMD_HELPCONTENTS, CMD_HELPSEARCH, CMD_HELP_MANUAL, CMD_HELP_COMMANDS, CMD_HELP_RUNTIME, CMD_HELP_PLANKTON, CMD_HELP_ZELLE, CMD_HELP_KEYS
	CMD_OPTIONS, CMD_BACK
	CMD_OPENSEL                   '' open the file named under the caret (#INCLUDE)
	CMD_COUNT
end enum

'' ---------------------------------------------------------------- documents
'' Eight documents at most; opening a ninth is refused.  Keeps the window
'' list, the tabs and the Alt+number keys simple.
const MAX_DOCS = 8

type DocCache
	states(any) as ubyte          '' colouring state at the start of each line
	gen as integer = -1
	ol as Outline
	ol_gen as integer = -1
end type

dim shared docs(MAX_DOCS - 1) as TextDoc
dim shared dcache(MAX_DOCS - 1) as DocCache
dim shared ndocs as integer
dim shared cur_doc as integer = -1
dim shared overwrite_mode as boolean

'' ---------------------------------------------------------------- focus
const FOCUS_EDITOR = 0, FOCUS_SIDE = 1, FOCUS_BOTTOM = 2
dim shared focus as integer = FOCUS_EDITOR

'' ---------------------------------------------------------------- settings
dim shared ini as IniFile
dim shared ini_path as string
dim shared as integer font_pt = 10, tab_width = 4
dim shared as boolean font_smooth = false, auto_indent = true, smart_indent = true
dim shared as boolean auto_complete = true, code_tips = true, show_toolbar = true
dim shared as boolean show_side = true, show_bottom = true, zoomed = false
dim shared as boolean make_backups = true, show_splash = true, save_before_build = true, line_numbers = true
dim shared as integer side_w = 26, bottom_h = 9
dim shared recent(5) as string
dim shared last_dir as string

'' ---------------------------------------------------------------- toolchain
dim shared as string dir_app, dir_bin, dir_tcc, dir_gdb, dir_zelle, dir_docs, dir_examples
dim shared as string path_kbc, path_tcc, path_gdb, path_kbrun, path_help, path_keywords

'' ---------------------------------------------------------------- project
dim shared proj as Project

'' ---------------------------------------------------------------- messages
type Message
	kind as string               '' error warning panic leave note info
	file as string
	ln as integer                '' 1-based, 0 for none
	text as string
end type
dim shared msgs(any) as Message
dim shared nmsgs as integer
dim shared build_log(any) as string
dim shared nbuild_log as integer
dim shared status_msg as string
dim shared status_until as double

declare sub set_status(byref s as const string, byval secs as double = 4)
sub set_status(byref s as const string, byval secs as double = 4)
	status_msg = s
	status_until = plat_ticks() + secs
	plat_invalidate()
end sub

sub log_add(byref s as const string)
	if nbuild_log > ubound(build_log) then redim preserve build_log(iif(ubound(build_log) < 0, 255, (ubound(build_log) + 1) * 2 - 1))
	build_log(nbuild_log) = s
	nbuild_log += 1
end sub

sub msg_add(byref kind as const string, byref file as const string, byval ln as integer, byref text as const string)
	if nmsgs > ubound(msgs) then redim preserve msgs(iif(ubound(msgs) < 0, 63, (ubound(msgs) + 1) * 2 - 1))
	with msgs(nmsgs)
		.kind = kind : .file = file : .ln = ln : .text = text
	end with
	nmsgs += 1
end sub

function cdoc() byref as TextDoc
	return docs(iif(cur_doc < 0, 0, cur_doc))
end function

function have_doc() as boolean
	return cur_doc >= 0 andalso cur_doc < ndocs
end function

function doc_display_name(byval i as integer) as string
	if len(docs(i).path) then return path_file(docs(i).path)
	return docs(i).title
end function

function find_doc(byref path as const string) as integer
	for i as integer = 0 to ndocs - 1
		if len(docs(i).path) andalso lcase(docs(i).path) = lcase(path) then return i
	next
	return -1
end function

'' the colouring states of a document, recomputed when it changed
sub doc_states(byval i as integer)
	with dcache(i)
		if .gen = docs(i).gen andalso ubound(.states) >= docs(i).nlines then return
		static as ubyte kinds()
		static as ulong cps()
		redim .states(docs(i).nlines)
		dim as integer s = LS_NORMAL
		for l as integer = 0 to docs(i).nlines - 1
			.states(l) = s
			s = lex_line(docs(i).lines(l), s, kinds(), cps())
		next
		.states(docs(i).nlines) = s
		.gen = docs(i).gen
	end with
end sub

sub doc_outline(byval i as integer)
	doc_states(i)
	with dcache(i)
		if .ol_gen = docs(i).gen then return
		.ol.n = 0
		outline_scan(docs(i), .states(), .ol, docs(i).path, true)
		.ol_gen = docs(i).gen
	end with
end sub
