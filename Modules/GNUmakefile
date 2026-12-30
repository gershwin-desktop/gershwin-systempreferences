RPM_DISABLE_RELOCATABLE=YES

include $(GNUSTEP_MAKEFILES)/common.make
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM

SUBPROJECTS = \
	Appearance \
	DesktopBackground \
        TimeZone \
        Defaults \
	Dock \
	Internet

-include GNUmakefile.preamble

-include GNUmakefile.local

include $(GNUSTEP_MAKEFILES)/aggregate.make

-include GNUmakefile.postamble

# Modifier Keys was a pane of its own before it became a tab of the Keyboard
# pane; an update must not leave the old one beside it.
after-install::
	$(ECHO_NOTHING)rm -rf $(GNUSTEP_BUNDLES)/ModifierKeys.prefPane$(END_ECHO)
