// Path of Building engine host: one Lua state, no window. Compiles natively (tests) and to WebAssembly (the app).
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <time.h>
#include <zlib.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#define API EMSCRIPTEN_KEEPALIVE
#else
#define API
#endif

int luaopen_utf8(lua_State *L); // luautf8

static lua_State *L;
static char *result;

static int l_inflate(lua_State *S) {
	size_t n; const char *in = luaL_checklstring(S, 1, &n);
	z_stream z; memset(&z, 0, sizeof z);
	if (inflateInit2(&z, 47) != Z_OK) return luaL_error(S, "inflateInit failed"); // 47: zlib or gzip header
	luaL_Buffer b; luaL_buffinit(S, &b);
	z.next_in = (Bytef *)in; z.avail_in = n;
	int r;
	do {
		char *p = luaL_prepbuffsize(&b, 65536);
		z.next_out = (Bytef *)p; z.avail_out = 65536;
		r = inflate(&z, Z_NO_FLUSH);
		luaL_addsize(&b, 65536 - z.avail_out);
	} while (r == Z_OK);
	inflateEnd(&z);
	if (r != Z_STREAM_END) { lua_pushnil(S); return 1; }
	luaL_pushresult(&b);
	return 1;
}

static int l_deflate(lua_State *S) {
	size_t n; const char *in = luaL_checklstring(S, 1, &n);
	uLongf cap = compressBound(n);
	char *out = malloc(cap);
	int r = compress2((Bytef *)out, &cap, (const Bytef *)in, n, 9);
	if (r == Z_OK) lua_pushlstring(S, out, cap); else lua_pushnil(S);
	free(out);
	return 1;
}

static int traceback(lua_State *S) {
	luaL_traceback(S, S, luaL_tolstring(S, 1, NULL), 1);
	return 1;
}

static int protected(int nargs) { // calls the function under nargs args; leaves one string on the stack
	int base = lua_gettop(L) - nargs;
	lua_pushcfunction(L, traceback);
	lua_insert(L, base);
	int r = lua_pcall(L, nargs, 1, base);
	lua_remove(L, base);
	return r;
}

static char *keep(void) { // copies the top of the stack out of Lua's hands
	size_t n; const char *s = luaL_tolstring(L, -1, &n);
	free(result);
	result = malloc(n + 1);
	memcpy(result, s, n + 1);
	lua_settop(L, 0);
	return result;
}

// Runs a Lua file (prelude.lua). Returns "" when it worked, else the error text.
API char *engine_boot(const char *file) {
	L = luaL_newstate();
	luaL_openlibs(L);
	luaL_requiref(L, "lua-utf8", luaopen_utf8, 0);
	lua_settop(L, 0);
	lua_register(L, "Inflate", l_inflate);
	lua_register(L, "Deflate", l_deflate);
	if (luaL_loadfile(L, file) != LUA_OK) return keep();
	if (protected(0) != LUA_OK) return keep();
	lua_settop(L, 0);
	lua_pushliteral(L, "");
	return keep();
}

// Calls the global ENGINE(json) and returns its JSON answer. Errors come back as {"error": ...} from Lua itself.
API char *engine_call(const char *json) {
	lua_getglobal(L, "ENGINE");
	lua_pushstring(L, json);
	protected(1);
	return keep();
}

#ifndef __EMSCRIPTEN__
// engine-native <prelude.lua>   then one JSON request per line on stdin (run it inside PoB's src folder)
// engine-native --check         reads file names on stdin and reports those this Lua can't compile
int main(int argc, char **argv) {
	if (argc < 2) return 2;
	if (!strcmp(argv[1], "--check")) {
		char name[4096]; int bad = 0;
		lua_State *S = luaL_newstate();
		while (fgets(name, sizeof name, stdin)) {
			name[strcspn(name, "\n")] = 0;
			if (*name && luaL_loadfile(S, name) != LUA_OK) { puts(lua_tostring(S, -1)); bad = 1; }
			lua_settop(S, 0);
		}
		return bad;
	}
	const char *err = engine_boot(argv[1]);
	if (*err) { fprintf(stderr, "%s\n", err); return 1; }
	static char *line; size_t cap = 0; ssize_t n;
	while ((n = getline(&line, &cap, stdin)) > 0) {
		if (line[n - 1] == '\n') line[n - 1] = 0;
		struct timespec a, b; clock_gettime(CLOCK_MONOTONIC, &a);
		puts(engine_call(line)); fflush(stdout);
		clock_gettime(CLOCK_MONOTONIC, &b);
		fprintf(stderr, "%.0f ms\n", (b.tv_sec - a.tv_sec) * 1e3 + (b.tv_nsec - a.tv_nsec) / 1e6);
	}
}
#endif
