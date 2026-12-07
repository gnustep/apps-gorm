/* IBPalette.h
 *
 * Copyright (C) 2003 Free Software Foundation, Inc.
 *
 * Author:	Gregory John Casamento <greg.casamento@gmail.com>
 * Date:	2003
 * 
 * This file is part of GNUstep.
 * 
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation; either version 2.1 of the License, or
 * (at your option) any later version.
 * 
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 * 
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02111 USA.
 */

#ifndef INCLUDED_IBPALETTE_H
#define INCLUDED_IBPALETTE_H

#include <Foundation/Foundation.h>

#include <InterfaceBuilder/IBDocuments.h>
#include <InterfaceBuilder/IBSystem.h>

// forward references
@class NSString;
@class NSImage;
@class NSWindow;
@class NSView;

/*
 * Pasteboard types used for DnD when views are dragged out of a palette
 * window into another window in Gorm (or, in the case of IBWindowPboardType
 * onto the desktop).
 */
/** <ignore> autogsdoc does not parse IB_EXTERN declarations. */
IB_EXTERN NSString	*IBCellPboardType;
IB_EXTERN NSString	*IBMenuPboardType;
IB_EXTERN NSString	*IBMenuCellPboardType;
IB_EXTERN NSString	*IBObjectPboardType;
IB_EXTERN NSString	*IBViewPboardType;
IB_EXTERN NSString	*IBWindowPboardType;
IB_EXTERN NSString	*IBFormatterPboardType;
/** end of text ignored by autogsdoc </ignore> */

/*
 * Pasteboard types used for DnD from images or sounds tab
 * to views or inspector's textfield onto the desktop).
 * NOTE: These are specific to Gorm... 
 */
/** <ignore> autogsdoc does not parse IB_EXTERN declarations. */
IB_EXTERN NSString	*GormImagePboardType;
IB_EXTERN NSString	*GormSoundPboardType;
IB_EXTERN NSString      *GormLinkPboardType;
/** end of text ignored by autogsdoc </ignore> */
/**
 * Optional protocol for palettes providing Widget Library descriptions.
 * GNUstep extension.
 * The object is the insertion prototype returned by +[IBPalette objectForView:],
 * not necessarily its preview view. Return a localized description, or nil
 * (or an empty string) to use the library's generic description. Descriptions
 * are requested when the palette is added to the library and copied by it.
 * Existing palettes need not adopt this protocol.
 */
@protocol IBPaletteDescriptions <NSObject>
- (NSString *) descriptionForObject: (id)object;
@end

GS_EXPORT_CLASS
@interface IBPalette : NSObject
{
  NSWindow	  *originalWindow;
  NSImage	  *icon;
  id<IBDocuments> paletteDocument;
}
/*
 * For internal use only - these class methods return the information
 * associated with a particular view.
 */
+ (id) objectForView: (NSView*)aView;
/**
 * Return the pasteboard type string associated with the given view when
 * dragged from the palette.
 */
+ (NSString*) typeForView: (NSView*)aView;

/**
 * Associate a particular object and DnD type with a view - so that
 * Gorm knows to initiate a DnD session with the specified object
 * and type rather than an archived copy of the view itsself and
 * the default type (IBViewPboardType).
 */
- (void) associateObject: (id)anObject
		    type: (NSString*)aType
		    with: (NSView*)aView;

/**
 * Alternate spelling of associateObject:type:with:.
 */
- (void) associateObject: (id)anObject
                 ofType: (NSString*)aType
               withView: (NSView*)aView;

/**
 * Releases all the instance variables apart from the window (which is
 * presumed to release itsself when closed) and removes self as an observer
 * of notifications before destroying self.
 */
- (void) dealloc;

/**
 * Method called by GUI builder application when a new palette has been created 
 * and its model (nib/gorm) has been loaded.  Any palette initialization should 
 * be done here.
 */
- (void) finishInstantiate;

/**
 * Return the icon representing the palette.
 */
- (NSImage*) paletteIcon;

/**
 * Return the window containing the views that may be dragged from the
 * palette.
 */
- (NSWindow*) originalWindow;

/**
 * Returns an object representing the palette which conforms to the
 * IBDocuments protocol.
 */
- (id<IBDocuments>) paletteDocument;
@end
#endif
