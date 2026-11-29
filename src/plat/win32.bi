'' win32.bi - Plankton on Windows: one window, GDI, and the Unicode APIs.
''
'' Everything is drawn into a 32-bit DIB section and copied to the window
'' in WM_PAINT.  Text goes through ExtTextOutW with one advance per cell,
'' so Courier New stays on the grid whatever characters are in a line.
'' Strings cross into Windows as UTF-16 and come back as UTF-8.

#pragma once
#define UNICODE
#define _WIN32_WINNT &h0A00
#include once "windows.bi"
#include once "win/shellapi.bi"
#include once "win/shlobj.bi"
#inclib "msimg32"
#inclib "shell32"

'' ------------------------------------------------------------ UTF-16

'' a UTF-16 copy of a UTF-8 string that frees itself
type WStr
	p as wstring ptr
	n as integer
	declare constructor(byref s as const string)
	declare destructor()
end type

constructor WStr(byref s as const string)
	dim as integer need = MultiByteToWideChar(CP_UTF8, 0, strptr(s), len(s), NULL, 0)
	p = allocate((need + 1) * 2)
	if need > 0 then MultiByteToWideChar(CP_UTF8, 0, strptr(s), len(s), p, need)
	cast(ushort ptr, p)[need] = 0
	n = need
end constructor

destructor WStr()
	deallocate(p)
end destructor

function from_w(byval w as const wstring ptr, byval n as integer = -1) as string
	if w = NULL then return ""
	dim as integer need = WideCharToMultiByte(CP_UTF8, 0, w, n, NULL, 0, NULL, NULL)
	if need <= 0 then return ""
	dim as string r = space(need)
	WideCharToMultiByte(CP_UTF8, 0, w, n, strptr(r), need, NULL, NULL)
	if n = -1 andalso len(r) andalso r[len(r) - 1] = 0 then r = left(r, len(r) - 1)
	return r
end function

'' ------------------------------------------------------------ state

dim shared as HWND g_hwnd, g_splash
dim shared as HINSTANCE g_inst
dim shared as HDC g_memdc
dim shared as HBITMAP g_dib, g_olddib
dim shared as HFONT g_font, g_font_bold
dim shared as HFONT g_font_sym          '' Segoe UI Symbol, for what Courier New lacks
dim shared as integer g_dpi = 96, g_ascent = 12
dim shared as boolean g_quit
dim shared as ushort g_high_surrogate
dim shared g_dx() as long

'' pictures: one memory DC per bitmap, drawn with a magenta key colour
type Pic
	dc as HDC
	bmp as HBITMAP
	old as HGDIOBJ
	w as integer
	h as integer
	cell as integer         '' width of one icon in a strip, 0 for a single picture
end type
dim shared g_strip as Pic, g_strip_dis as Pic, g_mascot as Pic, g_logo as Pic, g_splash_pic as Pic
const KEY_COLOUR = &hFF00FF      '' magenta, as in the BMP files

function rgb_of(byval c as ulong) as COLORREF
	return ((c and &hFF) shl 16) or (c and &hFF00) or ((c shr 16) and &hFF)
end function

'' ------------------------------------------------------------ fonts

sub make_fonts()
	if g_font then DeleteObject(g_font)
	if g_font_bold then DeleteObject(g_font_bold)
	if g_font_sym then DeleteObject(g_font_sym)
	dim as long h = -MulDiv(app_font_points(), g_dpi, 72)
	dim as DWORD q = iif(app_font_smooth(), CLEARTYPE_QUALITY, NONANTIALIASED_QUALITY)
	g_font = CreateFontW(h, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS, q, FIXED_PITCH or FF_MODERN, "Courier New")
	g_font_bold = CreateFontW(h, 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS, q, FIXED_PITCH or FF_MODERN, "Courier New")
	'' for the few signs Courier New does not have
	g_font_sym = CreateFontW(h, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS, q, DEFAULT_PITCH, "Segoe UI Symbol")
	dim as HDC dc = GetDC(NULL)
	dim as HGDIOBJ old = SelectObject(dc, g_font)
	dim as TEXTMETRICW tm
	GetTextMetricsW(dc, @tm)
	SelectObject(dc, old)
	ReleaseDC(NULL, dc)
	CELLW = tm.tmAveCharWidth
	CELLH = tm.tmHeight + tm.tmExternalLeading
	g_ascent = tm.tmAscent
	if CELLW < 4 then CELLW = 8
	if CELLH < 8 then CELLH = 16
	SCALE_PCT = (g_dpi * 100) \ 96
end sub

'' ------------------------------------------------------------ pictures

sub pic_free(byref p as Pic)
	if p.dc then
		SelectObject(p.dc, p.old)
		DeleteDC(p.dc)
	end if
	if p.bmp then DeleteObject(p.bmp)
	p.dc = 0 : p.bmp = 0 : p.w = 0 : p.h = 0
end sub

function pic_load(byref p as Pic, byref res as const string, byval cell as integer) as boolean
	pic_free(p)
	dim as WStr w = WStr(res)
	p.bmp = LoadImageW(g_inst, w.p, IMAGE_BITMAP, 0, 0, LR_CREATEDIBSECTION)
	if p.bmp = 0 then return false
	dim as BITMAP bm
	GetObject(p.bmp, sizeof(BITMAP), @bm)
	p.w = bm.bmWidth : p.h = bm.bmHeight
	p.dc = CreateCompatibleDC(NULL)
	p.old = SelectObject(p.dc, p.bmp)
	p.cell = cell
	return true
end function

