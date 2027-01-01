/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
#import "DesktopBackgroundPreview.h"
#import "AppearanceMetrics.h"

static NSSize ScreenSize(void)
{
  NSSize size = [[NSScreen mainScreen] frame].size;

  return size.width > 0 && size.height > 0 ? size : NSMakeSize(4, 3);
}

/* The picture file of a drag, or nil when it holds no single picture. */
static NSString *DraggedPicture(id<NSDraggingInfo> info)
{
  NSArray *paths = [[info draggingPasteboard] propertyListForType: NSFilenamesPboardType];
  NSString *path = [paths count] == 1 ? [paths objectAtIndex: 0] : nil;
  NSString *extension = [[path pathExtension] lowercaseString];

  return [[NSImage imageFileTypes] containsObject: extension] ? path : nil;
}

@implementation DesktopBackgroundPreview

+ (NSSize)sizeForWidth:(CGFloat)width
{
  NSSize screen = ScreenSize();

  return NSMakeSize(width, round(width * screen.height / screen.width));
}

- (id)initWithFrame:(NSRect)frame
{
  self = [super initWithFrame: frame];
  if (self)
    {
      color = [[NSColor blackColor] retain];
      [self registerForDraggedTypes: [NSArray arrayWithObject: NSFilenamesPboardType]];
    }
  return self;
}

- (void)dealloc
{
  [prompt release];
  [color release];
  [picturePath release];
  [picture release];
  [super dealloc];
}

- (void)setDelegate:(id<DesktopBackgroundPreviewDelegate>)aDelegate
{
  delegate = aDelegate;
}

- (void)setPrompt:(NSString *)text
{
  ASSIGNCOPY(prompt, text);
  [self setNeedsDisplay: YES];
}

- (void)showColor:(NSColor *)aColor
          picture:(NSString *)path
            style:(DesktopBackgroundStyle)aStyle
{
  ASSIGN(color, aColor);
  style = aStyle;
  if (path != picturePath && ![path isEqualToString: picturePath])
    {
      ASSIGNCOPY(picturePath, path);
      DESTROY(picture);
      if (path != nil)
        {
          [NSThread detachNewThreadSelector: @selector(readPicture:)
                                   toTarget: self
                                 withObject: picturePath];
        }
    }
  [self setNeedsDisplay: YES];
}

- (void)readPicture:(NSString *)path
{
  CREATE_AUTORELEASE_POOL(pool);
  NSData *data = [NSData dataWithContentsOfFile: path];

  if (data != nil)
    {
      [self performSelectorOnMainThread: @selector(takePicture:)
                             withObject: [NSArray arrayWithObjects: path, data, nil]
                          waitUntilDone: NO];
    }
  [pool release];
}

/* The picture as read, unless another was chosen meanwhile.  It is kept at
 * the scale of the preview, as drawing a large one anew for every step of a
 * color being picked would be slow. */
- (void)takePicture:(NSArray *)pathAndData
{
  NSImage *full;
  NSImageRep *rep;
  CGFloat scale = NSWidth([self bounds]) / ScreenSize().width;

  if (![[pathAndData objectAtIndex: 0] isEqualToString: picturePath])
    {
      return;
    }
  full = [[[NSImage alloc] initWithData: [pathAndData objectAtIndex: 1]] autorelease];
  rep = [full bestRepresentationForDevice: nil];
  if (rep == nil)
    {
      return;
    }
  /* The desktop shows a picture by its pixels, whatever size it claims. */
  pictureSize = [rep pixelsWide] > 0 ? NSMakeSize([rep pixelsWide], [rep pixelsHigh])
                                     : [full size];
  pictureSize.width = MAX(1, round(pictureSize.width * scale));
  pictureSize.height = MAX(1, round(pictureSize.height * scale));

  [picture release];
  picture = [[NSImage alloc] initWithSize: pictureSize];
  [picture lockFocus];
  [full drawInRect: NSMakeRect(0, 0, pictureSize.width, pictureSize.height)
          fromRect: NSZeroRect
         operation: NSCompositeCopy
          fraction: 1.0];
  [picture unlockFocus];
  [self setNeedsDisplay: YES];
}

- (void)drawPicture
{
  NSRect box = [self bounds];
  NSRect place = DesktopBackgroundPictureRect(pictureSize, box.size, style);
  CGFloat x, y;

  if (style != DesktopBackgroundStyleTile)
    {
      [picture drawInRect: place
                 fromRect: NSZeroRect
                operation: NSCompositeSourceOver
                 fraction: 1.0];
      return;
    }
  /* From the top left on. */
  for (y = NSMinY(place); y > -pictureSize.height; y -= pictureSize.height)
    {
      for (x = 0; x < NSWidth(box); x += pictureSize.width)
        {
          [picture drawInRect: NSMakeRect(x, y, pictureSize.width, pictureSize.height)
                     fromRect: NSZeroRect
                    operation: NSCompositeSourceOver
                     fraction: 1.0];
        }
    }
}

/* Over several lines if it is wider than the small screen. */
- (void)drawPrompt
{
  NSRect box = NSInsetRect([self bounds], METRICS_SPACE_8, METRICS_SPACE_8);
  NSMutableParagraphStyle *paragraph;
  NSDictionary *attributes;
  NSColor *back = [color colorUsingColorSpaceName: NSCalibratedWhiteColorSpace];
  NSRect needed;

  paragraph = [[[NSParagraphStyle defaultParagraphStyle] mutableCopy] autorelease];
  [paragraph setAlignment: NSTextAlignmentCenter];
  /* Readable on any color the desktop may have. */
  attributes = [NSDictionary dictionaryWithObjectsAndKeys:
    METRICS_FONT_SYSTEM_REGULAR_11, NSFontAttributeName,
    [back whiteComponent] > 0.5 ? [NSColor blackColor] : [NSColor whiteColor],
    NSForegroundColorAttributeName,
    paragraph, NSParagraphStyleAttributeName, nil];
  needed = [prompt boundingRectWithSize: box.size
                                options: NSStringDrawingUsesLineFragmentOrigin
                             attributes: attributes];
  box.origin.y = floor(NSMidY(box) - NSHeight(needed) / 2);
  box.size.height = ceil(NSHeight(needed));
  [prompt drawInRect: box withAttributes: attributes];
}

- (void)drawRect:(NSRect)rect
{
  NSRect box = [self bounds];

  [color set];
  NSRectFill(box);
  if (picture != nil)
    {
      [self drawPicture];
    }
  else if (picturePath == nil)
    {
      [self drawPrompt];
    }
  /* A drag that will be taken is told by a wide frame in the selection
   * color, which shows on any picture. */
  [(targeted ? [NSColor selectedControlColor] : [NSColor controlShadowColor]) set];
  NSFrameRectWithWidth(box, targeted ? 3 : 1);
}

- (void)setTargeted:(BOOL)flag
{
  targeted = flag;
  [self setNeedsDisplay: YES];
}

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info
{
  [self setTargeted: DraggedPicture(info) != nil];
  return targeted ? NSDragOperationCopy : NSDragOperationNone;
}

- (void)draggingExited:(id<NSDraggingInfo>)info
{
  [self setTargeted: NO];
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)info
{
  NSString *path = DraggedPicture(info);

  [self setTargeted: NO];
  if (path == nil)
    {
      return NO;
    }
  [delegate preview: self didReceivePicture: path];
  return YES;
}

@end
