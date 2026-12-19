; =============================================================================
; SID, Raster IRQ and Fire Button Dispatch
; Address range: $0E14 - $0F05
; =============================================================================
;
; This module handles:
; 1. SID setup for the transition into play
; 2. IRQ setup for raster-based effects
; 3. Fire button action dispatch based on game phase
;
; SID REGISTER REFERENCE (addresses $D400-$D418):
;   $D400-$D406: Voice 1 (Freq Lo/Hi, Pulse Lo/Hi, Control, AD, SR)
;   $D407-$D40D: Voice 2
;   $D40E-$D414: Voice 3
;   $D415-$D416: Filter Cutoff (Lo/Hi)
;   $D417: Resonance + Filter Enable
;   $D418: Volume + Filter Mode
;
; =============================================================================

; -----------------------------------------------------------------------------
; sub_0E14 - Initialize SID for the title-to-map transition
; -----------------------------------------------------------------------------
; Called at $1C88 and $1CBC to set up filtered noise for the two sweeps.
;
; Configuration:
;   Volume: $4F (max volume + high-pass filter mode)
;   Filter: Resonance=$F (max), voices 1+2 through filter
;   Voices 1&2: Noise waveform ($81), slow attack ($8F), quick release ($F1)
;   Voice 3: Separate envelope and high frequency byte
;   Filter cutoff: $C8 (moderately high)
; -----------------------------------------------------------------------------
sub_0E14:
        LDA #$4F                ; Volume=$F (max), Filter mode=$4 (high-pass)
        STA SID_VOLUME
        LDA #$F3                ; Resonance=$F (max), Filter voices 1+2
        STA SID_RESFLT
        LDX #$01
        STX $0343               ; Set scratch byte $0343
        DEX
        STX $0344               ; Clear scratch byte $0344
        LDA #$8F                ; Attack=$8, Decay=$F
        JSR sub_20E7            ; Set AD for all voices
        LDA #$04                ; Voice 3: Attack=$0, Decay=$4
        STA SID_V3AD
        LDA #$F1                ; Sustain=$F (max), Release=$1
        JSR sub_20F1            ; Set SR for all voices
        LDA #$F7                ; Voice 3: Sustain=$F, Release=$7
        STA SID_V3SR
        LDA #$81                ; Waveform: Noise ($80) + Gate on ($01)
        STA SID_V1CTRL          ; Voice 1: noise generator
        STA SID_V2CTRL          ; Voice 2: noise generator
        STA SID_V1FREQH         ; Voice 1 frequency high byte
        LDA #$01
        STA SID_V2FREQL         ; Voice 2 frequency low byte
        LDA #$64                ; Voice 3 frequency high byte
        STA SID_V3FREQH
        LDA #$C8                ; Filter cutoff = $C8 (mid-high)
        STA SID_FCUTH
        RTS

; -----------------------------------------------------------------------------
; sub_0E56 - Setup Raster IRQ for Visual Effects
; -----------------------------------------------------------------------------
; Configures a raster interrupt for screen split effects.
; The IRQ handler (at $0E7A) manages the playfield/status background
; split and updates the river glyph at $E358-$E35F.
; -----------------------------------------------------------------------------
sub_0E56:
        SEI
        LDA #$7A
        STA IRQ_VECTOR_LO
        LDA #$0E
        STA IRQ_VECTOR_HI
        LDX #$07
        STX $0348               ; IRQ_COUNT (IRQ timer)
        LDA #$00
        STA VIC_RASTER
        LDA VIC_SCROLY
        AND #$7F
        STA VIC_SCROLY
        LDA #$81
        STA VIC_IRQMSK
        CLI
        RTS

