; =============================================================================
; Display Utilities and Terrain/Unit Info
; Address range: $1E8B - $2012
; =============================================================================
; This module handles:

; - String output routines
; - Game state/turn management
; - Terrain and unit information display at cursor position
; - Cursor position to map coordinate conversion
; =============================================================================

; -----------------------------------------------------------------------------
; sub_1E8B - Print String from $1D54 Table
; -----------------------------------------------------------------------------
; Prints characters starting at $1D54+X until $5C terminator is reached
; -----------------------------------------------------------------------------
sub_1E8B:
        LDA $1D54,X
        CMP #$5C
        BEQ L1E99
        JSR CHROUT
        INX
        JMP sub_1E8B

L1E99:
        RTS

; -----------------------------------------------------------------------------
; sub_1E9A - Print String from $1DBE Table
; -----------------------------------------------------------------------------
; Prints characters starting at $1DBE+X until $5C terminator is reached
; -----------------------------------------------------------------------------
sub_1E9A:
        LDA $1DBE,X
        CMP #$5C
        BEQ L1E99
        JSR CHROUT
        INX
        JMP sub_1E9A

; -----------------------------------------------------------------------------
; end_phase_1EA8 - Game Phase and Turn Transition
; -----------------------------------------------------------------------------
; Manages the 6-state turn system. Each round has 3 phases x 2 players:
;
; Combined State = (GAME_STATE * 2) + CURRENT_PLAYER + 1
;
; | State | Phase | Player  | German Name      | Description                    |
; |-------|-------|---------|------------------|--------------------------------|
; |   1   |   0   | Eldoin | Bewegungsphase   | Movement, full points          |
; |   2   |   0   | Dailor  | Bewegungsphase   | Movement, then reset attacks   |
; |   3   |   1   | Eldoin | Angriffsphase    | One attack per unit             |
; |   4   |   1   | Dailor  | Angriffsphase    | One attack per unit            |
; |   5   |   2   | Eldoin | Torphase         | Fortification phase            |
; |   6   |   2   | Dailor  | Torphase         | End round, reset, inc turn     |
;
; State 6 triggers: Reset all movement points, increment turn counter
; Leaving states 2 and 3 resets one attack per unit ($20D3).
; -----------------------------------------------------------------------------
end_phase_1EA8:
        LDA $034A               ; GAME_STATE (game phase: 0, 1, or 2)
        ASL A                   ; phase * 2
        CLC
        ADC $0347               ; + player (0 or 1)
        ADC #$01                ; + 1 = combined state (1-6)
        CMP #$06                ; End of round (State 6)?
        BNE L1EC1
        ; State 6: End of round - reset movement and increment turn
        JSR restore_movement_20C0 ; Reset all units' movement (B = B_max)
        JSR complete_round_227E ; Count completed round and check limit
        LDA #$00                ; Next player and phase both zero
        JMP loc_1ECE

L1EC1:
        ; Check for attack phase transitions (states 2 and 3)
        CMP #$02                ; Dailor finished Bewegungsphase? (next: Eldoin Angriffsphase)
        BEQ L1EC9
        CMP #$03                ; Eldoin finished Angriffsphase? (next: Dailor Angriffsphase)
        BNE loc_1ECE

L1EC9:
        ; Leaving states 2 and 3 starts the next attack phase
        PHA
        JSR reset_attacks_20D3  ; Set attack allowance to one
        PLA

loc_1ECE:
        ; Decode combined state back to phase and player
        TAX
        AND #$01                ; Extract player (bit 0)
        STA $0347               ; CURRENT_PLAYER (0=Eldoin, 1=Dailor)
        TXA
        LSR A                   ; Extract phase (bits 1-2)
        STA $034A               ; GAME_STATE (0=Bewegung, 1=Angriff, 2=Tor)
        JSR sub_1F69            ; Play phase transition sound
        JSR sub_1C35            ; Reset cursor sprite at column 20, row 13
        JMP sub_1D0E            ; Display phase/player info

; -----------------------------------------------------------------------------
; sub_1EE2 - Display Terrain/Unit Info at Cursor Position
; -----------------------------------------------------------------------------
; Reads the tile at cursor position and displays its name.
; If terrain_index < 11 ($0B): displays terrain name (Wiese, Fluss, etc.)
; If terrain_index >= 11: displays unit type name
; Uses lookup table at $1D39 for string offsets
; -----------------------------------------------------------------------------
sub_1EE2:
        JSR sub_1F1C            ; Get terrain/unit index from cursor
        PHA
        CMP #$0B                ; Is it a terrain type (< 11)?
        BCS L1F14               ; No, it's a unit - handle separately
        PHA
        LDX #$18
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        PLA

