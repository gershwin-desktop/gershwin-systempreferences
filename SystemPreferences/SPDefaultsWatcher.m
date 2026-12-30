/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */
#import "SPDefaultsWatcher.h"

#include <fcntl.h>
#include <unistd.h>
#ifdef __linux__
#include <sys/inotify.h>
#else
#include <sys/types.h>
#include <sys/event.h>
#include <sys/time.h>
#endif

#ifndef O_CLOEXEC
#define O_CLOEXEC 0
#endif

/* A descriptor that becomes readable when an entry of the folder changes, or
 * -1.  The defaults are written to a new file that then takes the place of
 * the old one, so a change of the folder is enough to go by. */
static int OpenQueue(const char *path, int *folder)
{
  int queue;

  *folder = -1;
#ifdef __linux__
  queue = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
  if (queue >= 0
    && inotify_add_watch(queue, path, IN_CLOSE_WRITE | IN_MOVED_TO | IN_DELETE) < 0)
    {
      close(queue);
      queue = -1;
    }
#else
  struct kevent change;

  *folder = open(path, O_RDONLY | O_CLOEXEC);
  if (*folder < 0)
    {
      return -1;
    }
  queue = kqueue();
  EV_SET(&change, *folder, EVFILT_VNODE, EV_ADD | EV_CLEAR, NOTE_WRITE, 0, 0);
  if (queue >= 0 && kevent(queue, &change, 1, NULL, 0, NULL) < 0)
    {
      close(queue);
      queue = -1;
    }
  if (queue < 0)
    {
      close(*folder);
      *folder = -1;
    }
#endif
  return queue;
}

/* Takes what is pending, so that the descriptor is not readable any more. */
static void DrainQueue(int queue)
{
#ifdef __linux__
  char events[4096];

  while (read(queue, events, sizeof(events)) > 0)
    {
    }
#else
  struct kevent event;
  struct timespec now = { 0, 0 };

  while (kevent(queue, NULL, 0, &event, 1, &now) > 0)
    {
    }
#endif
}

@implementation SPDefaultsWatcher

- (id)init
{
  NSString *library = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory,
    NSUserDomainMask, YES) lastObject];

  return [self initWithFolder: [library stringByAppendingPathComponent: @"Preferences"]];
}

- (id)initWithFolder:(NSString *)path
{
  int queue;

  self = [super init];
  if (self == nil)
    {
      return nil;
    }
  queue = OpenQueue([path fileSystemRepresentation], &folder);
  if (queue < 0)
    {
      NSLog(@"Cannot watch %@: changes made elsewhere show late", path);
      [self release];
      return nil;
    }
  handle = [[NSFileHandle alloc] initWithFileDescriptor: queue closeOnDealloc: YES];
  [[NSNotificationCenter defaultCenter]
    addObserver: self
       selector: @selector(folderDidChange:)
           name: NSFileHandleDataAvailableNotification
         object: handle];
  [handle waitForDataInBackgroundAndNotify];
  return self;
}

- (void)dealloc
{
  [[NSNotificationCenter defaultCenter] removeObserver: self];
  /* Both are only set once the folder is watched. */
  if (handle != nil && folder >= 0)
    {
      close(folder);
    }
  [handle release];
  [super dealloc];
}

- (void)folderDidChange:(NSNotification *)notification
{
  DrainQueue([handle fileDescriptor]);
  [[NSUserDefaults standardUserDefaults] synchronize];
  [[NSNotificationCenter defaultCenter]
    postNotificationName: NSUserDefaultsDidChangeNotification
                  object: [NSUserDefaults standardUserDefaults]];
  [handle waitForDataInBackgroundAndNotify];
}

@end
