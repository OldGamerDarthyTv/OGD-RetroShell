; OGD RetroShell - Shell layer
; Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Signature-agnostic forwarding stubs (x64). Each exported stub loads its index
; into r11 and jumps to OgdForward. OgdForward jumps straight to the cached real
; System32\dxgi.dll function; on the first call it resolves it through the C++
; helper OgdResolveDxgi while preserving the four argument registers (integer
; and XMM), so callers see exactly the original calling convention.

EXTERN OgdResolveDxgi:PROC
EXTERN g_OgdDxgiTargets:QWORD

.code

OgdForward PROC
    ; fast path: no stack change, so no unwind data is needed here
    lea     rax, g_OgdDxgiTargets
    mov     rax, QWORD PTR [rax + r11*8]
    test    rax, rax
    jz      OgdForwardSlow
    jmp     rax
OgdForward ENDP

; First call of an export: resolve it. Reached by jmp, so on entry rsp points at
; the caller's return address like any function; the FRAME directives give the
; OS unwinder (exceptions, ETW/debugger stack walks) correct data for this prologue.
OgdForwardSlow PROC FRAME
    ; entry: rsp = 16k+8. Five pushes (40) -> 16k-32. 70h keeps alignment.
    push    rcx
    .pushreg rcx
    push    rdx
    .pushreg rdx
    push    r8
    .pushreg r8
    push    r9
    .pushreg r9
    push    r11
    .pushreg r11
    sub     rsp, 70h
    .allocstack 70h
    .endprolog
    movdqu  XMMWORD PTR [rsp+20h], xmm0
    movdqu  XMMWORD PTR [rsp+30h], xmm1
    movdqu  XMMWORD PTR [rsp+40h], xmm2
    movdqu  XMMWORD PTR [rsp+50h], xmm3
    mov     rcx, r11
    call    OgdResolveDxgi
    movdqu  xmm0, XMMWORD PTR [rsp+20h]
    movdqu  xmm1, XMMWORD PTR [rsp+30h]
    movdqu  xmm2, XMMWORD PTR [rsp+40h]
    movdqu  xmm3, XMMWORD PTR [rsp+50h]
    add     rsp, 70h
    pop     r11
    pop     r9
    pop     r8
    pop     rdx
    pop     rcx
    test    rax, rax
    jz      failed
    jmp     rax
failed:
    mov     eax, 80004005h          ; E_FAIL
    ret
OgdForwardSlow ENDP

FWD MACRO name, index
name PROC
    mov     r11, index
    jmp     OgdForward
name ENDP
ENDM

FWD OgdFwd_01, 0
FWD OgdFwd_02, 1
FWD OgdFwd_03, 2
FWD OgdFwd_04, 3
FWD OgdFwd_05, 4
FWD OgdFwd_06, 5
FWD OgdFwd_07, 6
FWD OgdFwd_08, 7
FWD OgdFwd_09, 8
FWD OgdFwd_10, 9
FWD OgdFwd_11, 10
FWD OgdFwd_12, 11
FWD OgdFwd_13, 12
FWD OgdFwd_14, 13
FWD OgdFwd_15, 14
FWD OgdFwd_16, 15
FWD OgdFwd_17, 16
FWD OgdFwd_18, 17
FWD OgdFwd_19, 18
FWD OgdFwd_20, 19

END
