/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
#import <AppKit/AppKit.h>
#import "DesktopBackgroundSettings.h"

@class DesktopBackgroundPreview;

@protocol DesktopBackgroundPreviewDelegate
/* A picture file was dropped on the preview. */
- (void)preview:(DesktopBackgroundPreview *)preview didReceivePicture:(NSString *)path;
@end

/* A small screen showing the desktop background as set, and where a picture
 * file is dropped to become the picture of the desktop. */
@interface DesktopBackgroundPreview : NSView
{
  id<DesktopBackgroundPreviewDelegate> delegate;
  NSString *prompt;
  NSColor *color;
  DesktopBackgroundStyle style;
  NSString *picturePath;
  NSImage *picture;
  NSSize pictureSize;
  BOOL targeted;
}

/* The size of a preview of this width, shaped like the screen. */
+ (NSSize)sizeForWidth:(CGFloat)width;

/* Not retained. */
- (void)setDelegate:(id<DesktopBackgroundPreviewDelegate>)aDelegate;

/* Shown as long as there is no picture. */
- (void)setPrompt:(NSString *)text;

/* Shows the color, and over it the picture placed as on the screen; the path
 * is nil for the color alone.  The file is read off the main thread, so the
 * picture shows a little later. */
- (void)showColor:(NSColor *)aColor
          picture:(NSString *)path
            style:(DesktopBackgroundStyle)aStyle;

@end