'' the toolbar strip and the title picture follow the size of a cell
sub load_pictures()
	'' the toolbar and the title pane are two cells high
	dim as integer s = 16
	if 2 * CELLH - 6 >= 24 then s = 24
	if 2 * CELLH - 6 >= 32 then s = 32
	pic_load(g_strip, "TOOLS" & s, s)
	pic_load(g_strip_dis, "TOOLSD" & s, s)
	dim as integer m = 16
	if 2 * CELLH - 4 >= 24 then m = 24
	if 2 * CELLH - 4 >= 32 then m = 32
	if 2 * CELLH - 4 >= 48 then m = 48
	pic_load(g_mascot, "MASCOT" & m, 0)
	pic_load(g_logo, iif(SCALE_PCT >= 175, "LOGO2X", "LOGO"), 0)
end sub

sub gx_image(byval img as integer, byval x as integer, byval y as integer)
	dim as Pic ptr p = NULL
	dim as integer sx = 0
	if img = IMG_MASCOT then
		p = @g_mascot
	elseif img = IMG_LOGO then
		p = @g_logo
	elseif img >= IMG_TOOL0 + 50 then
		p = @g_strip_dis : sx = (img - IMG_TOOL0 - 50) * g_strip_dis.cell
	elseif img >= IMG_TOOL0 then
		p = @g_strip : sx = (img - IMG_TOOL0) * g_strip.cell
	end if
	if p = NULL orelse p->dc = 0 then return
	dim as integer w = iif(p->cell, p->cell, p->w)
	if sx + w > p->w then return
	TransparentBlt(g_memdc, x, y, w, p->h, p->dc, sx, 0, w, p->h, KEY_COLOUR)
end sub

function gx_image_w(byval img as integer) as integer
	if img = IMG_MASCOT then return g_mascot.w
	if img = IMG_LOGO then return g_logo.w
	if img >= IMG_TOOL0 + 50 then return iif(g_strip_dis.dc, g_strip_dis.cell, 0)
	if img >= IMG_TOOL0 then return iif(g_strip.dc, g_strip.cell, 0)
	return 0
end function

function gx_image_h(byval img as integer) as integer
	if img = IMG_MASCOT then return g_mascot.h
	if img = IMG_LOGO then return g_logo.h
	if img >= IMG_TOOL0 + 50 then return g_strip_dis.h
	if img >= IMG_TOOL0 then return g_strip.h
	return 0
end function

'' ------------------------------------------------------------ drawing

dim shared g_bits as ulong ptr     '' the back buffer's pixels, top row first

sub make_backbuffer()
	if g_memdc = 0 then g_memdc = CreateCompatibleDC(NULL)
	if g_dib then
		SelectObject(g_memdc, g_olddib)
		DeleteObject(g_dib)
	end if
	dim as BITMAPINFO bi
	bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER)
	bi.bmiHeader.biWidth = iif(SCR_W > 0, SCR_W, 1)
	bi.bmiHeader.biHeight = -iif(SCR_H > 0, SCR_H, 1)
	bi.bmiHeader.biPlanes = 1
	bi.bmiHeader.biBitCount = 32
	bi.bmiHeader.biCompression = BI_RGB
	dim as any ptr bits
	g_dib = CreateDIBSection(g_memdc, @bi, DIB_RGB_COLORS, @bits, NULL, 0)
	g_bits = bits
	g_olddib = SelectObject(g_memdc, g_dib)
	SelectObject(g_memdc, GetStockObject(DC_BRUSH))
	SelectObject(g_memdc, GetStockObject(DC_PEN))
end sub

sub gx_fill(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval c as ulong)
	if w <= 0 orelse h <= 0 then return
	dim as RECT r = (x, y, x + w, y + h)
	SetDCBrushColor(g_memdc, rgb_of(c))
	FillRect(g_memdc, @r, GetStockObject(DC_BRUSH))
end sub

'' darken what is already drawn, as the text-mode shadow kept the characters
'' under it but dimmed them; keep is out of 256
sub gx_shade(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval keep as integer)
	if g_bits = 0 then return
	if x < 0 then w += x : x = 0
	if y < 0 then h += y : y = 0
	if x + w > SCR_W then w = SCR_W - x
	if y + h > SCR_H then h = SCR_H - y
	if w <= 0 orelse h <= 0 then return
	GdiFlush()
	for yy as integer = y to y + h - 1
		dim as ulong ptr p = g_bits + yy * SCR_W + x
		for xx as integer = 0 to w - 1
			dim as ulong c = p[xx]
			p[xx] = (((((c shr 16) and 255) * keep) shr 8) shl 16) or (((((c shr 8) and 255) * keep) shr 8) shl 8) or (((c and 255) * keep) shr 8)
		next
	next
end sub

sub gx_vgrad(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval c1 as ulong, byval c2 as ulong)
	if h <= 0 then return
	dim as integer r1 = (c1 shr 16) and 255, g1 = (c1 shr 8) and 255, b1 = c1 and 255
	dim as integer r2 = (c2 shr 16) and 255, g2 = (c2 shr 8) and 255, b2 = c2 and 255
	for i as integer = 0 to h - 1
		dim as integer t = iif(h > 1, (i * 256) \ (h - 1), 0)
		'' banded in steps of 8 levels, so the bands stay even
		dim as integer rr = ((r1 + ((r2 - r1) * t) \ 256) and &hF8)
		dim as integer gg = ((g1 + ((g2 - g1) * t) \ 256) and &hF8)
		dim as integer bb = ((b1 + ((b2 - b1) * t) \ 256) and &hF8)
		gx_fill(x, y + i, w, 1, (rr shl 16) or (gg shl 8) or bb)
	next
end sub

