; =============================================================================
; Sound Effects - Part 2
; Address range: $20E7 - $227D
; =============================================================================
;
; SOUND EFFECT USAGE IN GAME:
;   sub_20E7: Helper - Set Attack/Decay for all voices
;   sub_20F1: Helper - Set Sustain/Release for all voices
;   sub_20FB: Destruction effect for a killed unit
;   sub_2129: Vary voice 1 pitch from BASIC ROM $A000-$A0FF
;   sub_2178: Low tone notification
;   death_sound_2197: High pitch beep - unit destroyed notification
;   sub_2263: Noise burst
;
; =============================================================================

; -----------------------------------------------------------------------------
; sub_20E7 - Set Attack/Decay for All Voices
; -----------------------------------------------------------------------------
; Convenience routine to set ADSR Attack/Decay on all three SID voices.
;
; Input: A = Attack/Decay value
;   High nibble selects the attack rate, low nibble the decay rate.
; -----------------------------------------------------------------------------
sub_20E7:
        STA SID_V1AD            ; Voice 1 Attack/Decay
        STA SID_V2AD            ; Voice 2 Attack/Decay
        STA SID_V3AD            ; Voice 3 Attack/Decay
        RTS

; -----------------------------------------------------------------------------
; sub_20F1 - Set Sustain/Release for All Voices
; -----------------------------------------------------------------------------
; Convenience routine to set ADSR Sustain/Release on all three SID voices.
;
; Input: A = Sustain/Release value
;   High nibble selects sustain level, low nibble the release rate.
; -----------------------------------------------------------------------------
sub_20F1:
        STA SID_V1SR            ; Voice 1 Sustain/Release
        STA SID_V2SR            ; Voice 2 Sustain/Release
        STA SID_V3SR            ; Voice 3 Sustain/Release
        RTS

; -----------------------------------------------------------------------------
; sub_20FB - Unit destruction filter sweep
; -----------------------------------------------------------------------------
; Creates a descending filter sweep for impact effect.
; Called when a unit is killed in combat.
;
; Technique: Sweeps filter cutoff from $A0 down to $10 in 10 steps,
; creating a "thump" that fades from bright to muffled.
;
; SID Configuration:
;   Volume: $2F (max + bandpass)
;   ADSR: Attack=$C, Decay=$F, Sustain=$F, Release=$C
;   Filter: Sweeps downward through 10 steps (X*16 = $A0 to $10)
; -----------------------------------------------------------------------------
sub_20FB:
        JSR sub_209C            ; Initialize SID (click sound)
        LDA #$2F                ; Volume=$F, filter mode=$2 (bandpass)
        STA SID_VOLUME
        LDA #$CF                ; Attack=$C, Decay=$F
        JSR sub_20E7
        LDA #$FC                ; Sustain=$F, Release=$C
        JSR sub_20F1
        LDA #$23                ; Sawtooth, sync and gate on
        JSR sub_1CE4
        LDX #$0A                ; 10 filter sweep steps

L2114:
        LDY #$6E                ; Delay between steps
        JSR sub_1CF3
        TXA                     ; X = 10, 9, 8, ... 1
        ASL A                   ; X * 2
        ASL A                   ; X * 4
        ASL A                   ; X * 8
        ASL A                   ; X * 16 (= $A0, $90, $80, ... $10)
        STA SID_FCUTH           ; Descending filter cutoff
        DEX
        BNE L2114               ; Loop until X = 0
        LDA #$21                ; Sawtooth and gate on
        JMP sub_1CE4

; -----------------------------------------------------------------------------
; sub_2129 - Varied Pitch Sound Effect (Self-Modifying Code)
; -----------------------------------------------------------------------------
; Creates varied sound effects by reading from BASIC ROM ($A000+).
; Uses self-modifying code to cycle through ROM addresses, producing
; a deterministic but varied sequence of pitch values.
; Input: None
; Output: Plays sound with frequency based on ROM byte
; -----------------------------------------------------------------------------
sub_2129:
        JSR sub_2075            ; Initialize SID
        LDA #$05
        JSR sub_20E7            ; Set Attack/Decay
        LDA #$69
        JSR sub_20F1            ; Set Sustain/Release
        LDA #$15
        JSR sub_1CE4            ; Triangle, ring modulation and gate on
        LDA #$2F
        STA SID_VOLUME          ; Set volume
        LDA $A000               ; Read byte from BASIC ROM (address modified below)
        AND #$3F                ; Mask to 0-63 for frequency range
        INC $2141               ; Self-modify: increment address low byte ($A000→$A001→...)
        STA SID_V1FREQH         ; Set voice 1 frequency high byte
        LDA #$C8
        STA SID_V2FREQH         ; Set voice 2 frequency
        LDA #$B4
        STA SID_V3FREQH         ; Set voice 3 frequency
        LDA #$14
        JSR sub_1CE4            ; Release gate, keep triangle and ring modulation
        RTS

