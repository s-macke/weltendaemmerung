; =============================================================================
; Movement validation and departure costs, $0A70-$0BF2
; =============================================================================
; $0A70 decides whether direction input moves a selected unit (Z=0) or
; just the cursor (Z=1). The cursor can scroll the map in all phases.
; $01 (white) reads as $F1 in VIC_SP0COL. Selection toggles the low bit.
; The map is 80 x 40. Y in the left/right tests is the column index
; within a row, not the vertical map coordinate.
sub_0A70:
        LDA $034A               ; GAME_STATE (game phase)
        CMP #$01                ; Angriffsphase?
        BEQ L0A80               ; Yes, skip movement (Z=1)
        CMP #$02                ; Torphase?
        BEQ L0A80               ; Yes, skip movement (Z=1)
        ; Phase 0: Check sprite color for movement state
        LDA VIC_SP0COL
        CMP #$F1                ; White idle cursor?

L0A80:
        RTS

L0A81:
        LDA $0353               ; MOVE_FLAG (movement flag)
        BNE L0A62
        LDX #$03

L0A88:
        LDY #$5A
        JSR sub_1CF3
        JSR sub_20A4
        DEX
        BNE L0A88
        JMP sub_1EE2

L0A96:
        LDA $0353               ; MOVE_FLAG (movement flag)
        BEQ L0A62
        LDA #$20
        JSR sub_1CE4
        JMP sub_1EE2

; -----------------------------------------------------------------------------
; sub_0AA3 - Validate a selected unit's step west
; -----------------------------------------------------------------------------
; Decrement map X, held as a column offset in register Y.
; Flow: Phase check -> Boundary check -> Terrain validation -> Deduct cost
; If movement blocked or boundary hit, returns to input handler at loc_08FE.
; -----------------------------------------------------------------------------
sub_0AA3:
        JSR sub_0A70            ; Check if movement allowed in current phase

L0AA6:
        BEQ L0A80               ; Free cursor, skip unit validation
        LDX $034C               ; Load CURSOR_MAP_Y
        JSR sub_0F82            ; Get map pointer for current row
        DEY                     ; Decrement column (map X)
        BMI L0AB6               ; If Y < 0, at left boundary - abort
        JSR sub_0B10            ; Validate terrain at destination
        BCC L0B01               ; Carry clear = allowed, deduct points

L0AB6:
        PLA                     ; Movement blocked - clean up stack
        PLA
        JMP loc_08FE            ; Return to main input handler (left)

; -----------------------------------------------------------------------------
; sub_0ABB - Validate a selected unit's step east
; -----------------------------------------------------------------------------
; Increment map X, held as a column offset in register Y.
; Reject column $50. The 80 valid zero-based columns run from 0 to $4F.
; Blocked terrain goes to loc_0922. The column limit takes L0AB6.
; -----------------------------------------------------------------------------
sub_0ABB:
        JSR sub_0A70            ; Check if movement allowed in current phase
        BEQ L0A80               ; Free cursor, skip unit validation
        LDX $034C               ; Load CURSOR_MAP_Y
        JSR sub_0F82            ; Get map pointer for current row
        INY                     ; Increment column (map X)
        CPY #$50                ; Check right boundary (80 tiles)
        BEQ L0AB6               ; At boundary - abort
        JSR sub_0B10            ; Validate terrain at destination
        BCC L0B01               ; Carry clear = allowed, deduct points
        PLA                     ; Movement blocked - clean up stack
        PLA
        JMP loc_0922            ; Return to main input handler (right)

; -----------------------------------------------------------------------------
; sub_0AD5 - Validate a selected unit's step north
; -----------------------------------------------------------------------------
; At map Y=0, DEX produces 0 and the DEX in $0F82 wraps it to $FF.
; $0B10 then reads $9FB0 + map X. If that byte permits entry, $0B01
; charges the unit before $1BDC refuses to scroll. See docs/original_bugs.md.
; If movement blocked, returns to input handler at loc_095D.
; -----------------------------------------------------------------------------
sub_0AD5:
        JSR sub_0A70            ; Check if movement allowed in current phase
        BEQ L0A80               ; Free cursor, skip unit validation
        LDX $034C               ; Load CURSOR_MAP_Y
        DEX                     ; Decrement row (map Y)
        JSR sub_0F82            ; Get map pointer for new row
        JSR sub_0B10            ; Validate terrain at destination
        BCC L0B01               ; Carry clear = allowed, deduct points
        PLA                     ; Movement blocked - clean up stack
        PLA
        JMP loc_095D            ; Return to main input handler (up)

