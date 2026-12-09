/* cne-core.h - what the parts of the core say to each other. */
#ifndef CNE_CORE_H
#define CNE_CORE_H

#include <stddef.h>
#include <stdint.h>

/* A text a person reads is a key of languages/en.json, each of its
 * arguments after a TEXT_ARG (chimera docs/translations.md). */
#define TEXT_ARG "\x1f"

#ifdef __cplusplus
extern "C" {
#endif

/* cne-files.c: the machine's disk */
int cne_files_load(char *err, int errsize);
size_t cne_files_count(void);
void cne_saves_init(void);
int cne_saves_count(void);
const char *cne_saves_name(int index);
int64_t cne_saves_size(int index);
const uint8_t *cne_saves_data(int index);

/* cne-seams.c: the clock and the random numbers */
void cne_clock_set(uint32_t fps, int64_t start_seconds);
void cne_clock_advance(void);          /* one frame on */
uint64_t cne_clock_frame(void);        /* frames run */
uint32_t cne_clock_fps(void);
void cne_random_seed(uint64_t seed);

#ifdef __cplusplus
}
#endif

#endif