'' Courier New lacks a few signs (♡, for one) and ExtTextOutW does no font
'' fallback, so those are blanked out of the line before it is drawn and
'' then drawn one by one in Segoe UI Symbol, centred in their cells.
dim shared g_glyphs() as ushort
dim shared g_missing() as ushort       '' the characters taken out
dim shared g_has_wide as boolean

private function sym_take_out(byval w as wstring ptr, byval n as integer) as boolean
	if ubound(g_glyphs) < n then redim g_glyphs(n + 64) : redim g_missing(n + 64)
	SelectObject(g_memdc, g_font)
	if GetGlyphIndicesW(g_memdc, w, n, @g_glyphs(0), GGI_MARK_NONEXISTING_GLYPHS) = GDI_ERROR then return false
	dim as ushort ptr u = cast(ushort ptr, w)
	dim as boolean any_ = false
	for i as integer = 0 to n - 1
		g_missing(i) = 0
		if g_glyphs(i) = &hFFFF andalso u[i] >= &h2000 andalso (u[i] < &hD800 orelse u[i] > &hDFFF) then
			g_missing(i) = u[i]
			u[i] = 32
			any_ = true
		end if
	next
	return any_
end function

private sub sym_draw(byval x as integer, byval y as integer, byval n as integer, byval u as ushort ptr)
	dim as HGDIOBJ old = SelectObject(g_memdc, g_font_sym)
	SetBkMode(g_memdc, TRANSPARENT)
	dim as integer cx = x
	for i as integer = 0 to n - 1
		if u[i] >= &hDC00 andalso u[i] <= &hDFFF then continue for
		if g_missing(i) then
			dim as wstring * 2 one
			cast(ushort ptr, @one)[0] = g_missing(i)
			cast(ushort ptr, @one)[1] = 0
			dim as SIZE sz
			GetTextExtentPoint32W(g_memdc, @one, 1, @sz)
			dim as RECT r = (cx, y, cx + CELLW, y + CELLH)
			ExtTextOutW(g_memdc, cx + (CELLW - sz.cx) \ 2, y + (CELLH - sz.cy) \ 2, ETO_CLIPPED, @r, @one, 1, NULL)
		end if
		cx += CELLW
	next
	SelectObject(g_memdc, old)
end sub

sub gx_text(byval x as integer, byval y as integer, byref s as const string, byval fg as ulong, byval bg as ulong, byval flags as integer)
	if len(s) = 0 then return
	dim as WStr w = WStr(s)
	if w.n <= 0 then return
	if ubound(g_dx) < w.n then redim g_dx(w.n + 64)
	dim as ushort ptr u = cast(ushort ptr, w.p)
	dim as integer cells = 0
	g_has_wide = false
	for i as integer = 0 to w.n - 1
		if u[i] >= &h2000 then g_has_wide = true
		'' the second half of a surrogate pair takes no space of its own
		if u[i] >= &hDC00 andalso u[i] <= &hDFFF then
			g_dx(i) = 0
		else
			g_dx(i) = CELLW
			cells += 1
		end if
	next
	dim as boolean missing = false
	if g_has_wide then missing = sym_take_out(w.p, w.n)
	SelectObject(g_memdc, iif(flags and GX_BOLD, g_font_bold, g_font))
	SetTextColor(g_memdc, rgb_of(fg))
	dim as RECT r = (x, y, x + cells * CELLW, y + CELLH)
	if (flags and GX_OPAQUE) then
		SetBkMode(g_memdc, OPAQUE)
		SetBkColor(g_memdc, rgb_of(bg))
		ExtTextOutW(g_memdc, x, y, ETO_OPAQUE or ETO_CLIPPED, @r, w.p, w.n, @g_dx(0))
	else
		SetBkMode(g_memdc, TRANSPARENT)
		ExtTextOutW(g_memdc, x, y, 0, NULL, w.p, w.n, @g_dx(0))
	end if
	if missing then sym_draw(x, y, w.n, u)
	if (flags and GX_ULINE) then gx_fill(x, y + g_ascent + 1, cells * CELLW, iif(SCALE_PCT >= 200, 2, 1), fg)
end sub

sub gx_line(byval x1 as integer, byval y1 as integer, byval x2 as integer, byval y2 as integer, byval c as ulong)
	SetDCPenColor(g_memdc, rgb_of(c))
	MoveToEx(g_memdc, x1, y1, NULL)
	LineTo(g_memdc, x2, y2)
	SetPixel(g_memdc, x2, y2, rgb_of(c))
end sub

sub gx_clip(byval x as integer, byval y as integer, byval w as integer, byval h as integer)
	SelectClipRgn(g_memdc, NULL)
	IntersectClipRect(g_memdc, x, y, x + w, y + h)
end sub

sub gx_noclip()
	SelectClipRgn(g_memdc, NULL)
end sub

'' ------------------------------------------------------------ services

sub plat_invalidate()
	if g_hwnd then InvalidateRect(g_hwnd, NULL, FALSE)
end sub

sub plat_quit()
	g_quit = true
	if g_hwnd then DestroyWindow(g_hwnd)
end sub

sub plat_set_title(byref s as const string)
	dim as WStr w = WStr(s)
	SetWindowTextW(g_hwnd, w.p)
end sub

function plat_clipboard_get() as string
	dim as string r
	if OpenClipboard(g_hwnd) = 0 then return ""
	dim as HANDLE h = GetClipboardData(CF_UNICODETEXT)
	if h then
		dim as wstring ptr p = GlobalLock(h)
		if p then r = from_w(p) : GlobalUnlock(h)
	end if
	CloseClipboard()
	return r
end function