; -----------------------------------------------------------------------------
; $215B is the Lindwurm sound, reached through $158A entry 12.
sub_215B:
        JSR sub_2075
        LDA #$7C
        JSR sub_20E7
        STA SID_V1FREQH
        LDA #$55
        JSR sub_20F1
        JSR sub_1CEE
        LDX #$04
        JSR sub_1581
        LDA #$82
        JMP sub_1CE4

; sub_2178 - Low Tone Sound Effect
; -----------------------------------------------------------------------------
sub_2178:
        JSR sub_1CEE
        JSR sub_2075
        LDA #$0A
        JSR sub_20E7
        LDA #$57
        JSR sub_20F1
        LDA #$32
        STA SID_FCUTH
        LDY #$50
        JSR sub_1CF3
        LDA #$14
        JMP sub_1CE4

; -----------------------------------------------------------------------------
; death_sound_2197 - High Pitch Sound
; -----------------------------------------------------------------------------
; Plays a high-pitched beep using voice 3.
; Shares tail code (loc_20AE) with sub_20A4 to save bytes.
; Flow: sub_209C -> set high freq -> loc_20AE (sustain/release + trigger)
; -----------------------------------------------------------------------------
death_sound_2197:
        JSR sub_209C            ; Initialize voices and start sawtooth
        LDA #$A0                ; High frequency value (160 decimal)
        STA SID_V3FREQH         ; Set voice 3 frequency high byte -> high pitch
        LDA #$FA                ; Sustain $F, release rate $A
        JMP loc_20AE            ; -> sub_20F1 (set S/R) -> sub_1CEE (trigger) -> sub_1CE2 (cleanup)

; -----------------------------------------------------------------------------
; Additional effects selected by the patched JSR at $15BA.
; $21A4 spear bearers, $21D1 archers/warship/wagons, $21FD ram,
; $2215 catapult, $2231 wolf riders.
sub_21A4:
        JSR sub_2075
        LDA #$1F
        STA SID_VOLUME
        LDA #$F7
        STA SID_RESFLT
        LDA #$C8
        STA SID_V1FREQH
        STA SID_V2FREQH
        STA SID_V3FREQH
        LDA #$77
        JSR sub_20E7
        LDA #$79
        JSR sub_20F1
        JSR sub_1CEE
        LDY #$00
        JSR sub_1CF3
        JMP sub_1CE2

sub_21D1:
        JSR sub_2075
        LDA #$77
        JSR sub_20F1
        LDA #$2F
        STA SID_VOLUME
        JSR sub_1CEE
        LDX #$FF

L21E3:
        TXA
        LSR A
        ROR A
        ROR A
        STA SID_V1FREQH
        STA SID_V2FREQH
        STA SID_V3FREQH
        LDY #$01
        JSR sub_1CF3
        DEX
        CPX #$64
        BNE L21E3
        JMP sub_1CE2

sub_21FD:
        JSR sub_2075
        LDX #$0F

L2202:
        JSR sub_20A4
        TXA
        LSR A
        ROR A
        ROR A
        ROR A
        ROR A
        TAY
        JSR sub_1CF3
        DEX
        BNE L2202
        JMP sub_1CE2

sub_2215:
        JSR sub_2075
        JSR sub_1CEE
        LDX #$00

L221D:
        STX SID_V1FREQH
        STX SID_V2FREQH
        STX SID_V3FREQH
        LDY #$01
        JSR sub_1CF3
        INX
        BNE L221D
        JMP sub_1CE2

sub_2231:
        JSR sub_2075
        LDA #$00
        JSR sub_1CE4
        LDY #$21
        STY SID_V3CTRL
        LDA #$F9
        JSR sub_20F1
        LDX #$02
        STX SID_V3FREQH

L2248:
        STX SID_V3FREQL
        LDY #$01
        JSR sub_1CF3
        INX
        BNE L2248

L2253:
        STX SID_V3FREQL
        LDY #$01
        JSR sub_1CF3
        DEX
        BNE L2253
        LDA #$20
        JMP sub_1CE4

; sub_2263 - Noise Burst Sound
; -----------------------------------------------------------------------------
sub_2263:
        JSR sub_2075
        LDA #$1F
        STA SID_FCUTH
        STA SID_VOLUME
        LDA #$FF
        JSR sub_20F1
        JSR sub_1CEE
        LDY #$00
        JSR sub_1CF3
        JMP sub_1CE2
