// Copyright The Phorepoc Authors
// SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

// pinephone_aboot.h -- the PinePhone's board header for the arm64 kernel (adaptation-arm64 board/aboot.cpp,
// PHE_ABOOT_BOARD; board.env beside it): the board's facts, then the A64's part (adaptation-a64 a64_aboot.h).
//   memory   pinephone_mem.h
//   SD log   sector 4608 (the 'PHORELOG' header) and the text after it: where the 32-bit a64_glue.cpp keeps it, so
//            the golden image in slot A finds a slot B run's log (os/tools/phorepoc-arm/sd_layout.py)
#include "pinephone_mem.h"
#define A64_RAM_BASE ((u64)PINEPHONE_RAM_BASE)
#define A64_RAM_TOP ((u64)PINEPHONE_RAM_TOP)
#define A64_CRUMB_PA ((u64)PINEPHONE_CRUMB_PA)
#define A64_SDLOG_SECTOR 4608
#define BOARD_ROM_LIST_MAX 40		// the ROM file list's directory slots
#include "a64_aboot.h"
