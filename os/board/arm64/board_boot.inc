// Copyright The Phorepoc Authors
// SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

/* board_boot.inc -- the PinePhone's progress marks in the generic arm64 bootstrap (adaptation-arm64
 * bootstrap/boot_hooks.inc BOOT_MARK): before the console exists, the RGB LED and the crumb page tell how far a boot
 * got. n = 1 red (entered), 2 magenta (at EL1), 3 cyan (MMU on, still at the identity address); the crumb page
 * (pinephone_mem.h) holds {'P64S', n, CurrentEL}. boot.cmd sets the LED pins up as outputs.
 * Clobbers x1-x3. Provenance: basis: the A64 user manual (PIO data register); a64_board_config.h. derived: new code. */
#include "a64_board_config.h"
#include "pinephone_mem.h"
#define A64_PIO_DAT(port) (0x01C20800 + (port) * 0x24 + 0x10)
#define HAVE_BOOT_MARK 1
    .macro  BOOT_MARK n
    ldr     x1, =PINEPHONE_CRUMB_PA
    ldr     w2, =0x53343650
    str     w2, [x1]
    mov     w2, #\n
    str     w2, [x1, #4]
    mrs     x2, CurrentEL
    str     w2, [x1, #8]
    dsb     sy
    ldr     x1, =A64_PIO_DAT(A64_LED_RED_PORT)
    ldr     w2, [x1]
    ldr     w3, =(1 << A64_LED_RED_PIN) | (1 << A64_LED_GREEN_PIN) | (1 << A64_LED_BLUE_PIN)
    bic     w2, w2, w3
    .if \n == 1
    ldr     w3, =(1 << A64_LED_RED_PIN)
    .elseif \n == 2
    ldr     w3, =(1 << A64_LED_RED_PIN) | (1 << A64_LED_BLUE_PIN)
    .else
    ldr     w3, =(1 << A64_LED_GREEN_PIN) | (1 << A64_LED_BLUE_PIN)
    .endif
    orr     w2, w2, w3
    str     w2, [x1]
    .endm