loc_1EF1:
        TAX
        LDA $1D39,X             ; Load string offset for terrain index X
        PHA
        LDX #$17
        JSR KERNAL_CLEAR_ROW
        LDY #$0F
        JSR KERNAL_SET_CURSOR
        PLA
        TAX
        JSR sub_1E9A
        PLA
        CMP #$06
        BEQ L1E99
        JSR sub_0F8C
        BMI L1E99
        LDX #$2F
        JMP sub_1E8B

L1F14:
        PHA
        JSR sub_1FAB
        PLA
        JMP loc_1EF1

; -----------------------------------------------------------------------------
; sub_1F1C - Get Terrain/Unit Index from Cursor Position
; -----------------------------------------------------------------------------
; Converts sprite cursor position to map coordinates, reads the tile,
; and calculates the terrain index using: terrain_index = char_code - $69
;
; TERRAIN INDEX MAPPING:
;   Char $69 -> Index 0 -> Wiese (Meadow) variant 1
;   Char $6A -> Index 1 -> Wiese (Meadow) variant 2
;   Char $6B -> Index 2 -> Fluss (River)
;   Char $6C -> Index 3 -> Wald (Forest)
;   Char $6D -> Index 4 -> Ende (End phase)
;   Char $6E -> Index 5 -> Sumpf (Swamp)
;   Char $6F -> Index 6 -> Tor (Gate)
;   Char $70 -> Index 7 -> Gebirge (Mountains)
;   Char $71 -> Index 8 -> Pflaster (Pavement)
;   Char $72 -> Index 9 -> Mauer (Wall)
;   Char $73 -> Index 10 -> Mauer (Wall)
;   Char < $69 -> Index 9 (default: Mauer/Wall)
;   Char $74-$83 -> Index $0B-$1A (unit type = index - $0B)
;
; Output: A = terrain/unit index, stored in $034F
; -----------------------------------------------------------------------------
sub_1F1C:
        LDA VIC_SP0Y            ; Get sprite Y position
        SEC
        SBC #$30                ; Subtract screen offset
        LSR A
        LSR A
        LSR A                   ; Divide by 8 for tile row
        STA $A7                 ; TEMP_SPRITE_Y (sprite row)
        LDA VIC_SP0X            ; Get sprite X position (low byte)
        STA $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        LDA VIC_SPXMSB          ; Get sprite X MSB
        AND #$01
        STA $A9                 ; TEMP_SPRITE_MSB (sprite X high bit)
        LDA $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        SEC
        SBC #$16                ; Subtract screen offset
        STA $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        LDA $A9                 ; TEMP_SPRITE_MSB (sprite X high bit)
        SBC #$00
        STA $A9                 ; TEMP_SPRITE_MSB (sprite X high bit)
        LSR $A9                 ; TEMP_SPRITE_MSB (sprite X high bit)
        ROR $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        LSR $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        LSR $A8                 ; Divide by 8 for tile column
        LDA $A7                 ; TEMP_SPRITE_Y (sprite row)
        CLC
        ADC $0341               ; SCROLL_Y (map scroll Y)
        STA $034C               ; CURSOR_MAP_Y (cursor Y on map)
        LDA $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        ADC $0340               ; SCROLL_X (map scroll X)
        STA $034B               ; CURSOR_MAP_X (cursor X on map)
        JSR sub_1F77
        LDA ($D1),Y             ; SCREEN_PTR (screen line ptr lo) - read char code
        SEC
        SBC #$69                ; Calculate terrain index = char - $69
        BCS L1F65               ; If char >= $69, use calculated index
        LDA #$09                ; If char < $69, default to index 9 (Mauer)

L1F65:
        STA $034F               ; ACTION_UNIT (unit in action) - terrain/unit index
        RTS

; -----------------------------------------------------------------------------
; sub_1F69 - Phase transition sound
; -----------------------------------------------------------------------------
sub_1F69:
        JSR sub_209C
        LDA #$14
        JSR sub_1CE4
        LDA #$14
        JSR sub_1CE4
        RTS

; -----------------------------------------------------------------------------
; sub_1F77 - Use sprite cell ($A7 row, $A8 column) for screen and color pointers
; -----------------------------------------------------------------------------
sub_1F77:
        LDX $A7                 ; TEMP_SPRITE_Y (sprite row)
        JSR KERNAL_SCREEN_ROW
        JSR KERNAL_COLOR_ROW
        LDY $A8                 ; TEMP_SPRITE_X (sprite X, converted to column)
        RTS

