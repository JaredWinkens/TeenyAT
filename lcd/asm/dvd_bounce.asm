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
.const FRAME_DELAY 3000
.const RECT_COLOR_START 1200
.const COLOR_STEP 271
.const SPEED_ADDR 0x7000
.const SPEED_MIN 1
.const SPEED_MAX 4

!main
	; Draw only fills (no outline) for cleaner motion.
	set rE, 1
	str [DRAWFILL], rE
	str [DRAWSTROKE], rZ

	; Keep the rectangle color in STROKE so rE can be a scratch register.
	set rE, RECT_COLOR_START
	str [STROKE], rE

	; Initial speed magnitude.
	set rE, SPEED_MIN
	str [SPEED_ADDR], rE

	; Rectangle state: rA=x, rB=y, rC=vx, rD=vy.
	set rA, 10
	set rB, 6
	set rC, 1
	set rD, 1

!loop
	; Keyboard speed control: W to speed up, S to slow down.
	lod rE, [KEY]
	cmp rE, 'W'
	je !speed_up
	cmp rE, 'S'
	je !speed_down
	jmp !after_speed_input

!speed_up
	lod rE, [SPEED_ADDR]
	cmp rE, SPEED_MAX
	jge !after_speed_input
	inc rE
	str [SPEED_ADDR], rE
	cal !apply_speed
	jmp !after_speed_input

!speed_down
	lod rE, [SPEED_ADDR]
	cmp rE, SPEED_MIN
	jle !after_speed_input
	dec rE
	str [SPEED_ADDR], rE
	cal !apply_speed

!after_speed_input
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

	; Bounce on left wall.
	cmp rA, 0
	jg !check_x_max
	set rA, 0
	set rC, 1
	cal !randomize_vy
	cal !next_color

!check_x_max
	; Bounce on right wall.
	cmp rA, MAX_POS
	jl !check_y_min
	set rA, MAX_POS
	set rC, -1
	cal !randomize_vy
	cal !next_color

!check_y_min
	; Bounce on top wall.
	cmp rB, 0
	jg !check_y_max
	set rB, 0
	set rD, 1
	cal !randomize_vx
	cal !next_color

!check_y_max
	; Bounce on bottom wall.
	cmp rB, MAX_POS
	jl !frame_delay
	set rB, MAX_POS
	set rD, -1
	cal !randomize_vx
	cal !next_color

!frame_delay
	dly FRAME_DELAY
	jmp !loop

;--------------------
; Advances the rectangle color.
!next_color
	lod rE, [STROKE]
	add rE, COLOR_STEP
	str [STROKE], rE
	ret

;--------------------
; Randomize Y velocity to either +1 or -1.
!randomize_vy
	lod rE, [RAND_BITS]
	and rE, 1
	lod rD, [SPEED_ADDR]
	cmp rE, rZ
	je !randomize_vy_done
	neg rD

!randomize_vy_done
	ret

;--------------------
; Randomize X velocity to either +1 or -1.
!randomize_vx
	lod rE, [RAND_BITS]
	and rE, 1
	lod rC, [SPEED_ADDR]
	cmp rE, rZ
	je !randomize_vx_done
	neg rC

!randomize_vx_done
	ret

;--------------------
; Applies speed magnitude to current velocity signs.
!apply_speed
	cmp rC, 0
	jg !apply_vx_pos
	lod rC, [SPEED_ADDR]
	neg rC
	jmp !apply_vy

!apply_vx_pos
	lod rC, [SPEED_ADDR]

!apply_vy
	cmp rD, 0
	jg !apply_vy_pos
	lod rD, [SPEED_ADDR]
	neg rD
	ret

!apply_vy_pos
	lod rD, [SPEED_ADDR]
	ret
    