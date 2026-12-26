; ===========================================================================
; SONIC MOVESET - THE DEATH OF THE FREEDOM FIGHTERS (GENESIS REMAKE)
; Innehåller: Super Peel-Out, Homing Attack, Wall Jump & Boost
; Kontrollschema: A/C = Hopp / Peel-Out / Wall Jump | B = Boost
; ===========================================================================

; RAM-variabler (använder ledigt utrymme i slutet av Sonic 2 RAM)
Boost_Energy        = $FFFFFE60 ; 1 byte (0 - 100)
Boost_Active        = $FFFFFE61 ; 1 byte (0 = av, 1 = på)
PeelOut_Flag        = $FFFFFE62 ; 1 byte (0 = av, 1 = laddar)
PeelOut_Timer       = $FFFFFE63 ; 1 byte (laddningstid)
Homing_Used         = $FFFFFE64 ; 1 byte (0 = redo, 1 = använd i detta hopp)

; ---------------------------------------------------------------------------
; Huvudanrop som körs varje bildruta från Sonics fysikloop (Obj01)
; ---------------------------------------------------------------------------
Sonic_CustomMoves_Update:
        bsr.w   Sonic_CheckBoost
        tst.b   (Boost_Active).w
        bne.s   .skipGroundMoves        ; Hoppa över Peel-Out om Boost är aktiv

        btst    #1,status(a0)           ; Är Sonic i luften?
        bne.s   .inAir

        ; --- På marken ---
        clr.b   (Homing_Used).w         ; Återställ Homing Attack vid landning
        bsr.w   Sonic_CheckPeelOut
        rts

.inAir:
        ; --- I luften ---
        bsr.w   Sonic_CheckWallJump
        bsr.w   Sonic_CheckHomingAttack

.skipGroundMoves:
        rts

; ===========================================================================
; 1. SUPER PEEL-OUT (Upp + A/C stillastående)
; ===========================================================================
Sonic_CheckPeelOut:
        tst.b   (PeelOut_Flag).w
        bne.s   .charging

        ; Starta laddning om farten är 0, Upp hålls inne och A eller C trycks
        tst.w   inertia(a0)
        bne.s   .done
        move.b  (Ctrl_1_Held_Logical).w,d0
        andi.b  #button_up_mask,d0
        beq.s   .done
        move.b  (Ctrl_1_Press_Logical).w,d0
        andi.b  #button_A_mask|button_C_mask,d0
        beq.s   .done

        move.b  #1,(PeelOut_Flag).w
        clr.b   (PeelOut_Timer).w
        move.b  #1,anim(a0)             ; Springanimation
        move.w  #$BC,d0                 ; Spin Dash-ljud (laddning)
        jsr     (PlaySound_Special).l
        rts

.charging:
        ; Släpp iväg om spelaren släpper Upp
        move.b  (Ctrl_1_Held_Logical).w,d0
        andi.b  #button_up_mask,d0
        beq.s   .release

        cmpi.b  #30,(PeelOut_Timer).w   ; Max laddning 0.5 sek (30 frames)
        bhs.s   .maxed
        addq.b  #1,(PeelOut_Timer).w
.maxed:
        rts

.release:
        clr.b   (PeelOut_Flag).w
        cmpi.b  #20,(PeelOut_Timer).w   ; Kräver minst 20 frames laddning
        blo.s   .done

        move.w  #$C00,d0                ; Peel-Out topphastighet
        btst    #0,status(a0)           ; Tittar Sonic åt vänster?
        beq.s   .setSpeed
        neg.w   d0
.setSpeed:
        move.w  d0,inertia(a0)
        move.w  d0,x_vel(a0)
        move.w  #$BE,d0                 ; Release-ljudeffekt
        jsr     (PlaySound_Special).l
.done:
        rts

; ===========================================================================
; 2. HOMING ATTACK (Tryck A/C igen i luften för att sikta på närmaste fiende)
; ===========================================================================
Sonic_CheckHomingAttack:
        tst.b   (Homing_Used).w
        bne.s   .done
        btst    #2,status(a0)           ; Måste vara i hopp/rull-läge
        beq.s   .done

        move.b  (Ctrl_1_Press_Logical).w,d0
        andi.b  #button_A_mask|button_C_mask,d0
        beq.s   .done

        move.b  #1,(Homing_Used).w
        move.w  #$A0,d0                 ; Hopp/Dash-ljud
        jsr     (PlaySound_Special).l

        ; Leta efter närmaste aktiva fiende i Object RAM ($FFFFB000 - $FFFFD5FF)
        lea     (Object_RAM+$800).w,a1  ; Hoppa över spelare/HUD
        moveq   #$5F,d6                 ; Antal objektslots att söka igenom
        move.w  #$7FFF,d5               ; Närmaste avstånd hittills
        movea.w #0,a2                   ; Pekare till målfiende

