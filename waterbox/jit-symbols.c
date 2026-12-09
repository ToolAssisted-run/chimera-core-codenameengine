/* jit-symbols.c - what LLVM asks of the dynamic loader, answered by the core.
 *
 * Before LLVM's JIT makes code (llvmpipe compiles every shader with it) it
 * opens "the program itself" with dlopen(NULL), so that code it generates can
 * call functions found by name. The sandbox's C library is static and has no
 * dynamic loader: its dlopen says "Dynamic loading not supported", LLVM
 * makes no JIT, and Mesa crashes on the missing JIT. So both builds link
 * these instead of the C library's (--wrap=dlopen,dlsym,dlclose):
 *
 *   dlopen(NULL) is the program, a handle of its own; any other file is not
 *   there (the core loads no libraries);
 *   dlsym answers from the short table below and from nowhere else, in both
 *   builds alike - the native build must not find a function by name that
 *   the sandbox cannot, or the two would run different code. A name that is
 *   not in the table is said once on the console, so it can be added.
 *
 * One library is there besides: "libGL.so", the OpenGL the core brings.
 * Dear ImGui's OpenGL loader (in Lime, for Codename Engine's console) looks
 * for it by name and asks it for glXGetProcAddressARB, which here answers
 * from the core's OSMesa (cne-core.cpp) as SDL's window does.
 *
 * Measured 2026-10-20 (chimera-core-godot47, whose file this was): llvmpipe's code for Godot's shaders asked for no name
 * at all over Dodge the Creeps and the 2D platformer demo. The sandbox build
 * of Godot also looks for iconv this way (its Unix OS does, when the C
 * library is not glibc) and is told no, which leaves it as the native build:
 * the core's OS converts no text encodings.
 */
#include <stdio.h>
#include <string.h>

static int chimera_program;
static int chimera_libgl;

/* cne-core.cpp: a function of the core's OpenGL, by name */
void *chimera_gl_lookup(const char *name);

struct jit_symbol
{
	const char *name;
	void *address;
};

static const struct jit_symbol jit_symbols[] = {
	{ "memcpy", (void *)memcpy },
	{ "memmove", (void *)memmove },
	{ "memset", (void *)memset },
};

void *__wrap_dlopen(const char *file, int mode)
{
	(void)mode;
	if (file == NULL) return (void *)&chimera_program;
	if (!strcmp(file, "libGL.so") || !strcmp(file, "libGL.so.1")) return (void *)&chimera_libgl;
	return NULL;
}

int __wrap_dlclose(void *handle)
{
	return handle == (void *)&chimera_program || handle == (void *)&chimera_libgl ? 0 : -1;
}

void *__wrap_dlsym(void *handle, const char *name)
{
	if (handle == (void *)&chimera_libgl)
	{
		if (!strcmp(name, "glXGetProcAddressARB") || !strcmp(name, "glXGetProcAddress"))
			return (void *)chimera_gl_lookup;
		return chimera_gl_lookup(name);
	}
	for (size_t i = 0; i < sizeof jit_symbols / sizeof jit_symbols[0]; i++)
		if (strcmp(jit_symbols[i].name, name) == 0)
			return jit_symbols[i].address;
	fprintf(stderr, "chimera: %s was asked for by name; this core gives no function by name but those in jit-symbols.c\n", name);
	return NULL;
}
