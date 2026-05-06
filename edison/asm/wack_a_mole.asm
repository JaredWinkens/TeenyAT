; WACK-A-MOLE program for the TeenyAT Edison Experiment Board
; Author: Jared Winkens
; Description: Moles randomly pop up from 8 holes, and the player must hit them by pressing the corresponding button before they disappear. 
; Controls:
;   Top row holes:    Q W E R
;   Bottom row holes: A S D F
;   Restart at game-over: D-pad LEFT

; TeenyAT Constants
.const PORT_A_DIR 0x8000
.const PORT_B_DIR 0x8001
.const PORT_A 0x8002
.const PORT_B 0x8003
.const RAND 0x8010

.const LCD_CURSOR 0xA000
.const LCD_CLEAR_SCREEN 0xA001
.const LCD_CURSOR_X 0xA00A
.const LCD_CURSOR_Y 0xA00B
.const LCD_CURSOR_XY 0xA00C
.const BUZZER_LEFT 0xA010
.const BUZZER_RIGHT 0xA011

.const BUTTON_MASK 0xFF00
.const NO_INDEX -1

; Input bit masks
.const Q_KEY 0x8000
.const W_KEY 0x4000
.const E_KEY 0x2000
.const R_KEY 0x1000
.const A_KEY 0x0800
.const S_KEY 0x0400
.const D_KEY 0x0200
.const F_KEY 0x0100

.const ESC_KEY 0x0001

.const TOTAL_ROUNDS 30

; Difficulty tuning
.const EASY_START_DELAY 260
.const EASY_MIN_DELAY 180
.const EASY_DECAY 1

.const MED_START_DELAY 130
.const MED_MIN_DELAY 60
.const MED_DECAY 2

.const HARD_START_DELAY 80
.const HARD_MIN_DELAY 20
.const HARD_DECAY 3

.const HIT_FLASH_FRAMES 30

; Render glyphs
.const HOLE_CHAR 0x87
.const MOLE_CHAR 0xF3
.const HIT_CHAR '*'

; HUD/screen cursor locations
.const STATS_XY 0x0000
.const SCORE_XY 0x0200
.const MISS_XY 0x0700
.const ROUND_XY 0x0C00

.const START_L0_XY 0x0100
.const START_L1_XY 0x0101
.const START_L2_XY 0x0102
.const START_L3_XY 0x0103

.const GAMEOVER_L0_XY 0x0500
.const GAMEOVER_L1_XY 0x0301
.const GAMEOVER_L2_XY 0x0302
.const GAMEOVER_L3_XY 0x0203
.const GAMEOVER_SCORE_XY 0x0A01
.const GAMEOVER_MISS_XY 0x0A02

.const KEY_HINT_XY 0x0103

.const HIT_TONE 0x0370
.const MISS_TONE 0x01D0
.const WRONG_TONE 0x01B0

; Jump over variables and data to code entry point.
    jmp !init

; Runtime state
.var ACTIVE_MOLE 0
.var SCORE 0
.var MISSES 0
.var ROUNDS_LEFT TOTAL_ROUNDS
.var ROUND_DELAY MED_START_DELAY
.var ROUND_DELAY_MIN MED_MIN_DELAY
.var ROUND_DECAY MED_DECAY
.var PREV_BUTTON_STATE 0
.var HIT_FLAG 0

; Program setup, start screen, and game loop entry.
!init
    set rA, 0xFFFF
    str [PORT_A_DIR], rA
    str [PORT_B_DIR], rZ
    str [PORT_B], rZ

    cal !show_start_screen
    cal !choose_difficulty
    cal !wait_for_button_release

    cal !reset_game_state

!game_loop
    lod rA, [ROUNDS_LEFT]
    cmp rA, rZ
    je !game_over

    cal !play_round

    lod rA, [ROUNDS_LEFT]
    dec rA
    str [ROUNDS_LEFT], rA

    cal !update_stats
    jmp !game_loop

!game_over
    cal !show_game_over
    cal !wait_for_escape_button
    cal !wait_for_escape_release
    jmp !init

; Reset state for a fresh run after difficulty selection.
!reset_game_state
    str [SCORE], rZ
    str [MISSES], rZ
    str [PREV_BUTTON_STATE], rZ

    set rA, TOTAL_ROUNDS
    str [ROUNDS_LEFT], rA

    lod rA, [ROUND_DELAY]
    str [ROUND_DELAY], rA

    str [PORT_B], rZ

    cal !draw_board
    cal !update_stats
    ret

