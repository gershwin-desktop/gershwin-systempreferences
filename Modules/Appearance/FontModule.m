/* (c) Ingolf Jandt, September 2006 
 *
 * Copyright (C) 2010 Free Software Foundation, Inc.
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

#import <AppKit/AppKit.h>
#import "FontModule.h"
#import "AppearanceMetrics.h"

/* Room for a line in a large font. */
static const CGFloat SampleHeight = 64.0;

@implementation FontModule

+ (BOOL)isCompatible { return YES; }

- (NSString *) localized: (NSString *)key
{
  return NSLocalizedStringFromTableInBundle(key, nil, [self bundle], @"");
}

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

- (NSView *) createMainView
{
  const CGFloat pad = METRICS_SPACE_16;
  const CGFloat gap = METRICS_SPACE_8;
  const CGFloat rowHeight = METRICS_TEXT_INPUT_FIELD_HEIGHT;
  const CGFloat width = 592.0;
  const CGFloat height = 340.0;
  NSView *view;
  NSTextField *label, *note;
  NSButton *choose;
  CGFloat labelWidth, buttonWidth, y;

  view = [[[NSView alloc] initWithFrame: NSMakeRect(0, 0, width, height)] autorelease];
  [view setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];

  label = [self labelWithText: [self localized: @"Used for:"]
                         font: METRICS_FONT_SYSTEM_REGULAR_13];
  labelWidth = ceil([[label cell] cellSize].width);
  choose = [[[NSButton alloc] initWithFrame: NSZeroRect] autorelease];
  [choose setButtonType: NSMomentaryPushInButton];
  [choose setBezelStyle: NSRoundedBezelStyle];
  [choose setTitle: [self localized: @"Choose..."]];
  [choose setTarget: self];
  [choose setAction: @selector(setButtonAction:)];
  buttonWidth = MAX(METRICS_BUTTON_MIN_WIDTH, ceil([[choose cell] cellSize].width));

  y = height - pad - rowHeight;
  [label setFrame: NSMakeRect(pad, y + 3, labelWidth, 17)];
  [label setAutoresizingMask: NSViewMinYMargin];
  [view addSubview: label];
  keyPopup = [[[NSPopUpButton alloc] initWithFrame:
    NSMakeRect(pad + labelWidth + gap, y,
               width - 2 * pad - labelWidth - buttonWidth - 2 * gap, rowHeight)
                                         pullsDown: NO] autorelease];
  [keyPopup setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  [keyPopup setTarget: self];
  [keyPopup setAction: @selector(keyPopupAction:)];
  [view addSubview: keyPopup];
  [choose setFrame: NSMakeRect(width - pad - buttonWidth, y, buttonWidth, rowHeight)];
  [choose setAutoresizingMask: NSViewMinXMargin | NSViewMinYMargin];
  [view addSubview: choose];

  y -= pad + SampleHeight;
  previewTextField = [[[NSTextField alloc] initWithFrame:
    NSMakeRect(pad, y, width - 2 * pad, SampleHeight)] autorelease];
  [previewTextField setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  [previewTextField setEditable: NO];
  [previewTextField setBezeled: YES];
  [previewTextField setDrawsBackground: YES];
  [previewTextField setAlignment: NSTextAlignmentCenter];
  [view addSubview: previewTextField];

  /* The toolkit keeps the fonts of an application for as long as it runs. */
  note = [self labelWithText:
    [self localized: @"Applications use a new font the next time they are opened."]
                        font: METRICS_FONT_SYSTEM_REGULAR_11];
  y -= gap + 14;
  [note setFrame: NSMakeRect(pad, y, width - 2 * pad, 14)];
  [note setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  [view addSubview: note];
  return view;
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
  NSEnumerator *titles;
  NSString *title;

  fontKeys = [[NSArray arrayWithObjects: @"NSFont", @"NSLabelFont",
		       @"NSBoldFont",
		       @"NSMenuFont", @"NSMessageFont",
		       @"NSPaletteFont", @"NSTitleBarFont",
		       @"NSToolTipsFont", @"NSControlContentFont", 
		       @"NSUserFont", @"NSUserFixedPitchFont", nil] retain];
  [keyPopup removeAllItems];
  titles = [[NSArray arrayWithObjects:
	    @"Default Font", @"Label Font",
	    @"Bold Font",
	    @"Menu Font", @"Message Font",
	    @"Palette Font", @"Title Bar Font",
	    @"Tool Tip Font", @"Control Content Font",
	    @"User Font", @"User Fixed-Pitch Font", nil] objectEnumerator];
  while ((title = [titles nextObject]) != nil)
    {
      [keyPopup addItemWithTitle: [self localized: title]];
    }
  [keyPopup selectItemAtIndex: 0];

  [self updatePreview];
}

- (void) keyPopupAction: (id)sender
{
  [self updatePreview];
}

- (void) setButtonAction: (id)sender
{
  NSFontManager *fontMgr = [NSFontManager sharedFontManager];
  [fontMgr setSelectedFont: [previewTextField font]  isMultiple:NO];
  [fontMgr orderFrontFontPanel: self];
}

- (void) changeFont: (id) sender
{
  NSFont *newFont;

  newFont = [sender convertFont: [previewTextField font]];

  if (newFont != nil)
    {
      NSString *fontKey;
      NSUserDefaults *defaults;
      NSMutableDictionary *domain; 

      defaults = [NSUserDefaults standardUserDefaults];
      domain =  [[defaults persistentDomainForName: NSGlobalDomain] mutableCopy];
      fontKey  = [fontKeys objectAtIndex: [keyPopup indexOfSelectedItem]];

      [domain setObject:[newFont fontName] 
		 forKey: fontKey];
      [domain setObject: 
		[NSString stringWithFormat: @"%.1f", [newFont pointSize]]
		 forKey: [fontKey stringByAppendingString:@"Size"]];

      [defaults setPersistentDomain: domain forName: NSGlobalDomain];
      [defaults synchronize];
      [domain release];
      [self updatePreview];
    }
}

- (void) updatePreview;
{
  NSDictionary *domain;
  NSString *fontName, *fontKey, *sizeKey, *sizeString;
  float fontSize;

  domain = [[NSUserDefaults standardUserDefaults] 
	     persistentDomainForName: NSGlobalDomain];
  fontKey = [fontKeys objectAtIndex:[keyPopup indexOfSelectedItem]];
  fontName = [domain objectForKey: fontKey];
  if (fontName)
    {
      sizeKey = [fontKey stringByAppendingString:@"Size"];
      sizeString = [domain objectForKey: sizeKey];
      if (sizeString!=nil)
	{
	  fontSize=[sizeString floatValue];
	  [previewTextField setFont: [NSFont fontWithName: fontName 
					     size:fontSize]];
	  [previewTextField setStringValue: 
			      [fontName stringByAppendingFormat:
					  @", %.1f pt",	fontSize]];
	}
      else
	{
	  [previewTextField setFont:[NSFont fontWithName: fontName size:12.0]];
	  [previewTextField setStringValue: fontName];
	}
    }
  else
    {
      [previewTextField setFont:[NSFont systemFontOfSize: -1]];
      [previewTextField setStringValue: [self localized: @"Not set"]];
    }
}

-(void) willUnselect
{
  NSFontPanel *panel = [[NSFontManager sharedFontManager] fontPanel:NO];
  if (panel!=nil)
    {
      [panel close];
    }
}

-(void) dealloc
{
  [fontKeys release];
  [super dealloc];
}
@end
