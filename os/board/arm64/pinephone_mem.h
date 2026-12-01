// Copyright The Phorepoc Authors
// SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

// pinephone_mem.h -- the PinePhone's memory facts for the arm64 kernel, as plain numbers (the C++ board header and the
// bootstrap marks both include it):
//   RAM      the DRAM Symbian uses: from PA 1 GB (where the A64 decodes DRAM) to 0x9FE00000, below the crumb page
//   crumb    the page at 0x9FFFF000: RAM no image claims, read after a reset (the 32-bit board's breadcrumb page)
#define PINEPHONE_RAM_BASE 0x40000000
#define PINEPHONE_RAM_TOP 0x9FE00000
#define PINEPHONE_CRUMB_PA 0x9FFFF000
