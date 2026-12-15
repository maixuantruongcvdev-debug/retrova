; Echo, one of the games that come with Retrova.
; Copyright (C) 2026 MxT APP. Part of Retrova, AGPL-3.0.
;
; Four arrows light up one after the other; the player repeats them. Each
; right step scores 5 and each round is one step longer. A wrong one costs 5.
; make.py turns this, common.asm and pictures/echo.py into echo.gbc.

wLength EQU $C010
wAt EQU $C011
wLit EQU $C012        ; how long a step is lit, in frames
wGlow EQU $C013       ; how long the player's own arrow stays lit
wSteps EQU $C020      ; 32 times 1 up, 2 down, 3 left, 4 right

STATE_START EQU 0
STATE_DARK EQU 1
STATE_LIT EQU 2
STATE_TURN EQU 3
STATE_REST EQU 4

PATIENCE EQU 200
LONGEST EQU 32

Setup:
  ld a, 2
  ld [wLength], a
  ld [wRun], a
  ld a, 18
  ld [wLit], a
  ld a, 60
  ld [wTimer], a
  ld a, NOTE_START
  ld [wNote], a
  ret

Draw:
  ret

Play:
  ld a, [wState]
  cp STATE_TURN
  jp z, Turn
  ld hl, wTimer
  dec [hl]
  ret nz
  ld a, 1
  ld [wRedraw], a
  ld a, [wState]
  cp STATE_DARK
  jr z, Next
  cp STATE_LIT
  jr z, Darken
  cp STATE_REST
  jr z, Round
  call Deal

; Shows the steps from the first one.
Round:
  ld a, 0
  ld [wAt], a
  ld [wLamp], a
  ld a, NOTE_WATCH
  ld [wNote], a
  ld a, STATE_DARK
  ld [wState], a
  ld a, 14
  ld [wTimer], a
  ret

Darken:
  ld a, 0
  ld [wLamp], a
  ld a, STATE_DARK
  ld [wState], a
  ld a, 6
  ld [wTimer], a
  ret

Next:
  call Step
  ld a, [wLength]
  cp b
  jr z, .turn
  ld a, b
  inc a
  ld [wAt], a
  ld a, [hl]
  ld [wLamp], a
  call Tone
  ld a, STATE_LIT
  ld [wState], a
  ld a, [wLit]
  ld [wTimer], a
  ret
.turn:
  ld a, 0
  ld [wAt], a
  ld a, STATE_TURN
  ld [wState], a
  ld a, PATIENCE
  ld [wTimer], a
  ld a, NOTE_TURN
  ld [wNote], a
  ret

; b = wAt, hl = that step
Step:
  ld a, [wAt]
  ld b, a
  add a, $20          ; wSteps
  ld l, a
  ld h, $C0
  ret

Turn:
  ld a, [wGlow]
  or a
  jr z, .dark
  dec a
  ld [wGlow], a
  jr nz, .dark
  ld [wLamp], a
  ld a, 1
  ld [wRedraw], a
.dark:
  ld a, [wPressed]
  ld b, a
  ld c, 1
  bit 6, b
  jr nz, .pressed
  inc c
  bit 7, b
  jr nz, .pressed
  inc c
  bit 5, b
  jr nz, .pressed
  inc c
  bit 4, b
  jr nz, .pressed
  ld hl, wTimer
  dec [hl]
  ret nz
  jr Wrong
.pressed:
  ld a, 1
  ld [wRedraw], a
  call Step
  ld a, [hl]
  cp c
  jr nz, Wrong
  ld [wLamp], a
  call Tone
  ld a, 12
  ld [wGlow], a
  ld a, PATIENCE
  ld [wTimer], a
  ld a, $05
  call AddScore
  ld a, [wAt]
  inc a
  ld [wAt], a
  ld b, a
  ld a, [wLength]
  cp b
  ret nz

  ; The round is done. The next one has one step more.
  cp LONGEST
  jr z, .longest
  inc a
  ld [wLength], a
  ld a, [wRun]
  add a, 1
  daa
  ld [wRun], a
.longest:
  ld a, [wLit]
  cp 9
  jr c, .quick
  dec a
  ld [wLit], a
.quick:
  ld a, NOTE_NICE
  ld [wNote], a
  ld a, 34
  jr Rest

; The right arrow lights up, then other steps follow, one fewer.
Wrong:
  call TakeFive
  call Crash
  call Step
  ld a, [hl]
  ld [wLamp], a
  ld a, NOTE_WRONG
  ld [wNote], a
  ld a, 1
  ld [wRedraw], a
  ld a, [wLength]
  cp 3
  jr c, .shortest
  dec a
  ld [wLength], a
  ld a, [wRun]
  sub 1
  daa
  ld [wRun], a
.shortest:
  call Deal
  ld a, 56

; a = how long
Rest:
  ld [wTimer], a
  ld a, STATE_REST
  ld [wState], a
  ld a, 0
  ld [wGlow], a
  ret

Deal:
  ld hl, wSteps
  ld b, LONGEST
.one:
  call Random
  and 3
  inc a
  ld [hl+], a
  dec b
  jr nz, .one
  ret

; a = 1 to 4
Tone:
  push hl
  add a, a
  ld e, a
  ld d, 0
  ld hl, Tones-2
  add hl, de
  ld a, $80
  ldh [NR21], a
  ld a, $A3
  ldh [NR22], a
  ld a, [hl+]
  ldh [NR23], a
  ld a, [hl]
  ldh [NR24], a
  pop hl
  ret

Tones:
  dw $8739
  dw $8673
  dw $86D6
  dw $8713
