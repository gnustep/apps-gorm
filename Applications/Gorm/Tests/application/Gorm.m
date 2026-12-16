/*
 * Copyright (C) 2026 Free Software Foundation, Inc.
 *
 * This file is part of GNUstep.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 */

#import "Testing.h"
#import <Foundation/Foundation.h>

/* Keep this executable named Gorm: Haiku used to return its image instead
 * of loading the plugin when both executables had that same name.
 */
int main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  NSString *path = [[[NSFileManager defaultManager] currentDirectoryPath]
    stringByAppendingPathComponent: @"../../../../Plugins/Gorm/Gorm.plugin"];
  NSBundle *bundle = [NSBundle bundleWithPath: [path stringByStandardizingPath]];
  NSString *className = [[bundle infoDictionary] objectForKey: @"NSPrincipalClass"];
  Class pluginClass;

  START_SET("Native Gorm plugin loading")

  PASS(bundle != nil, "the built native Gorm plugin exists")
  PASS([className isEqualToString: @"GormGormPlugin"],
    "the native plugin declares its principal class")
  pluginClass = [bundle classNamed: className];
  PASS(pluginClass != Nil,
    "a process named Gorm can load the native plugin's principal class")

  END_SET("Native Gorm plugin loading")

  RELEASE(pool);
  return 0;
}