!play_round
    psh rA
    psh rB
    psh rC
    psh rD
    psh rE

    lod rA, [RAND]
    mod rA, 8
    str [ACTIVE_MOLE], rA

    set rB, MOLE_CHAR
    cal !draw_hole_char

    str [HIT_FLAG], rZ
    lod rE, [ROUND_DELAY]

; One active-mole window. Player can hit once before timeout.
!round_loop
    cal !get_new_press_index_rB
    cmp rB, NO_INDEX
    je !round_no_input

    lod rA, [ACTIVE_MOLE]
    cmp rB, rA
    je !round_hit

    cal !wrong_buzz
    jmp !round_after_input

!round_hit
    set rA, 1
    str [HIT_FLAG], rA

    lod rA, [SCORE]
    inc rA
    str [SCORE], rA
    str [PORT_B], rA

    lod rA, [ACTIVE_MOLE]
    set rB, HIT_CHAR
    cal !draw_hole_char
    cal !hit_buzz
    cal !hold_hit_marker

    set rE, rZ
    jmp !round_after_input

!round_no_input
!round_after_input
    cal !frame_delay

    cmp rE, rZ
    je !round_done

    dec rE
    cmp rE, rZ
    jg !round_loop

    lod rA, [HIT_FLAG]
    cmp rA, rZ
    jne !round_done

    lod rA, [MISSES]
    inc rA
    str [MISSES], rA
    cal !miss_buzz

!round_done
    lod rA, [ACTIVE_MOLE]
    set rB, HOLE_CHAR
    cal !draw_hole_char

    lod rA, [ROUND_DELAY]
    lod rB, [ROUND_DELAY_MIN]
    cmp rA, rB
    jle !round_done_speed

    lod rB, [ROUND_DECAY]
    sub rA, rB
    str [ROUND_DELAY], rA

!round_done_speed
    pop rE
    pop rD
    pop rC
    pop rB
    pop rA
    ret

; Returns first newly pressed button index in rB, or -1 if none/invalid.
; 0..3 => QWER, 4..7 => ASDF
!get_new_press_index_rB
    psh rA
    psh rC
    psh rD
    psh rE

    set rB, NO_INDEX

    lod rA, [PORT_A]
    and rA, BUTTON_MASK

    lod rC, [PREV_BUTTON_STATE]

    set rD, rA
    xor rD, rC
    and rD, rA

    str [PREV_BUTTON_STATE], rA

    cmp rD, rZ
    je !get_press_return

    set rC, 0
!get_press_map_loop
    lod rE, [rC + !KEY_MASKS]
    cmp rE, rD
    je !get_press_found

    inc rC
    cmp rC, 8
    jl !get_press_map_loop
    jmp !get_press_return

!get_press_found
    set rB, rC

!get_press_return
    pop rE
    pop rD
    pop rC
    pop rA
    ret

; Clears LCD and draws HUD + all 8 hole tiles.
!draw_board
    psh rA
    psh rB

    str [LCD_CLEAR_SCREEN], rZ

    set rA, STATS_XY
    str [LCD_CURSOR_XY], rA
    set rB, !STATS_TEMPLATE
    cal !print_string_rB

    set rA, KEY_HINT_XY
    str [LCD_CURSOR_XY], rA
    set rB, !KEY_HINT
    cal !print_string_rB

    set rA, 0
!draw_holes_loop
    set rB, HOLE_CHAR
    cal !draw_hole_char
    inc rA
    cmp rA, 8
    jl !draw_holes_loop

    pop rB
    pop rA
    ret

; Draw character rB into hole index rA.
!draw_hole_char
    psh rC
    psh rD

    lod rC, [rA + !HOLE_X]
    lod rD, [rA + !HOLE_Y]

    str [LCD_CURSOR_X], rC
    str [LCD_CURSOR_Y], rD
    str [LCD_CURSOR], rB

    pop rD
    pop rC
    ret

; Refreshes score/miss/round counters on row 0.
!update_stats
    psh rA
    psh rB

    lod rA, [SCORE]
    set rB, SCORE_XY
    cal !draw_two_digit

    lod rA, [MISSES]
    set rB, MISS_XY
    cal !draw_two_digit

    lod rA, [ROUNDS_LEFT]
    set rB, ROUND_XY
    cal !draw_two_digit

    pop rB
    pop rA
    ret

