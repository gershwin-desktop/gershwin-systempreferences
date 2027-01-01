/* Themes.h
 *  
 * Copyright (C) 2009-2014 Free Software Foundation, Inc.
 *
 * Author: Riccardo Mottola <rmottola@users.sf.net>
 * Date: October 2009
 *
 * This file is part of the GNUstep Appearance Preference Pane
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 * 
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 * 
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02111 USA.
 */

#import <GNUstepGUI/GSTheme.h>

#import "Themes.h"
#import "AppearanceMetrics.h"

static const CGFloat PreviewSide = 128.0;
static const CGFloat RowHeight = 17.0;
static const CGFloat MinimumLabelWidth = 80.0;

/* Shows which theme is selected behind its icon and name. */
@interface ThemeCell : NSButtonCell
@end

@implementation ThemeCell

- (void) drawWithFrame: (NSRect)frame inView: (NSView *)view
{
  if ([self state] == NSOnState)
    {
      [[NSColor selectedControlColor] set];
      [[NSBezierPath bezierPathWithRoundedRect: frame xRadius: 4.0 yRadius: 4.0] fill];
    }
  [super drawWithFrame: frame inView: view];
}

@end

@interface Themes (Private)
- (NSString *) localized: (NSString *)key;
- (NSView *) createMainView;
- (NSString *) pathOfTheme: (NSString *)name;
- (NSDictionary *) infoOfThemeAtPath: (NSString *)path;
- (NSImage *) imageInThemeAtPath: (NSString *)path names: (NSArray *)names;
- (NSImage *) ownImageNamed: (NSString *)name;
- (void) showDetails: (NSString *)details
             authors: (NSString *)authors
             version: (NSString *)version
             license: (NSString *)license
             preview: (NSImage *)preview;
- (void) selectThemeNamed: (NSString *)name;
@end

@implementation Themes

+ (BOOL)isCompatible {
  return [[NSFileManager defaultManager] fileExistsAtPath: @"/System/Library/Themes"];
}

+ (NSString *)compatibilityReason {
  return @"No theme engine found";
}


- (NSView *) loadMainView
{
  if ([self mainView] == nil)
    {
      [self setMainView: [self createMainView]];
      [self mainViewDidLoad];
    }
  return [self mainView];
}

- (void)mainViewDidLoad
{
  NSButtonCell	*proto;

  proto = [[ThemeCell alloc] init];
  [proto setButtonType: NSOnOffButton];
  [proto setBordered: NO];
  [proto setFont: METRICS_FONT_SYSTEM_REGULAR_11];
  [proto setAlignment: NSCenterTextAlignment];
  [proto setImagePosition: NSImageAbove];
  [proto setSelectable: NO];
  [proto setEditable: NO];

  [matrix setPrototype: proto];
  [proto release];
  [matrix renewRows:1 columns:1];
  [matrix setAutosizesCells: NO];
  [matrix setCellSize: NSMakeSize(72,72)];
  [matrix setIntercellSpacing: NSMakeSize(8,8)];
  [matrix setAutoresizingMask: NSViewNotSizable];
  [matrix setMode: NSRadioModeMatrix];
  [matrix setAction: @selector(changeSelection:)];
  [matrix setTarget: self];

  [self loadThemes:self];
}

/* Another tool may have set another theme since the pane was shown. */
- (void) willSelect
{
  [super willSelect];
  [self selectThemeNamed: [[GSTheme theme] name]];
}

/** standard to implement fot Preference Panes */
-(void) willUnselect
{

}

- (void) changeSelection: (id)sender
{
  NSButtonCell	*cell = [sender selectedCell];
  NSString	*name = [cell title];

  [nameField setStringValue: name];

  /* Read theme metadata directly from the bundle's Info.plist so that we
   * do NOT call [GSTheme loadThemeNamed:].  Loading a theme instantiates
   * its class and injects method overrides (class_addMethod) into live
   * classes — which can crash NSMenu and other shared objects even when
   * the theme is only being previewed, not applied.
   */
  NSString *path = [self pathOfTheme: name];
  NSDictionary *info = [self infoOfThemeAtPath: path];
  NSString *previewName = [info objectForKey: @"GSThemePreview"];
  NSImage *preview = nil;

  if (path == nil)
    {
      /* The default theme has no separate bundle on disk. */
      [self showDetails: [self localized: @"Default GNUstep theme"]
                authors: nil
                version: nil
                license: nil
                preview: [self ownImageNamed: @"gnustep_preview_128"]];
      return;
    }

  if ([previewName length] > 0)
    {
      preview = [self imageInThemeAtPath: path
                                   names: [NSArray arrayWithObject: previewName]];
    }
  [self showDetails: [info objectForKey: @"GSThemeDetails"]
            authors: [[info objectForKey: @"GSThemeAuthors"]
                       componentsJoinedByString: @"\n"]
            version: [info objectForKey: @"GSThemeVersion"]
            license: [info objectForKey: @"GSThemeLicense"]
            preview: preview ? preview : [self ownImageNamed: @"no_preview"]];
}

