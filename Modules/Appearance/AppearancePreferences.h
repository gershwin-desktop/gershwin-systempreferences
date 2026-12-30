/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#import <AppKit/AppKit.h>
#import "PreferencePanes.h"

@class FontModule, Themes;

/* Joins the panes for the theme and the fonts as tabs, over the settings that
 * belong to neither.  The two remain panes of their own that are shown in a
 * tab instead of the window. */
@interface AppearancePreferences : NSPreferencePane
{
  Themes *themes;
  FontModule *fonts;
  NSTabView *tabView;
  NSButton *blinkCheck;
}
@end
