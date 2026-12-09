/* cne-inputs.h - the controls, in the order waterbox.config lists them:
 * a PC's mouse and keyboard, as Codename Engine is played. Each is
 *   IN(name in waterbox.config, the test scripts' token, kind, code)
 * with kind MB (a mouse button, code its SDL number), MW (a notch of the
 * wheel, code +1 up or -1 down) or KEY (code the SDL_SCANCODE_ name without
 * its prefix). The axes are the mouse's place in the window, 0 to 65535 on
 * each side. waterbox.config and this list change together, in the same
 * order (check-inputs.py). */
#define CNE_INPUTS \
	IN("Mouse Left Button", "MouseLeft", MB, 1) \
	IN("Mouse Middle Button", "MouseMiddle", MB, 2) \
	IN("Mouse Right Button", "MouseRight", MB, 3) \
	IN("Mouse Wheel Up", "WheelUp", MW, 1) \
	IN("Mouse Wheel Down", "WheelDown", MW, -1) \
	IN("Mouse Back Button", "MouseBack", MB, 4) \
	IN("Mouse Forward Button", "MouseForward", MB, 5) \
	IN("Key Escape", "Escape", KEY, ESCAPE) \
	IN("Key F1", "F1", KEY, F1) \
	IN("Key F2", "F2", KEY, F2) \
	IN("Key F3", "F3", KEY, F3) \
	IN("Key F4", "F4", KEY, F4) \
	IN("Key F5", "F5", KEY, F5) \
	IN("Key F6", "F6", KEY, F6) \
	IN("Key F7", "F7", KEY, F7) \
	IN("Key F8", "F8", KEY, F8) \
	IN("Key F9", "F9", KEY, F9) \
	IN("Key F10", "F10", KEY, F10) \
	IN("Key F11", "F11", KEY, F11) \
	IN("Key F12", "F12", KEY, F12) \
	IN("Key Scroll Lock", "ScrollLock", KEY, SCROLLLOCK) \
	IN("Key Pause", "Pause", KEY, PAUSE) \
	IN("Key Backquote", "Backquote", KEY, GRAVE) \
	IN("Key 1", "Key1", KEY, 1) \
	IN("Key 2", "Key2", KEY, 2) \
	IN("Key 3", "Key3", KEY, 3) \
	IN("Key 4", "Key4", KEY, 4) \
	IN("Key 5", "Key5", KEY, 5) \
	IN("Key 6", "Key6", KEY, 6) \
	IN("Key 7", "Key7", KEY, 7) \
	IN("Key 8", "Key8", KEY, 8) \
	IN("Key 9", "Key9", KEY, 9) \
	IN("Key 0", "Key0", KEY, 0) \
	IN("Key Minus", "Minus", KEY, MINUS) \
	IN("Key Equals", "Equals", KEY, EQUALS) \
	IN("Key Backspace", "Backspace", KEY, BACKSPACE) \
	IN("Key Tab", "Tab", KEY, TAB) \
	IN("Key Q", "KeyQ", KEY, Q) \
	IN("Key W", "KeyW", KEY, W) \
	IN("Key E", "KeyE", KEY, E) \
	IN("Key R", "KeyR", KEY, R) \
	IN("Key T", "KeyT", KEY, T) \
	IN("Key Y", "KeyY", KEY, Y) \
	IN("Key U", "KeyU", KEY, U) \
	IN("Key I", "KeyI", KEY, I) \
	IN("Key O", "KeyO", KEY, O) \
	IN("Key P", "KeyP", KEY, P) \
	IN("Key Left Bracket", "LeftBracket", KEY, LEFTBRACKET) \
	IN("Key Right Bracket", "RightBracket", KEY, RIGHTBRACKET) \
	IN("Key Backslash", "Backslash", KEY, BACKSLASH) \
	IN("Key Caps Lock", "CapsLock", KEY, CAPSLOCK) \
	IN("Key A", "KeyA", KEY, A) \
	IN("Key S", "KeyS", KEY, S) \
	IN("Key D", "KeyD", KEY, D) \
	IN("Key F", "KeyF", KEY, F) \
	IN("Key G", "KeyG", KEY, G) \
	IN("Key H", "KeyH", KEY, H) \
	IN("Key J", "KeyJ", KEY, J) \
	IN("Key K", "KeyK", KEY, K) \
	IN("Key L", "KeyL", KEY, L) \
	IN("Key Semicolon", "Semicolon", KEY, SEMICOLON) \
	IN("Key Quote", "Quote", KEY, APOSTROPHE) \
	IN("Key Enter", "Enter", KEY, RETURN) \
	IN("Key Left Shift", "LeftShift", KEY, LSHIFT) \
	IN("Key Z", "KeyZ", KEY, Z) \
	IN("Key X", "KeyX", KEY, X) \
	IN("Key C", "KeyC", KEY, C) \
	IN("Key V", "KeyV", KEY, V) \
	IN("Key B", "KeyB", KEY, B) \
	IN("Key N", "KeyN", KEY, N) \
	IN("Key M", "KeyM", KEY, M) \
	IN("Key Comma", "Comma", KEY, COMMA) \
	IN("Key Period", "Period", KEY, PERIOD) \
	IN("Key Slash", "Slash", KEY, SLASH) \
	IN("Key Right Shift", "RightShift", KEY, RSHIFT) \
	IN("Key Left Control", "LeftControl", KEY, LCTRL) \
	IN("Key Left Alt", "LeftAlt", KEY, LALT) \
	IN("Key Space", "Space", KEY, SPACE) \
	IN("Key Right Alt", "RightAlt", KEY, RALT) \
	IN("Key Right Control", "RightControl", KEY, RCTRL) \
	IN("Key Insert", "Insert", KEY, INSERT) \
	IN("Key Home", "Home", KEY, HOME) \
	IN("Key Page Up", "PageUp", KEY, PAGEUP) \
	IN("Key Delete", "Delete", KEY, DELETE) \
	IN("Key End", "End", KEY, END) \
	IN("Key Page Down", "PageDown", KEY, PAGEDOWN) \
	IN("Key Up", "Up", KEY, UP) \
	IN("Key Left", "Left", KEY, LEFT) \
	IN("Key Down", "Down", KEY, DOWN) \
	IN("Key Right", "Right", KEY, RIGHT) \
	IN("Key Num Lock", "NumLock", KEY, NUMLOCKCLEAR) \
	IN("Numpad Divide", "KpDivide", KEY, KP_DIVIDE) \
	IN("Numpad Multiply", "KpMultiply", KEY, KP_MULTIPLY) \
	IN("Numpad Subtract", "KpSubtract", KEY, KP_MINUS) \
	IN("Numpad 7", "Kp7", KEY, KP_7) \
	IN("Numpad 8", "Kp8", KEY, KP_8) \
	IN("Numpad 9", "Kp9", KEY, KP_9) \
	IN("Numpad Add", "KpAdd", KEY, KP_PLUS) \
	IN("Numpad 4", "Kp4", KEY, KP_4) \
	IN("Numpad 5", "Kp5", KEY, KP_5) \
	IN("Numpad 6", "Kp6", KEY, KP_6) \
	IN("Numpad 1", "Kp1", KEY, KP_1) \
	IN("Numpad 2", "Kp2", KEY, KP_2) \
	IN("Numpad 3", "Kp3", KEY, KP_3) \
	IN("Numpad Enter", "KpEnter", KEY, KP_ENTER) \
	IN("Numpad 0", "Kp0", KEY, KP_0) \
	IN("Numpad Decimal", "KpDecimal", KEY, KP_PERIOD)

#define CNE_AXES \
	AX("Mouse X", "mx", 32768) \
	AX("Mouse Y", "my", 32768)
