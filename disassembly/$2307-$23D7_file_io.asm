; =============================================================================
; Disk I/O $2307-$23C2 and western-edge victory $23C3-$23D7
; =============================================================================
; SAVE creates a PRG named by one letter A-Z on drive 8. Its first two
; bytes are $F0 $4F, followed by 5,769 bytes ($4FF0 through $6678).
;   $4FF0-$4FFF     16   Count, unused byte, 13 gate flags, rounds (BCD)
;   $5000-$5C7F  3,200   80 x 40 terrain or occupant glyphs
;   $5C80-$5F9F    800   Saved gap, contents may vary
;   $5FA0-$6677  1,752   292 six-byte records
;   $6678            1   Extra byte. No record terminator is guaranteed.
; Full PRG length is 5,771 bytes. See docs/save_format.md.
;
; Save at a round boundary. On error, display the message and retry.
loc_2307:
        LDX #$16
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        INX
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        LDX #$16
        LDY #$0E
        JSR KERNAL_SET_CURSOR   ; $E50C
        JSR sub_2347            ; Get filename letter from user (A-Z)
        LDX #$08                ; Device 8 (disk drive)
        JSR SETLFS              ; Set logical file parameters
        LDA #$01                ; Filename length = 1
        LDX #$5C                ; Filename at $035C (lo)
        LDY #$03                ; Filename at $035C (hi)
        JSR SETNAM              ; Set filename
        LDA #$4F
        STA $F8                 ; TEMP_PTR1 hi = $4F -> $4FF0
        LDA #$F0
        STA $F7                 ; TEMP_PTR1 lo = $F0
        LDA #$F7                ; ZP pointer location for start address
        LDX #$79                ; End address lo = $79
        LDY #$66                ; End address hi = $66 -> $6679 (exclusive)
        JSR SAVE                ; KERNAL: Save $4FF0-$6678 to disk
        BCC L2346               ; Success? Return
        LDX #$16
        JSR KERNAL_CLEAR_ROW    ; $E9FF
        JSR sub_2391            ; Display error message
        JMP loc_2307            ; Retry save

L2346:
        RTS

; -----------------------------------------------------------------------------
; sub_2347 - Get Save/Load Filename Letter
; -----------------------------------------------------------------------------
; Prompts user for single letter A-Z, stores at $035C
; -----------------------------------------------------------------------------
sub_2347:
        LDX #$47
        JSR sub_1E8B            ; Display prompt text
        JSR enable_keyboard_irq_23B9 ; Allow KERNAL keyboard scanning

L234F:
        JSR GETIN               ; KERNAL: Get character from keyboard
        CMP #$41                ; < 'A'?
        BCC L234F               ; Yes, wait for valid input
        CMP #$5B                ; > 'Z'?
        BCS L234F               ; Yes, wait for valid input
        STA $035C               ; TEMP_COMBAT (filename letter A-Z during disk I/O)
        JSR CHROUT              ; KERNAL: Echo character to screen
        JSR skip_keyboard_irq_23BD ; Skip keyboard scanning during play

L2363:
        RTS

; -----------------------------------------------------------------------------
; sub_2364 - Load Game from Disk
; -----------------------------------------------------------------------------
; Load the round data at the PRG address. The cursor and phase are not saved.
; On error, displays message and retries.
; -----------------------------------------------------------------------------
sub_2364:
        LDX #$12
        LDY #$0E
        JSR KERNAL_SET_CURSOR   ; $E50C
        JSR sub_2347            ; Get filename letter from user (A-Z)
        LDX #$08                ; Device 8 (disk drive)
        LDY #$01                ; Secondary address
        JSR SETLFS              ; Set logical file parameters
        LDA #$01                ; Filename length = 1
        LDX #$5C                ; Filename at $035C (lo)
        LDY #$03                ; Filename at $035C (hi)
        JSR SETNAM              ; Set filename
        LDA #$00                ; Load to address in file header
        JSR LOAD                ; KERNAL: Load file -> $4FF0-$6678
        BCC L2363               ; Success? Return
        JSR sub_23A9            ; Clear error area
        JSR sub_2391            ; Display error message
        JSR sub_23A9            ; Clear error area
        JMP sub_2364            ; Retry load

; -----------------------------------------------------------------------------
; sub_2391 - Display Error Message and Wait for Key
; -----------------------------------------------------------------------------
sub_2391:
        JSR enable_keyboard_irq_23B9 ; Allow KERNAL keyboard scanning
        LDX $D6                 ; CURSOR_ROW - get current cursor row
        LDY #$0F
        JSR KERNAL_SET_CURSOR   ; $E50C
        LDX #$55
        JSR sub_1E8B            ; Display error message text
        JSR sub_2129            ; Play the error sound

L23A3:
        JSR GETIN               ; KERNAL: Get keyboard input
        BEQ L23A3               ; Wait for any key
        RTS

; -----------------------------------------------------------------------------
; sub_23A9 - Clear Error Message Area
; -----------------------------------------------------------------------------
; Restore the title background over the old error text
; -----------------------------------------------------------------------------
sub_23A9:
        LDX #$14                ; 21 characters to clear

L23AB:
        LDA #$69                ; Meadow glyph
        STA $C2DC,X             ; Write to screen RAM
        LDA #$0B                ; Dark gray color
        STA $DADC,X             ; Write to color RAM
        DEX
        BPL L23AB
        RTS

; -----------------------------------------------------------------------------
; The game IRQ jumps through the absolute operand at $0EAC/AD.
; $EA31 runs the KERNAL keyboard scan. $EA7E goes straight to IRQ exit.
enable_keyboard_irq_23B9:
        LDA #$31
        BNE L23BF

skip_keyboard_irq_23BD:
        LDA #$7E

L23BF:
        STA $0EAC               ; Patch the low byte of JMP $EAxx

L23C2:
        RTS

; $08D0 calls this after committing each step. Dailor wins immediately
; when a unit reaches the westernmost map column, even with Eldoin's
; commander alive. Reuse his action code as the Dailor victory flag.
check_west_edge_23C3:
        LDX $034B               ; CURSOR_MAP_X (one-based)
        DEX
        BNE L23C2               ; Map X must be zero
        LDA $034F               ; ACTION_UNIT at destination
        CMP #$12                ; Dailor units are $12-$1A
        BCC L23C2
        LDA #$11
        STA $034F               ; Dailor wins
        JMP show_victory_1456
