/* input-names.h - the controls for the test harness (gate-harness.h): their
 * tokens, in the core's order (core/cne-inputs.h). */
#ifndef INPUT_NAMES_H
#define INPUT_NAMES_H
#include "core/cne-inputs.h"
#define IN(name, token, kind, code) token,
static const char *const gate_button_tokens[] = { CNE_INPUTS };
#undef IN
#define AX(name, token, neutral) token,
static const char *const gate_axis_tokens[] = { CNE_AXES };
#undef AX
#define AX(name, token, neutral) neutral,
static const int gate_axis_neutral[] = { CNE_AXES };
#undef AX
#define GATE_BTN_COUNT ((int)(sizeof gate_button_tokens / sizeof gate_button_tokens[0]))
#define GATE_AXIS_COUNT ((int)(sizeof gate_axis_tokens / sizeof gate_axis_tokens[0]))
#endif
