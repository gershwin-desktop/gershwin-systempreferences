/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#import "AppearancePreferences.h"
#import "AppearanceMetrics.h"
#import "FontModule.h"
#import "Themes.h"

/* Read by the menus of every application; on unless stored otherwise. */
static NSString *const KeyBlink = @"EauMenuItemBlink";

static const CGFloat PaneWidth = 640.0;
static const CGFloat PaneHeight = 440.0;

@implementation AppearancePreferences

+ (BOOL)isCompatible
{
  return YES;
}

- (id)initWithBundle:(NSBundle *)bundle
{
  self = [super initWithBundle: bundle];
  if (self)
    {
      themes = [[Themes alloc] initWithBundle: bundle];
      fonts = [[FontModule alloc] initWithBundle: bundle];
    }
  return self;
}

- (void)dealloc
{
  [themes release];
  [fonts release];
  [tabView release];
  [blinkCheck release];
  [super dealloc];
}

- (NSString *)localized:(NSString *)key
{
  return NSLocalizedStringFromTableInBundle(key, nil, [self bundle], @"");
}

- (void)addTabForPane:(NSPreferencePane *)pane label:(NSString *)label
{
  NSTabViewItem *item = [[NSTabViewItem alloc] initWithIdentifier: label];

  [item setLabel: [self localized: label]];
  [item setView: [pane loadMainView]];
  [tabView addTabViewItem: item];
  [item release];
}

/* No nib: the pane is built in code so that the spacing follows
 * AppearanceMetrics.h and survives resizing. */
- (NSView *)loadMainView
{
  const CGFloat width = PaneWidth - 2 * METRICS_CONTENT_SIDE_MARGIN;
  const CGFloat tabBottom = METRICS_CONTENT_BOTTOM_MARGIN + METRICS_RADIO_BUTTON_SIZE
                            + METRICS_SPACE_16;
  NSView *view = [self mainView];

  if (view != nil)
    {
      return view;
    }
  view = [[[NSView alloc] initWithFrame: NSMakeRect(0, 0, PaneWidth, PaneHeight)] autorelease];
  [view setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];

  tabView = [[NSTabView alloc] initWithFrame:
    NSMakeRect(METRICS_CONTENT_SIDE_MARGIN, tabBottom, width,
               PaneHeight - METRICS_CONTENT_TOP_MARGIN - tabBottom)];
  [tabView setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [self addTabForPane: themes label: @"Theme"];
  [self addTabForPane: fonts label: @"Fonts"];
  [view addSubview: tabView];

  blinkCheck = [[NSButton alloc] initWithFrame:
    NSMakeRect(METRICS_CONTENT_SIDE_MARGIN, METRICS_CONTENT_BOTTOM_MARGIN,
               width, METRICS_RADIO_BUTTON_SIZE)];
  [blinkCheck setAutoresizingMask: NSViewWidthSizable | NSViewMaxYMargin];
  [blinkCheck setButtonType: NSSwitchButton];
  [blinkCheck setTitle: [self localized: @"Blink menu items when chosen"]];
  [blinkCheck setTarget: self];
  [blinkCheck setAction: @selector(blinkChanged:)];
  [view addSubview: blinkCheck];

  [self setMainView: view];
  return view;
}

- (void)willSelect
{
  NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
  id blink;

  [super willSelect];
  [defaults synchronize];
  blink = [[defaults persistentDomainForName: NSGlobalDomain] objectForKey: KeyBlink];
  [blinkCheck setState: (blink == nil || [blink boolValue]) ? NSOnState : NSOffState];
  [themes willSelect];
  [fonts willSelect];
}

- (void)willUnselect
{
  [themes willUnselect];
  [fonts willUnselect];
  [super willUnselect];
}

/* The font panel talks to the pane that is shown. */
- (void)changeFont:(id)sender
{
  [fonts changeFont: sender];
}

- (void)blinkChanged:(id)sender
{
  NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
  NSMutableDictionary *global = [NSMutableDictionary dictionaryWithDictionary:
    [defaults persistentDomainForName: NSGlobalDomain]];

  [global setObject: [NSNumber numberWithBool: [blinkCheck state] == NSOnState]
             forKey: KeyBlink];
  [defaults setPersistentDomain: global forName: NSGlobalDomain];
  [defaults synchronize];
}

@end
