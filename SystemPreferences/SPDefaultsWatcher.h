/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */
#import <Foundation/Foundation.h>

/* The toolkit looks only every half minute whether another process wrote
 * the user's defaults, and then only at the domains this application itself
 * is configured by.  This waits for the folder of the defaults to change and
 * posts NSUserDefaultsDidChangeNotification at once, which is all a pane
 * needs to observe in order to follow changes made elsewhere. */
@interface SPDefaultsWatcher : NSObject
{
  NSFileHandle *handle;
  int folder;
}

/* Watches the user's defaults, or returns nil if they cannot be watched. */
- (id)init;
- (id)initWithFolder:(NSString *)path;

@end