; Draw decimal value in rA as 2 digits at cursor location in rB.
!draw_two_digit
    psh rA
    psh rB
    psh rC

    set rC, rA
    div rC, 10
    mod rA, 10

    add rC, '0'
    add rA, '0'

    str [LCD_CURSOR_XY], rB
    str [LCD_CURSOR], rC
    str [LCD_CURSOR], rA

    pop rC
    pop rB
    pop rA
    ret

; Splash screen shown before choosing difficulty.
!show_start_screen
    psh rA
    psh rB

    str [LCD_CLEAR_SCREEN], rZ

    set rA, START_L0_XY
    str [LCD_CURSOR_XY], rA
    set rB, !START_LINE_0
    cal !print_string_rB

    set rA, START_L1_XY
    str [LCD_CURSOR_XY], rA
    set rB, !START_LINE_1
    cal !print_string_rB

    set rA, START_L2_XY
    str [LCD_CURSOR_XY], rA
    set rB, !START_LINE_2
    cal !print_string_rB

    set rA, START_L3_XY
    str [LCD_CURSOR_XY], rA
    set rB, !START_LINE_3
    cal !print_string_rB

    pop rB
    pop rA
    ret

; Waits for Q/W/E and applies timing profile.
!choose_difficulty
    psh rA

!choose_difficulty_loop
    lod rA, [PORT_A]
    and rA, BUTTON_MASK

    cmp rA, Q_KEY
    je !set_easy

    cmp rA, W_KEY
    je !set_medium

    cmp rA, E_KEY
    je !set_hard

    jmp !choose_difficulty_loop

!set_easy
    set rA, EASY_START_DELAY
    str [ROUND_DELAY], rA
    set rA, EASY_MIN_DELAY
    str [ROUND_DELAY_MIN], rA
    set rA, EASY_DECAY
    str [ROUND_DECAY], rA
    jmp !choose_difficulty_done

!set_medium
    set rA, MED_START_DELAY
    str [ROUND_DELAY], rA
    set rA, MED_MIN_DELAY
    str [ROUND_DELAY_MIN], rA
    set rA, MED_DECAY
    str [ROUND_DECAY], rA
    jmp !choose_difficulty_done

!set_hard
    set rA, HARD_START_DELAY
    str [ROUND_DELAY], rA
    set rA, HARD_MIN_DELAY
    str [ROUND_DELAY_MIN], rA
    set rA, HARD_DECAY
    str [ROUND_DECAY], rA

!choose_difficulty_done
    pop rA
    ret

; End screen with final score and misses.
!show_game_over
    psh rA
    psh rB

    str [LCD_CLEAR_SCREEN], rZ

    set rA, GAMEOVER_L0_XY
    str [LCD_CURSOR_XY], rA
    set rB, !GAMEOVER_LINE_0
    cal !print_string_rB

    set rA, GAMEOVER_L1_XY
    str [LCD_CURSOR_XY], rA
    set rB, !GAMEOVER_LINE_1
    cal !print_string_rB

    set rA, GAMEOVER_L2_XY
    str [LCD_CURSOR_XY], rA
    set rB, !GAMEOVER_LINE_2
    cal !print_string_rB

    set rA, GAMEOVER_L3_XY
    str [LCD_CURSOR_XY], rA
    set rB, !GAMEOVER_LINE_3
    cal !print_string_rB

    lod rA, [SCORE]
    set rB, GAMEOVER_SCORE_XY
    cal !draw_two_digit

    lod rA, [MISSES]
    set rB, GAMEOVER_MISS_XY
    cal !draw_two_digit

    pop rB
    pop rA
    ret

; Prints a zero-terminated .raw string whose address is in rB.
!print_string_rB
    psh rA

!print_string_loop
    lod rA, [rB]
    cmp rA, rZ
    je !print_string_done

    str [LCD_CURSOR], rA
    inc rB
    jmp !print_string_loop

!print_string_done
    pop rA
    ret

!wait_for_any_button
    psh rA
!wait_for_any_loop
    lod rA, [PORT_A]
    and rA, BUTTON_MASK
    cmp rA, rZ
    je !wait_for_any_loop
    pop rA
    ret

