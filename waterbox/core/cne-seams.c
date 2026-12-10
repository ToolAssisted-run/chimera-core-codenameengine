/* cne-seams.c - what the engine asks the C library about the world,
 * answered by the core.
 *
 * Linked with -Wl,--wrap=<name> for each __wrap_ below, in both builds
 * (link-core.sh), so the native reference and the sandbox give the same
 * answers:
 *
 *   - time: every clock (SDL's tick counter, hxcpp's timer, Haxe's Date,
 *     OpenAL's) reads the frame clock. It stands still within a frame and
 *     moves exactly one frame's time between two: frame * 1e9 / fps
 *     nanoseconds since the machine started, which is the Start Time
 *     setting on the calendar. The time zone is UTC, whatever the computer's.
 *   - random numbers: Haxe's Math.random and Std.random call the C library's
 *     rand(), whose sequence is not the same in glibc and musl. Here it is
 *     the core's own (splitmix64, its state in the machine's memory), started
 *     from the Random Seed setting; hxcpp's own srand(time ^ pid) at start
 *     is mixed into it, and the process id is 1 in both builds.
 *   - the environment: empty.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>

#include "cne-core.h"

static uint32_t g_fps = 60;
#ifdef CNE_BREAK_CLOCK_INVISIBLE
/* a test only (docs/PLAN.md): the frame count in memory no savestate carries */
#include <emulibc.h>
static uint64_t *g_frame_cell;
static uint64_t *frame_cell(void)
{
	if (!g_frame_cell) g_frame_cell = (uint64_t *)alloc_invisible(sizeof *g_frame_cell);
	return g_frame_cell;
}
#define g_frame (*frame_cell())
#else
static uint64_t g_frame;
#endif
static int64_t g_start = 946684800; /* 2000-01-01 00:00:00 UTC */

void cne_clock_set(uint32_t fps, int64_t start_seconds)
{
	g_fps = fps ? fps : 60;
	g_start = start_seconds;
	g_frame = 0;
}
void cne_clock_advance(void) { g_frame++; }
uint64_t cne_clock_frame(void) { return g_frame; }
uint32_t cne_clock_fps(void) { return g_fps; }

/* nanoseconds since the machine started */
static uint64_t elapsed_ns(void)
{
	return (g_frame / g_fps) * 1000000000ull + ((g_frame % g_fps) * 1000000000ull) / g_fps;
}

int __wrap_clock_gettime(clockid_t id, struct timespec *ts)
{
	if (!ts) { errno = EFAULT; return -1; }
	uint64_t ns = elapsed_ns();
	/* the calendar clocks start at Start Time; the others at one day, so
	 * nothing reads a zero as "never" */
	int64_t base = (id == CLOCK_REALTIME || id == CLOCK_REALTIME_COARSE) ? g_start : 86400;
	ts->tv_sec = (time_t)(base + (int64_t)(ns / 1000000000ull));
	ts->tv_nsec = (long)(ns % 1000000000ull);
	return 0;
}

int __wrap_gettimeofday(struct timeval *tv, void *tz)
{
	(void)tz;
	if (tv)
	{
		uint64_t ns = elapsed_ns();
		tv->tv_sec = (time_t)(g_start + (int64_t)(ns / 1000000000ull));
		tv->tv_usec = (suseconds_t)((ns % 1000000000ull) / 1000);
	}
	return 0;
}

time_t __wrap_time(time_t *t)
{
	time_t v = (time_t)(g_start + (int64_t)(elapsed_ns() / 1000000000ull));
	if (t) *t = v;
	return v;
}

struct tm *__wrap_localtime(const time_t *t) { return gmtime(t); }
struct tm *__wrap_localtime_r(const time_t *t, struct tm *out) { return gmtime_r(t, out); }
time_t __wrap_mktime(struct tm *tm) { return timegm(tm); }

/* -------------------------------------------------------- random numbers */

static uint64_t g_rand_state = 0x9e3779b97f4a7c15ull;


static uint64_t g_project_seed;

/* the Random Seed setting: where the numbers start */
void cne_random_seed(uint64_t seed)
{
	g_project_seed = seed;
	g_rand_state = seed ^ 0x9e3779b97f4a7c15ull;
}

/* A program that seeds the C library's numbers itself (hxcpp seeds them at
 * start with the time and its process id) seeds them on top of the Random
 * Seed setting, so the setting still decides where they start. */
