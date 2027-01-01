/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */
#import <AppKit/AppKit.h>
#import "DesktopBackgroundPreferences.h"
#import "DesktopBackgroundSettings.h"
#import "AppearanceMetrics.h"

/* Workspace reads these keys from its own bundle identifier domain. */
static NSString *const WorkspaceDomain = @"org.gnustep.Workspace";

static const CGFloat PaneWidth = 640.0;
static const CGFloat PaneHeight = 440.0;
static const CGFloat MinimumLabelWidth = 110.0;
static const CGFloat PreviewWidth = 224.0;

@interface DesktopBackgroundMainView : NSView
{
  DesktopBackgroundPreferences *_layoutOwner;
}
- (void)setLayoutOwner:(DesktopBackgroundPreferences *)owner;
@end

@implementation DesktopBackgroundMainView

- (void)setFrameSize:(NSSize)newSize
{
  [super setFrameSize: newSize];
  [_layoutOwner relayoutForSize: newSize];
}

- (void)viewDidMoveToWindow
{
  [super viewDidMoveToWindow];
  if ([self window] && [self superview])
    {
      /* GNUstep sizes the box content a few pixels wider than the pane
       * area and setFrame: bypasses setFrameSize:, so fit and lay out
       * explicitly. */
      [self setFrame: [[self superview] bounds]];
      [_layoutOwner relayoutForSize: [self bounds].size];
    }
}

- (void)setLayoutOwner:(DesktopBackgroundPreferences *)owner
{
  _layoutOwner = owner;
}

@end

@implementation DesktopBackgroundPreferences

+ (BOOL)isCompatible
{
  return YES;
}

/* No nib: the pane is built in code so that the spacing follows
 * AppearanceMetrics.h and survives resizing. */
- (NSString *)mainNibName
{
  return nil;
}

- (NSView *)loadMainView
{
  if (_mainView == nil)
    {
      _mainView = [[self createMainView] retain];
      [self reloadControls];
    }
  return _mainView;
}

- (void)willSelect
{
  [super willSelect];
  [self reloadControls];
  /* Another application may set the background while the pane is shown. */
  [self stopFollowingDefaults];
  [[NSNotificationCenter defaultCenter]
    addObserver: self
       selector: @selector(defaultsDidChange:)
           name: NSUserDefaultsDidChangeNotification
         object: [NSUserDefaults standardUserDefaults]];
}

- (void)willUnselect
{
  [self stopFollowingDefaults];
  /* The color panel must not go on to change a pane that is gone. */
  [colorWell deactivate];
  [super willUnselect];
}

- (void)stopFollowingDefaults
{
  [[NSNotificationCenter defaultCenter]
    removeObserver: self
              name: NSUserDefaultsDidChangeNotification
            object: nil];
}

- (void)defaultsDidChange:(NSNotification *)notification
{
  [self reloadControls];
}

- (void)dealloc
{
  [self stopFollowingDefaults];
  [preview setDelegate: nil];
  [preview release];
  [mainView release];
  [backgroundBox release];
  [colorLabel release];
  [colorWell release];
  [useImageCheck release];
  [imageLabel release];
  [imageField release];
  [chooseButton release];
  [styleLabel release];
  [stylePopUp release];
  [super dealloc];
}

- (NSString *)localized:(NSString *)key
{
  return NSLocalizedStringFromTableInBundle(key, nil, [self bundle], @"");
}

- (NSTextField *)labelWithText:(NSString *)text
{
  NSTextField *label = [[NSTextField alloc] initWithFrame: NSZeroRect];

  [label setStringValue: text];
  [label setBezeled: NO];
  [label setBordered: NO];
  [label setEditable: NO];
  [label setSelectable: NO];
  [label setDrawsBackground: NO];
  [label setAlignment: NSTextAlignmentRight];
  [label setFont: METRICS_FONT_SYSTEM_REGULAR_13];
  return label;
}

- (NSButton *)checkboxWithTitle:(NSString *)title action:(SEL)action
{
  NSButton *button = [[NSButton alloc] initWithFrame: NSZeroRect];

  [button setButtonType: NSSwitchButton];
  [button setTitle: title];
  [button setTarget: self];
  [button setAction: action];
  return button;
}

- (NSPopUpButton *)popUpWithTitles:(NSArray *)titles action:(SEL)action
{
  NSPopUpButton *popUp = [[NSPopUpButton alloc] initWithFrame: NSZeroRect
                                                    pullsDown: NO];
  NSUInteger i;

  for (i = 0; i < [titles count]; i++)
    [popUp addItemWithTitle: [self localized: [titles objectAtIndex: i]]];
  [popUp setTarget: self];
  [popUp setAction: action];
  return popUp;
}

