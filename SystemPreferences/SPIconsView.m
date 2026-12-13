#include <AppKit/AppKit.h>
#include <math.h>
#include "SPIconsView.h"
#include "SPIcon.h"

/* The width of an icon's cell. A language whose labels need more room (a
   Japanese label has no spaces to break at) sets "SPIconCellWidth" in its
   Localizable.strings; others keep 56. */
static CGFloat SPIconCellWidth(void)
{
  static CGFloat width = 0;

  if (width == 0) {
    width = [[[NSBundle mainBundle] localizedStringForKey: @"SPIconCellWidth"
                                                    value: @"56"
                                                    table: nil] floatValue];
    width = MAX(width, 56);
  }
  return width;
}
#define ICONW SPIconCellWidth()
#define ICONH 52
#define CONTENT_MARGIN 12
// Side margin matches METRICS_CONTENT_SIDE_MARGIN (24) used by the panes,
// so the start page aligns with the preference panes at the window edges.
#define SIDE_MARGIN 24
// TOP_MARGIN controls the top whitespace before the first header/separator. Set so
#define TOP_MARGIN 0
#define HEADER_HEIGHT 14
#define HEADER_ICON_GAP 6
#define CATEGORY_SPACING 6
#define ICON_HORIZONTAL_SPACING 18
#define ICON_VERTICAL_SPACING 4

static NSArray<NSString *> *preferredCategoryOrder(void)
{
  static NSArray<NSString *> *order = nil;
  if (order == nil) {
    order = [[NSArray alloc] initWithObjects:
      @"Personal",
      @"Hardware",
      @"Network",
      @"System",
      @"Other",
      nil];
  }
  return order;
}

@interface SPIconsView ()
{
  NSMutableArray *separatorsY;
  BOOL isTiling;
}
- (NSMutableArray *)mutableArrayForCategory:(NSString *)category
                                  dictionary:(NSMutableDictionary *)dict
                                       create:(BOOL)create;
- (NSArray<NSString *> *)orderedVisibleCategoryNames;
- (NSTextField *)headerForCategory:(NSString *)category;
@end

@implementation SPIconsView

- (void)dealloc
{
  RELEASE(allIconsByCategory);
  RELEASE(visibleIconsByCategory);
  RELEASE(categoryHeaders);
  RELEASE(separatorsY);
  [super dealloc];
}

- (id)initWithFrame:(NSRect)frameRect
{
  self = [super initWithFrame: frameRect];

  if (self) {
    allIconsByCategory = [NSMutableDictionary new];
    visibleIconsByCategory = [NSMutableDictionary new];
    categoryHeaders = [NSMutableDictionary new];
    separatorsY = [NSMutableArray new];
    isTiling = NO;
  }

  return self;
}

- (NSMutableArray *)mutableArrayForCategory:(NSString *)category
                                  dictionary:(NSMutableDictionary *)dict
                                       create:(BOOL)create
{
  NSMutableArray *array = [dict objectForKey: category];

  if (array == nil && create) {
    array = [NSMutableArray new];
    [dict setObject: array forKey: category];
    [array release];
  }

  return array;
}

- (void)addIcon:(SPIcon *)icon forCategory:(NSString *)category
{
  if (category == nil || [category length] == 0) {
    category = @"Other";
  }

  NSMutableArray *allArray = [self mutableArrayForCategory: category
                                                  dictionary: allIconsByCategory
                                                       create: YES];
  [allArray addObject: icon];

  NSMutableArray *visibleArray = [self mutableArrayForCategory: category
                                                     dictionary: visibleIconsByCategory
                                                          create: YES];
  [visibleArray addObject: icon];
  [icon setHidden: NO];
  [self addSubview: icon];
}

- (NSArray<NSString *> *)orderedVisibleCategoryNames
{
  NSMutableArray *ordered = [NSMutableArray array];
  NSArray *preferred = preferredCategoryOrder();

  for (NSString *category in preferred) {
    if ([visibleIconsByCategory objectForKey: category]) {
      [ordered addObject: category];
    }
  }

  for (NSString *category in [visibleIconsByCategory allKeys]) {
    if (![ordered containsObject: category]) {
      [ordered addObject: category];
    }
  }

  return ordered;
}

- (NSTextField *)headerForCategory:(NSString *)category
{
  NSTextField *header = [categoryHeaders objectForKey: category];

  if (header == nil) {
    header = [[NSTextField alloc] initWithFrame: NSZeroRect];
    [header setEditable: NO];
    [header setBezeled: NO];
    [header setBordered: NO];
    [header setDrawsBackground: NO];
    [header setBackgroundColor: [NSColor clearColor]];
    [header setFont: [NSFont boldSystemFontOfSize: 11]];
    [header setAlignment: NSLeftTextAlignment];
    [header setSelectable: NO];
    [header setTextColor: [NSColor controlTextColor]];
    [categoryHeaders setObject: header forKey: category];
    [header release];
  }

  [header setStringValue: NSLocalizedString(category, nil)];

  if ([header superview] == nil) {
    [self addSubview: header];
  }

  [header setHidden: NO];
  return header;
}