.searchLoop:
        tst.b   id(a1)
        beq.s   .nextObj
        tst.b   collision_flags(a1)     ; Har objektet fiendekollision?
        beq.s   .nextObj
        tst.b   render_flags(a1)        ; Är fienden synlig på skärmen?
        bpl.s   .nextObj

        move.w  x_pos(a1),d0
        sub.w   x_pos(a0),d0
        bpl.s   .absX
        neg.w   d0
.absX:
        move.w  y_pos(a1),d1
        sub.w   y_pos(a0),d1
        bpl.s   .absY
        neg.w   d1
.absY:
        add.w   d1,d0                   ; Manhattan-avstånd
        cmp.w   d5,d0
        bhs.s   .nextObj
        move.w  d0,d5
        movea.l a1,a2

.nextObj:
        lea     object_size(a1),a1
        dbf     d6,.searchLoop

        ; Om ingen fiende hittades inom 160 pixlar -> gör en rak Air Dash framåt
        cmpa.w  #0,a2
        beq.s   .airDash
        cmpi.w  #160,d5
        bhi.s   .airDash

        ; Sikta rakt mot fienden (a2)
        move.w  x_pos(a2),d0
        sub.w   x_pos(a0),d0
        asl.w   #3,d0                   ; Skala hastighet mot mål
        move.w  d0,x_vel(a0)

        move.w  y_pos(a2),d1
        sub.w   y_pos(a0),d1
        asl.w   #3,d1
        move.w  d1,y_vel(a0)
        rts

.airDash:
        move.w  #$800,d0
        btst    #0,status(a0)
        beq.s   .setDash
        neg.w   d0
.setDash:
        move.w  d0,x_vel(a0)
        clr.w   y_vel(a0)
.done:
        rts

; ===========================================================================
; 3. WALL JUMP (Hopp vid väggkontakt i luften)
; ===========================================================================
Sonic_CheckWallJump:
        move.b  (Ctrl_1_Press_Logical).w,d0
        andi.b  #button_A_mask|button_C_mask,d0
        beq.s   .done

        ; Kontrollera vägg till höger
        move.w  x_pos(a0),d3
        addi.w  #10,d3
        jsr     (CheckRightWallDist).l
        tst.w   d1
        bpl.s   .checkLeft              ; Ingen vägg till höger

        ; Hoppa snett uppåt åt vänster
        move.w  #-$400,x_vel(a0)
        move.w  #-$600,y_vel(a0)
        bset    #0,status(a0)           ; Vänd Sonic åt vänster
        bset    #2,status(a0)           ; Sätt i rull/hoppläge
        move.b  #2,anim(a0)
        clr.b   (Homing_Used).w         ; Tillåt ny Homing Attack efter Wall Jump
        move.w  #$A0,d0
        jsr     (PlaySound_Special).l
        rts

.checkLeft:
        ; Kontrollera vägg till vänster
        move.w  x_pos(a0),d3
        subi.w  #10,d3
        jsr     (CheckLeftWallDist).l
        tst.w   d1
        bpl.s   .done                   ; Ingen vägg till vänster

        ; Hoppa snett uppåt åt höger
        move.w  #$400,x_vel(a0)
        move.w  #-$600,y_vel(a0)
        bclr    #0,status(a0)           ; Vänd Sonic åt höger
        bset    #2,status(a0)
        move.b  #2,anim(a0)
        clr.b   (Homing_Used).w
        move.w  #$A0,d0
        jsr     (PlaySound_Special).l
.done:
        rts

; ===========================================================================
; 4. BOOST (Håll inne B-knappen för maxfart + attack-skydd)
; ===========================================================================
Sonic_CheckBoost:
        move.b  (Ctrl_1_Held_Logical).w,d0
        andi.b  #button_B_mask,d0
        beq.s   .stopBoost

        tst.b   (Boost_Energy).w
        beq.s   .stopBoost

        ; Aktivera Boost
        move.b  #1,(Boost_Active).w
        subq.b  #1,(Boost_Energy).w     ; Förbruka energi

        move.w  #$1000,d0               ; Boost-hastighet
        btst    #0,status(a0)
        beq.s   .applyBoost
        neg.w   d0
.applyBoost:
        move.w  d0,inertia(a0)
        move.w  d0,x_vel(a0)
        bset    #2,status(a0)           ; Gör Sonic till en attack-hitbox
        move.b  #2,anim(a0)
        rts

.stopBoost:
        clr.b   (Boost_Active).w
        ; Ladda långsamt upp energi när Boost inte används
        cmpi.b  #100,(Boost_Energy).w
        bhs.s   .done
        addq.b  #1,(Boost_Energy).w
.done:
        rts
