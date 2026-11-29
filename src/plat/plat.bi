'' plat.bi - what Plankton needs from the machine it runs on.
''
'' win32.bi implements these for Windows.  The rest of Plankton draws and
'' reacts only through them.

#pragma once

'' ---------------------------------------------------------------- drawing
const GX_OPAQUE = 1
const GX_BOLD   = 2
const GX_ULINE  = 4

declare sub gx_fill(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval c as ulong)
declare sub gx_shade(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval keep as integer)
declare sub gx_text(byval x as integer, byval y as integer, byref s as const string, byval fg as ulong, byval bg as ulong, byval flags as integer)
declare sub gx_line(byval x1 as integer, byval y1 as integer, byval x2 as integer, byval y2 as integer, byval c as ulong)
declare sub gx_vgrad(byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval c1 as ulong, byval c2 as ulong)
declare sub gx_image(byval img as integer, byval x as integer, byval y as integer)
declare function gx_image_w(byval img as integer) as integer
declare function gx_image_h(byval img as integer) as integer
declare sub gx_clip(byval x as integer, byval y as integer, byval w as integer, byval h as integer)
declare sub gx_noclip()

'' images, loaded by the platform layer from its resources
const IMG_MASCOT  = 1     '' title pane icon, about the height of a cell
const IMG_LOGO    = 2     '' About box picture
const IMG_TOOL0   = 100   '' toolbar icons IMG_TOOL0 + n

'' cell metrics and screen size in pixels, set by the platform layer
dim shared as integer CELLW = 8, CELLH = 16, SCR_W = 640, SCR_H = 480, SCALE_PCT = 100

'' ---------------------------------------------------------------- input
const K_BACK = 8, K_TAB = 9, K_ENTER = 13, K_ESC = 27, K_SPACE = 32
const K_PGUP = 1001, K_PGDN = 1002, K_END = 1003, K_HOME = 1004
const K_LEFT = 1005, K_UP = 1006, K_RIGHT = 1007, K_DOWN = 1008
const K_INS = 1009, K_DEL = 1010, K_APPS = 1011
const K_F1 = 1101          '' K_F1 + n - 1 for Fn
const M_SHIFT = 1, M_CTRL = 2, M_ALT = 4

const MS_DOWN = 1, MS_UP = 2, MS_MOVE = 3, MS_DBL = 4, MS_RDOWN = 5

'' ---------------------------------------------------------------- services
declare sub plat_invalidate()
declare sub plat_quit()
declare sub plat_set_title(byref s as const string)
declare function plat_clipboard_get() as string
declare sub plat_clipboard_set(byref s as const string)
declare function plat_ticks() as double                  '' seconds
declare sub plat_beep()
declare sub plat_fonts_changed()            '' font size or smoothing setting changed

declare function plat_read_file(byref path as const string, byref data_ as string) as boolean
declare function plat_write_file(byref path as const string, byref data_ as const string) as boolean
declare function plat_exists(byref path as const string) as boolean
declare function plat_is_dir(byref path as const string) as boolean
declare function plat_mkdir_all(byref path as const string) as boolean
declare function plat_delete_file(byref path as const string) as boolean
declare function plat_file_time(byref path as const string) as double
'' names of the entries of a folder; isdir() tells folders from files
declare function plat_list_dir(byref path as const string, names() as string, isdir() as boolean) as integer
declare function plat_drives() as string                 '' "C:\|D:\|"
declare function plat_full_path(byref path as const string) as string
declare function plat_exe_dir() as string
declare function plat_config_dir() as string
declare function plat_temp_dir() as string
declare function plat_cwd() as string
declare sub plat_shell_open(byref path as const string)

'' child processes: output collected by a thread; poll with plat_proc_read
const PROC_PIPES   = 1    '' stdin/stdout/stderr through pipes, no window
const PROC_CONSOLE = 2    '' a console window of its own
declare function plat_spawn(byref cmdline as const string, byref cwd as const string, byref env_add as const string, byval flags as integer) as integer
declare function plat_proc_read(byval h as integer) as string
declare sub plat_proc_write(byval h as integer, byref s as const string)
declare function plat_proc_done(byval h as integer, byref code as integer) as boolean
declare sub plat_proc_kill(byval h as integer)
declare sub plat_proc_close(byval h as integer)
declare function plat_proc_pid(byval h as integer) as integer
declare function plat_break_process(byval pid as integer) as boolean
declare function plat_quote_arg(byref s as const string) as string

'' ---------------------------------------------------------------- app side
'' implemented by Plankton itself, called by the platform layer
declare sub app_init(byref cmdline as const string)
declare sub app_paint()
declare sub app_resize()
declare sub app_key(byval k as integer, byval mods as integer)
declare sub app_char(byval cp as ulong)
declare sub app_mouse(byval ev as integer, byval x as integer, byval y as integer, byval mods as integer)
declare sub app_wheel(byval lines_ as integer, byval x as integer, byval y as integer, byval mods as integer)
declare sub app_tick()
declare function app_close_request() as boolean
declare sub app_shutdown()
declare sub app_metrics_changed()
declare sub app_drop_file(byref path as const string)
declare function app_font_points() as integer
declare function app_font_smooth() as boolean