; -----------------------------------------------------------------------------
; sub_0AEB - Validate a selected unit's step south
; -----------------------------------------------------------------------------
; At map Y=39, INX followed by the DEX in $0F82 produces row 40.
; $0B10 reads $5C80 + map X in the saved gap. As above, the unit can
; lose points before $1BF0 refuses to scroll.
; If movement blocked, returns to input handler at loc_0985.
; -----------------------------------------------------------------------------
sub_0AEB:
        JSR sub_0A70            ; Check if movement allowed in current phase
        BEQ L0AA6               ; Free cursor, return via L0AA6
        LDX $034C               ; Load CURSOR_MAP_Y
        INX                     ; Increment row (map Y)
        JSR sub_0F82            ; Get map pointer for new row
        JSR sub_0B10            ; Validate terrain at destination
        BCC L0B01               ; Carry clear = allowed, deduct points
        PLA                     ; Movement blocked - clean up stack
        PLA
        JMP loc_0985            ; Return to main input handler (down)

; -----------------------------------------------------------------------------
; L0B01 - Deduct Movement Points from Unit
; -----------------------------------------------------------------------------
; Loads current movement (unit[3]), subtracts terrain cost via sub_0B82,
; stores result back. Uses decimal mode so SBC operates in BCD.
; -----------------------------------------------------------------------------
L0B01:
        JSR sub_1FF6            ; Find unit record at cursor
        LDY #$03
        LDA ($F9),Y             ; Load unit[3] = current movement points
        SED                     ; Enable decimal mode (affects SBC in sub_0B82)
        JSR sub_0B82            ; Subtract movement cost - SBC uses BCD arithmetic
        STA ($F9),Y             ; Store updated movement points
        CLD                     ; Disable decimal mode
        RTS

; -----------------------------------------------------------------------------
; sub_0B10 - Validate Terrain at Destination
; -----------------------------------------------------------------------------
; Checks if the unit can move to the destination tile.
; Different units have different terrain access rules.
;
; INPUT:
;   ($B4),Y = Map pointer to destination tile
;   $034F = ACTION_UNIT (unit type + $0B, range $0B-$1A)
;
; OUTPUT:
;   Carry Clear (CLC): Movement allowed
;   Carry Set (SEC): Movement blocked
;   $0353 = MOVE_FLAG for blocked moves and type-specific effects
;
; TERRAIN CODES:
;   $61-$68: Fortress walls - blocked for non-fliers
;   $69-$6A: Wiese (Meadow) - passable
;   $6B: Fluss (River) - all types can enter
;   $6C: Wald (Forest) - passable with cost
;   $6D: Ende (End phase) - passable
;   $6E: Sumpf (Swamp) - passable with cost
;   $6F: Tor (Gate) - blocked for most units
;   $70: Gebirge (Mountains) - blocked for most units
;   $71: Pflaster (Pavement) - passable except for ships
;   $72-$73: Mauer (Wall) - blocked for non-fliers
;   >= $74: Another unit present - blocked
;
; UNIT SPECIAL CASES:
;   $0D (Eagle): Can pass all terrain
;   $14 (Bloodsucker): Can pass all terrain
;   $0F (Warship): River only, with sound via sub_204C
;   $10, $19, $1A: Use L0B71 and play the movement sound at L0A81
;   $11, $16: Movement with sound effect
; -----------------------------------------------------------------------------
sub_0B10:
        LDA ($B4),Y             ; Load destination tile char code
        LDX $034F               ; Load ACTION_UNIT (unit type + $0B)
        CPX #$0D                ; Eagle?
        BEQ L0B6A               ; Yes, special flying movement
        CPX #$14                ; Bloodsucker?
        BEQ L0B6A               ; Yes, special flying movement
        CPX #$0F                ; Warship?
        BEQ L0B59               ; Yes, special water handling
        CMP #$69                ; Char < Wiese ($69)?
        BCC L0B52               ; Yes, fortress wall
        CMP #$73                ; Wall variant 2 ($73)?
        BEQ L0B52               ; Yes, blocked
        CMP #$72                ; Wall variant 1 ($72)?
        BEQ L0B52               ; Yes, blocked
        CMP #$6F                ; Tor (Gate, $6F)?
        BEQ L0B52               ; Yes, blocked for most units
        CMP #$70                ; Gebirge (Mountains, $70)?
        BEQ L0B52               ; Yes, blocked for most units
        CMP #$74                ; Unit present (>= $74)?
        BCS L0B52               ; Yes, collision - blocked
        CPX #$11                ; Commander (Eldoin)?
        BEQ L0B78               ; Yes, movement with sound
        CPX #$16                ; Commander (Dailor)?
        BEQ L0B78               ; Yes, movement with sound
        CPX #$10                ; Cavalry?
        BEQ L0B71               ; Yes, direct movement
        CPX #$1A                ; Wolf Riders?
        BEQ L0B71               ; Yes, direct movement
        CPX #$19                ; Wagon Drivers?
        BEQ L0B71               ; Yes, direct movement
        JSR sub_20A4            ; Play standard movement sound
        CLC                     ; Allow movement
        RTS

