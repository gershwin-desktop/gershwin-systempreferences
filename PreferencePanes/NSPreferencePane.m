/* NSPreferencePane.m
 *
 * Copyright (C) 2005-2010 Free Software Foundation, Inc.
 *
 * Author: Enrico Sersale <enrico@imago.ro>
 * Date: December 2005
 *
 * This file is part of the GNUstep PreferencePanes framework
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation; either version 2.1 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02111 USA.
 */

#include <AppKit/AppKit.h>
#include "NSPreferencePane.h"

/* The text a pane's nib was made with is English; after loading, each
   title, label and tooltip that has an entry in the pane's
   Localizable.strings for the user's language is replaced by it.  Only
   for a pane that asks for it with GSPrefPaneLocalizesMainView = YES in
   its Info.plist, so that a pane which localizes itself is left alone. */
static NSString *PPLocalized(NSBundle *bundle, NSString *s)
{
  if ([s length] == 0)
    {
      return s;
    }
  return [bundle localizedStringForKey: s value: s table: nil];
}

static void PPLocalizeCell(NSBundle *bundle, NSCell *cell)
{
  if ([cell isKindOfClass: [NSButtonCell class]])
    {
      NSButtonCell *b = (NSButtonCell *)cell;
      [b setTitle: PPLocalized(bundle, [b title])];
      if ([[b alternateTitle] length] > 0)
        {
          [b setAlternateTitle: PPLocalized(bundle, [b alternateTitle])];
        }
    }
  else if ([cell isKindOfClass: [NSTextFieldCell class]]
           && ![cell isEditable] && [cell type] == NSTextCellType)
    {
      [cell setStringValue: PPLocalized(bundle, [cell stringValue])];
    }
}

static void PPLocalizeView(NSBundle *bundle, NSView *view)
{
  NSEnumerator *e;
  id sub;

  if ([[view toolTip] length] > 0)
    {
      [view setToolTip: PPLocalized(bundle, [view toolTip])];
    }

  if ([view isKindOfClass: [NSPopUpButton class]])
    {
      NSPopUpButton *p = (NSPopUpButton *)view;
      NSInteger i;

      for (i = 0; i < [p numberOfItems]; i++)
        {
          [[p itemAtIndex: i] setTitle: PPLocalized(bundle, [[p itemAtIndex: i] title])];
        }
      [p synchronizeTitleAndSelectedItem];
    }
  else if ([view isKindOfClass: [NSMatrix class]])
    {
      e = [[(NSMatrix *)view cells] objectEnumerator];
      while ((sub = [e nextObject]) != nil)
        {
          PPLocalizeCell(bundle, sub);
        }
    }
  else if ([view isKindOfClass: [NSControl class]])
    {
      if ([(NSControl *)view cell] != nil)
        {
          PPLocalizeCell(bundle, [(NSControl *)view cell]);
        }
    }
  else if ([view isKindOfClass: [NSBox class]])
    {
      [(NSBox *)view setTitle: PPLocalized(bundle, [(NSBox *)view title])];
    }
  else if ([view isKindOfClass: [NSTabView class]])
    {
      e = [[(NSTabView *)view tabViewItems] objectEnumerator];
      while ((sub = [e nextObject]) != nil)
        {
          [sub setLabel: PPLocalized(bundle, [sub label])];
          PPLocalizeView(bundle, [sub view]);
        }
    }

  if ([view isKindOfClass: [NSTableView class]])
    {
      e = [[(NSTableView *)view tableColumns] objectEnumerator];
      while ((sub = [e nextObject]) != nil)
        {
          NSCell *h = [sub headerCell];
          [h setStringValue: PPLocalized(bundle, [h stringValue])];
        }
    }

  e = [[view subviews] objectEnumerator];
  while ((sub = [e nextObject]) != nil)
    {
      PPLocalizeView(bundle, sub);
    }
}

@implementation NSPreferencePane

- (void) dealloc
{
  TEST_RELEASE (_bundle);
  TEST_RELEASE (_mainView);
  [super dealloc];
}

- (NSUInteger) hash
{
  return [[_bundle bundleIdentifier] hash];
}

