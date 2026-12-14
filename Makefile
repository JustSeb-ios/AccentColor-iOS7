TARGET = iphone:clang:9.3:7.0
ARCHS = armv7
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AccentColor
AccentColor_FILES = Tweak.xm
AccentColor_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics
AccentColor_CFLAGS = -fobjc-arc
# libgcc_s.1 y libc++abi aportan los simbolos de excepciones que usa armv7.
AccentColor_LDFLAGS = -lgcc_s.1 -lc++abi
# Desactiva clang modules: con el SDK de iOS en Linux falla "could not build module 'Darwin'".
AccentColor_USE_MODULES = 0

include $(THEOS_MAKE_PATH)/tweak.mk