; Wait until all gameplay buttons are released (debounce/edge reset).
!wait_for_button_release
    psh rA
!wait_release_loop
    lod rA, [PORT_A]
    and rA, BUTTON_MASK
    cmp rA, rZ
    jne !wait_release_loop
    pop rA
    ret

; Wait for and release dedicated restart input (D-pad LEFT / ESC_KEY).
!wait_for_escape_button
    psh rA
!wait_for_escape_loop
    lod rA, [PORT_A]
    and rA, ESC_KEY
    cmp rA, rZ
    je !wait_for_escape_loop
    pop rA
    ret

!wait_for_escape_release
    psh rA
!wait_escape_release_loop
    lod rA, [PORT_A]
    and rA, ESC_KEY
    cmp rA, rZ
    jne !wait_escape_release_loop
    pop rA
    ret

; Feedback and timing helpers.
!hit_buzz
    psh rA
    set rA, HIT_TONE
    str [BUZZER_LEFT], rA
    cal !beep_delay
    str [BUZZER_LEFT], rZ
    pop rA
    ret

!miss_buzz
    psh rA
    set rA, MISS_TONE
    str [BUZZER_LEFT], rA
    cal !beep_delay
    cal !beep_delay
    str [BUZZER_LEFT], rZ
    pop rA
    ret

!wrong_buzz
    psh rA
    set rA, WRONG_TONE
    bts rA, 15
    str [BUZZER_RIGHT], rA
    cal !short_delay
    str [BUZZER_RIGHT], rZ
    pop rA
    ret

!frame_delay
    psh rC
    set rC, 20
!frame_delay_loop
    dly 300
    lup rC, !frame_delay_loop
    pop rC
    ret

; Keeps hit marker visible long enough to read.
!hold_hit_marker
    psh rC
    set rC, HIT_FLASH_FRAMES
!hold_hit_marker_loop
    cal !frame_delay
    lup rC, !hold_hit_marker_loop
    pop rC
    ret

!beep_delay
    psh rC
    set rC, 12
!beep_delay_loop
    dly 300
    lup rC, !beep_delay_loop
    pop rC
    ret

!short_delay
    psh rC
    set rC, 6
!short_delay_loop
    dly 250
    lup rC, !short_delay_loop
    pop rC
    ret

; Data tables and text
!HOLE_X
.raw 2 6 10 14 2 6 10 14

!HOLE_Y
.raw 1 1 1 1 2 2 2 2

!KEY_MASKS
.raw Q_KEY W_KEY E_KEY R_KEY A_KEY S_KEY D_KEY F_KEY

!STATS_TEMPLATE
.raw 'S' ':' '0' '0' ' ' 'M' ':' '0' '0' ' ' 'R' ':' '0' '0' 0

!KEY_HINT
.raw 'Q' 'W' 'E' 'R' ' ' 't' 'o' 'p' ' ' ' ' 'A' 'S' 'D' 'F' ' ' 'b' 'o' 't' 0

!START_LINE_0
.raw 'W' 'A' 'C' 'K' ' ' 'A' ' ' 'M' 'O' 'L' 'E' 0

!START_LINE_1
.raw 'Q' ':' 'E' 'a' 's' 'y' ' ' ' ' ' ' ' ' 'P' 'i' 'c' 'k' ' ' 'a' 0

!START_LINE_2
.raw 'W' ':' 'M' 'e' 'd' 'i' 'u' 'm' ' ' ' ' 'M' 'o' 'd' 'e' 0

!START_LINE_3
.raw 'E' ':' 'H' 'a' 'r' 'd' ' ' ' ' ' ' ' ' 'T' 'o' ' ' 'S' 't' 'a' 'r' 't' 0

!GAMEOVER_LINE_0
.raw 'G' 'A' 'M' 'E' ' ' 'O' 'V' 'E' 'R' 0

!GAMEOVER_LINE_1
.raw 'S' 'c' 'o' 'r' 'e' ':' 0

!GAMEOVER_LINE_2
.raw 'M' 'i' 's' 's' ' ' ':' 0

!GAMEOVER_LINE_3
.raw 'P' 'r' 'e' 's' 's' ' ' 'L' 'E' 'F' 'T' ' ' 'r' 'e' 's' 't' 'a' 'r' 't' 0
