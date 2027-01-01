RPM_DISABLE_RELOCATABLE=YES

include $(GNUSTEP_MAKEFILES)/common.make
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM

BUNDLE_NAME = Appearance
BUNDLE_EXTENSION = .prefPane

Appearance_HAS_RESOURCE_BUNDLE = yes

OBJCFLAGS += -Wall

Appearance_OBJC_FILES = AppearancePreferences.m Themes.m FontModule.m

Appearance_PRINCIPAL_CLASS = AppearancePreferences

Appearance_RESOURCE_FILES = \
Appearance.tiff \
gnustep_preview_128.tiff \
no_preview.tiff \
Resources/English.lproj \
Resources/Japanese.lproj 

Appearance_LANGUAGES = \
Resources/English

ifeq ($(findstring darwin, $(GNUSTEP_TARGET_OS)), darwin)
  ADDITIONAL_GUI_LIBS += -lGSPreferencePanes
else
  ADDITIONAL_GUI_LIBS += -lPreferencePanes
endif

include $(GNUSTEP_MAKEFILES)/bundle.make

-include GNUmakefile.preamble
-include GNUmakefile.postamble