- (IBAction)save:(id)sender
{
  NSUserDefaults      *defaults;
  NSMutableDictionary *domain;
  NSString            *themeName;

  defaults = [NSUserDefaults standardUserDefaults];
  domain = [NSMutableDictionary dictionaryWithDictionary: [defaults persistentDomainForName: NSGlobalDomain]];
  themeName = [nameField stringValue];

  /* GNUstep is written out rather than removed: the system defaults name
     the desktop's own theme, so without the user's entry the running
     applications and the next login would fall back to that theme. */
  [domain setObject:themeName
             forKey: @"GSTheme"];
  [defaults setPersistentDomain: domain forName: NSGlobalDomain];
  [defaults synchronize];

  /* Without this the applications already running only notice the new theme
     the next time they re-read the defaults by themselves, which is once
     every half minute.  GSTheme listens for this notification and re-reads
     the defaults the moment it arrives. */
  [[NSDistributedNotificationCenter defaultCenter]
    postNotificationName: @"GSThemePreferenceDidChangeNotification"
                  object: nil];
}


- (void) loadThemes: (id)sender
{
  /* Avoid [NSMutableSet set] that confuses GCC 3.3.3. */
  NSMutableSet		*set = AUTORELEASE([NSMutableSet new]);

  unsigned		existing = [[matrix cells] count];
  NSFileManager		*mgr = [NSFileManager defaultManager];
  NSEnumerator		*enumerator;
  NSString		*path;
  NSString		*name;
  NSButtonCell		*cell;
  unsigned		count = 0;

  /* Ensure the first cell contains the default theme.
   * Do NOT call loadThemeNamed: here — that instantiates the theme class
   * and injects method overrides into live classes via class_addMethod,
   * which can corrupt NSMenu and other shared classes even without
   * applying the theme.  Instead, just display the name.
   */
  cell = [matrix cellAtRow: 0 column: count++];
  [cell setImage: [NSImage imageNamed: @"GNUstep"]];
  [cell setTitle: @"GNUstep"];

  /* Go through all the themes in the standard locations and find their names.
   */
  enumerator = [NSSearchPathForDirectoriesInDomains
    (NSAllLibrariesDirectory, NSAllDomainsMask, YES) objectEnumerator];
  while ((path = [enumerator nextObject]) != nil)
    {
      NSEnumerator	*files;
      NSString		*file;

      path = [path stringByAppendingPathComponent: @"Themes"];
      files = [[mgr directoryContentsAtPath: path] objectEnumerator];
      while ((file = [files nextObject]) != nil)
        {
	  NSString	*ext = [file pathExtension];

	  name = [file stringByDeletingPathExtension];
	  if ([ext isEqualToString: @"theme"] == YES
	    && [name isEqualToString: @"GNUstep"] == NO
	    && [[name pathExtension] isEqual: @"backup"] == NO)
	    {
	      [set addObject: name];
	    }
	}
    }

  /* Sort theme names alphabetically and add each to the matrix.
   * Only read the icon from the bundle's Resources without fully loading
   * the theme, so no method overrides are injected.
   */
  NSArray *array = [[set allObjects] sortedArrayUsingSelector:
    @selector(caseInsensitiveCompare:)];
  enumerator = [array objectEnumerator];
  while ((name = [enumerator nextObject]) != nil)
    {
      /* Locate the theme bundle without instantiating the theme class. */
      NSString *themePath = [self pathOfTheme: name];

      if (themePath != nil)
        {
          /* Try to load an icon image from the bundle resources
           * without calling [bundle load] or [GSTheme loadThemeNamed:].
           */
          NSMutableArray *iconNames = [NSMutableArray arrayWithObjects:
            @"icon.tiff", @"icon.png", nil];
          NSString *iconName = [[self infoOfThemeAtPath: themePath]
            objectForKey: @"GSThemeIcon"];
          NSImage *themeIcon;

          if ([iconName length] > 0)
            {
              [iconNames insertObject: iconName atIndex: 0];
            }
          themeIcon = [self imageInThemeAtPath: themePath names: iconNames];

          if (count >= existing)
            {
              [matrix addColumn];
              existing++;
            }
          cell = [matrix cellAtRow: 0 column: count];
          [cell setImage: themeIcon];  /* nil is OK — cell will just have no image */
          [cell setTitle: name];
          count++;
        }
    }

  /* Empty any unused cells.
   */
  while (count < existing)
    {
      cell = [matrix cellAtRow: 0 column: count];
      [cell setImage: nil];
      [cell setTitle: @""];
      count++;
    }

  [matrix sizeToCells];
  [matrix setNeedsDisplay: YES];
}

