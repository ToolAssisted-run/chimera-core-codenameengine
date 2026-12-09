/* run-native.c - the native reference for the test scripts.
 *
 * Links the SAME engine, Lime, SDL and Mesa the guest build uses, compiled
 * for this computer (the native flavour of every build script), with the
 * sandbox's own math functions (make-native-libm.sh), and drives the core's
 * calls directly. The work dir holds what the sandbox would see mounted: the
 * project's files (the assets zip, the mods), the "slots" file naming them,
 * and the "settings" JSON.
 *
 * usage: run-native <workdir> [gate-harness options]
 */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>

/* The core wraps the C library's file calls (link-core.sh): the harness's
 * own files - the movie, the pictures, the sound - are the computer's, so
 * the harness calls the C library's own functions. */
FILE *__real_fopen(const char *path, const char *mode);
int __real_mkdir(const char *path, mode_t mode);
int __real_chdir(const char *path);
#define fopen __real_fopen
#define mkdir __real_mkdir
char *__real_getenv(const char *name);
#define getenv __real_getenv

#include "gate-harness.h"

extern int Init(void);
extern const char *GetLoadError(void);
extern void SetButton(int32_t index, int32_t state);
extern void SetAxis(int32_t index, int32_t value);
extern void FrameAdvance(uint64_t packed);
extern uint32_t *GetVideoBgra(void);
extern int GetVideoWidth(void);
extern int GetVideoHeight(void);
extern int16_t *GetAudio(void);
extern int GetAudioSampleCount(void);
extern int InputWasRead(void);
extern void SetRenderingEnabled(int on);
extern int GetVsyncNumerator(void);
extern int GetVsyncDenominator(void);
extern uint64_t GetCycleCount(void);
extern uint8_t *GetMemoryDomainPtr(int index);
extern int32_t GetSaveDataFileCount(void);
extern const char *GetSaveDataFileName(int32_t i);
extern int64_t GetSaveDataFileSize(int32_t i);
extern const uint8_t *GetSaveDataFileBuffer(int32_t i);

static void frame(void) { FrameAdvance(0); }
static const uint8_t *game_state(void) { return GetMemoryDomainPtr(0); }
static const uint32_t *video(int *w, int *h)
{
	*w = GetVideoWidth();
	*h = GetVideoHeight();
	return GetVideoBgra();
}
static const int16_t *audio(int *n)
{
	*n = GetAudioSampleCount();
	return GetAudio();
}

int main(int argc, char **argv)
{
	if (argc < 2)
	{
		fprintf(stderr, "usage: run-native <workdir> [options]\n");
		return 2;
	}
	static struct gate_opts o;
	if (!gate_parse_opts(argc, argv, 2, &o))
		return 2;
	/* the sandbox's environment and nothing of this computer's (the core
	 * answers getenv with nothing in both builds; this is for the C library
	 * and whatever reads the environment before the core) */
	clearenv();
	setenv("WATERBOX", "1", 1);
	if (__real_chdir(argv[1]) != 0)
	{
		perror(argv[1]);
		return 1;
	}

	struct gate_core c = {
		.init = Init,
		.load_error = GetLoadError,
		.set_button = SetButton,
		.set_axis = SetAxis,
		.frame = frame,
		.video = video,
		.audio = audio,
		.input_was_read = InputWasRead,
		.vsync_numerator = GetVsyncNumerator,
		.vsync_denominator = GetVsyncDenominator,
		.pre_frame = NULL,
		.set_rendering = SetRenderingEnabled,
		.clock = GetCycleCount,
		.savedata_count = GetSaveDataFileCount,
		.savedata_name = GetSaveDataFileName,
		.savedata_size = GetSaveDataFileSize,
		.savedata_buffer = GetSaveDataFileBuffer,
		.game_state = game_state,
	};
	return gate_run(&c, &o);
}
