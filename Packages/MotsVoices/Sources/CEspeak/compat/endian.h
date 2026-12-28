// Written for Mots, in place of espeak-ng's compat/endian.h: that one picks a system header that iOS has without
// these functions.
#pragma once
#include <machine/endian.h>
#include <libkern/OSByteOrder.h>

#undef le16toh
#undef le32toh
#undef htole16
#undef htole32
#define le16toh(x) OSSwapLittleToHostInt16(x)
#define le32toh(x) OSSwapLittleToHostInt32(x)
#define htole16(x) OSSwapHostToLittleInt16(x)
#define htole32(x) OSSwapHostToLittleInt32(x)
