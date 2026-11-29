'' core_test.bas - checks of Plankton's portable core, run on the build machine.
''     fbc -exx tests/core_test.bas && ./core_test path/to/keywords.ini
#include once "../src/core/u8.bi"
#include once "../src/core/textdoc.bi"
#include once "../src/core/lang.bi"
#include once "../src/core/mi.bi"
#include once "../src/core/project.bi"

dim shared fails as integer, passes as integer
sub check(byval ok as boolean, byref what as const string)
	if ok then
		passes += 1
	else
		fails += 1
		print "FAIL: "; what
	end if
end sub

function read_all(byref p as const string) as string
	dim as integer f = freefile
	if open(p for binary access read as #f) <> 0 then return ""
	dim as string s = space(lof(f))
	get #f, , s
	close #f
	return s
end function

'' ---- UTF-8
check(u8_len("Kalkül") = 6, "u8_len")
check(u8_ofs("Kalkül", 5) = 6, "u8_ofs")
check(u8_mid("größe", 2, 2) = "öß", "u8_mid")
check(u8_chr(&h21D2) = "⇒", "u8_chr")
check(path_noext("C:\a\b.kb") = "C:\a\b", "path_noext")
check(path_file("C:\a\b.kb") = "b.kb", "path_file")

'' ---- documents and undo
dim as TextDoc d
doc_init(d)
doc_set_text(d, "PRINT 1" & chr(13, 10) & "PRINT 2" & chr(13, 10))
check(d.nlines = 3 andalso d.crlf, "load crlf")
d.marks(1) = MARK_BREAK
dim as TPos e = doc_insert(d, mkpos(0, 7), chr(10) & "x = 3")
check(d.nlines = 4 andalso d.lines(1) = "x = 3" andalso d.marks(2) = MARK_BREAK, "insert lines moves marks")
check(e.ln = 1 andalso e.col = 5, "insert end")
doc_new_group(d)
dim as string gone = doc_delete(d, mkpos(0, 5), mkpos(2, 5))
check(d.nlines = 2 andalso d.lines(0) = "PRINT 2", "delete join")
check(doc_undo(d) andalso d.nlines = 4 andalso d.lines(2) = "PRINT 2", "undo delete")
check(doc_undo(d) andalso d.nlines = 3 andalso d.lines(0) = "PRINT 1", "undo insert")
check(not doc_modified(d), "unmodified after undo")
check(doc_redo(d) andalso d.lines(1) = "x = 3", "redo")
doc_set_text(d, "a" & chr(9) & "b" & chr(10) & "  W" & chr(10) & "über")
check(d.lines(0) = "a   b" andalso d.tabs_expanded = 1, "tabs expanded")
'' typing merges into one undo record
doc_init(d)
for i as integer = 0 to 4
	d.cur = doc_insert(d, d.cur, mid("hello", i + 1, 1))
next
check(d.nundo = 1 andalso d.lines(0) = "hello", "typing merged")
doc_set_text(d, "Find the word find, FIND it" & chr(10) & "refind")
dim as TPos ra, rb
check(doc_find(d, "find", mkpos(0, 0), true, false, true, false, ra, rb) andalso ra.col = 0, "find whole ci")
check(doc_find(d, "find", mkpos(0, 1), true, true, true, false, ra, rb) andalso ra.col = 14, "find case")
check(not doc_find(d, "find", mkpos(0, 20), true, true, true, false, ra, rb), "whole word skips refind")
check(doc_find(d, "find", mkpos(1, 0), false, false, false, false, ra, rb) andalso ra.ln = 0 andalso ra.col = 20, "find backward")

'' ---- keywords and colouring
dim as string kwpath = command(1)
if len(kwpath) = 0 then kwpath = "../work/kalkulbasic/docs/keywords.ini"
kw_load_text(read_all(kwpath))
kw_add_extras()
check(nkw > 150, "keywords loaded: " & nkw)
check(kw_find("WRITE MEMBLOCK BYTE") >= 0 andalso kw(kw_find("LEFT")).kind = KW_FUNC, "kw lookup")

dim as ubyte kinds()
dim as ulong cps()
function kstr(kinds() as ubyte, byval n as integer) as string
	dim as string r
	for i as integer = 0 to n - 1
		r &= hex(kinds(i))
	next
	return r
end function
dim as string ln = "WRITE MEMBLOCK BYTE 1, 0, 255 ' poke"
dim as integer st = lex_line(ln, LS_NORMAL, kinds(), cps())
check(kinds(0) = TK_COMMAND andalso kinds(18) = TK_COMMAND andalso kinds(20) = TK_NUMBER andalso kinds(31) = TK_COMMENT, "command span: " & kstr(kinds(), u8_len(ln)))
ln = "DIM s AS CStack = NEWL CStack(1) : iTop += KMax"
st = lex_line(ln, LS_NORMAL, kinds(), cps())
check(kinds(0) = TK_KEYWORD andalso kinds(9) = TK_TYPE andalso kinds(35) = TK_FIELD andalso kinds(43) = TK_CONST, "naming kinds: " & kstr(kinds(), u8_len(ln)))
ln = "V0 * 2 ⇒ Z0 /' open"
st = lex_line(ln, LS_NORMAL, kinds(), cps())
check(st = LS_COMMENT andalso kinds(0) = TK_ZUSE andalso kinds(7) = TK_OP andalso kinds(9) = TK_ZUSE, "zuse + block comment: " & kstr(kinds(), u8_len(ln)))
st = lex_line("still '/ PRINT !""a\""b""", LS_COMMENT, kinds(), cps())
check(st = LS_NORMAL andalso kinds(0) = TK_COMMENT andalso kinds(9) = TK_KEYWORD andalso kinds(15) = TK_STRING andalso kinds(20) = TK_STRING, "close comment, escaped string")
check(lex_line("    ZUSE", LS_NORMAL, kinds(), cps()) = LS_ZUSE, "zuse block opens")
st = lex_line("     V | 0    0", LS_ZUSE, kinds(), cps())
check(st = LS_ZUSE andalso kinds(5) = TK_ZUSE andalso kinds(7) = TK_OP andalso kinds(9) = TK_ZUSE, "zuse V row")
check(lex_line("    END ZUSE", LS_ZUSE, kinds(), cps()) = LS_NORMAL, "zuse closes")
st = lex_line("x = &HFF + &ZL0L0 + 1.5e3", LS_NORMAL, kinds(), cps())
check(kinds(4) = TK_NUMBER andalso kinds(11) = TK_NUMBER andalso kinds(23) = TK_NUMBER, "number forms")

'' ---- outline
doc_set_text(d, "SUB Greet(aName AS STRING)" & chr(10) & "END SUB" & chr(10) & "/'" & chr(10) & "SUB Hidden()" & chr(10) & "'/" & chr(10) _
	& "TYPE CStack EXTENDS CBase" & chr(10) & "  iTop AS INTEGER" & chr(10) & "  SUB PushL(aV AS INTEGER)" & chr(10) & "  END SUB" & chr(10) & "END TYPE" & chr(10) _
	& "PLAN Max(V0 a AS INTEGER, V1 b AS INTEGER) => R0 AS INTEGER" & chr(10) & "DIM a AS INTEGER, b$, c(9) AS REAL" & chr(10) & "_LIT KName = ""x""")
dim as ubyte states()
redim states(d.nlines)
dim as integer s2 = LS_NORMAL
for l as integer = 0 to d.nlines - 1
	states(l) = s2
	s2 = lex_line(d.lines(l), s2, kinds(), cps())
next
dim as Outline o
outline_scan(d, states(), o, "t.kb", true)
dim as string names = ""
for i as integer = 0 to o.n - 1
	names &= ol_kind_name(o.items(i).kind) & ":" & o.items(i).name & "@" & o.items(i).ln & " "
next
check(names = "SUB:Greet@0 TYPE:CStack@5 method:PushL@7 PLAN:Max@10 DIM:a@11 DIM:b$@11 DIM:c@11 _LIT:KName@12 ", "outline: " & names)
check(o.items(0).sig = "(aName AS STRING)", "sig")

'' ---- GDB/MI
dim as MiRec r
check(mi_parse("^done,bkpt={number=""1"",type=""breakpoint"",file=""main.kb"",fullname=""C:\\p\\main.kb"",line=""5""}", r), "mi parse")
check(r.rclass = "^" andalso r.what = "done" andalso mi_str(r, "bkpt.line") = "5" andalso mi_str(r, "bkpt.fullname") = "C:\p\main.kb", "mi values")
check(mi_parse("*stopped,reason=""breakpoint-hit"",frame={addr=""0x1"",func=""kbf_AddL"",args=[{name=""kbarg_aV"",value=""5""}],line=""5""},thread-id=""1""", r), "mi stopped")
dim as integer args_ = mi_find(r, "frame.args")
check(args_ >= 0 andalso mi_str(r, "name", mi_first(r, args_)) = "kbarg_aV", "mi list of tuples")
check(mi_parse("12^error,msg=""No symbol \""x\"" in current context.""", r) andalso r.token = 12 andalso mi_str(r, "msg") = "No symbol ""x"" in current context.", "mi error + token")
check(mi_parse("~""Breakpoint 1, main () at a.kb:3\n""", r) andalso r.rclass = "~" andalso right(r.text, 1) = chr(10), "mi stream")
check(mi_parse("^done,variables=[{name=""v_count"",type=""kb_int"",value=""3""},{name=""kb_pm"",value=""0""}]", r), "mi variables")
dim as boolean internal
check(kb_demangle("v_count", internal) = "count" andalso not internal, "demangle local")
check(kb_demangle("v_name_S", internal) = "name$", "demangle suffix")
check(kb_func_name("kbm_CStack_PushL") = "CStack.PushL" andalso kb_func_name("kbf_My__Sub") = "My_Sub", "func names")

'' ---- projects
dim as Project p
proj_parse(p, "// test" & chr(10) & "PROJECT Hello" & chr(10) & "SOURCE main.kb util.kb" & chr(10) _
	& "MACRO TRACE" & chr(10) & "OPTION MODULES OFF" & chr(10) & "STACKSIZE 0x5000", "/tmp/hello/hello.kbp")
check(p.name = "Hello" andalso p.nsources = 2 andalso p.sources(1) = "util.kb" andalso not p.modules, "project parse")
check(p.target = "hello.exe" andalso p.nunknown = 1, "project defaults, unknown kept")
dim as Project p2
proj_parse(p2, proj_text(p), "/tmp/hello/hello.kbp")
check(p2.nsources = 2 andalso p2.nmacros = 1 andalso p2.nunknown = 1 andalso proj_text(p2) = proj_text(p), "project round trip")

'' ---- diagnostics
dim as Diag dg
check(parse_diag("C:\Users\x (1)\main.kb(12) error: TCount is not a type", dg) andalso dg.ln = 12 andalso dg.file = "C:\Users\x (1)\main.kb" andalso dg.kind = "error", "diag parse")
check(parse_diag("main.kb(3) panic: Panic KB-ARRAY 1: index 10 outside 0..9", dg) andalso dg.kind = "panic", "panic report")
check(not parse_diag("kbc: 1 error(s)", dg), "not a diag")

'' ---- ini
dim as IniFile ini
ini_parse(ini, "[editor]" & chr(10) & "font=10" & chr(10) & "[recent]" & chr(10) & "1=a.kb")
ini_set(ini, "Editor", "theme", "classic")
check(ini_get(ini, "editor", "FONT") = "10" andalso ini_get(ini, "editor", "theme") = "classic", "ini")

print passes; " passed,"; fails; " failed"
if fails then end 1