static void program_seed(unsigned seed)
{
#ifdef CNE_BREAK_SEED
	/* a test only (docs/PLAN.md): the program's own seed alone, as before
	 * 2026-12-10 */
	g_rand_state = (uint64_t)seed ^ 0x9e3779b97f4a7c15ull;
#else
	g_rand_state = (g_project_seed ^ 0x9e3779b97f4a7c15ull) + ((uint64_t)seed << 32 | seed);
#endif
}

static uint64_t splitmix64(void)
{
	uint64_t z = (g_rand_state += 0x9e3779b97f4a7c15ull);
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ull;
	z = (z ^ (z >> 27)) * 0x94d049bb133111ebull;
	return z ^ (z >> 31);
}

int __wrap_rand(void) { return (int)(splitmix64() >> 33); } /* 0 to 2^31-1, RAND_MAX in both C libraries */
long __wrap_random(void) { return (long)(splitmix64() >> 33); }
void __wrap_srand(unsigned seed) { program_seed(seed); }
void __wrap_srandom(unsigned seed) { program_seed(seed); }

/* ------------------------------------------------------------ environment */

char *__wrap_getenv(const char *name) { (void)name; return NULL; }
char *__wrap_secure_getenv(const char *name) { (void)name; return NULL; }

/* -------------------------------------------------------------- programs */

/* The machine runs no other program: a process the engine would start (a
 * system query, opening a web page or a folder) fails as if the computer
 * had none to run. Natively too, so the reference starts nothing either. */
int __wrap_fork(void) { errno = EAGAIN; return -1; }
int __wrap_vfork(void) { errno = EAGAIN; return -1; }
int __wrap_system(const char *cmd) { (void)cmd; return -1; }
void *__wrap_popen(const char *cmd, const char *mode) { (void)cmd; (void)mode; errno = ENOSYS; return NULL; }
int __wrap_posix_spawn(void *pid, const char *path, const void *fa, const void *attr, char *const argv[], char *const envp[])
{ (void)pid; (void)path; (void)fa; (void)attr; (void)argv; (void)envp; return ENOSYS; }
int __wrap_posix_spawnp(void *pid, const char *file, const void *fa, const void *attr, char *const argv[], char *const envp[])
{ (void)pid; (void)file; (void)fa; (void)attr; (void)argv; (void)envp; return ENOSYS; }
int __wrap_execv(const char *path, char *const argv[]) { (void)path; (void)argv; errno = ENOSYS; return -1; }
int __wrap_execvp(const char *file, char *const argv[]) { (void)file; (void)argv; errno = ENOSYS; return -1; }
int __wrap_execve(const char *path, char *const argv[], char *const envp[]) { (void)path; (void)argv; (void)envp; errno = ENOSYS; return -1; }

/* ----------------------------------------------------------- the computer */

/* the program's process id: 1, as the sandbox says (hxcpp seeds the random
 * numbers with it, and the native reference's own id would differ in every
 * run) */
int __wrap_getpid(void) { return 1; }

#include <sys/utsname.h>
#include <unistd.h>

/* One computer for every machine: Linux on x86-64, one processor. */
int __wrap_uname(struct utsname *u)
{
	if (!u) { errno = EFAULT; return -1; }
	memset(u, 0, sizeof *u);
	strcpy(u->sysname, "Linux");
	strcpy(u->nodename, "chimera");
	strcpy(u->release, "6.0.0");
	strcpy(u->version, "#1");
	strcpy(u->machine, "x86_64");
	return 0;
}

long __real_sysconf(int name);
long __wrap_sysconf(int name)
{
	if (name == _SC_NPROCESSORS_ONLN || name == _SC_NPROCESSORS_CONF) return 1;
	if (name == _SC_PHYS_PAGES) return (1024L << 20) / 4096; /* 1 GiB, as the sandbox's sysinfo says */
	return __real_sysconf(name);
}
int __wrap_get_nprocs(void) { return 1; }
int __wrap_get_nprocs_conf(void) { return 1; }

/* the processor time the program has used: the frame clock's, as if it had
 * used all of it (hxcpp's Sys.cpuTime) */
#include <sys/times.h>
clock_t __wrap_times(struct tms *t)
{
	const clock_t ticks = (clock_t)(elapsed_ns() / 10000000ull);   /* 100 a second */
	if (t)
	{
		t->tms_utime = ticks;
		t->tms_stime = 0;
		t->tms_cutime = 0;
		t->tms_cstime = 0;
	}
	return ticks + 8640000;   /* from one day, as the monotonic clock */
}
clock_t __wrap_clock(void) { return (clock_t)(elapsed_ns() / 1000ull); }
