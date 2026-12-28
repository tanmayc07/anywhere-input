#include <stdint.h>
// Messages expire when the callback returns. 0 reports status, -1 initialization failure.
// A positive recording ID reports completion and its negative reports failure.
typedef void (*Report)(int32_t, const char *);
void boot(Report);
void begin_audio(int32_t);
// Samples are mono 16 kHz floats, copied before return.
void samples(const float *, int32_t);
void finish_audio(void);
void cancel_audio(void);
void shutdown_engine(void);
