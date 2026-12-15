; Signal, one of the games that come with Retrova.
; Copyright (C) 2026 MxT APP. Part of Retrova, AGPL-3.0.
;
; Red, amber, green: press A on green. A hit scores 10 and shortens the next
; green, pressing early costs 5. make.py turns this, common.asm and
; pictures/signal.py into signal.gbc.

wGreen EQU $C010      ; how long green stays, in frames
wCar EQU $C011
wDash EQU $C012       ; 0 parked, 1 driving off, 2 coming back

STATE_RED EQU 0
STATE_AMBER EQU 1
STATE_GREEN EQU 2
STATE_SHOW EQU 3

SLOWEST EQU 46
FASTEST EQU 22
PARKED EQU 20

Setup:
  ld a, SLOWEST
  ld [wGreen], a
  ld a, PARKED
  ld [wCar], a
  ld a, 110
  ld [wTimer], a
  ld a, 1
  ld [wLamp], a
  ld a, NOTE_START
  ld [wNote], a
  ret

Draw:
  ld hl, $FE00
  ; The engine makes it tremble.
  ld a, [wFrame]
  and 4
  rrca
  rrca
  add a, 126
  ld d, a
  ld a, [wCar]
  ld e, a
  ld c, SPRITE_TILES
  ld b, 4
.part:
  ld a, d
  ld [hl+], a
  ld a, e
  ld [hl+], a
  add a, 8
  ld e, a
  ld a, c
  ld [hl+], a
  add a, 2
  ld c, a
  ld a, 0
  ld [hl+], a
  dec b
  jr nz, .part
  ret

MoveCar:
  ld a, [wDash]
  or a
  ret z
  ld b, a
  ld a, [wCar]
  add a, 5
  ld [wCar], a
  dec b
  jr nz, .back
  cp 170
  ret c
  ld a, 224           ; just off the left edge
  ld [wCar], a
  ld a, 2
  ld [wDash], a
  ret
.back:
  cp 170
  ret nc
  cp PARKED
  ret c
  ld a, PARKED
  ld [wCar], a
  ld a, 0
  ld [wDash], a
  ret

Play:
  call MoveCar
  ld a, [wState]
  cp STATE_SHOW
  jr z, .tick
  ld a, [wPressed]
  and 3               ; A or B
  jr z, .tick
  ld a, [wState]
  cp STATE_GREEN
  jp z, Hit
  jp Early
.tick:
  ld hl, wTimer
  dec [hl]
  ret nz
  ld a, 1
  ld [wRedraw], a
  ld a, [wState]
  cp STATE_RED
  jr z, .amber
  cp STATE_AMBER
  jr z, .green
  cp STATE_GREEN
  jp z, Late

  ld a, STATE_RED
  ld [wState], a
  ld a, 1
  ld [wLamp], a
  ld a, NOTE_WAIT
  ld [wNote], a
  call Random
  and 63
  add a, 30
  ld [wTimer], a
  ret

.amber:
  ld a, STATE_AMBER
  ld [wState], a
  ld a, 2
  ld [wLamp], a
  ld a, NOTE_READY
  ld [wNote], a
  call Random
  and 31
  add a, 14
  ld [wTimer], a
  ld a, $80
  ldh [NR21], a
  ld a, $61
  ldh [NR22], a
  ld a, $00
  ldh [NR23], a
  ld a, $86
  ldh [NR24], a
  ret

.green:
  ld a, STATE_GREEN
  ld [wState], a
  ld a, 3
  ld [wLamp], a
  ld a, NOTE_GO
  ld [wNote], a
  ld a, [wGreen]
  ld [wTimer], a
  ld a, $80
  ldh [NR21], a
  ld a, $A2
  ldh [NR22], a
  ld a, $00
  ldh [NR23], a
  ld a, $87
  ldh [NR24], a
  ret

Show:
  ld a, STATE_SHOW
  ld [wState], a
  ld a, 1
  ld [wRedraw], a
  ret

Hit:
  ld a, $10
  call AddScore

  ld a, [wRun]
  cp $99
  jr z, .full
  add a, 1
  daa
  ld [wRun], a
.full:
  ; Every fifth hit in a row gets a louder note.
  and $0F
  ld b, NOTE_FIRE
  jr z, .note
  cp 5
  jr z, .note
  ld b, NOTE_NICE
.note:
  ld a, b
  ld [wNote], a

  ld a, [wGreen]
  cp FASTEST+1
  jr c, .fast
  sub 2
  ld [wGreen], a
.fast:
  ld a, [wDash]
  or a
  jr nz, .driving
  ld a, 1
  ld [wDash], a
.driving:
  ld a, 32
  ld [wTimer], a

  ; A rising chirp, higher with every hit in a row.
  ld a, $17
  ldh [NR10], a
  ld a, $80
  ldh [NR11], a
  ld a, $C2
  ldh [NR12], a
  ld a, [wRun]
  and $0F
  swap a
  ldh [NR13], a
  ld a, $86
  ldh [NR14], a
  jp Show

Early:
  call TakeFive
  ld a, 0
  ld [wRun], a
  ld a, 1
  ld [wLamp], a
  ld a, NOTE_EARLY
  ld [wNote], a
  ld a, 48
  ld [wTimer], a
  call Crash
  jp Show

Late:
  ld a, 0
  ld [wRun], a
  ld [wLamp], a
  ld a, NOTE_LATE
  ld [wNote], a
  ld a, [wGreen]
  cp SLOWEST
  jr nc, .slow
  add a, 2
  ld [wGreen], a
.slow:
  ld a, 40
  ld [wTimer], a
  ld a, $2D
  ldh [NR10], a
  ld a, $80
  ldh [NR11], a
  ld a, $82
  ldh [NR12], a
  ld a, $00
  ldh [NR13], a
  ld a, $84
  ldh [NR14], a
  jp Show
