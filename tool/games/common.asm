; What the games that come with Retrova share.
; Copyright (C) 2026 MxT APP. Part of Retrova, AGPL-3.0.
;
; A game brings Setup, run once; Draw, run while the picture is not being
; sent; and Play, run once a frame.

P1 EQU $FF00
NR10 EQU $FF10
NR11 EQU $FF11
NR12 EQU $FF12
NR13 EQU $FF13
NR14 EQU $FF14
NR21 EQU $FF16
NR22 EQU $FF17
NR23 EQU $FF18
NR24 EQU $FF19
NR41 EQU $FF20
NR42 EQU $FF21
NR43 EQU $FF22
NR44 EQU $FF23
NR50 EQU $FF24
NR51 EQU $FF25
NR52 EQU $FF26
LCDC EQU $FF40
LY EQU $FF44
VBK EQU $FF4F
BCPS EQU $FF68
BCPD EQU $FF69
OCPS EQU $FF6A
OCPD EQU $FF6B

; Retrova reads the score from here: two bytes, decimal digits, low one first.
wScore EQU $C000
wState EQU $C002
wTimer EQU $C003
; Retrova writes a run's number into the first byte in the first second, so
; friends get the same run. Nothing may draw a random number before that.
wRandom EQU $C004
wHeld EQU $C006       ; down, up, left, right, then Start, Select, B, A
wPressed EQU $C007    ; the same, only those that went down in this frame
wNote EQU $C008
wRedraw EQU $C009
wFrame EQU $C00A
wRun EQU $C00B        ; the second number on the top line, decimal digits
wLamp EQU $C00C       ; the one that is lit, from 1; 0 for none

SCORE_AT EQU $9827
RUN_AT EQU $9831
NOTE_AT EQU $9860

Start:
  di
  ld sp, $DFFF
.wait:
  ldh a, [LY]
  cp 144
  jr nz, .wait
  ld a, 0
  ldh [LCDC], a

  ld hl, $C000
  ld b, 0
  ld a, 0
.clear:
  ld [hl+], a
  dec b
  jr nz, .clear
  ld hl, $FE00
  ld b, 160
.objects:
  ld [hl+], a
  dec b
  jr nz, .objects

  ldh [VBK], a
  ld hl, $8000
  ld de, Tiles
  ld bc, TILES_SIZE
  call Copy
  ld hl, $8C00
  ld de, Font
  ld bc, FONT_SIZE
  call Copy
  ld hl, $8F00
  ld de, Sprites
  ld bc, SPRITES_SIZE
  call Copy
  ld de, Map
  call CopyMap
  ld a, 1
  ldh [VBK], a
  ld de, Attributes
  call CopyMap
  ld a, 0
  ldh [VBK], a

  ld a, $80
  ldh [BCPS], a
  ldh [OCPS], a
  ld hl, Palettes
  ld b, 64
.palettes:
  ld a, [hl+]
  ldh [BCPD], a
  dec b
  jr nz, .palettes
  ld b, 64
.sprites:
  ld a, [hl+]
  ldh [OCPD], a
  dec b
  jr nz, .sprites

  ld a, $80
  ldh [NR52], a
  ld a, $FF
  ldh [NR51], a
  ld a, $55
  ldh [NR50], a

  ld a, $5A
  ld [wRandom], a
  ld [wRandom+1], a
  ld a, 1
  ld [wRedraw], a
  call Setup

  ; Screen, tiles from $8000, objects 8 by 16.
  ld a, $97
  ldh [LCDC], a

Loop:
  ldh a, [LY]
  cp 144
  jr z, Loop
.wait:
  ldh a, [LY]
  cp 144
  jr nz, .wait
  call Draw
  ld a, [wRedraw]
  or a
  call nz, Redraw
  ld hl, wFrame
  inc [hl]
  call ReadPad
  call Play
  jr Loop

; hl = to, de = from, bc = how many
Copy:
  ld a, b
  or c
  ret z
  ld a, [de]
  ld [hl+], a
  inc de
  dec bc
  jr Copy

