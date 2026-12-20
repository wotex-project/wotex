/* Only the static Linux AArch64 register reference uses this private profile. */
#ifndef WOTEX_REGISTER_LIMITS_H
#define WOTEX_REGISTER_LIMITS_H

#define REGISTER_BASE "/opt/register/payload"
#define REGISTER_UID 65532
#define REGISTER_FRAME 131072U
#define REGISTER_GUARD_BYTES (16UL * 1024UL * 1024UL)
#define REGISTER_CODEC_BYTES (48UL * 1024UL * 1024UL)
#define REGISTER_READY_FD 3

#endif