@end

@implementation Themes (Private)

- (NSString *) localized: (NSString *)key
{
  return NSLocalizedStringFromTableInBundle(key, nil, [self bundle], @"");
}

/* The bundle of a theme, or nil for the default one, which has none. */
- (NSString *) pathOfTheme: (NSString *)name
{
  NSString *file = [name stringByAppendingPathExtension: @"theme"];
  NSEnumerator *libraries = [NSSearchPathForDirectoriesInDomains
    (NSAllLibrariesDirectory, NSAllDomainsMask, YES) objectEnumerator];
  NSString *library;

  while ((library = [libraries nextObject]) != nil)
    {
      NSString *path = [[library stringByAppendingPathComponent: @"Themes"]
                                 stringByAppendingPathComponent: file];
      BOOL isDir = NO;

      if ([[NSFileManager defaultManager] fileExistsAtPath: path isDirectory: &isDir]
        && isDir)
        {
          return path;
        }
    }
  return nil;
}

/* Read as a file: asking the bundle for more would load its code. */
- (NSDictionary *) infoOfThemeAtPath: (NSString *)path
{
  NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
    [path stringByAppendingPathComponent: @"Resources/Info-gnustep.plist"]];

  if (info == nil)
    {
      info = [NSDictionary dictionaryWithContentsOfFile:
        [path stringByAppendingPathComponent: @"Info.plist"]];
    }
  return info;
}

/* The first of the images the theme has, or nil. */
- (NSImage *) imageInThemeAtPath: (NSString *)path names: (NSArray *)names
{
  NSString *resources = [path stringByAppendingPathComponent: @"Resources"];
  NSEnumerator *enumerator = [names objectEnumerator];
  NSString *name;

  while ((name = [enumerator nextObject]) != nil)
    {
      NSString *file = [resources stringByAppendingPathComponent: name];

      if ([[NSFileManager defaultManager] fileExistsAtPath: file])
        {
          return [[[NSImage alloc] initWithContentsOfFile: file] autorelease];
        }
    }
  return nil;
}

- (NSImage *) ownImageNamed: (NSString *)name
{
  NSString *path = [[self bundle] pathForResource: name ofType: @"tiff"];

  return [[[NSImage alloc] initWithContentsOfFile: path] autorelease];
}

- (void) showDetails: (NSString *)details
             authors: (NSString *)authors
             version: (NSString *)version
             license: (NSString *)license
             preview: (NSImage *)preview
{
  NSString *unknown = [self localized: @"Not stated"];

  [detailsView setString: [details length] > 0 ? details : unknown];
  [authorsView setString: [authors length] > 0 ? authors : unknown];
  [versionField setStringValue: [version length] > 0 ? version : unknown];
  [licenseField setStringValue: [license length] > 0 ? license : unknown];
  [previewView setImage: preview];
}

- (void) selectThemeNamed: (NSString *)name
{
  NSUInteger column;

  for (column = 0; column < [[matrix cells] count]; column++)
    {
      if ([[[matrix cellAtRow: 0 column: column] title] isEqualToString: name])
        {
          [matrix selectCellAtRow: 0 column: column];
          [self changeSelection: matrix];
          return;
        }
    }
}

#pragma mark - main view

- (NSTextField *) labelWithText: (NSString *)text font: (NSFont *)font
{
  NSTextField *label = [[[NSTextField alloc] initWithFrame: NSZeroRect] autorelease];

  [label setStringValue: text];
  [label setBezeled: NO];
  [label setBordered: NO];
  [label setEditable: NO];
  [label setSelectable: NO];
  [label setDrawsBackground: NO];
  [label setFont: font];
  return label;
}

/* Text of any length, which scrolls when it is longer than its place. */
- (NSTextView *) addTextWithFrame: (NSRect)frame toView: (NSView *)view
{
  NSScrollView *scroll = [[NSScrollView alloc] initWithFrame: frame];
  NSTextView *text;

  [scroll setBorderType: NSNoBorder];
  [scroll setDrawsBackground: NO];
  [scroll setHasVerticalScroller: YES];
  [scroll setAutohidesScrollers: YES];
  [scroll setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];

  frame.origin = NSZeroPoint;
  frame.size = [scroll contentSize];
  text = [[NSTextView alloc] initWithFrame: frame];
  [text setEditable: NO];
  [text setDrawsBackground: NO];
  [text setFont: METRICS_FONT_SYSTEM_REGULAR_13];
  [text setVerticallyResizable: YES];
  [text setAutoresizingMask: NSViewWidthSizable];
  /* In line with the labels beside it. */
  [text setTextContainerInset: NSZeroSize];
  [[text textContainer] setLineFragmentPadding: 0.0];
  [scroll setDocumentView: text];
  [view addSubview: scroll];
  [text release];
  [scroll release];
  return text;
}

