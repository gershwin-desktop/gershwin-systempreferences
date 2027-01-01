/* main.m
 *  
 * Copyright (C) 2005-2010 Free Software Foundation, Inc.
 *
 * Author: Enrico Sersale <enrico@imago.ro>
 *         Riccardo Mottola
 *
 * Date: December 2005
 *
 * This file is part of the GNUstep SystemPreferences application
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


#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import "SystemPreferences.h"

void createMenu();

int main(int argc, char **argv, char** env)
{
	CREATE_AUTORELEASE_POOL (pool);
	NSApplication *theApp = [NSApplication sharedApplication];  
	createMenu();  
	[theApp setDelegate: [SystemPreferences systemPreferences]];

	// Single-instance: if another instance is already running, forward the
	// requested pane (or "go back to start screen") to it and exit.
	{
	  NSString *target = nil;
	  NSInteger i;

	  for (i = 1; i < argc; i++) {
	    NSString *arg = [NSString stringWithUTF8String: argv[i]];
	    if ([arg hasPrefix: @"-"] == NO) {
	      target = arg;
	      break;
	    }
	  }

	  NSConnection *conn = [NSConnection connectionWithRegisteredName:
	    kSystemPreferencesServiceName host: nil];
	  if (conn) {
	    [conn setRequestTimeout: 5.0];
	    id proxy = [conn rootProxy];
	    if (proxy) {
	      /* Only forward and exit when the peer is actually alive.  A stale
	         name-server entry from a killed instance must not make us exit. */
	      BOOL forwarded = NO;
	      NS_DURING
	        [proxy performSelector: @selector(openPane:) withObject: target];
	        forwarded = YES;
	      NS_HANDLER
	      NS_ENDHANDLER
	      if (forwarded) {
	        DESTROY (pool);
	        return 0;
	      }
	    }
	  }
	}

	[theApp run];	
	DESTROY (pool);
	return 0;
}

NSMenuItem *addItemToMenu(NSMenu *menu, NSString *str, 
																NSString *comm, NSString *sel, NSString *key)
{
	NSMenuItem *item = (NSMenuItem *)[menu addItemWithTitle: NSLocalizedString(str, comm)
												action: NSSelectorFromString(sel) keyEquivalent: key]; 
	return item;
}

void createMenu()
{
	NSMenu *mainmenu;
	NSMenu *menu;
	NSMenuItem *menuItem;
	
	// Main
	mainmenu = AUTORELEASE ([[NSMenu alloc] initWithTitle: NSLocalizedString(@"System Preferences", nil)]);
	
	// Info 	
	menuItem = addItemToMenu(mainmenu, NSLocalizedString(@"Info", nil), @"", nil, @"");
	menu = [NSMenu new];
	[mainmenu setSubmenu: menu forItem: menuItem];
	RELEASE (menu);
	addItemToMenu(menu, NSLocalizedString(@"Info Panel...", nil), @"", @"orderFrontStandardInfoPanel:", @"");
	addItemToMenu(menu, NSLocalizedString(@"Help...", nil), @"", nil, @"?"); 
  
	// Edit
	menuItem = addItemToMenu(mainmenu, NSLocalizedString(@"Edit", nil), @"", nil, @"");
	menu = [NSMenu new];
	[mainmenu setSubmenu: menu forItem: menuItem];	
	RELEASE (menu);
	addItemToMenu(menu, NSLocalizedString(@"Cut", nil), @"", @"cut:", @"x");
	addItemToMenu(menu, NSLocalizedString(@"Copy", nil), @"", @"copy:", @"c");
	addItemToMenu(menu, NSLocalizedString(@"Paste", nil), @"", @"paste:", @"v");
	addItemToMenu(menu, NSLocalizedString(@"Select All", nil), @"", @"selectAll:", @"a");
		
	// Windows
	menuItem = addItemToMenu(mainmenu, NSLocalizedString(@"Windows", nil), @"", nil, @"");
	menu = [NSMenu new];
	[mainmenu setSubmenu: menu forItem: menuItem];		
	RELEASE (menu);
	addItemToMenu(menu, NSLocalizedString(@"Arrange in Front", nil), @"", @"arrangeInFront:", @"");
	addItemToMenu(menu, NSLocalizedString(@"Miniaturize Window", nil), @"", @"performMiniaturize:", @"m");
	addItemToMenu(menu, NSLocalizedString(@"Close Window", nil), @"", @"performClose:", @"w");
  [[NSApplication sharedApplication] setWindowsMenu: menu];

	// Services 
	menuItem = addItemToMenu(mainmenu, NSLocalizedString(@"Services", nil), @"", nil, @"");
	menu = [NSMenu new];
	[mainmenu setSubmenu: menu forItem: menuItem];		
	RELEASE (menu);
	[[NSApplication sharedApplication] setServicesMenu: menu];

	// Hide
	addItemToMenu(mainmenu, NSLocalizedString(@"Hide", nil), @"", @"hide:", @"h");
	addItemToMenu(mainmenu, NSLocalizedString(@"Hide Others", nil), @"", @"hideOtherApplications:", @"H");
	addItemToMenu(mainmenu, NSLocalizedString(@"Show All", nil), @"", @"unhideAllApplications:", @"");
	
	// Quit
	addItemToMenu(mainmenu, NSLocalizedString(@"Quit", nil), @"", @"terminate:", @"q");

	[[NSApplication sharedApplication] setMainMenu: mainmenu];		
}
