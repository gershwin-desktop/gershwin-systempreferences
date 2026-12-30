/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */
#import "DockSettings.h"

static NSString *const KeyPosition = @"dockposition";
static NSString *const KeyHidden = @"hidedock";
static NSString *const KeyStyle = @"dockstyle";
static NSString *const KeyMagnification = @"dockmagnification";
static NSString *const KeyIconSize = @"docklargesize";

static const int IconSizes[] = { 32, 48, 64, 96, 128 };
static const NSInteger IconSizeCount = sizeof(IconSizes) / sizeof(IconSizes[0]);
static const int DefaultIconSize = 96;

@implementation DockSettings

/* The pop-up lists Left, Bottom, Right; Workspace numbers them Left, Right,
 * Bottom. */
+ (DockSettingsPosition)positionForPopupIndex:(NSInteger)index
{
  switch (index)
    {
      case 0: return DockSettingsPositionLeft;
      case 1: return DockSettingsPositionBottom;
      default: return DockSettingsPositionRight;
    }
}

+ (NSInteger)popupIndexForPosition:(DockSettingsPosition)position
{
  switch (position)
    {
      case DockSettingsPositionLeft: return 0;
      case DockSettingsPositionBottom: return 1;
      default: return 2;
    }
}

- (id)initWithDomain:(NSDictionary *)aDomain
{
  self = [super init];
  if (self)
    {
      domain = [aDomain copy];
      changes = [NSMutableDictionary new];
    }
  return self;
}

- (void)dealloc
{
  [domain release];
  [changes release];
  [super dealloc];
}

/* A value set since init wins over the one read from the domain. */
- (id)storedValueForKey:(NSString *)key
{
  id value = [changes objectForKey: key];

  return value ? value : [domain objectForKey: key];
}

- (DockSettingsPosition)position
{
  id value = [self storedValueForKey: KeyPosition];

  /* Workspace falls back to the right edge when nothing is stored. */
  if (value == nil)
    return DockSettingsPositionRight;
  switch ([value intValue])
    {
      case DockSettingsPositionLeft: return DockSettingsPositionLeft;
      case DockSettingsPositionBottom: return DockSettingsPositionBottom;
      default: return DockSettingsPositionRight;
    }
}

- (void)setPosition:(DockSettingsPosition)position
{
  [changes setObject: [NSNumber numberWithInt: position] forKey: KeyPosition];
}

- (BOOL)dockVisible
{
  return ![[self storedValueForKey: KeyHidden] boolValue];
}

- (void)setDockVisible:(BOOL)visible
{
  [changes setObject: [NSNumber numberWithBool: !visible] forKey: KeyHidden];
}

- (DockSettingsStyle)style
{
  int style = [[self storedValueForKey: KeyStyle] intValue];

  /* Workspace reads an unknown value as Classic, so the pane shows it so. */
  if (style == DockSettingsStyleModern || style == DockSettingsStyle3D)
    {
      return (DockSettingsStyle)style;
    }
  return DockSettingsStyleClassic;
}

- (void)setStyle:(DockSettingsStyle)style
{
  [changes setObject: [NSNumber numberWithInt: style] forKey: KeyStyle];
}

- (BOOL)magnificationEnabled
{
  id value = [self storedValueForKey: KeyMagnification];

  return (value == nil) ? YES : [value boolValue];
}

- (void)setMagnificationEnabled:(BOOL)enabled
{
  [changes setObject: [NSNumber numberWithBool: enabled] forKey: KeyMagnification];
}

+ (NSInteger)iconSizeCount
{
  return IconSizeCount;
}

- (NSInteger)iconSizeIndex
{
  id value = [self storedValueForKey: KeyIconSize];
  int size = (value == nil) ? DefaultIconSize : [value intValue];
  NSInteger nearest = 0;
  NSInteger i;

  for (i = 1; i < IconSizeCount; i++)
    {
      if (abs(IconSizes[i] - size) < abs(IconSizes[nearest] - size))
        {
          nearest = i;
        }
    }
  return nearest;
}

- (void)setIconSizeIndex:(NSInteger)index
{
  [changes setObject: [NSNumber numberWithInt: IconSizes[index]] forKey: KeyIconSize];
}

- (NSDictionary *)changedDomain
{
  return [[changes copy] autorelease];
}

@end
