Plankton 1.0
============

by vsv ♡
Copyright (c) 2026 vanishingcrystals

Plankton is an IDE for kalkulBASIC: an editor, a build tool and a debugger
in one program, with the compiler, a C compiler and GDB in the same
folder.  Nothing else has to be installed.

Needs Windows 10 or later, 64-bit.


Starting
--------

Run plankton.exe.  Press F3 to open one of the programs in the examples
folder and Ctrl+F9 to build and run it.  F1 shows help on the word under
the caret; the Help menu has the rest, including the kalkulBASIC manual.

To keep Plankton on a USB stick with its settings, create an empty file
called plankton.ini next to plankton.exe.  Otherwise settings are kept in
%APPDATA%\Plankton.


Folders
-------

  bin\         kbc.exe (the compiler) and kbrun.exe
  tcc\         Tiny C Compiler, used by kbc to build programs
  gdb\         GDB, for debugging
  zelle\       the Zelle class library
  templates\   used by File, New project
  examples\    example programs
  docs\        help file, kalkulBASIC manual, licences.txt


Versions
--------

  Plankton     1.0.3
  kbc          0.1.4
  TinyCC       0.9.28rc (mob, 84fdcd9a)
  GDB          16.3

See docs\licences.txt for the licences of TinyCC, GDB and the other
parts.


Command line
------------

  plankton [file.kb | project.kbp]

Opens the file or project.  With no argument Plankton opens what was open
when it was last closed.
