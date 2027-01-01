"""Garde la fenêtre d'essai visible au-dessus des autres, sans prendre le clavier : cachée, macOS met ses animations en pause et les essais mentent."""
FLOTTER = """const { ctypes } = ChromeUtils.importESModule("resource://gre/modules/ctypes.sys.mjs"), o = ctypes.open("/usr/lib/libobjc.A.dylib"), id = ctypes.voidptr_t, t = ctypes.char.ptr, A = ctypes.default_abi;
const c = o.declare("objc_getClass", A, id, t), s = o.declare("sel_registerName", A, id, t), e = (r, ...a) => o.declare("objc_msgSend", A, r, id, id, ...a), L = e(id)(e(id)(c("NSApplication"), s("sharedApplication")), s("windows")), n = e(ctypes.unsigned_long)(L, s("count"));
for (let i = 0; i < n; i++) { const w = e(id, ctypes.unsigned_long)(L, s("objectAtIndex:"), i); if (e(ctypes.bool)(w, s("isVisible"))) { e(ctypes.void_t, ctypes.long)(w, s("setLevel:"), 3); e(ctypes.void_t)(w, s("orderFrontRegardless")); } }
o.close(); await new Promise(r => setTimeout(r, 500)); return [window.isFullyOccluded, document.hidden];"""
