ifeq ($(GNUSTEP_MAKEFILES),)
GNUSTEP_MAKEFILES := $(shell gnustep-config --variable=GNUSTEP_MAKEFILES)
endif
include $(GNUSTEP_MAKEFILES)/common.make
TOOL_NAME = outletCollectionRuntime
outletCollectionRuntime_OBJC_FILES = outletCollectionRuntime.m
outletCollectionRuntime_TOOL_LIBS = -lgnustep-gui
include $(GNUSTEP_MAKEFILES)/tool.make
