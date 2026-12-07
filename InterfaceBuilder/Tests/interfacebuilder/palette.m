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
#import <AppKit/AppKit.h>
#import <InterfaceBuilder/IBPalette.h>

@interface AssociationTestPalette : IBPalette
{
  unsigned int associationCount;
}
- (unsigned int) associationCount;
@end

@implementation AssociationTestPalette
- (id) init
{
  /* These tests need no palette resources or window. */
  return self;
}

- (void) associateObject: (id)anObject
                   type: (NSString*)aType
                   with: (NSView*)aView
{
  associationCount++;
  [super associateObject: anObject type: aType with: aView];
}

- (unsigned int) associationCount
{
  return associationCount;
}
@end

int main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  AssociationTestPalette *palette = [AssociationTestPalette new];
  NSView *view = [NSView new];
  NSObject *original = [NSObject new];
  NSObject *replacement = [NSObject new];

  START_SET("Palette association spellings")

  [palette associateObject: original type: IBObjectPboardType with: view];
  PASS([IBPalette objectForView: view] == original
       && [[IBPalette typeForView: view] isEqual: IBObjectPboardType],
       "the original spelling associates the exact object and drag type")

  [palette associateObject: replacement
                   ofType: IBFormatterPboardType
                 withView: view];
  PASS([IBPalette objectForView: view] == replacement
       && [[IBPalette typeForView: view] isEqual: IBFormatterPboardType],
       "the alternate spelling replaces the object and drag type")
  PASS([palette associationCount] == 2,
       "the alternate spelling calls the existing subclass override once")

  [palette associateObject: original type: IBObjectPboardType with: view];
  PASS([IBPalette objectForView: view] == original
       && [[IBPalette typeForView: view] isEqual: IBObjectPboardType],
       "both spellings update the same association")

  END_SET("Palette association spellings")

  RELEASE(replacement);
  RELEASE(original);
  RELEASE(view);
  RELEASE(palette);
  RELEASE(pool);
  return 0;
}
