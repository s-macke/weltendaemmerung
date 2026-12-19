; =============================================================================
; Initialization - Hardware setup, memory initialization
; Address range: $080D - $0884
; =============================================================================
;
; This module handles the complete startup sequence from BASIC SYS 2061:
;   1. Clear hardware registers (SID, game state variables)
;   2. Copy character ROM to RAM for custom character set
;   3. Configure VIC-II for custom screen/character memory
;   4. Display title screen and wait for menu selection
;   5. Load game data (new or saved)
;   6. Play intro animation with music
;   7. Initialize cursor sprite and enter main loop
;
; See docs/title_screen.md for full documentation.
; =============================================================================

; -----------------------------------------------------------------------------
; loc_080D - Main Entry Point (called via SYS 2061 from BASIC header)
; -----------------------------------------------------------------------------
; $12D4 assigns ownership by type. The placement data has 133 Eldoin and
; 159 Dailor units. Only the Dailor count is tracked, in ordinary binary.
; Eldoin wins when that count reaches zero or after 15 complete rounds.
; Dailor wins by killing the Eldoin commander or reaching the western edge.
; -----------------------------------------------------------------------------
loc_080D:
        LDA #$9F                ; Initialize Dailor unit counter (159 units)
        STA $4FF0               ; STATE_DAILOR_UNITS (decremented on kill)
        LDA #$00
        LDX #$18

; -----------------------------------------------------------------------------
; L0816 - Clear Hardware and State Memory
; -----------------------------------------------------------------------------
; Zeros out:
;   - SID registers ($D400-$D418) - silence audio
;   - Game variables ($0340-$0358) - scroll position, temp storage
;   - Remaining workspace ($0359-$0371), including pointer high byte
;   - Gate flags ($4FF2-$4FFE), round counter ($4FFF), first 11 map bytes
; -----------------------------------------------------------------------------
L0816:
        STA SID_V1FREQL,X
        STA $0340,X             ; SCROLL_X (map scroll X)
        STA $0359,X             ; ATTACKER_PTR (attacker data ptr hi)
        STA $4FF2,X             ; STATE_GATE_FLAGS (gate/build location flags)
        DEX
        BPL L0816

; -----------------------------------------------------------------------------
; Copy Character ROM to RAM ($D000 -> $E000)
; -----------------------------------------------------------------------------
; $01 = $31 exposes character ROM at $D000 and RAM under the KERNAL.
; The destination high byte runs from $E0 through $FF. The first 4 KiB
; come from character ROM. The next 4 KiB copy that RAM image into $F000.
        JSR sub_1B22            ; Expose character ROM at $D000
        LDA #$00
        STA $F7                 ; TEMP_PTR1 (general ptr lo)
        STA $F9                 ; TEMP_PTR2 (general ptr lo)
        TAY
        LDA #$D0
        STA $F8                 ; Source: $D000 (Character ROM)
        LDA #$E0
        STA $FA                 ; Dest: $E000 (RAM copy)

L0837:
        LDA ($F7),Y             ; Read from Character ROM
        STA ($F9),Y             ; Write to RAM
        INY
        BNE L0837
        INC $F8                 ; Next source page
        INC $FA                 ; Next dest page
        LDA $FA                 ; TEMP_PTR2 (general ptr hi)
        BNE L0837               ; Stop when the destination page wraps to zero
        JSR sub_1B28            ; Bank ROMs back in

; -----------------------------------------------------------------------------
; Configure VIC-II Memory Layout
; -----------------------------------------------------------------------------
; Screen memory: $C000-$C3FF (set via HIBASE $0288 = $C0)
; Character set: $E000-$EFFF (set via CIA2_PRA and VIC_VMCSB)
;
; CIA2_PRA = $94, inverted low bits %00 select VIC bank $C000-$FFFF.
;
; VIC_VMCSB = $08:
;   bits 4-7 = screen offset (0 = $C000)
;   bits 1-3 = char set offset (4 = +$2000 = $E000 in VIC bank)
; -----------------------------------------------------------------------------
        LDA #$ED
        STA $0341               ; SCROLL_Y = -19 before the map reveal
        LDA #$C0
        STA $0288               ; HIBASE - screen at $C000
        LDA #$94
        STA CIA2_PRA            ; VIC bank 3 ($C000-$FFFF)
        LDA #$08
        STA VIC_VMCSB           ; Screen $C000, chars $E000

; -----------------------------------------------------------------------------
; Display Title Screen
; -----------------------------------------------------------------------------
        JSR sub_15CD            ; Load custom character patterns to $E2F0
        JSR sub_0BF3            ; Display title screen and menu, wait for input
        JSR sub_0E56            ; Install game IRQ for background and river

; -----------------------------------------------------------------------------
; Handle Menu Selection
; -----------------------------------------------------------------------------
; MENU_SELECT ($035D) contains:
;   $86 = F3 pressed (new game) - need to decompress map and init game
;   $C4 = value returned after successful F1 load in sub_2364
; -----------------------------------------------------------------------------
        LDA $035D               ; MENU_SELECT (menu selection)
        CMP #$C4                ; Was saved game loaded?
        BEQ L0873               ; Yes: skip map decompression
        JSR sub_1721            ; Decompress map data ($1788 -> $5000)
        JSR sub_0FAC            ; Initialize game logic and unit placement

; -----------------------------------------------------------------------------
; L0873 - Title Screen Animation Sequence
; -----------------------------------------------------------------------------
; Plays dramatic intro animation before entering gameplay:
;   1. Shift the title down with a descending SID sweep
;   2. Reload character patterns (may have been modified)
;   3. Scroll the playfield into view with a rising SID sweep
;   4. Initialize cursor sprite
;   5. Set SID to noise waveform for ambient sound
;   6. Final initialization before main loop
; -----------------------------------------------------------------------------
L0873:
        JSR sub_1C88            ; Scroll title away (19 iterations)
        JSR sub_15CD            ; Reload custom characters
        JSR sub_1CBC            ; Reveal the map (19 iterations)
        JSR sub_1C35            ; Position cursor at screen cell (20,13)
        JSR sub_1CE2            ; Set SID voices to noise waveform
        JSR sub_1D0E            ; Display player, phase and cursor information