sub plat_clipboard_set(byref s as const string)
	if OpenClipboard(g_hwnd) = 0 then return
	EmptyClipboard()
	dim as WStr w = WStr(s)
	dim as HGLOBAL h = GlobalAlloc(GMEM_MOVEABLE, (w.n + 1) * 2)
	if h then
		dim as any ptr p = GlobalLock(h)
		memcpy(p, w.p, (w.n + 1) * 2)
		GlobalUnlock(h)
		SetClipboardData(CF_UNICODETEXT, h)
	end if
	CloseClipboard()
end sub

function plat_ticks() as double
	return timer
end function

sub plat_beep()
	MessageBeep(MB_OK)
end sub

sub plat_fonts_changed()
	make_fonts()
	load_pictures()
	dim as RECT rc
	GetClientRect(g_hwnd, @rc)
	SCR_W = rc.right : SCR_H = rc.bottom
end sub

function plat_read_file(byref path as const string, byref data_ as string) as boolean
	dim as WStr w = WStr(path)
	dim as HANDLE h = CreateFileW(w.p, GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL)
	if h = INVALID_HANDLE_VALUE then return false
	dim as LARGE_INTEGER sz
	GetFileSizeEx(h, @sz)
	if sz.QuadPart > 256 * 1024 * 1024 then CloseHandle(h) : return false
	data_ = space(sz.QuadPart)
	dim as DWORD got = 0
	dim as boolean ok = true
	if sz.QuadPart > 0 then ok = ReadFile(h, strptr(data_), sz.QuadPart, @got, NULL) <> 0
	CloseHandle(h)
	if got < len(data_) then data_ = left(data_, got)
	return ok
end function

function plat_write_file(byref path as const string, byref data_ as const string) as boolean
	'' written beside the file first, then moved over it, so that a full
	'' disk does not leave half a source file behind
	dim as string tmp = path & ".plankton-tmp"
	dim as WStr wt = WStr(tmp), wp = WStr(path)
	dim as HANDLE h = CreateFileW(wt.p, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL)
	if h = INVALID_HANDLE_VALUE then return false
	dim as DWORD put_ = 0
	dim as boolean ok = true
	if len(data_) then ok = WriteFile(h, strptr(data_), len(data_), @put_, NULL) <> 0 andalso put_ = len(data_)
	CloseHandle(h)
	if not ok then DeleteFileW(wt.p) : return false
	return MoveFileExW(wt.p, wp.p, MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) <> 0
end function

function plat_exists(byref path as const string) as boolean
	dim as WStr w = WStr(path)
	return GetFileAttributesW(w.p) <> INVALID_FILE_ATTRIBUTES
end function

function plat_is_dir(byref path as const string) as boolean
	dim as WStr w = WStr(path)
	dim as DWORD a = GetFileAttributesW(w.p)
	return a <> INVALID_FILE_ATTRIBUTES andalso (a and FILE_ATTRIBUTE_DIRECTORY) <> 0
end function