L0B52:                          ; Movement blocked
        LDA #$01
        STA $0353               ; Set MOVE_FLAG = blocked
        SEC                     ; Return with carry set (blocked)
        RTS

L0B59:                          ; Warship special handling
        STA $0353               ; Store terrain in MOVE_FLAG
        CMP #$6B                ; Is destination River ($6B)?
        BNE L0B52               ; No, block movement
        LDX #$00
        STX $0353               ; Clear MOVE_FLAG
        JSR sub_204C            ; Play warship movement sound
        CLC                     ; Allow movement
        RTS

L0B6A:                          ; Flying units (Eagle, Bloodsucker)
        STA $0353               ; Store terrain in MOVE_FLAG
        CMP #$74                ; Is another unit present?
        BCS L0B52               ; Yes, collision - blocked

L0B71:                          ; Direct movement (no extra update)
        LDX #$00
        STX $0353               ; Clear MOVE_FLAG
        CLC                     ; Allow movement
        RTS

L0B78:                          ; Movement with sound (Commanders)
        LDX #$00
        STX $0353               ; Clear MOVE_FLAG
        JSR sub_209C            ; Play sound effect
        CLC                     ; Allow movement
        RTS

; -----------------------------------------------------------------------------
; sub_0B82 - Calculate and Subtract Movement Cost
; -----------------------------------------------------------------------------
; $0B10 has already checked permission to enter the destination.
; Byte 5 still holds the SOURCE terrain. A positive balance permits a
; final step even if the cost exceeds it. $0BB4 clamps BCD underflow
; (result >= $20) to zero. $09F2 stores destination terrain afterwards.
; Input: A = current movement points (on stack after PHA)
; Output: A = movement points after terrain cost subtracted (BCD)
; -----------------------------------------------------------------------------
sub_0B82:
        PHA                     ; Save current movement points
        LDY #$05
        LDA ($F9),Y             ; Load unit[5] = terrain under unit
        TAY                     ; Y = terrain type
        LDA $034F               ; ACTION_UNIT (tile minus $69)
        CLD                     ; Disable decimal mode for binary arithmetic
        SEC
        SBC #$0B                ; Action index to unit type (binary SBC)
        SED                     ; Re-enable decimal mode for movement calc
        TAX                     ; X = unit type index
        TYA                     ; A = terrain type
        LDY #$03
        CMP #$6B                ; River terrain (Fluss)?
        BEQ L0BA5
        CMP #$6C                ; Forest terrain (Wald)?
        BEQ L0BAB
        CMP #$6E                ; Swamp terrain (Sumpf)?
        BEQ L0BB1
        PLA                     ; Default: cost = 1
        SEC
        SBC #$01                ; BCD subtract 1 movement point
        RTS

L0BA5:
        LDA $0BC3,X             ; River cost table (indexed by unit type)
        JMP loc_0BB4

L0BAB:
        LDA $0BD3,X             ; Forest cost table (indexed by unit type)
        JMP loc_0BB4

L0BB1:
        LDA $0BE3,X             ; Swamp cost table (indexed by unit type)

loc_0BB4:
        STA $0342               ; TEMP_CALC (temp calc lo)
        PLA
        SEC
        SBC $0342               ; TEMP_CALC (temp calc lo)
        CMP #$20
        BCC L0BC2
        LDA #$00

L0BC2:
        RTS

; -----------------------------------------------------------------------------
; Movement Cost Tables - Per-unit costs for special terrain types
; -----------------------------------------------------------------------------
; Each table has 16 bytes, one per unit type (0-15).
; Unit types: 0=Schwertträger, 1=Bogenschützen(E), 2=Adler, 3=Lanzenträger,
;             4=Kriegsschiff, 5=Reiterei, 6=Feldherr(E), 7=Bogenschützen(D),
;             8=Katapult, 9=Blutsauger, 10=Axtmänner, 11=Feldherr(D),
;             12=Lindwurm, 13=Rammbock, 14=Wagenfahrer, 15=Wolfsreiter
; -----------------------------------------------------------------------------

; $0BC3: River (Fluss) movement costs - terrain char $6B
        .byte $04, $04, $01, $04, $01, $04, $04, $02, $04, $01, $02, $02, $04, $04, $05, $02

; $0BD3: Forest (Wald) movement costs - terrain char $6C
        .byte $02, $02, $01, $03, $00, $04, $02, $02, $04, $01, $02, $02, $01, $03, $07, $02

; $0BE3: Swamp (Sumpf) movement costs - terrain char $6E
        .byte $03, $03, $01, $03, $00, $04, $03, $03, $04, $01, $03, $03, $01, $04, $07, $04
