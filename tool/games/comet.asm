; Comet, one of the games that come with Retrova.
; Copyright (C) 2026 MxT APP. Part of Retrova, AGPL-3.0.
;
; Comets and rocks fall, faster and faster. A comet caught scores 10, a rock
; costs 5. make.py turns this, common.asm and pictures/comet.py into comet.gbc.

wShip EQU $C010       ; its left edge, eight to the right as objects have it
wHurt EQU $C011       ; frames until the ship can be hit or catch again
wSpawn EQU $C012      ; frames until something new falls
wGap EQU $C013        ; how many there are from one to the next
wSpeed EQU $C014      ; sixteenths of a pixel a frame
wPart EQU $C015
wStep EQU $C016       ; pixels in this frame
wNoteTime EQU $C017
wFalling EQU $C020    ; six times: what (0 nothing), x, y
wObjects EQU $C080    ; what Draw sends: 14 times y, x, tile, palette

COMET EQU 1
ROCK EQU 2
SHIP_Y EQU 124

Setup:
  ld a, 80
  ld [wShip], a
  ld a, 90
  ld [wTimer], a
  ld a, 1
  ld [wSpawn], a
  ld a, 34
  ld [wGap], a
  ld a, 28
  ld [wSpeed], a
  ld a, NOTE_START
  ld [wNote], a
  ret

Draw:
  ld hl, $FE00
  ld de, wObjects
  ld b, 56
.byte:
  ld a, [de]
  ld [hl+], a
  inc de
  dec b
  jr nz, .byte
  ret

Play:
  call MoveShip
  ld a, [wTimer]
  or a
  jr z, .started
  dec a
  ld [wTimer], a
  jp Arrange
.started:
  call Harder
  call Spawn
  call Fall
  ; The note goes after a while.
  ld a, [wNoteTime]
  or a
  jp z, Arrange
  dec a
  ld [wNoteTime], a
  jp nz, Arrange
  ld a, NOTE_NONE
  ld [wNote], a
  ld a, 1
  ld [wRedraw], a
  jp Arrange

MoveShip:
  ld a, [wHurt]
  or a
  jr z, .whole
  dec a
  ld [wHurt], a
.whole:
  ld a, [wHeld]
  ld b, a
  ld a, [wShip]
  bit 4, b
  jr z, .left
  add a, 3
.left:
  bit 5, b
  jr z, .edge
  sub 3
.edge:
  cp 10
  jr nc, .right
  ld a, 10
.right:
  cp 150
  jr c, .set
  ld a, 150
.set:
  ld [wShip], a
  ret

; Every 256 frames it gets faster.
Harder:
  ld a, [wFrame]
  or a
  ret nz
  ld a, [wSpeed]
  add a, 3
  ld [wSpeed], a
  ld a, [wGap]
  cp 18
  ret c
  sub 2
  ld [wGap], a
  ret

Spawn:
  ld hl, wSpawn
  dec [hl]
  ret nz
  ld a, [wGap]
  ld [wSpawn], a
  ; Drawn even when there is no room, so every player gets the same sky.
  call Random
  ld d, a
  call Random
  and 127
  add a, 16
  ld e, a
  ld hl, wFalling
  ld b, 6
.slot:
  ld a, [hl]
  or a
  jr z, .free
  inc hl
  inc hl
  inc hl
  dec b
  jr nz, .slot
  ret
.free:
  ld a, d
  and 7
  cp 4                ; half of each
  ld a, COMET
  jr c, .kind
  ld a, ROCK
.kind:
  ld [hl+], a
  ld a, e
  ld [hl+], a
  ld a, 2
  ld [hl], a
  ret

Fall:
  ld a, [wSpeed]
  ld b, a
  ld a, [wPart]
  add a, b
  ld c, a
  and 15
  ld [wPart], a
  ld a, c
  swap a
  and 15
  ld [wStep], a
  ld hl, wFalling
  ld b, 6
.one:
  ld a, [hl]
  or a
  jr z, .skip
  push bc
  push hl
  call FallOne
  pop hl
  pop bc
.skip:
  inc hl
  inc hl
  inc hl
  dec b
  jr nz, .one
  ret

; hl = one of wFalling
FallOne:
  ld b, [hl]
  ld d, h
  ld e, l
  inc hl
  ld c, [hl]
  inc hl
  ld a, [wStep]
  add a, [hl]
  ld [hl], a
  cp 160
  jr nc, .gone
  sub SHIP_Y-11
  cp 23
  ret nc
  ld a, [wShip]
  add a, 12
  sub c
  cp 25
  ret nc
  ld a, [wHurt]
  or a
  ret nz
  ld a, 0
  ld [de], a
  ld a, b
  cp ROCK
  jp z, Hurt
  jp Caught
.gone:
  ld a, 0
  ld [de], a
  ret

Caught:
  ld a, $10
  call AddScore
  ld a, [wRun]
  cp $99
  jr z, .full
  add a, 1
  daa
  ld [wRun], a
.full:
  and $0F
  ld b, NOTE_FIRE
  jr z, .note
  cp 5
  jr z, .note
  ld b, NOTE_CAUGHT
.note:
  ; A rising chirp, higher with every catch in a row.
  ld a, $17
  ldh [NR10], a
  ld a, $80
  ldh [NR11], a
  ld a, $A2
  ldh [NR12], a
  ld a, [wRun]
  and $0F
  swap a
  ldh [NR13], a
  ld a, $86
  ldh [NR14], a
  jr Say

Hurt:
  call TakeFive
  ld a, 0
  ld [wRun], a
  ld a, 50
  ld [wHurt], a
  call Crash
  ld b, NOTE_HURT

; b = the note
Say:
  ld a, b
  ld [wNote], a
  ld a, 36
  ld [wNoteTime], a
  ld a, 1
  ld [wRedraw], a
  ret

; Puts what Draw sends together: the ship, then what falls.
Arrange:
  ld hl, wObjects
  ld d, SHIP_Y
  ld a, [wHurt]
  bit 2, a
  jr z, .seen
  ld d, 0
.seen:
  ld a, [wShip]
  ld e, a
  ld b, SPRITE_TILES
  ld c, 0
  call Pair
  ld de, wFalling
  ld a, 6
.next:
  push af
  ld a, [de]
  inc de
  ld c, a
  or a
  jr z, .none
  add a, a            ; four tiles for each kind
  add a, a
  add a, SPRITE_TILES
  ld b, a
  push de
  ld a, [de]
  push af
  inc de
  ld a, [de]
  ld d, a
  pop af
  ld e, a
  call Pair
  pop de
  jr .done
.none:
  push de
  ld d, 0
  call Pair
  pop de
.done:
  inc de
  inc de
  pop af
  dec a
  jr nz, .next
  ret

; Two objects side by side: d = y, e = x, b = tile, c = palette, hl = where
Pair:
  call .half
  ld a, e
  add a, 8
  ld e, a
  inc b
  inc b
.half:
  ld [hl], d
  inc hl
  ld [hl], e
  inc hl
  ld [hl], b
  inc hl
  ld [hl], c
  inc hl
  ret
