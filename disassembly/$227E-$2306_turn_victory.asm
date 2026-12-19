; =============================================================================
; Turn Counter and Victory Check
; Address range: $227E - $2306
; =============================================================================
; Handles turn progression and game ending conditions:
; - Turn counter increment (BCD format)
; - Turn display on screen
; - Eldoin victory after 15 complete rounds
; - Continue or save at the end of a non-final round
; =============================================================================

; -----------------------------------------------------------------------------
; complete_round_227E - Turn Counter Display and Victory Check
; -----------------------------------------------------------------------------
; $4FFF counts completed rounds in BCD, starting at zero. Called only
; after Dailor's gate phase. Display the new value and check for $15.
; Values $01-$14 offer WEITER or SAVE GAME before the next round.
; -----------------------------------------------------------------------------
complete_round_227E:
        LDA $4FFF               ; STATE_TURN_COUNTER (completed rounds, BCD)
        SED                     ; Enable decimal mode
        CLC
        ADC #$01                ; BCD add: turn = turn + 1 (e.g., $09 + $01 = $10)
        STA $4FFF               ; Store completed rounds
        CLD                     ; Disable decimal mode
        PHA                     ; Save completed count for limit test
        LDX #$16                ; First status row to clear (22-24)

L228C:
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        INX
        CPX #$19
        BNE L228C
        LDX #$16
        LDY #$10
        JSR KERNAL_SET_CURSOR   ; $E50C
        LDA $4FFF               ; STATE_TURN_COUNTER (completed rounds, BCD)
        JSR sub_1F90            ; Display turn number
        LDX #$63
        JSR sub_1E8B            ; Print turn label string
        PLA                     ; Restore turn value
        CMP #$15                ; Is it turn 15?
        BNE L22B1               ; No, continue game
        STA $034F               ; ACTION_UNIT - store for victory screen
        JMP show_victory_1456   ; Jump to victory/game end routine

; -----------------------------------------------------------------------------
; L22B1 - Continue or save the game
; -----------------------------------------------------------------------------
; WEITER returns to the game. SAVE GAME branches to the disk routine.
; -----------------------------------------------------------------------------
L22B1:
        LDX #$17
        LDY #$10
        JSR KERNAL_SET_CURSOR
        LDX #$36
        JSR sub_1E8B            ; WEITER
        LDX #$18
        LDY #$0E
        JSR KERNAL_SET_CURSOR
        LDX #$3D
        JSR sub_1E8B            ; SAVE GAME

; -----------------------------------------------------------------------------
; L22C9 - Continue / save input loop
; -----------------------------------------------------------------------------
; Joystick 1 selects WEITER (up) or SAVE GAME (down). Fire confirms.
; Displays '>' cursor at selected option.
; -----------------------------------------------------------------------------
L22C9:
        LDA #$3E                ; '>' cursor character
        STA $C3A4               ; Screen position for option 1
        LDA #$01
        STA $DBA4               ; Color RAM for option 1
        LDA #$20                ; Space (clear cursor)
        STA $C3CC               ; Screen position for option 2

loc_22D8:
        LDA CIA1_PRB            ; Joystick 1 ($DC01)
        TAX
        AND #$01                ; Check UP direction
        BEQ L22C9               ; If pressed, reset to option 1
        TXA
        AND #$02                ; Check DOWN direction
        BEQ L22ED               ; If pressed, move to option 2
        TXA
        AND #$10                ; Check FIRE button
        BEQ L22FF               ; If pressed, confirm selection
        JMP loc_22D8            ; Continue polling

L22ED:
        LDA #$3E                ; '>' cursor
        STA $C3CC               ; Move cursor to option 2
        LDA #$01
        STA $DBCC               ; Set color for option 2
        LDA #$20                ; Space
        STA $C3A4               ; Clear cursor from option 1
        JMP loc_22D8

; -----------------------------------------------------------------------------
; L22FF - Confirm Selection
; -----------------------------------------------------------------------------
; Checks which option was selected and returns accordingly.
; -----------------------------------------------------------------------------
L22FF:
        LDA $C3A4               ; Check if cursor at option 1
        CMP #$3E
        BNE loc_2307            ; SAVE GAME
        RTS                     ; WEITER