; -----------------------------------------------------------------------------
; sub_1F82 - Gate action sounds
; -----------------------------------------------------------------------------
sub_1F82:
        JSR sub_2263
        JMP sub_2178

; -----------------------------------------------------------------------------
; sub_1F88 - Print Character with Equals Sign
; -----------------------------------------------------------------------------
sub_1F88:
        JSR CHROUT
        LDA #$3D
        JMP CHROUT

; -----------------------------------------------------------------------------
; sub_1F90 - Print BCD Number
; -----------------------------------------------------------------------------
; Prints a BCD number with space padding
; -----------------------------------------------------------------------------
sub_1F90:
        TAY
        LSR A
        LSR A
        LSR A
        LSR A
        BEQ L1F9D
        CLC
        ADC #$30
        JSR CHROUT

L1F9D:
        TYA
        AND #$0F
        CLC
        ADC #$30
        JSR CHROUT
        LDA #$20
        JMP CHROUT

; -----------------------------------------------------------------------------
; sub_1FAB - Display Unit Information
; -----------------------------------------------------------------------------
; Shows unit stats in order: R B A V
;   R = Reichweite (Range) - from $1027 table (constant)
;   B = unit[3], movement in phase 0 and attacks remaining in phase 1
;   A = Angriff (Attack) - from $1047 table (constant)
;   V = Verteidigung (Defense) - from unit[2] (can change in combat)
; All values are BCD encoded.
; -----------------------------------------------------------------------------
sub_1FAB:
        JSR sub_1F1C            ; Get terrain/unit index at cursor
        SEC
        SBC #$0B                ; Convert to unit type (0-15)
        STA $0346               ; Store unit type index
        LDX #$18
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        LDY #$0A
        JSR KERNAL_SET_CURSOR
        LDA #$52                ; 'R'
        JSR sub_1F88            ; Print "R="
        LDX $0346               ; Get unit type
        LDA $1027,X             ; Load R (Range) from table
        JSR sub_1F90            ; Print BCD value
        LDA #$42                ; 'B'
        JSR sub_1F88            ; Print "B="
        JSR sub_1FF6            ; Find unit record at cursor
        LDY #$02
        LDA ($F9),Y             ; Load unit[2] = V (save for later)
        PHA
        INY
        LDA ($F9),Y             ; Load unit[3] = B (movement or attacks left)
        JSR sub_1F90            ; Print BCD value
        LDA #$41                ; 'A'
        JSR sub_1F88            ; Print "A="
        LDX $0346               ; Get unit type
        LDA $1047,X             ; Load A (Attack) from table
        JSR sub_1F90            ; Print BCD value
        LDA #$56                ; 'V'
        JSR sub_1F88            ; Print "V="
        PLA                     ; Restore V value from unit[2]
        JMP sub_1F90            ; Print BCD value

; -----------------------------------------------------------------------------
; sub_1FF6 - Find Unit Record at Cursor Position
; -----------------------------------------------------------------------------
; Searches through unit records at $5FA0 to find the unit at the current
; cursor position (CURSOR_MAP_X, CURSOR_MAP_Y).
;
; INPUT:
;   $034B = CURSOR_MAP_X (one-based target X coordinate)
;   $034C = CURSOR_MAP_Y (one-based target Y coordinate)
;
; OUTPUT:
;   $F9-$FA = Pointer to the 6-byte unit record matching cursor position
;
; Unit record structure at ($F9):
;   [0] X coordinate    [3] B_current (movement or attacks left)
;   [1] Y coordinate    [4] B_max (movement reset value)
;   [2] V (defense)     [5] Current terrain under unit
;
; Unit coordinates are zero-based. INX converts each one to a one-based
; cursor coordinate. A dead unit's Y ($FF) becomes 0 and cannot match.
;
; CALLED FROM: L0B01 (movement cost), sub_1FAB (display unit stats)
; -----------------------------------------------------------------------------
sub_1FF6:
        JSR sub_15C2            ; Init pointer $F9 = $5FA0 (unit data start)

loc_1FF9:
        LDA ($F9),Y             ; Load unit[0] = X coordinate (Y=0)
        TAX
        INX                     ; Convert stored X to map X
        CPX $034B               ; Compare with cursor X
        BNE L200C               ; No match, try next unit
        INY
        LDA ($F9),Y             ; Load unit[1] = Y coordinate (Y=1)
        TAX
        INX                     ; Convert stored Y to map Y
        CPX $034C               ; Compare with cursor Y
        BEQ L2012               ; Match found, return with $F9 pointing to unit

L200C:
        JSR sub_20B7            ; Advance $F9 by 6 bytes (next unit)
        JMP loc_1FF9            ; Continue search

L2012:
        RTS