; de = 20 by 18 bytes
CopyMap:
  ld hl, $9800
  ld c, 18
.row:
  ld b, 20
.column:
  ld a, [de]
  ld [hl+], a
  inc de
  dec b
  jr nz, .column
  push de
  ld de, 12
  add hl, de
  pop de
  dec c
  jr nz, .row
  ret

; The top line, the lamps and the note.
Redraw:
  ld a, 0
  ld [wRedraw], a

  ld hl, SCORE_AT
  ld a, [wScore+1]
  call Digits
  ld a, [wScore]
  call Digits
  ld hl, RUN_AT
  ld a, [wRun]
  call Digits

  ; Lamps are palettes: eight bytes off, eight bytes on, for each one.
  ld hl, Lamps
  ld b, 1
.lamp:
  ld a, b
  cp LAMPS+1
  jr z, .note
  add a, a
  add a, a
  add a, a
  or $80
  ldh [BCPS], a
  push hl
  ld a, [wLamp]
  cp b
  jr nz, .off
  ld de, 8
  add hl, de
.off:
  ld c, 8
.colour:
  ld a, [hl+]
  ldh [BCPD], a
  dec c
  jr nz, .colour
  pop hl
  ld de, 16
  add hl, de
  inc b
  jr .lamp

  ; The note: its colour, then 20 letters.
.note:
  ld a, $BA
  ldh [BCPS], a
  ld hl, Notes
  ld de, 22
  ld a, [wNote]
  or a
  jr z, .found
.next:
  add hl, de
  dec a
  jr nz, .next
.found:
  ld a, [hl+]
  ldh [BCPD], a
  ld a, [hl+]
  ldh [BCPD], a
  ld de, NOTE_AT
  ld b, 20
.letter:
  ld a, [hl+]
  ld [de], a
  inc de
  dec b
  jr nz, .letter
  ret

; a = two digits, hl = where
Digits:
  ld c, a
  swap a
  call .one
  ld a, c
.one:
  and $0F
  add a, ZERO
  ld [hl+], a
  ret

ReadPad:
  ld a, $20
  ldh [P1], a
  ldh a, [P1]
  ldh a, [P1]
  ldh a, [P1]
  cpl
  and $0F
  swap a
  ld b, a
  ld a, $10
  ldh [P1], a
  ldh a, [P1]
  ldh a, [P1]
  ldh a, [P1]
  cpl
  and $0F
  or b
  ld b, a
  ld a, [wHeld]
  cpl
  and b
  ld [wPressed], a
  ld a, b
  ld [wHeld], a
  ld a, $30
  ldh [P1], a
  ret

; a = the next random byte. Always the same row for the same run number,
; whatever the player does. Keeps bc, de and hl.
Random:
  push hl
  ld a, [wRandom]
  ld l, a
  ld a, [wRandom+1]
  ld h, a
  rra
  ld a, l
  rra
  xor h
  ld h, a
  ld a, l
  rra
  ld a, h
  rra
  xor l
  ld l, a
  xor h
  ld h, a
  ld [wRandom+1], a
  ld a, l
  ld [wRandom], a
  xor h
  pop hl
  ret

; a = points to add, decimal digits. Changes a and b.
AddScore:
  ld b, a
  ld a, [wScore]
  add a, b
  daa
  ld [wScore], a
  ld a, [wScore+1]
  adc a, 0
  daa
  ld [wScore+1], a
  ret

; Five points back, never below zero.
TakeFive:
  ld a, [wScore+1]
  or a
  jr nz, .take
  ld a, [wScore]
  cp 5
  ret c
.take:
  ld a, [wScore]
  sub 5
  daa
  ld [wScore], a
  ld a, [wScore+1]
  sbc a, 0
  daa
  ld [wScore+1], a
  ret

; A low crash.
Crash:
  ld a, 0
  ldh [NR41], a
  ld a, $C3
  ldh [NR42], a
  ld a, $5B
  ldh [NR43], a
  ld a, $80
  ldh [NR44], a
  ret
