; ===========================================================================
; SONIC: THE DEATH OF THE FREEDOM FIGHTERS - SEGA GENESIS REMAKE
; Huvudfil (main.asm)
; ===========================================================================

        cpu 68000
        padding off
        listing purecode
        supmode on

        ; 1. Ladda grundkonstanter och makron från motorn
        include "s2.constants.asm"
        include "s2.macros.asm"

        ; 2. Ladda in hela spelmotorn, Emerald Hill och ljuddrivrutinen
        include "s2_core.asm"

        ; 3. Ladda in dina egna moves (Peel-Out, Homing Attack, Wall Jump, Boost)
        include "code/sonic_moves.asm"

        end