- (void)tile
{
  // Prevent infinite recursion
  if (isTiling) {
    return;
  }
  
  isTiling = YES;
  
  NSRect bounds = [self bounds];
  // clear previous separators
  [separatorsY removeAllObjects];
  // Use TOP_MARGIN so the first separator is positioned to match toolbar vertical spacing
  float y = bounds.size.height - TOP_MARGIN;
  /* GNUstep sizes the box content view 5px wider than the window content.
     Layout against the window content width so the icon grid padding to the
     window edges stays symmetric and matches the pref panes (SIDE_MARGIN). */
  float availW = bounds.size.width;
  NSWindow *layoutWin = [self window];
  if (layoutWin) {
    availW = [[layoutWin contentView] frame].size.width;
  }
  float width = fmaxf(availW - SIDE_MARGIN * 2, ICONW);
  int iconsPerRow = MAX(1, (int)((width + ICON_HORIZONTAL_SPACING) / (ICONW + ICON_HORIZONTAL_SPACING)));
  /* Spread the icons so the row exactly fills the SIDE_MARGIN-limited area:
     equal padding (24) at both window edges, matching the pref panes. */
  float hSpacing = ICON_HORIZONTAL_SPACING;
  if (iconsPerRow > 1) {
    float avail = width - iconsPerRow * ICONW;
    if (avail > (iconsPerRow - 1) * ICON_HORIZONTAL_SPACING) {
      hSpacing = avail / (iconsPerRow - 1);
    }
  }
  float iconStartX = SIDE_MARGIN;
  NSArray *categories = [self orderedVisibleCategoryNames];

  NSUInteger catCount = [categories count];
  for (NSUInteger cidx = 0; cidx < catCount; cidx++) {
    NSString *category = [categories objectAtIndex: cidx];
    NSArray *icons = [visibleIconsByCategory objectForKey: category];

    if ([icons count] == 0) {
      continue;
    }

    NSTextField *header = [self headerForCategory: category];
    float headerHeight = HEADER_HEIGHT;
    // Shift category labels 3px downwards for improved visual spacing
    float headerY = y - headerHeight - 3;
    header.frame = NSMakeRect(SIDE_MARGIN, headerY, width, headerHeight);
    y = headerY - HEADER_ICON_GAP;

    // For the very first category, add a separator ABOVE the header
    if (cidx == 0) {
      float topSeparatorY = headerY + headerHeight + (HEADER_ICON_GAP );
      [separatorsY addObject: @(topSeparatorY)];
    }

    float sectionTop = y;
    int rowsUsed = ([icons count] + iconsPerRow - 1) / iconsPerRow;
    float iconsHeight = rowsUsed * ICONH + MAX(0, rowsUsed - 1) * ICON_VERTICAL_SPACING;
    float iconRowBaseY = sectionTop - ICONH;

    for (NSUInteger idx = 0; idx < [icons count]; idx++) {
      SPIcon *icon = [icons objectAtIndex: idx];
      int row = idx / iconsPerRow;
      int col = idx % iconsPerRow;
      float iconX = iconStartX + col * (ICONW + hSpacing);
      float iconY = iconRowBaseY - row * (ICONH + ICON_VERTICAL_SPACING);
      [icon setHidden: NO];
      [icon setFrame: NSMakeRect(iconX, iconY, ICONW, ICONH)];
      // Ensure the icon recalculates its label lines and layout for the new frame
      if ([icon respondsToSelector: @selector(tile)]) {
        [icon tile];
      }
    }

    y = sectionTop - iconsHeight - CATEGORY_SPACING;

    // Add a separator between this category and the next, but not after the last one
    if (cidx + 1 < catCount) {
      float separatorY = sectionTop - iconsHeight - (CATEGORY_SPACING / 2.0);
      [separatorsY addObject: @(separatorY)];
    }
  }

  // Resize window content if icons overflow the current bounds
  // Compute used height and expand window content size when needed.
  float usedTop = bounds.size.height - CONTENT_MARGIN;
  float usedHeight = usedTop - y;
  float desiredContentHeight = usedHeight + CONTENT_MARGIN * 2;

  NSWindow *win = [self window];
  if (win) {
    NSSize contentSize = [[win contentView] frame].size;
    if (desiredContentHeight > contentSize.height) {
      NSSize newContent = NSMakeSize(contentSize.width, desiredContentHeight);
      // Resize the window frame while preserving the window's top-left position so
      // the window does not visually move on screen when the content grows.
      NSRect frame = [win frame];
      CGFloat titleAndBorder = frame.size.height - contentSize.height;
      CGFloat newFrameHeight = newContent.height + titleAndBorder;
      NSPoint topLeft = NSMakePoint(frame.origin.x, frame.origin.y + frame.size.height);
      NSRect newFrame = NSMakeRect(frame.origin.x, topLeft.y - newFrameHeight, frame.size.width, newFrameHeight);
      [win setFrame: newFrame display: NO animate: NO];
      // Window resize will trigger setFrame/resizeWithOldSuperviewSize
      // which will call tile again, but the guard above prevents recursion
    }
  }

  /* By category key: a header shows the translated name, not the key. */
  for (NSString *category in [categoryHeaders allKeys]) {
    if (![categories containsObject: category]) {
      [[categoryHeaders objectForKey: category] setHidden: YES];
    }
  }

  isTiling = NO;
  
  [self setNeedsDisplay: YES];
}

