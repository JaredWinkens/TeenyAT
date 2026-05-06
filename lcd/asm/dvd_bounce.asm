; DVD Screensaver program for the TeenyAT LCD Screen
; Author: Jared Winkens
; Description:
;   A small rectangle bounces around the LCD. Press W to cycle its color.
;   Bounce reflections include slight angle changes so the path is less repetitive.

; Controls:
;   W = advance color

; TeenyAT Constants
.const PORT_A_DIR   0x8000
.const PORT_B_DIR   0x8001
.const PORT_A       0x8002
.const PORT_B       0x8003
.const RAND         0x8010
.const RAND_BITS    0x8011

; LCD Peripherals
.const LIVESCREEN 0x9000
.const UPDATESCREEN 0xA000
.const X1 0xD000
.const Y1 0xD001
.const X2 0xD002
.const Y2 0xD003
.const STROKE 0xD010
.const FILL 0xD011
.const DRAWFILL 0xD012
.const DRAWSTROKE 0xD013
.const UPDATE 0xE000
.const RECT 0xE010
.const LINE 0xE011
.const POINT 0xE012
.const MOUSEX 0xFFFC
.const MOUSEY 0xFFFD
.const MOUSEB 0xFFFB
.const TERM 0xFFFF
.const KEY 0xFFFE

; Animation settings
.const SCREEN_MAX 63
.const RECT_LAST 4
.const MAX_POS 59
.const POS_RANGE 60
.const FRAME_DELAY 7000
.const RECT_COLOR_START 1200
.const COLOR_STEP 271
.const TMP0_ADDR 0x7001
.const SPEED_MIN 1
.const SPEED_MAX 3

!main
	; Draw only fills (no outline) for cleaner motion.
	set rE, 1
	str [DRAWFILL], rE
	str [DRAWSTROKE], rZ

	; Keep the rectangle color in STROKE so rE can be a scratch register.
	set rE, RECT_COLOR_START
	str [STROKE], rE

	; Randomize start position so runs do not repeat the same path.
	lod rA, [RAND_BITS]
	mod rA, POS_RANGE
	lod rB, [RAND_BITS]
	mod rB, POS_RANGE

	; Velocity starts at unit speed with randomized signs.
	set rC, 1
	set rD, 1

	lod rE, [RAND_BITS]
	and rE, 1
	cmp rE, rZ
	je !keep_start_vx
	neg rC

!keep_start_vx
	lod rE, [RAND_BITS]
	and rE, 1
	cmp rE, rZ
	je !keep_start_vy
	neg rD

!keep_start_vy
!loop
	; Press W to cycle rectangle color.
	lod rE, [KEY]
	cmp rE, 'W'
	jne !after_color_input
	cal !next_color

!after_color_input
	; Clear update buffer to black.
	str [X1], rZ
	str [Y1], rZ
	set rE, SCREEN_MAX
	str [X2], rE
	str [Y2], rE
	str [FILL], rZ
	str [RECT], rZ

	; Draw the moving rectangle.
	str [X1], rA
	str [Y1], rB

	set rE, RECT_LAST
	add rE, rA
	str [X2], rE

	set rE, RECT_LAST
	add rE, rB
	str [Y2], rE

	lod rE, [STROKE]
	str [FILL], rE
	str [RECT], rZ
	str [UPDATE], rZ

	; Move for next frame.
	add rA, rC
	add rB, rD

	; Bounce on left wall (reflect X direction).
	cmp rA, 0
	jg !check_x_max
	set rA, 0
	cmp rC, 0
	jg !left_x_ok
	neg rC

!left_x_ok
	cal !nudge_vy

!check_x_max
	; Bounce on right wall (reflect X direction).
	cmp rA, MAX_POS
	jl !check_y_min
	set rA, MAX_POS
	cmp rC, 0
	jl !right_x_ok
	neg rC

!right_x_ok
	cal !nudge_vy

!check_y_min
	; Bounce on top wall (reflect Y direction).
	cmp rB, 0
	jg !check_y_max
	set rB, 0
	cmp rD, 0
	jg !top_y_ok
	neg rD

!top_y_ok
	cal !nudge_vx

!check_y_max
	; Bounce on bottom wall (reflect Y direction).
	cmp rB, MAX_POS
	jl !frame_delay
	set rB, MAX_POS
	cmp rD, 0
	jl !bottom_y_ok
	neg rD

!bottom_y_ok
	cal !nudge_vx

!frame_delay
	dly FRAME_DELAY
	jmp !loop

; Advances the rectangle color.
!next_color
	lod rE, [STROKE]
	add rE, COLOR_STEP
	str [STROKE], rE
	ret

; Nudge Y velocity magnitude by +/-1 while preserving sign.
!nudge_vy
	str [TMP0_ADDR], rC
	cmp rD, 0
	jg !nudge_vy_pos
	set rC, rD
	neg rC
	cal !nudge_mag_rC
	neg rC
	set rD, rC
	lod rC, [TMP0_ADDR]
	ret

!nudge_vy_pos
	set rC, rD
	cal !nudge_mag_rC
	set rD, rC
	lod rC, [TMP0_ADDR]
	ret

; Nudge X velocity magnitude by +/-1 while preserving sign.
!nudge_vx
	cmp rC, 0
	jg !nudge_vx_pos
	neg rC
	cal !nudge_mag_rC
	neg rC
	ret

!nudge_vx_pos
	cal !nudge_mag_rC
	ret

; Nudge positive magnitude in rC up/down by 1, clamped to SPEED_MIN..SPEED_MAX.
; This produces slight per-bounce angle variation.
!nudge_mag_rC
	lod rE, [RAND_BITS]
	and rE, 1
	cmp rE, rZ
	je !nudge_mag_up

!nudge_mag_down
	cmp rC, SPEED_MIN
	jle !nudge_mag_force_up
	dec rC
	ret

!nudge_mag_up
	cmp rC, SPEED_MAX
	jge !nudge_mag_force_down
	inc rC
	ret

!nudge_mag_force_up
	inc rC
	ret

!nudge_mag_force_down
	dec rC
	ret
    