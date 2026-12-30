/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */
#import <Foundation/Foundation.h>
#import "Testing.h"
#import "../SPDefaultsWatcher.h"

@interface Observer : NSObject
{
@public
  unsigned announced;
}
- (void)defaultsDidChange:(NSNotification *)notification;
@end

@implementation Observer
- (void)defaultsDidChange:(NSNotification *)notification
{
  announced++;
}
@end

/* Runs the loop until something was announced, but far less than the half
 * minute after which the toolkit looks by itself. */
static BOOL Announced(Observer *observer)
{
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow: 3.0];

  while (observer->announced == 0 && [end timeIntervalSinceNow] > 0)
    {
      [[NSRunLoop currentRunLoop] runMode: NSDefaultRunLoopMode
                               beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.1]];
    }
  return observer->announced > 0;
}

int main(void)
{
  CREATE_AUTORELEASE_POOL(pool);
  NSFileManager *manager = [NSFileManager defaultManager];
  SPDefaultsWatcher *watcher;
  Observer *observer;
  NSString *folder, *file;

  folder = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  file = [folder stringByAppendingPathComponent: @"org.example.plist"];
  [manager createDirectoryAtPath: folder
     withIntermediateDirectories: YES
                      attributes: nil
                           error: NULL];

  START_SET("a change made by another process")
    /* Whatever the defaults announce for themselves is over by then. */
    [[NSUserDefaults standardUserDefaults] synchronize];
    watcher = [[SPDefaultsWatcher alloc] initWithFolder: folder];
    PASS(watcher != nil, "the folder of the defaults is watched");
    observer = [Observer new];
    [[NSNotificationCenter defaultCenter] addObserver: observer
                                             selector: @selector(defaultsDidChange:)
                                                 name: NSUserDefaultsDidChangeNotification
                                               object: nil];
    [@"{ size = 64; }" writeToFile: file atomically: YES];
    PASS(Announced(observer), "is announced at once");
    observer->announced = 0;
    [@"{ size = 96; }" writeToFile: file atomically: YES];
    PASS(Announced(observer), "is announced the second time too");
    [watcher release];
    [[NSNotificationCenter defaultCenter] removeObserver: observer];
    [observer release];
  END_SET("a change made by another process")

  PASS([[[SPDefaultsWatcher alloc] initWithFolder: @"/nonexistent"] autorelease] == nil,
       "a folder that is not there cannot be watched");

  [manager removeFileAtPath: folder handler: nil];
  DESTROY(pool);
  return 0;
}