function plat_mkdir_all(byref path as const string) as boolean
	dim as string p = str_replace(path, "/", "\")
	for i as integer = 3 to len(p)
		if mid(p, i, 1) = "\" orelse i = len(p) then
			dim as WStr w = WStr(iif(i = len(p), p, left(p, i - 1)))
			CreateDirectoryW(w.p, NULL)
		end if
	next
	return plat_is_dir(path)
end function

function plat_delete_file(byref path as const string) as boolean
	dim as WStr w = WStr(path)
	return DeleteFileW(w.p) <> 0
end function

function plat_file_time(byref path as const string) as double
	dim as WStr w = WStr(path)
	dim as WIN32_FILE_ATTRIBUTE_DATA fa
	if GetFileAttributesExW(w.p, GetFileExInfoStandard, @fa) = 0 then return 0
	dim as FILETIME lt
	FileTimeToLocalFileTime(@fa.ftLastWriteTime, @lt)
	dim as ulongint t = (culngint(lt.dwHighDateTime) shl 32) or lt.dwLowDateTime
	'' 100 ns ticks since 1601 -> days since 30 December 1899
	return cdbl(t) / 864000000000# - 109205#
end function

function plat_list_dir(byref path as const string, names() as string, isdir() as boolean) as integer
	dim as integer n = 0
	redim names(63) : redim isdir(63)
	dim as WIN32_FIND_DATAW fd
	dim as WStr w = WStr(path_join(path, "*"))
	dim as HANDLE h = FindFirstFileW(w.p, @fd)
	if h = INVALID_HANDLE_VALUE then return 0
	do
		dim as string nm = from_w(@fd.cFileName)
		if nm <> "." andalso nm <> ".." andalso (fd.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) = 0 then
			if n > ubound(names) then redim preserve names(n * 2) : redim preserve isdir(n * 2)
			names(n) = nm
			isdir(n) = (fd.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0
			n += 1
		end if
	loop while FindNextFileW(h, @fd)
	FindClose(h)
	return n
end function

function plat_drives() as string
	dim as wstring * 512 buf
	dim as integer n = GetLogicalDriveStringsW(510, @buf)
	dim as string r
	dim as integer i = 0
	while i < n
		dim as string d = from_w(@buf + i)
		if len(d) = 0 then exit while
		r &= d & "|"
		i += len(d) + 1
	wend
	return r
end function

function plat_full_path(byref path as const string) as string
	dim as WStr w = WStr(path)
	dim as wstring * 4100 buf
	dim as DWORD n = GetFullPathNameW(w.p, 4096, @buf, NULL)
	if n = 0 orelse n > 4096 then return path
	return from_w(@buf)
end function

function plat_exe_dir() as string
	dim as wstring * 4100 buf
	GetModuleFileNameW(NULL, @buf, 4096)
	return path_dir(from_w(@buf))
end function

function getenv_w(byref nm as const string) as string
	dim as WStr w = WStr(nm)
	dim as wstring * 4100 buf
	dim as DWORD n = GetEnvironmentVariableW(w.p, @buf, 4096)
	if n = 0 orelse n > 4096 then return ""
	return from_w(@buf)
end function

function plat_config_dir() as string
	dim as string a = getenv_w("APPDATA")
	if len(a) = 0 then a = plat_exe_dir()
	return path_join(a, "Plankton")
end function

function plat_temp_dir() as string
	dim as wstring * 1100 buf
	dim as DWORD n = GetTempPathW(1024, @buf)
	dim as string t = from_w(@buf)
	if right(t, 1) = "\" then t = left(t, len(t) - 1)
	return t
end function

function plat_cwd() as string
	dim as wstring * 4100 buf
	GetCurrentDirectoryW(4096, @buf)
	return from_w(@buf)
end function

sub plat_shell_open(byref path as const string)
	dim as WStr w = WStr(path)
	ShellExecuteW(g_hwnd, "open", w.p, NULL, NULL, SW_SHOWNORMAL)
end sub

'' Windows' rules for one command-line argument (CommandLineToArgvW)
function plat_quote_arg(byref s as const string) as string
	if len(s) andalso instr(s, any !" \t""") = 0 then return s
	dim as string r = """"
	dim as integer bs = 0
	for i as integer = 0 to len(s) - 1
		dim as ubyte c = s[i]
		if c = 92 then
			bs += 1
		elseif c = 34 then
			r &= string(bs * 2 + 1, "\") & """"
			bs = 0
		else
			if bs then r &= string(bs, "\") : bs = 0
			r &= chr(c)
		end if
	next
	r &= string(bs * 2, "\") & """"
	return r
end function

'' ------------------------------------------------------------ processes

type ProcSlot
	used as boolean
	hproc as HANDLE
	hin as HANDLE              '' our end of the child's stdin
	hout as HANDLE             '' our end of the child's stdout and stderr
	thread as any ptr
	lock as any ptr
	buf as string
	eof as boolean
	pid as integer
end type
dim shared procs(15) as ProcSlot

private sub reader_thread(byval arg as any ptr)
	dim as integer i = cint(arg)
	dim as zstring * 4097 tmp
	do
		dim as DWORD got = 0
		if ReadFile(procs(i).hout, @tmp, 4096, @got, NULL) = 0 orelse got = 0 then exit do
		MutexLock(procs(i).lock)
		procs(i).buf &= left(tmp, got)
		MutexUnlock(procs(i).lock)
	loop
	MutexLock(procs(i).lock)
	procs(i).eof = true
	MutexUnlock(procs(i).lock)
end sub

function plat_spawn(byref cmdline as const string, byref cwd as const string, byref env_add as const string, byval flags as integer) as integer
	dim as integer i = -1
	for k as integer = 0 to 15
		if not procs(k).used then i = k : exit for
	next
	if i < 0 then return 0
	dim as SECURITY_ATTRIBUTES sa
	sa.nLength = sizeof(sa) : sa.bInheritHandle = TRUE
	dim as STARTUPINFOW si
	si.cb = sizeof(si)
	dim as PROCESS_INFORMATION pi
	dim as HANDLE out_r, out_w, in_r, in_w
	dim as DWORD cf = CREATE_UNICODE_ENVIRONMENT
	if (flags and PROC_PIPES) then
		if CreatePipe(@out_r, @out_w, @sa, 0) = 0 then return 0
		if CreatePipe(@in_r, @in_w, @sa, 0) = 0 then CloseHandle(out_r) : CloseHandle(out_w) : return 0
		SetHandleInformation(out_r, HANDLE_FLAG_INHERIT, 0)
		SetHandleInformation(in_w, HANDLE_FLAG_INHERIT, 0)
		si.dwFlags = STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW
		si.wShowWindow = SW_HIDE
		si.hStdOutput = out_w : si.hStdError = out_w : si.hStdInput = in_r
		cf or= CREATE_NO_WINDOW
	else
		cf or= CREATE_NEW_CONSOLE
	end if
	'' the environment block: ours, plus NAME=value lines from env_add
	dim as string envblock = ""
	dim as wstring ptr cur_env = GetEnvironmentStringsW()
	dim as ushort ptr q = cast(ushort ptr, cur_env)
	dim as integer k = 0
	while q[k] <> 0 orelse q[k + 1] <> 0
		k += 1
	wend
	dim as integer cur_len = k + 1            '' up to the last string's terminator
	dim as WStr extra = WStr(str_replace(env_add, chr(10), chr(0)) & iif(len(env_add), chr(0), ""))
	dim as ushort ptr block = allocate((cur_len + extra.n + 2) * 2)
	memcpy(block, q, cur_len * 2)
	if extra.n then memcpy(block + cur_len, extra.p, extra.n * 2)
	block[cur_len + extra.n] = 0
	block[cur_len + extra.n + 1] = 0
	FreeEnvironmentStringsW(cur_env)
	dim as WStr wc = WStr(cmdline), wd = WStr(cwd)
	dim as BOOL ok = CreateProcessW(NULL, wc.p, NULL, NULL, iif(flags and PROC_PIPES, TRUE, FALSE), cf, block, _
	                                iif(len(cwd), wd.p, NULL), @si, @pi)
	deallocate(block)
	if (flags and PROC_PIPES) then
		CloseHandle(out_w) : CloseHandle(in_r)
	end if
	if ok = 0 then
		if (flags and PROC_PIPES) then CloseHandle(out_r) : CloseHandle(in_w)
		return 0
	end if
	CloseHandle(pi.hThread)
	with procs(i)
		.used = true
		.hproc = pi.hProcess
		.pid = pi.dwProcessId
		.buf = ""
		.eof = (flags and PROC_PIPES) = 0
		.hin = iif(flags and PROC_PIPES, in_w, NULL)
		.hout = iif(flags and PROC_PIPES, out_r, NULL)
		.lock = MutexCreate()
		.thread = NULL
		if (flags and PROC_PIPES) then .thread = ThreadCreate(@reader_thread, cast(any ptr, i))
	end with
	return i + 1
end function

function plat_proc_read(byval h as integer) as string
	if h < 1 orelse h > 16 orelse not procs(h - 1).used then return ""
	with procs(h - 1)
		if .lock = NULL then return ""
		MutexLock(.lock)
		dim as string r = .buf
		.buf = ""
		MutexUnlock(.lock)
		return r
	end with
end function

sub plat_proc_write(byval h as integer, byref s as const string)
	if h < 1 orelse h > 16 orelse not procs(h - 1).used then return
	if procs(h - 1).hin = NULL then return
	dim as DWORD put_
	WriteFile(procs(h - 1).hin, strptr(s), len(s), @put_, NULL)
end sub

function plat_proc_done(byval h as integer, byref code as integer) as boolean
	if h < 1 orelse h > 16 orelse not procs(h - 1).used then code = -1 : return true
	with procs(h - 1)
		if WaitForSingleObject(.hproc, 0) <> WAIT_OBJECT_0 then return false
		MutexLock(.lock)
		dim as boolean e = .eof
		MutexUnlock(.lock)
		if not e then return false
		dim as DWORD c
		GetExitCodeProcess(.hproc, @c)
		code = cint(c)
		return true
	end with
end function

sub plat_proc_kill(byval h as integer)
	if h < 1 orelse h > 16 orelse not procs(h - 1).used then return
	TerminateProcess(procs(h - 1).hproc, 1)
end sub

sub plat_proc_close(byval h as integer)
	if h < 1 orelse h > 16 orelse not procs(h - 1).used then return
	with procs(h - 1)
		if .hin then CloseHandle(.hin) : .hin = NULL
		if WaitForSingleObject(.hproc, 0) <> WAIT_OBJECT_0 then TerminateProcess(.hproc, 1)
		if .thread then ThreadWait(.thread) : .thread = NULL
		if .hout then CloseHandle(.hout) : .hout = NULL
		CloseHandle(.hproc)
		if .lock then MutexDestroy(.lock) : .lock = NULL
		.used = false
	end with
end sub

function plat_proc_pid(byval h as integer) as integer
	if h < 1 orelse h > 16 then return 0
	return procs(h - 1).pid
end function

function plat_break_process(byval pid as integer) as boolean
	dim as HANDLE p = OpenProcess(PROCESS_ALL_ACCESS, FALSE, pid)
	if p = NULL then return false
	dim as boolean ok = DebugBreakProcess(p) <> 0
	CloseHandle(p)
	return ok
end function

'' ------------------------------------------------------------ the window

function vk_to_key(byval vk as integer) as integer
	select case vk
	case VK_BACK : return K_BACK
	case VK_TAB : return K_TAB
	case VK_RETURN : return K_ENTER
	case VK_ESCAPE : return K_ESC
	case VK_SPACE : return K_SPACE
	case VK_PRIOR : return K_PGUP
	case VK_NEXT : return K_PGDN
	case VK_END : return K_END
	case VK_HOME : return K_HOME
	case VK_LEFT : return K_LEFT
	case VK_UP : return K_UP
	case VK_RIGHT : return K_RIGHT
	case VK_DOWN : return K_DOWN
	case VK_INSERT : return K_INS
	case VK_DELETE : return K_DEL
	case VK_APPS : return K_APPS
	case VK_F1 to VK_F12 : return K_F1 + (vk - VK_F1)
	case asc("A") to asc("Z"), asc("0") to asc("9") : return vk
	case VK_CANCEL : return K_F1 + 50       '' Ctrl+Break
	end select
	return 0
end function

function cur_mods() as integer
	dim as integer m = 0
	if GetKeyState(VK_SHIFT) < 0 then m or= M_SHIFT
	if GetKeyState(VK_CONTROL) < 0 then m or= M_CTRL
	if GetKeyState(VK_MENU) < 0 then m or= M_ALT
	return m
end function

dim shared g_GetDpiForWindow as function(byval as HWND) as UINT

sub update_dpi()
	dim as integer d = 96
	if g_GetDpiForWindow andalso g_hwnd then
		d = g_GetDpiForWindow(g_hwnd)
	else
		dim as HDC dc = GetDC(NULL)
		d = GetDeviceCaps(dc, LOGPIXELSY)
		ReleaseDC(NULL, dc)
	end if
	if d < 72 then d = 96
	g_dpi = d
	make_fonts()
	load_pictures()
end sub

sub save_placement()
	dim as WINDOWPLACEMENT wp
	wp.length = sizeof(wp)
	if GetWindowPlacement(g_hwnd, @wp) = 0 then return
	with wp.rcNormalPosition
		ini_set(ini, "window", "rect", .left & "," & .top & "," & .right & "," & .bottom)
	end with
	ini_set(ini, "window", "maximised", iif(wp.showCmd = SW_SHOWMAXIMIZED, "1", "0"))
end sub

sub restore_placement()
	dim as string r = ini_get(ini, "window", "rect", "")
	if len(r) = 0 then return
	dim as long v(3)
	dim as integer p = 1
	for i as integer = 0 to 3
		dim as integer k = instr(p, r & ",", ",")
		v(i) = valint(mid(r, p, k - p))
		p = k + 1
	next
	if v(2) - v(0) < 200 orelse v(3) - v(1) < 150 then return
	dim as WINDOWPLACEMENT wp
	wp.length = sizeof(wp)
	GetWindowPlacement(g_hwnd, @wp)
	wp.rcNormalPosition.left = v(0) : wp.rcNormalPosition.top = v(1)
	wp.rcNormalPosition.right = v(2) : wp.rcNormalPosition.bottom = v(3)
	wp.showCmd = iif(ini_get(ini, "window", "maximised", "0") = "1", SW_SHOWMAXIMIZED, SW_SHOWNORMAL)
	SetWindowPlacement(g_hwnd, @wp)
end sub

function wnd_proc(byval hwnd as HWND, byval msg as UINT, byval wp as WPARAM, byval lp as LPARAM) as LRESULT
	select case msg
	case WM_PAINT
		dim as PAINTSTRUCT ps
		dim as HDC dc = BeginPaint(hwnd, @ps)
		app_paint()
		BitBlt(dc, 0, 0, SCR_W, SCR_H, g_memdc, 0, 0, SRCCOPY)
		EndPaint(hwnd, @ps)
		return 0
	case WM_ERASEBKGND
		return 1
	case WM_SIZE
		if LOWORD(lp) > 0 andalso HIWORD(lp) > 0 then
			SCR_W = LOWORD(lp) : SCR_H = HIWORD(lp)
			make_backbuffer()
			app_resize()
		end if
		return 0
	case WM_GETMINMAXINFO
		dim as MINMAXINFO ptr mm = cast(MINMAXINFO ptr, lp)
		mm->ptMinTrackSize.x = 60 * CELLW
		mm->ptMinTrackSize.y = 22 * CELLH
		return 0
	case &h02E0      '' WM_DPICHANGED
		g_dpi = HIWORD(wp)
		make_fonts()
		load_pictures()
		dim as RECT ptr r = cast(RECT ptr, lp)
		SetWindowPos(hwnd, NULL, r->left, r->top, r->right - r->left, r->bottom - r->top, SWP_NOZORDER or SWP_NOACTIVATE)
		app_metrics_changed()
		return 0
	case WM_KEYDOWN, WM_SYSKEYDOWN
		dim as integer k = vk_to_key(wp)
		dim as integer m = cur_mods()
		'' Alt+F4 closes the window the Windows way
		if wp = VK_F4 andalso (m and M_ALT) andalso (m and M_CTRL) = 0 then return DefWindowProcW(hwnd, msg, wp, lp)
		if k = K_F1 + 50 then
			app_cmd(CMD_PAUSE)
		elseif k then
			app_key(k, m)
		elseif (m and M_CTRL) andalso wp = VK_OEM_2 then
			app_key(asc("/"), m)
		end if
		return 0
	case WM_SYSCHAR
		return 0          '' no beep for Alt+letter
	case WM_CHAR
		dim as integer m = cur_mods()
		'' Ctrl+letter shortcuts also produce control characters, and Ctrl+Space
		'' a space; AltGr (Ctrl+Alt) is a real character
		if (m and M_CTRL) andalso (m and M_ALT) = 0 then return 0
		dim as ulong c = wp
		if c >= &hD800 andalso c <= &hDBFF then g_high_surrogate = c : return 0
		if c >= &hDC00 andalso c <= &hDFFF then
			if g_high_surrogate = 0 then return 0
			c = &h10000 + ((g_high_surrogate - &hD800) shl 10) + (c - &hDC00)
			g_high_surrogate = 0
		end if
		if c >= 32 andalso c <> 127 then app_char(c)
		return 0
	case WM_LBUTTONDOWN
		SetCapture(hwnd)
		app_mouse(MS_DOWN, cshort(LOWORD(lp)), cshort(HIWORD(lp)), cur_mods())
		return 0
	case WM_LBUTTONDBLCLK
		app_mouse(MS_DBL, cshort(LOWORD(lp)), cshort(HIWORD(lp)), cur_mods())
		return 0
	case WM_LBUTTONUP
		ReleaseCapture()
		app_mouse(MS_UP, cshort(LOWORD(lp)), cshort(HIWORD(lp)), cur_mods())
		return 0
	case WM_RBUTTONDOWN
		app_mouse(MS_RDOWN, cshort(LOWORD(lp)), cshort(HIWORD(lp)), cur_mods())
		return 0
	case WM_MOUSEMOVE
		app_mouse(MS_MOVE, cshort(LOWORD(lp)), cshort(HIWORD(lp)), cur_mods())
		return 0
	case WM_MOUSEWHEEL
		dim as POINT pt = (cshort(LOWORD(lp)), cshort(HIWORD(lp)))
		ScreenToClient(hwnd, @pt)
		static as integer acc
		acc += cshort(HIWORD(wp))
		dim as integer n = acc \ 40
		acc -= n * 40
		if n then app_wheel(n, pt.x, pt.y, cur_mods())
		return 0
	case WM_TIMER
		app_tick()
		return 0
	case WM_DROPFILES
		dim as HDROP hd = cast(HDROP, wp)
		dim as integer n = DragQueryFileW(hd, &hFFFFFFFF, NULL, 0)
		for i as integer = 0 to n - 1
			dim as wstring * 4100 buf
			DragQueryFileW(hd, i, @buf, 4096)
			app_drop_file(from_w(@buf))
		next
		DragFinish(hd)
		return 0
	case WM_CLOSE
		save_placement()
		if app_close_request() then
			if not g_quit then DestroyWindow(hwnd)
		end if
		return 0
	case WM_DESTROY
		KillTimer(hwnd, 1)
		PostQuitMessage(0)
		return 0
	end select
	return DefWindowProcW(hwnd, msg, wp, lp)
end function

'' ------------------------------------------------------------ splash

function splash_proc(byval hwnd as HWND, byval msg as UINT, byval wp as WPARAM, byval lp as LPARAM) as LRESULT
	select case msg
	case WM_PAINT
		dim as PAINTSTRUCT ps
		dim as HDC dc = BeginPaint(hwnd, @ps)
		if g_splash_pic.dc then BitBlt(dc, 0, 0, g_splash_pic.w, g_splash_pic.h, g_splash_pic.dc, 0, 0, SRCCOPY)
		EndPaint(hwnd, @ps)
		return 0
	case WM_LBUTTONDOWN, WM_KEYDOWN, WM_TIMER
		DestroyWindow(hwnd)
		return 0
	case WM_DESTROY
		g_splash = NULL
		return 0
	end select
	return DefWindowProcW(hwnd, msg, wp, lp)
end function

sub show_splash_window()
	if not pic_load(g_splash_pic, "SPLASH", 0) then return
	dim as WNDCLASSW wc
	wc.lpfnWndProc = @splash_proc
	wc.hInstance = g_inst
	wc.hCursor = LoadCursorW(NULL, cast(LPCWSTR, 32512))   '' IDC_ARROW
	'' a static string: the class keeps the pointer as long as it is registered
	static as wstring * 16 class_name = "PlanktonSplash"
	wc.lpszClassName = cast(LPCWSTR, @class_name)
	RegisterClassW(@wc)
	dim as integer sw = GetSystemMetrics(SM_CXSCREEN), sh = GetSystemMetrics(SM_CYSCREEN)
	g_splash = CreateWindowExW(WS_EX_TOOLWINDOW or WS_EX_TOPMOST, "PlanktonSplash", "Plankton", WS_POPUP or WS_BORDER, _
	                           (sw - g_splash_pic.w) \ 2, (sh - g_splash_pic.h) \ 2, g_splash_pic.w, g_splash_pic.h, NULL, NULL, g_inst, NULL)
	ShowWindow(g_splash, SW_SHOW)
	UpdateWindow(g_splash)
	SetTimer(g_splash, 1, 1600, NULL)
end sub

'' ------------------------------------------------------------ start

'' a message box with the Windows error code, for the few things that can
'' go wrong before there is a window to report them in
sub fail_box(byref what as const string)
	dim as DWORD e = GetLastError()
	dim as WStr w = WStr(what & chr(13, 10, 13, 10) & "Windows error " & e)
	MessageBoxW(NULL, w.p, "Plankton", MB_ICONERROR)
end sub

sub plankton_main()
	g_inst = GetModuleHandleW(NULL)
	'' per-monitor DPI awareness is also in the manifest; this covers a
	'' manifest that was stripped
	dim as HMODULE u32 = GetModuleHandleW("user32.dll")
	dim as function(byval as any ptr) as BOOL set_ctx = cast(any ptr, GetProcAddress(u32, "SetProcessDpiAwarenessContext"))
	if set_ctx then set_ctx(cast(any ptr, -4))     '' DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
	g_GetDpiForWindow = cast(any ptr, GetProcAddress(u32, "GetDpiForWindow"))

	dim as WNDCLASSEXW wc
	wc.cbSize = sizeof(wc)
	wc.style = CS_DBLCLKS
	wc.lpfnWndProc = @wnd_proc
	wc.hInstance = g_inst
	wc.hIcon = LoadIconW(g_inst, cast(LPCWSTR, 1))
	wc.hIconSm = LoadImageW(g_inst, cast(LPCWSTR, 1), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0)
	wc.hCursor = LoadCursorW(NULL, cast(LPCWSTR, 32512))   '' IDC_ARROW
	static as wstring * 16 class_name = "PlanktonFrame"
	wc.lpszClassName = cast(LPCWSTR, @class_name)
	if RegisterClassExW(@wc) = 0 then
		fail_box("Plankton could not register its window class.")
		return
	end if

	update_dpi()
	g_hwnd = CreateWindowExW(WS_EX_ACCEPTFILES, cast(LPCWSTR, @class_name), "Plankton", WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT, _
	                         100 * CELLW, 40 * CELLH, NULL, NULL, g_inst, NULL)
	if g_hwnd = NULL then
		fail_box("Plankton could not create its window.")
		return
	end if
	update_dpi()
	dim as RECT rc
	GetClientRect(g_hwnd, @rc)
	SCR_W = rc.right : SCR_H = rc.bottom
	make_backbuffer()

	'' the command line after the program name
	dim as wstring ptr cl = GetCommandLineW()
	dim as long argc
	dim as wstring ptr ptr argv = CommandLineToArgvW(cl, @argc)
	dim as string first_arg = ""
	if argc > 1 then first_arg = from_w(argv[1])
	LocalFree(argv)

	app_init(first_arg)
	if show_splash andalso ini_get(ini, "display", "splash", "1") = "1" then show_splash_window()
	'' fonts may follow a setting read by app_init
	make_fonts()
	load_pictures()
	app_metrics_changed()
	restore_placement()
	if ini_get(ini, "window", "rect", "") = "" then ShowWindow(g_hwnd, SW_SHOWNORMAL)
	plat_set_title("Plankton - kalk" & chr(&hC3, &hBC) & "lBASIC")
	UpdateWindow(g_hwnd)
	SetTimer(g_hwnd, 1, 50, NULL)
	dim as MSG m
	while GetMessageW(@m, NULL, 0, 0) > 0
		TranslateMessage(@m)
		DispatchMessageW(@m)
	wend
	pic_free(g_strip) : pic_free(g_strip_dis) : pic_free(g_mascot) : pic_free(g_logo) : pic_free(g_splash_pic)
end sub
