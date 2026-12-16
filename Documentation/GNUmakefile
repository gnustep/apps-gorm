PACKAGE_NAME = gorm
ifeq ($(GNUSTEP_MAKEFILES),)
GNUSTEP_MAKEFILES := $(shell gnustep-config --variable=GNUSTEP_MAKEFILES)
endif
include $(GNUSTEP_MAKEFILES)/common.make

include ../Version

# Manuals and API references
DOCUMENT_NAME = Gorm InterfaceBuilder GormCore GormObjCHeaderParser

# Use the standard autogsdoc pipeline for styling, indexes and installation.
API_PROJECTS = InterfaceBuilder GormCore GormObjCHeaderParser
$(foreach project,$(API_PROJECTS),$(eval $(project)_AGSDOC_FILES = \
  $(project).gsdoc $(wildcard ../$(project)/*.h)))
$(foreach project,$(API_PROJECTS),$(eval $(project)_AGSDOC_FLAGS = \
  -MakeFrames NO -DocumentInstanceVariables NO \
  -HeaderDirectory ../$(project) -SourceDirectory ../$(project) \
  -Declared $(project) -IndexFile $(project) -Up $(project)))

DOCUMENT_TEXT_NAME = README NEWS INSTALL ANNOUNCE

MAN1_PAGES = gorm.1 gormtool.1
MAN1DIR = $(GNUSTEP_DOC_MAN)/man1
MKDIR_P ?= mkdir -p

all::

install:: install-man1

uninstall:: uninstall-man1

install-man1: $(MAN1_PAGES)
	$(MKDIR_P) $(MAN1DIR)
	$(INSTALL_DATA) $(MAN1_PAGES) $(MAN1DIR)

uninstall-man1:
	$(RM) -f $(addprefix $(MAN1DIR)/,$(MAN1_PAGES))

# The texinfo source files to be used
Gorm_TEXI_FILES = install.texi news.texi Gorm.texi announce.texi

ANNOUNCE_TEXI_FILES = version.texi
ANNOUNCE_TEXT_MAIN = announce.texi

README_TEXI_FILES = version.texi
README_TEXT_MAIN = readme.texi

INSTALL_TEXI_FILES = version.texi
INSTALL_TEXT_MAIN = install.texi

NEWS_TEXI_FILES = version.texi
NEWS_TEXT_MAIN = news.texi

-include Makefile.preamble

-include GNUmakefile.local

include $(GNUSTEP_MAKEFILES)/documentation.make

-include Makefile.postamble