; -----------------------------------------------------------------------------
; Game IRQ installed by $0E56. VIC interrupts alternate $D021 at lines
; 0 and 220. Other interrupts roll the river glyph every seventh tick.
; $23B9/$23BD patch the JMP at $0EAB to scan or skip the keyboard.
game_irq_0E7A:
        LDA VIC_VICIRQ
        STA VIC_VICIRQ
        BMI L0EAE
        DEC $0348               ; IRQ_COUNT (IRQ timer)
        BNE L0EAB
        CLD
        LDX #$06
        JSR sub_1B22
        LDY $E35F

L0E90:
        LDA $E358,X
        ASL A
        ADC #$00
        STA $E359,X
        DEX
        BPL L0E90
        JSR sub_1B28
        TYA
        ASL A
        ADC #$00
        STA $E358
        LDA #$07
        STA $0348               ; IRQ_COUNT (IRQ timer)

L0EAB:
        JMP KERNAL_IRQ_EXIT

L0EAE:
        LDA VIC_RASTER
        CMP #$DC
        BCS L0EC2
        LDA #$05
        STA VIC_BGCOL0
        LDA #$DC
        STA VIC_RASTER
        JMP KERNAL_RESTORE_RTI

L0EC2:
        LDA #$06
        STA VIC_BGCOL0
        LDA #$00
        STA VIC_RASTER
        JMP KERNAL_RESTORE_RTI

; Fire on an uncovered ENDE corner ($6D, index 4) advances any phase.
; Otherwise use the current phase and player to dispatch the action.
sub_0ECF:
        JSR sub_1F1C            ; Get terrain/unit index at cursor
        CMP #$04                ; Index 4 = Ende (End phase, char $6D)?
        BNE L0ED9               ; No, continue to phase dispatch
        JMP end_phase_1EA8      ; Yes, end turn/phase

; -----------------------------------------------------------------------------
; L0ED9 - Phase 2 (Torphase) Territory Validation
; -----------------------------------------------------------------------------
; Validates player is in their own territory before allowing fortification.
; Territory boundary: cursor X = $3C (map X = 59)
;   - Eldoin (Player 0): Can build on X < 60 (west)
;   - Dailor (Player 1): Can build on X >= 60 (east)
; If valid, jumps to L0F06 (see $0F06-$0FAB_torphase.asm for build logic).
; -----------------------------------------------------------------------------
L0ED9:
        LDA $034A               ; GAME_STATE (game phase)
        CMP #$02                ; Is it Phase 2 (Torphase)?
        BNE L0EF6               ; No, check other phases
        LDX $034B               ; CURSOR_MAP_X (cursor X on map)
        LDA $0347               ; CURRENT_PLAYER (active player)
        BEQ L0EEE               ; Branch if Eldoin (Player 0)
        ; Dailor (Player 1): Can only build on X >= 60
        CPX #$3C                ; Compare X with territory boundary
        BMI L0EF6               ; X < 60: wrong territory, deny
        BPL L0F06               ; X >= 60: own territory, jump to torphase

L0EEE:
        ; Eldoin (Player 0): Can only build on X < 60
        CPX #$3C                ; Compare X with territory boundary
        BMI L0F06               ; X < 60: own territory, jump to torphase
        RTS                     ; X >= 60: wrong territory, deny
        .byte $4C, $06, $0F     ; (dead code: JMP L0F06)

; -----------------------------------------------------------------------------
; L0EF6 - Phase 0/1 Action Dispatcher
; -----------------------------------------------------------------------------
; Phase 0 (Bewegungsphase): Call sub_12B1 for unit selection/movement
; Phase 1 (Angriffsphase): Call sub_12EE for combat initiation
; -----------------------------------------------------------------------------
L0EF6:
        LDA $034A               ; GAME_STATE (game phase)
        BNE L0EFE               ; Skip if not Phase 0
        JSR sub_12B1            ; Phase 0: Unit selection/movement

L0EFE:
        CMP #$01                ; Is it Phase 1 (Angriffsphase)?
        BNE L0F05
        JSR sub_12EE            ; Phase 1: Combat initiation

L0F05:
        RTS
