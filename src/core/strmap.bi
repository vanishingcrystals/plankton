'' strmap.bi - a small string -> integer hash table (open addressing).

#pragma once
#include once "u8.bi"

type StrMap
	keys(any) as string
	vals(any) as integer
	used(any) as ubyte
	count as integer
	cap as integer
end type

declare sub smap_put(byref m as StrMap, byref k as const string, byval v as integer)

sub smap_init(byref m as StrMap, byval cap as integer = 256)
	dim as integer c = 16
	while c < cap * 2 : c *= 2 : wend
	redim m.keys(c - 1)
	redim m.vals(c - 1)
	redim m.used(c - 1)
	m.cap = c
	m.count = 0
end sub

private function smap_slot(byref m as StrMap, byref k as const string) as integer
	dim as integer i = cint(hash_str(k) and culngint(m.cap - 1))
	while m.used(i)
		if m.keys(i) = k then return i
		i = (i + 1) and (m.cap - 1)
	wend
	return i
end function

private sub smap_grow(byref m as StrMap)
	dim as string ok(any)
	dim as integer ov(any)
	dim as ubyte ou(any)
	dim as integer oc = m.cap
	redim ok(oc - 1) : redim ov(oc - 1) : redim ou(oc - 1)
	for i as integer = 0 to oc - 1
		swap ok(i), m.keys(i)
		ov(i) = m.vals(i)
		ou(i) = m.used(i)
	next
	m.cap = oc * 2
	redim m.keys(m.cap - 1) : redim m.vals(m.cap - 1) : redim m.used(m.cap - 1)
	m.count = 0
	for i as integer = 0 to oc - 1
		if ou(i) then smap_put(m, ok(i), ov(i))
	next
end sub

sub smap_put(byref m as StrMap, byref k as const string, byval v as integer)
	if m.cap = 0 then smap_init(m)
	if (m.count + 1) * 2 > m.cap then smap_grow(m)
	dim as integer i = smap_slot(m, k)
	if m.used(i) = 0 then
		m.used(i) = 1
		m.keys(i) = k
		m.count += 1
	end if
	m.vals(i) = v
end sub

function smap_get(byref m as StrMap, byref k as const string, byval dflt as integer = -1) as integer
	if m.cap = 0 then return dflt
	dim as integer i = smap_slot(m, k)
	if m.used(i) then return m.vals(i)
	return dflt
end function

sub smap_clear(byref m as StrMap)
	for i as integer = 0 to m.cap - 1
		m.used(i) = 0
		m.keys(i) = ""
	next
	m.count = 0
end sub
