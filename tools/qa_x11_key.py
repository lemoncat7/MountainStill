import ctypes,sys,time
x=ctypes.CDLL("libX11.so.6");t=ctypes.CDLL("libXtst.so.6")
x.XOpenDisplay.argtypes=[ctypes.c_char_p];x.XOpenDisplay.restype=ctypes.c_void_p
x.XSetInputFocus.argtypes=[ctypes.c_void_p,ctypes.c_ulong,ctypes.c_int,ctypes.c_ulong]
x.XStringToKeysym.argtypes=[ctypes.c_char_p];x.XStringToKeysym.restype=ctypes.c_ulong
x.XKeysymToKeycode.argtypes=[ctypes.c_void_p,ctypes.c_ulong];x.XKeysymToKeycode.restype=ctypes.c_uint
x.XFlush.argtypes=[ctypes.c_void_p];x.XCloseDisplay.argtypes=[ctypes.c_void_p]
t.XTestFakeKeyEvent.argtypes=[ctypes.c_void_p,ctypes.c_uint,ctypes.c_int,ctypes.c_ulong]
d=x.XOpenDisplay(None);assert d
x.XSetInputFocus(d,int(sys.argv[1]),2,0)
k=x.XKeysymToKeycode(d,x.XStringToKeysym(sys.argv[2].encode()));assert k
for down in [1,0]:t.XTestFakeKeyEvent(d,k,down,0);x.XFlush(d);time.sleep(.05)
x.XCloseDisplay(d)