- (BOOL) isEqual: (id)other
{
  if (other == self)
    {
      return YES;
    }
  if ([other isKindOfClass: [NSPreferencePane class]])
    {
      return [[_bundle bundleIdentifier]
	isEqual: [[other bundle] bundleIdentifier]];
    }
  return NO;
}
//
// Initializing the preference pane
//
- (id) initWithBundle: (NSBundle *)bundle
{
  self = [super init];

  if (self)
    {
      if ([bundle bundleIdentifier] != nil)
        {
	  ASSIGN (_bundle, bundle);
	}
      else
	{
	  DESTROY(self);
	}
    }

  return self;
}

//
// Obtaining the preference pane bundle
//
- (NSBundle *) bundle
{
  return _bundle;
}

//
// Setting up the main view
//
- (NSView *) assignMainView
{
  NSView *view = [self mainView];

  if (view == nil)
    {
      if (_window == nil)
	{
	  [NSException raise: NSInternalInconsistencyException
	    format: @"The \"_window\" outlet doesn't exist in the nib!"];
	  return nil;
	}

      view = [_window contentView];
      [self setMainView: view];
      [view removeFromSuperview];

      if (_firstKeyView == nil)
	{
	  [self setFirstKeyView: view];
	}
      if (_initialKeyView == nil)
	{
	  [self setInitialKeyView: view];
	}
      if (_lastKeyView == nil)
	{
	  [self setLastKeyView: view];
	}

      DESTROY (_window);
    }

  return view;
}

- (NSView *) loadMainView
{
  NSView *view = [self mainView];

  if (view == nil)
    {
      if ([NSBundle loadNibNamed: [self mainNibName] owner: self] == NO)
	{
	  return nil;
	}

      view = [self assignMainView];
      if ([[[_bundle infoDictionary] objectForKey: @"GSPrefPaneLocalizesMainView"] boolValue])
        {
          PPLocalizeView(_bundle, view);
        }
      [self mainViewDidLoad];
    }

  return view;
}

- (NSString *) mainNibName
{
  NSString *name = [[_bundle infoDictionary] objectForKey: @"NSMainNibFile"];

  if (name)
    {
      name = [name stringByDeletingPathExtension];
    }

  return ((name != nil) ? name : (NSString *)@"Main");
}

- (NSView *) mainView
{
  return _mainView;
}

- (void) mainViewDidLoad
{
  /*
    Override this method to initialize the main view
    with the current preference settings.
  */
}

- (void) setMainView:(NSView *)view
{
  ASSIGN (_mainView, view);
}

//
// Handling keyboard focus
//
- (NSView *) firstKeyView
{
  return _firstKeyView;
}

- (NSView *) initialKeyView
{
  return _initialKeyView;
}

- (NSView *) lastKeyView
{
  return _lastKeyView;
}

- (void) setFirstKeyView: (NSView *)view
{
  _firstKeyView = view;
}

- (void) setInitialKeyView: (NSView *)view
{
  _initialKeyView = view;
}

- (void) setLastKeyView: (NSView *)view
{
  _lastKeyView = view;
}

- (BOOL) autoSaveTextFields
{
  return YES;
}

//
// Handling preference pane selection
//
- (BOOL) isSelected
{
  return (_mainView && [_mainView superview]);
}

- (void) didSelect
{
}

- (void) willSelect
{
}

- (void) didUnselect
{
}

- (void) replyToShouldUnselect: (BOOL)shouldUnselect
{
  NSString *notifName;

  if (shouldUnselect)
    {
      notifName = @"NSPreferencePaneDoUnselectNotification";
    }
  else
    {
      notifName = @"NSPreferencePaneCancelUnselectNotification";
    }

  [[NSNotificationCenter defaultCenter] postNotificationName: notifName
                                                      object: self];
}

- (NSPreferencePaneUnselectReply) shouldUnselect
{
  return NSUnselectNow;
}

- (void) willUnselect
{
}

//
// Help Menu support
//
- (void) updateHelpMenuWithArray: (NSArray *)arrayOfMenuItems
{
}

@end


@implementation NSPreferencePane (GNUstepExtensions)

- (NSString *) iconLabel
{
  NSString *label = [[_bundle infoDictionary] objectForKey: @"NSPrefPaneIconLabel"];

  /* The name in the user's language, from the pane's InfoPlist.strings. */
  if ([label length] == 0)
    {
      return label;
    }
  return [_bundle localizedStringForKey: @"NSPrefPaneIconLabel" value: label table: @"InfoPlist"];
}

- (NSComparisonResult) comparePane:(id)other
{
  return [[self iconLabel] compare: [other iconLabel]];
}

@end