- (void)viewDidMoveToWindow
{
  [super viewDidMoveToWindow];
  if ([self window] && [self superview]) {
    /* The host window sizes the content view 5px wider than the box
       (GNUstep NSBox contentView quirk).  Make the icons view exactly fill
       its superview so the icon grid margins to the window edges stay
       symmetric.  setFrame: re-tiles on the size change. */
    [self setFrame: [[self superview] bounds]];
  }
}

- (void)setFrame:(NSRect)frameRect
{
  NSRect oldFrame = [self frame];
  [super setFrame: frameRect];

  // Only re-tile if the size actually changed
  if ([self superview]
      && (oldFrame.size.width != frameRect.size.width
          || oldFrame.size.height != frameRect.size.height)) {
    [self tile];
  }
}

- (void)resizeWithOldSuperviewSize:(NSSize)oldBoundsSize
{
  NSSize current = [self frame].size;
  // Only re-tile if our size actually changed
  if (current.width != oldBoundsSize.width
      || current.height != oldBoundsSize.height) {
    [self tile];
  }
}

- (void)drawRect:(NSRect)rect
{
  [super drawRect: rect];

  if (separatorsY.count == 0) return;

  NSRect bounds = [self bounds];
  NSColor *lineColor = [NSColor colorWithCalibratedWhite:0.85 alpha:1.0];
  [lineColor setStroke];

  NSBezierPath *path = [NSBezierPath bezierPath];
  [path setLineWidth: 1.0];

  for (NSNumber *ny in separatorsY) {
    CGFloat y = [ny floatValue];
    // Draw separators spanning fully to window edges (extend by CONTENT_MARGIN to cover any left/right insets)
    [path moveToPoint: NSMakePoint(-CONTENT_MARGIN, y)];
    [path lineToPoint: NSMakePoint(bounds.size.width + CONTENT_MARGIN, y)];
  }

  [path stroke];
}

- (void)searchFieldChanged:(id)sender
{
  NSString *searchString = [sender stringValue];
  [self filterIconsWithString: searchString];
}

- (void)filterIconsWithString:(NSString *)searchString
{
  NSString *normalized = nil;

  if (searchString && [searchString length] > 0) {
    normalized = [searchString lowercaseString];
  }

  [visibleIconsByCategory removeAllObjects];

  for (NSString *category in [allIconsByCategory allKeys]) {
    NSMutableArray *matches = [NSMutableArray array];
    for (SPIcon *icon in [allIconsByCategory objectForKey: category]) {
      BOOL visible = YES;

      if (normalized) {
        NSString *label = [[icon labelString] lowercaseString];
        visible = ([label rangeOfString: normalized].location != NSNotFound);
      }

      [icon setHidden: !visible];

      if (visible) {
        [matches addObject: icon];
      }
    }

    if ([matches count] > 0) {
      [visibleIconsByCategory setObject: matches forKey: category];
    }
  }

  // If the search string is empty, ensure all icons are visible.
  if (!normalized) {
    [self showAllIcons];
    return;
  }

  [self tile];
}

- (void)showAllIcons
{
  [visibleIconsByCategory removeAllObjects];
  for (NSString *category in [allIconsByCategory allKeys]) {
    NSArray *all = [allIconsByCategory objectForKey:category];
    if ([all count] > 0) {
      NSMutableArray *copy = [NSMutableArray arrayWithArray: all];
      [visibleIconsByCategory setObject: copy forKey: category];
      for (SPIcon *icon in copy) {
        [icon setHidden: NO];
      }
    }
  }
  // Single tile call handles all icon layout; individual icon tile
  // calls are done inside tile() after setFrame: on each icon.
  [self tile];
}

@end
































