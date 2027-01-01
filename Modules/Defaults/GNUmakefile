RPM_DISABLE_RELOCATABLE=YES

include $(GNUSTEP_MAKEFILES)/common.make
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM

BUNDLE_NAME = Defaults
BUNDLE_EXTENSION = .prefPane

Defaults_HAS_RESOURCE_BUNDLE = yes

OBJCFLAGS += -Wall

Defaults_OBJC_FILES = Defaults.m 

Defaults_PRINCIPAL_CLASS = Defaults

Defaults_RESOURCE_FILES = \
Defaults.tiff \
Resources/English.lproj \
Resources/Japanese.lproj 

Defaults_LANGUAGES = \
Resources/English

ifeq ($(findstring darwin, $(GNUSTEP_TARGET_OS)), darwin)
  ADDITIONAL_GUI_LIBS += -lGSPreferencePanes
else
  ADDITIONAL_GUI_LIBS += -lPreferencePanes
endif

include $(GNUSTEP_MAKEFILES)/bundle.make

-include GNUmakefile.preamble
-include GNUmakefile.postamble