- (NSView *) createMainView
{
  const CGFloat pad = METRICS_SPACE_16;
  const CGFloat gap = METRICS_SPACE_8;
  const CGFloat width = 592.0;
  const CGFloat height = 340.0;
  const CGFloat listHeight = 92.0;
  /* From the top down, the height of each row beside the preview. */
  const CGFloat rowHeights[] = { 2 * RowHeight, 4 * RowHeight, RowHeight, RowHeight };
  NSString *const rows[] = { @"Description:", @"Authors:", @"Version:", @"License:" };
  NSTextField *labels[4];
  NSView *view;
  NSScrollView *list;
  NSButton *use;
  CGFloat labelWidth = MinimumLabelWidth;
  CGFloat x, y, fieldX;
  int i;

  view = [[[NSView alloc] initWithFrame: NSMakeRect(0, 0, width, height)] autorelease];
  [view setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];

  y = height - pad - listHeight;
  list = [[NSScrollView alloc] initWithFrame:
    NSMakeRect(pad, y, width - 2 * pad, listHeight)];
  [list setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  [list setBorderType: NSBezelBorder];
  [list setHasHorizontalScroller: YES];
  [list setAutohidesScrollers: YES];
  [list setBackgroundColor: [NSColor controlBackgroundColor]];
  matrix = [[NSMatrix alloc] initWithFrame: NSMakeRect(0, 0, 72, 72)];
  [list setDocumentView: matrix];
  [matrix release];
  [view addSubview: list];
  [list release];

  y -= pad;
  previewView = [[NSImageView alloc] initWithFrame:
    NSMakeRect(pad, y - PreviewSide, PreviewSide, PreviewSide)];
  [previewView setAutoresizingMask: NSViewMinYMargin];
  [previewView setImageScaling: NSImageScaleProportionallyDown];
  [view addSubview: previewView];
  [previewView release];

  for (i = 0; i < 4; i++)
    {
      labels[i] = [self labelWithText: [self localized: rows[i]]
                                 font: METRICS_FONT_SYSTEM_REGULAR_13];
      [labels[i] setAlignment: NSTextAlignmentRight];
      labelWidth = MAX(labelWidth, ceil([[labels[i] cell] cellSize].width));
    }

  x = pad + PreviewSide + pad;
  fieldX = x + labelWidth + gap;
  y -= RowHeight;
  nameField = [self labelWithText: @"" font: METRICS_FONT_SYSTEM_BOLD_13];
  [nameField setFrame: NSMakeRect(fieldX, y, width - fieldX - pad, RowHeight)];
  [nameField setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  [view addSubview: nameField];

  for (i = 0; i < 4; i++)
    {
      NSRect frame;

      y -= gap;
      [labels[i] setFrame: NSMakeRect(x, y - RowHeight, labelWidth, RowHeight)];
      [labels[i] setAutoresizingMask: NSViewMinYMargin];
      [view addSubview: labels[i]];

      y -= rowHeights[i];
      frame = NSMakeRect(fieldX, y, width - fieldX - pad, rowHeights[i]);
      if (i < 2)
        {
          NSTextView *text = [self addTextWithFrame: frame toView: view];

          if (i == 0)
            {
              detailsView = text;
            }
          else
            {
              authorsView = text;
            }
        }
      else
        {
          NSTextField *field = [self labelWithText: @""
                                              font: METRICS_FONT_SYSTEM_REGULAR_13];

          [field setFrame: frame];
          [field setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
          [view addSubview: field];
          if (i == 2)
            {
              versionField = field;
            }
          else
            {
              licenseField = field;
            }
        }
    }

  use = [[NSButton alloc] initWithFrame: NSZeroRect];
  [use setButtonType: NSMomentaryPushInButton];
  [use setBezelStyle: NSRoundedBezelStyle];
  [use setTitle: [self localized: @"Use Theme"]];
  [use setTarget: self];
  [use setAction: @selector(save:)];
  x = MAX(METRICS_BUTTON_MIN_WIDTH, ceil([[use cell] cellSize].width));
  [use setFrame: NSMakeRect(width - pad - x, pad, x, METRICS_BUTTON_HEIGHT)];
  [use setAutoresizingMask: NSViewMinXMargin | NSViewMaxYMargin];
  [view addSubview: use];
  [use release];

  return view;
}

@end
