; =============================================================================
; Sound Effects - Part 1
; Address range: $2013 - $20B6
; =============================================================================
;
; $2013 is reached from $0A5F after a successful flying step.
; $204C is reached from $0B65 for legal river movement by a warship.
; $2075 sets up the SID for several effects. $209C selects sawtooth
; with gate on. $20A4 starts and releases a short noise effect.
;
; $D418 bits 4, 5 and 6 select low-pass, band-pass and high-pass.
; The low nibble sets master volume. The AD and SR comments use register
; nibbles, independent of PAL/NTSC timing and when the gate is released.
;
; sub_2013 - Eagle and Bloodsucker movement
; Filter all three voices. The high cutoff byte runs from $00 to $C7.
; The high frequency bytes start at $C8, $64 and $32.
sub_2013:
        LDA #$2F                ; Volume=$F (max), filter mode=$2 (bandpass)
        STA SID_VOLUME
        LDA #$07                ; Resonance=$0, filter all 3 voices
        STA SID_RESFLT
        LDA #$8C                ; Initial filter cutoff (high)
        STA SID_FCUTH
        LDA #$65                ; Attack=$6, Decay=$5
        JSR sub_20E7            ; Set AD for all voices
        LDA #$57                ; Sustain=$5, Release=$7
        JSR sub_20F1            ; Set SR for all voices
        LDA #$C8                ; Voice 1 freq hi = $C8 (highest)
        STA SID_V1FREQH
        LSR A                   ; $C8 -> $64
        STA SID_V2FREQH         ; Voice 2 = one octave lower
        LSR A                   ; $64 -> $32
        STA SID_V3FREQH         ; Voice 3 = two octaves lower
        JSR sub_1CEE            ; Gate on all voices
        LDY #$00                ; Start filter sweep at 0

L203E:
        JSR KERNAL_DELAY_1MS    ; $EEB3
        STY SID_FCUTH           ; Sweep filter cutoff upward
        INY
        CPY #$C8                ; Stop before writing $C8
        BNE L203E
        JMP sub_1CE2            ; Gate off, cleanup

; -----------------------------------------------------------------------------
; sub_204C - Warship movement
; -----------------------------------------------------------------------------
; The warship path starts the three noise voices on a legal river step.
;
; SID Configuration:
;   ADSR: Attack=$C, Decay=$F, Sustain=$F, Release=$B
;   Frequency high bytes: V1=$96, V2=$4B, V3=$25
;   Filter: High resonance ($F7), cutoff=$64 (low)
;   Volume: $2F (max + bandpass)
; -----------------------------------------------------------------------------
sub_204C:
        LDA #$CF                ; Attack=$C, Decay=$F
        JSR sub_20E7
        LDA #$FB                ; Sustain=$F (max), Release=$B
        JSR sub_20F1
        LDA #$96                ; Voice 1 freq = $96 (low)
        STA SID_V1FREQH
        LSR A                   ; $96 -> $4B
        STA SID_V2FREQH         ; Voice 2 = one octave lower
        LSR A                   ; $4B -> $25
        STA SID_V3FREQH         ; Voice 3 = two octaves lower
        LDA #$64                ; Filter cutoff = $64 (low, muffled)
        STA SID_FCUTH
        LDA #$2F                ; Volume=$F, filter mode=$2 (bandpass)
        STA SID_VOLUME
        LDA #$F7                ; Resonance=$F (max), filter voices 1+2+3
        STA SID_RESFLT
        JMP sub_1CEE            ; Gate on all voices

; -----------------------------------------------------------------------------
; sub_2075 - Initialize Sound Voices (Common Setup)
; -----------------------------------------------------------------------------
; Standard initialization for most sound effects.
; Called by sub_209C, sub_20A4, sub_2129, death_sound_2197, etc.
;
; SID Configuration:
;   Volume: $1F (max + low-pass filter)
;   Frequencies: V1=$04, V2=$05, V3=$06 (low, close together for chorus)
;   ADSR: Attack=$5, Decay=$A, Sustain=$F, Release=$C
;   Filter: Cutoff=$82 (mid), Resonance=$F (max)
; -----------------------------------------------------------------------------
sub_2075:
        LDA #$1F                ; Volume=$F (max), filter mode=$1 (low-pass)
        STA SID_VOLUME
        LDY #$04
        STY SID_V1FREQH         ; Voice 1 freq hi = $04
        INY
        STY SID_V2FREQH         ; Voice 2 freq hi = $05
        INY
        STY SID_V3FREQH         ; Voice 3 freq hi = $06
        LDA #$5A                ; Attack=$5, Decay=$A
        JSR sub_20E7
        LDA #$FC                ; Sustain=$F (max), Release=$C
        JSR sub_20F1
        LDA #$82                ; Filter cutoff = $82 (mid)
        STA SID_FCUTH
        LDA #$F7                ; Resonance=$F, filter all 3 voices
        STA SID_RESFLT
        RTS

; -----------------------------------------------------------------------------
; sub_209C - Start sawtooth waveform
; -----------------------------------------------------------------------------
; Initialize the voices via $2075 before writing $21 to all controls.
; Used for UI feedback and as setup for other sound effects (e.g., death_sound_2197).
; -----------------------------------------------------------------------------
sub_209C:
        JSR sub_2075            ; Initialize all 3 SID voices (vol=$1F, freq=$04/$05/$06, ADSR=$5A/$FC, filter=$82/$F7)
        LDA #$21                ; Sawtooth waveform and gate on
        JMP sub_1CE4            ; Set all three voice control registers

; -----------------------------------------------------------------------------
; sub_20A4 - Short Confirmation Sound
; -----------------------------------------------------------------------------
sub_20A4:
        JSR sub_2075
        LDA #$0F
        JSR sub_20E7
        LDA #$52

loc_20AE:
        JSR sub_20F1
        JSR sub_1CEE
        JMP sub_1CE2