- (NSView *)createMainView
{
  DesktopBackgroundMainView *view;
  NSView *content;

  view = [[DesktopBackgroundMainView alloc]
           initWithFrame: NSMakeRect(0, 0, PaneWidth, PaneHeight)];
  [view setLayoutOwner: self];
  [view setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  mainView = view;

  /* Color, image and its style belong together, so one group box. */
  backgroundBox = [[NSBox alloc] initWithFrame: NSZeroRect];
  [backgroundBox setBoxType: NSBoxPrimary];
  [backgroundBox setBorderType: NSBezelBorder];
  [backgroundBox setTitlePosition: NSAtTop];
  [backgroundBox setTitle: [self localized: @"Desktop Picture"]];
  [view addSubview: backgroundBox];

  colorLabel = [self labelWithText: [self localized: @"Color:"]];
  colorWell = [[NSColorWell alloc] initWithFrame: NSZeroRect];
  [colorWell setTarget: self];
  [colorWell setAction: @selector(colorChanged:)];
  useImageCheck = [self checkboxWithTitle: [self localized: @"Use Picture"]
                                   action: @selector(useImageChanged:)];
  imageLabel = [self labelWithText: [self localized: @"Picture:"]];
  imageField = [self labelWithText: @""];
  [imageField setAlignment: NSTextAlignmentLeft];
  [[imageField cell] setLineBreakMode: NSLineBreakByTruncatingMiddle];
  chooseButton = [[NSButton alloc] initWithFrame: NSZeroRect];
  [chooseButton setButtonType: NSMomentaryPushInButton];
  [chooseButton setBezelStyle: NSRoundedBezelStyle];
  [chooseButton setTitle: [self localized: @"Choose..."]];
  [chooseButton setTarget: self];
  [chooseButton setAction: @selector(chooseImage:)];
  styleLabel = [self labelWithText: [self localized: @"Placement:"]];
  stylePopUp = [self popUpWithTitles:
    [NSArray arrayWithObjects: @"Center", @"Fit", @"Tile", @"Scale", nil]
                              action: @selector(styleChanged:)];

  preview = [[DesktopBackgroundPreview alloc] initWithFrame: NSZeroRect];
  [preview setPrompt: [self localized: @"Drop a picture file here"]];
  [preview setDelegate: self];

  content = [backgroundBox contentView];
  [content addSubview: colorLabel];
  [content addSubview: colorWell];
  [content addSubview: useImageCheck];
  [content addSubview: imageLabel];
  [content addSubview: imageField];
  [content addSubview: chooseButton];
  [content addSubview: styleLabel];
  [content addSubview: stylePopUp];
  [content addSubview: preview];

  [self relayoutForSize: [view bounds].size];
  return view;
}

/* Wide enough for the longest label in the user's language. */
- (CGFloat)labelWidth
{
  CGFloat width = MinimumLabelWidth;

  width = MAX(width, ceil([[colorLabel cell] cellSize].width));
  width = MAX(width, ceil([[imageLabel cell] cellSize].width));
  width = MAX(width, ceil([[styleLabel cell] cellSize].width));
  return width;
}

- (void)relayoutForSize:(NSSize)size
{
  const CGFloat pad = METRICS_SPACE_16;
  const CGFloat checkH = METRICS_RADIO_BUTTON_SIZE;
  const CGFloat popH = METRICS_TEXT_INPUT_FIELD_HEIGHT;
  const CGFloat gap = METRICS_SPACE_8;
  const CGFloat buttonW = MAX(METRICS_BUTTON_MIN_WIDTH,
                              ceil([[chooseButton cell] cellSize].width));
  const NSSize previewSize = [DesktopBackgroundPreview sizeForWidth: PreviewWidth];
  /* title inset + top pad + rows + bottom pad, see gershwin-ui-metrics */
  const CGFloat titleInset = 14.0;
  CGFloat boxH = titleInset + pad + popH + gap + checkH + gap + popH + gap
                 + popH + METRICS_SPACE_16 + previewSize.height + pad;
  CGFloat boxW = size.width - 2 * METRICS_CONTENT_SIDE_MARGIN;
  CGFloat labelW = [self labelWidth];
  CGFloat cw, ch, y, fieldX;

  if (backgroundBox == nil)
    return;

  [backgroundBox setFrame: NSMakeRect(METRICS_CONTENT_SIDE_MARGIN,
                                      size.height - METRICS_CONTENT_TOP_MARGIN - boxH,
                                      boxW, boxH)];
  [backgroundBox setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];

  cw = [[backgroundBox contentView] bounds].size.width;
  ch = [[backgroundBox contentView] bounds].size.height;
  fieldX = pad + labelW + gap;

  y = ch - pad - popH;
  [colorLabel setFrame: NSMakeRect(pad, y + 3, labelW, 17)];
  [colorWell setFrame: NSMakeRect(fieldX, y, 60, popH)];
  y -= gap + checkH;
  [useImageCheck setFrame: NSMakeRect(fieldX, y, cw - fieldX - pad, checkH)];
  y -= gap + popH;
  [imageLabel setFrame: NSMakeRect(pad, y + 3, labelW, 17)];
  [chooseButton setFrame: NSMakeRect(cw - pad - buttonW, y, buttonW, popH)];
  [imageField setFrame: NSMakeRect(fieldX, y + 3,
                                   cw - pad - buttonW - gap - fieldX, 17)];
  y -= gap + popH;
  [styleLabel setFrame: NSMakeRect(pad, y + 3, labelW, 17)];
  [stylePopUp setFrame: NSMakeRect(fieldX, y, cw - fieldX - pad, popH)];
  y -= METRICS_SPACE_16 + previewSize.height;
  [preview setFrame: NSMakeRect(fieldX, y, previewSize.width, previewSize.height)];
}

#pragma mark - defaults

/* A domain of another application is read from its file only once, so a new
 * reader is needed to see what was written since. */
- (NSUserDefaults *)freshDefaults
{
  NSUserDefaults *defaults = [[NSUserDefaults new] autorelease];

  [defaults synchronize];
  return defaults;
}

- (DesktopBackgroundSettings *)currentSettings
{
  return [[[DesktopBackgroundSettings alloc] initWithDomain:
    [[self freshDefaults] persistentDomainForName: WorkspaceDomain]] autorelease];
}

/* Workspace keeps its icon settings in the same "desktopinfo" dictionary,
 * so write back the whole merged dictionary and leave the other domain keys
 * alone. */
- (void)saveSettings:(DesktopBackgroundSettings *)settings
{
  NSUserDefaults *defaults = [self freshDefaults];
  NSMutableDictionary *domain;

  domain = [[[defaults persistentDomainForName: WorkspaceDomain] mutableCopy] autorelease];
  if (domain == nil)
    domain = [NSMutableDictionary dictionary];
  [domain setObject: [settings desktopInfo] forKey: @"desktopinfo"];
  [defaults setPersistentDomain: domain forName: WorkspaceDomain];
  [defaults synchronize];
}

- (NSColor *)colorOfSettings:(DesktopBackgroundSettings *)settings
{
  CGFloat r, g, b, a;

  [settings getRed: &r green: &g blue: &b alpha: &a];
  return [NSColor colorWithCalibratedRed: r green: g blue: b alpha: a];
}

- (void)reloadControls
{
  DesktopBackgroundSettings *settings = [self currentSettings];
  NSString *path = [settings imagePath];
  BOOL useImage = [settings useImage];
  NSColor *color = [self colorOfSettings: settings];

  /* A well in use would hand its color on to the color panel, under the
   * hands of the user. */
  if (![colorWell isActive])
    {
      [colorWell setColor: color];
    }
  [preview showColor: color picture: useImage ? path : nil style: [settings style]];
  [useImageCheck setState: useImage ? NSOnState : NSOffState];
  [imageField setStringValue: path ? path : [self localized: @"None"]];
  [stylePopUp selectItemAtIndex: [settings style]];

  /* Without an image there is nothing to switch on or to style. */
  [useImageCheck setEnabled: path != nil];
  [stylePopUp setEnabled: useImage];
}

#pragma mark - actions

- (void)colorChanged:(id)sender
{
  DesktopBackgroundSettings *settings = [self currentSettings];
  NSColor *color = [[colorWell color]
    colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
  CGFloat r, g, b, a;

  [color getRed: &r green: &g blue: &b alpha: &a];
  [settings setRed: r green: g blue: b alpha: a];
  [self saveSettings: settings];
  [self reloadControls];
}

- (void)useImageChanged:(id)sender
{
  DesktopBackgroundSettings *settings = [self currentSettings];

  [settings setUseImage: ([useImageCheck state] == NSOnState)];
  [self saveSettings: settings];
  [self reloadControls];
}

- (void)chooseImage:(id)sender
{
  NSOpenPanel *panel = [NSOpenPanel openPanel];

  [panel setAllowsMultipleSelection: NO];
  [panel setCanChooseDirectories: NO];
  [panel setAllowedFileTypes: [NSImage imageFileTypes]];
  if ([panel runModal] != NSOKButton)
    return;

  [self usePicture: [[panel URL] path]];
}

- (void)preview:(DesktopBackgroundPreview *)aPreview didReceivePicture:(NSString *)path
{
  [self usePicture: path];
}

- (void)usePicture:(NSString *)path
{
  DesktopBackgroundSettings *settings = [self currentSettings];

  [settings setImagePath: path];
  /* Picking an image is asking to see it. */
  [settings setUseImage: YES];
  [self saveSettings: settings];
  [self reloadControls];
}

- (void)styleChanged:(id)sender
{
  DesktopBackgroundSettings *settings = [self currentSettings];

  [settings setStyle: (DesktopBackgroundStyle)[stylePopUp indexOfSelectedItem]];
  [self saveSettings: settings];
  [self reloadControls];
}

@end
