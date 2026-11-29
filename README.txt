Plankton source
===============

Plankton is written in FreeBASIC 1.10 and draws its own windows with GDI.
The only other things it needs at build time are the Windows resource
compiler and, for the help file, Python 3.

  src/plankton.bas    the program
  src/core/           text, projects, keyword file, GDB/MI parsing
  src/ui/             drawing, menus, dialogs, the editor, the panels
  src/app/            commands, building, running, debugging, help
  src/plat/           plat.bi, what the program needs from the system,
                      and win32.bi, which provides it on Windows
  res/                icon, manifest, toolbar pictures, logo, splash
  kbrun/              the small console launcher in bin\kbrun.exe
  zelle/              the Zelle class library
  templates/          File, New project
  docs/src/           the Plankton and Zelle pages of the help
  tools/mkhelp.py     builds docs/plankton.hlp
  tools/build-gdb.sh  how gdb\gdb.exe is built
  tests/              unit tests for src/core
  package/            readme.txt and licences.txt for the release
  installer/          the NSIS setup script

Building on Windows:

  build
  build help

From Linux, with FreeBASIC's win64 libraries and MinGW-w64 installed:

  make
  make test
  make package KBC=../kalkulbasic TCC=... GDB=...

The help is made from the kalkulBASIC docs (MANUAL.md, COMMANDS.md,
RUNTIME.md, keywords.ini) and the two files in docs/src.  Edit those, not
plankton.hlp.

Plankton is written by vsv ♡.
Copyright (c) 2026 vanishingcrystals.  Released under the MIT licence; see
LICENSE.
