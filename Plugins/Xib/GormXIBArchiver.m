/** <title>GormXIBArchiver</title>

    <abstract>Interface of GormXIBKeyedArchiver</abstract>

    Copyright (C) 2023 Free Software Foundation, Inc.

    Author:  Gregory John Casamento <greg.casamento@gmail.com>
    Date: 2023

    This file is part of the GNUstep GUI Library.

    This library is free software; you can redistribute it and/or
    modify it under the terms of the GNU Lesser General Public
    License as published by the Free Software Foundation; either
    version 2.1 of the License, or (at your option) any later version.

    This library is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.	 See the GNU
    Lesser General Public License for more details.

    You should have received a copy of the GNU Lesser General Public
    License along with this library; see the file COPYING.LIB.
    If not, see <http://www.gnu.org/licenses/> or write to the
    Free Software Foundation, 51 Franklin Street, Fifth Floor,
    Boston, MA 02110-1301, USA.
*/

#import <Foundation/NSArray.h>
#import <Foundation/NSCharacterSet.h>
#import <Foundation/NSData.h>
#import <Foundation/NSString.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSXMLDocument.h>
#import <Foundation/NSXMLNode.h>
#import <Foundation/NSXMLElement.h>
#import <Foundation/NSXMLParser.h>
#import <Foundation/NSMapTable.h>

#import <AppKit/NSMenu.h>
#import <AppKit/NSPopUpButton.h>
#import <AppKit/NSView.h>
#import <AppKit/NSButton.h>
#import <AppKit/NSTextField.h>
#import <AppKit/NSBox.h>
#import <AppKit/NSTableView.h>
#import <AppKit/NSOutlineView.h>
#import <AppKit/NSBrowser.h>
#import <AppKit/NSColor.h>
#import <AppKit/NSToolbar.h>
#import <AppKit/NSToolbarItem.h>

#import <GNUstepBase/GSObjCRuntime.h>
#import <GNUstepGUI/GSNibLoading.h>

#import <GormCore/GormDocument.h>
#import <GormCore/GormDocumentController.h>
#import <GormCore/GormFilePrefsManager.h>
#import <GormCore/GormProtocol.h>
#import <GormCore/GormPrivate.h>
#import <GormCore/NSToolbarPrivate.h>

#import "GormXIBArchiver.h"

static NSArray *_externallyReferencedClasses = nil;
static NSDictionary *_signatures = nil;
static NSArray *_skipClass = nil;
static NSArray *_skipCollectionForKey = nil;
static NSArray *_singletonObjects = nil;
static NSDictionary *_methodToKeyName = nil;
static NSDictionary *_nonProperties = nil;
static NSArray *_excludedKeys = nil;
static NSDictionary *_mappedClassNames = nil;
static NSDictionary *_valueMapping = nil;

@interface NSButtonCell (_Private_)

- (NSButtonType) buttonType;

@end

@implementation NSButtonCell (_Private_)

- (NSButtonType) buttonType
{
  NSButtonType type = 0;
  NSInteger highlightsBy = [self highlightsBy];
  NSInteger showsStateBy = [self showsStateBy];
  BOOL imageDimsWhenDisabled = [self imageDimsWhenDisabled];
  NSString *imageName = [[self image] name];

  if ([imageName isEqualToString: @"GSSwitch"]
      || [imageName isEqualToString: @"NSSwitch"]
      || ([self image] != nil && [self image] == [NSImage imageNamed: @"NSSwitch"]))
    {
      type = NSSwitchButton;
    }
  else if ([imageName isEqualToString: @"GSRadio"]
           || [imageName isEqualToString: @"NSRadioButton"]
           || ([self image] != nil && [self image] == [NSImage imageNamed: @"NSRadioButton"]))
    {
      type = NSRadioButton;
    }
  else if ((highlightsBy == NSChangeBackgroundCellMask)
	   && (showsStateBy == NSNoCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSMomentaryLightButton;
    }
  else if ((highlightsBy == (NSPushInCellMask | NSChangeGrayCellMask))
	   && (showsStateBy == NSNoCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSMomentaryPushInButton;
    }
  else if ((highlightsBy == NSContentsCellMask)
	   && (showsStateBy == NSNoCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSMomentaryChangeButton;
    }
  else if ((highlightsBy == (NSPushInCellMask | NSChangeGrayCellMask))
	   && (showsStateBy == NSChangeBackgroundCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSPushOnPushOffButton;
    }
  else if ((highlightsBy == NSChangeBackgroundCellMask)
	   && (showsStateBy == NSChangeBackgroundCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSOnOffButton;
    }
  else if ((highlightsBy == (NSPushInCellMask | NSContentsCellMask))
	   && (showsStateBy == NSContentsCellMask)
	   && (imageDimsWhenDisabled == YES))
    {
      type = NSToggleButton;
    }
  return type;
}

- (NSString *) buttonTypeString
{
  NSButtonType type = [self buttonType];
  NSString *result = @"";

  switch (type)
    {
    case NSMomentaryLightButton:
      result = @"push";
      break;
    case NSMomentaryPushInButton:
      result = @"push"; // @"momentaryPushIn";
      break;
    case NSMomentaryChangeButton:
      result = @"momentarychange";
      break;
    case NSPushOnPushOffButton:
      result = @"push"; // @"pushonpushoff";
      break;
    case NSOnOffButton:
      result = @"onoff";
      break;
    case NSToggleButton:
      result = @"toggle";
      break;
    case NSSwitchButton:
      result = @"check";
      break;
    case NSRadioButton:
      result = @"radio";
      break;
    default:
      NSLog(@"Using unsupported button type %d", type);
      break;
    }

  return result;
}
@end

@interface NSString (_hex_)

- (NSString *) lowercaseFirstCharacter;
- (NSString *) splitString;
- (NSString *) hexString;

@end

@implementation NSString (_hex_)

- (NSString *) lowercaseFirstCharacter
{
  // Lowercase the first letter of the class to make the element name
  NSString *first = [[self substringToIndex: 1] lowercaseString];
  NSString *rest = [self substringFromIndex: 1];
  NSString *result = [NSString stringWithFormat: @"%@%@", first, rest];
  return result;
}

- (NSString *) splitString
{
  NSString *result = [self substringFromIndex: [self length] - 8];

  result = [NSString stringWithFormat: @"%@-%@-%@",
		     [result substringWithRange: NSMakeRange(0,3)],
		     [result substringWithRange: NSMakeRange(3,2)],
		     [result substringWithRange: NSMakeRange(5,3)]];

  return result;
}

- (NSString *) hexString
{
  NSUInteger l = [self length];
  unichar *c = malloc(l * sizeof(unichar));
  NSUInteger i = 0;

  [self getCharacters: c];

  NSString *result = @"";

  for (i = 0; i < l; i++)
    {
      result = [result stringByAppendingString: [NSString stringWithFormat: @"%x", c[i]]];
    }

  free(c);

  return result;
}

@end

@interface GormXIBArchiver (Private)

- (void) _collectObjectsFromObject: (id)obj
			withParent: (NSXMLElement  *)node;

- (void) _collectObjectsFromObject: (id)obj
			    ForKey: (NSString *)keyName
			withParent: (NSXMLElement  *)node;

- (NSString *) _createUniqueIdentifier;
- (BOOL) _isSingletonObject: (id)obj;

@end


@implementation GormXIBArchiver

+ (void) initialize
{
  if (self == [GormXIBArchiver class])
    {
      _externallyReferencedClasses =
	[[NSArray alloc] initWithObjects:
			   @"NSTableHeaderView",
			 nil];

      _valueMapping =
	[[NSDictionary alloc] initWithObjectsAndKeys:
				@"catalog", @"NSNamedColorSpace",
			      @"white", @"NSWhiteColorSpace",
			      @"deviceWhite", @"NSDeviceWhiteColorSpace",
			      @"calibratedWhite", @"NSCalibratedWhiteColorSpace",
			      @"deviceCMYK", @"NSDeviceCMYKColorSpace",
			      @"RGB", @"NSRGBColorSpace",
			      @"deviceRGB", @"NSDeviceRGBColorSpace",
			      @"calibratedRGB", @"NSCalibratedRGBColorSpace",
			      @"pattern", @"NSPatternColorSpace",
			      nil];

      _signatures =
	[[NSDictionary alloc] initWithObjectsAndKeys:
				@"char",        @"c",
				      @"int",           @"i",
			      @"short",         @"s",
			      @"long",          @"l",
			      @"long long",     @"q",
			      @"BOOL",          @"C", // unsigned char
				      @"unsigned int",  @"I",
			      @"unsigned short",@"S",
			      @"unsigned long", @"L",
				      @"unsigned long long", @"Q",
			      @"float",         @"f",
			      @"CGFloat",       @"d",
			      @"bool",          @"B",
			      @"void",          @"v",
			      @"char*",         @"*",
			      @"id",            @"@",
			      @"Class",         @"#",
			      @"SEL",           @":",
			      @"NSRect",        @"{_NSRect={_NSPoint=dd}{_NSSize=dd}}",
			      @"NSSize",        @"{_NSSize=dd}",
			      @"NSPoint",       @"{_NSPoint=dd}",
			      nil];
      _skipClass =
	[[NSArray alloc] initWithObjects:
			   @"NSBrowserCell",
			 nil];

      _skipCollectionForKey =
	[[NSArray alloc] initWithObjects:
			   @"headerView",
			 @"controlView",
			 @"outlineTableColumn",
			 @"documentView",
			 @"menu",
			 @"owner",
			 @"subviews",
			 @"contentView",
			 @"titleCell",
			 nil];

      _singletonObjects =
	[[NSArray alloc] initWithObjects:
			   @"GSNamedColor",
			 /* Inline value in a table column, not an independently
			  * integrated IB object. Giving it an ID makes Xcode seek
			  * a nonexistent NSTableHeaderCell integrator on re-save. */
			 @"NSTableHeaderCell",
			 @"NSFont",
			 @"NSColor",
			 @"NSImage",
			 @"GSCalibratedWhiteColor",
			 nil];

      _methodToKeyName =
	[[NSDictionary alloc] initWithObjectsAndKeys:
				@"name", @"colorNameComponent",
			      @"catalog", @"catalogNameComponent",
			      @"colorSpace", @"colorSpaceName",
			      @"white", @"whiteComponent",
			      @"red", @"redComponent",
			      @"green", @"greenComponent",
			      @"blue", @"blueComponent",
			      @"alpha", @"alphaComponent",
			      @"cyan", @"cyanComponent",
			      @"magenta", @"magentaComponent",
			      @"yellow", @"yellowComponent",
			      @"black", @"blackComponent",
			      nil];

      _nonProperties =
	[[NSDictionary alloc] initWithObjectsAndKeys:
			    [NSArray arrayWithObject: @"cells"],
			      @"NSMatrix",
			   [NSArray arrayWithObjects:
				      @"colorNameComponent",
				    @"catalogNameComponent",
				    @"colorSpaceName", nil],
			      @"GSNamedColor",
			   [NSArray arrayWithObjects:
				      @"whiteComponent",
				    @"colorSpaceName", nil],
			      @"GSWhiteColor",
			   [NSArray arrayWithObjects:
				      @"whiteComponent",
				    @"colorSpaceName", nil],
			      @"GSDeviceWhiteColor",
			   [NSArray arrayWithObjects:
				      @"whiteComponent",
				    @"colorSpaceName", nil],
			      @"GSCalibratedWhiteColor",
			   [NSArray arrayWithObjects:
				      @"cyanComponent",
				    @"magentaComponent",
				    @"yellowComponent",
				    @"blackComponent",
				    @"alphaComponent",
				    @"colorSpaceName", nil],
			      @"GSDeviceCMYKColor",
			   [NSArray arrayWithObjects:
				      @"redComponent",
				    @"blueComponent",
				    @"greenComponent",
				    @"alphaComponent",
				    @"colorSpaceName", nil],
			      @"GSRGBColor",
			   [NSArray arrayWithObjects:
				      @"redComponent",
				    @"blueComponent",
				    @"greenComponent",
				    @"alphaComponent",
				    @"colorSpaceName", nil],
			      @"GSDeviceRGBColor",
			   [NSArray arrayWithObjects:
				      @"redComponent",
				    @"blueComponent",
				    @"greenComponent",
				    @"alphaComponent",
				    @"colorSpaceName", nil],
			      @"GSCalibratedRGBColor",
			   [NSArray arrayWithObjects:
				      @"patternImage",
				    @"colorSpaceName", nil],
			      @"GSPatternColor",
			      nil];

      _mappedClassNames =
	[[NSDictionary alloc] initWithObjectsAndKeys:
				@"NSColor", @"GSNamedColor",
			      @"NSColor", @"GSWhiteColor",
			      @"NSColor", @"GSDeviceWhiteColor",
			      @"NSColor", @"GSCalibratedWhiteColor",
			      @"NSColor", @"GSDeviceCMYKColor",
			      @"NSColor", @"GSRGBColor",
			      @"NSColor", @"GSDeviceRGBColor",
			      @"NSColor", @"GSCalibratedRGBColor",
			      @"NSColor", @"GSPatternColor",
				@"NSView", @"GSTableCornerView",
			      @"NSMenu", @"GormNSMenu",
			      @"NSMenuView", @"GormNSMenuView",
			      @"NSWindow", @"GormNSWindow",
			      @"NSWindow", @"GormNSPanel",
			      @"NSPopUpButton", @"GormNSPopUpButton",
			      @"NSPopUpButtonCell", @"GormNSPopUpButtonCell",
			      @"NSBrowser", @"GormNSBrowser",
			      @"NSTableView", @"GormNSTableView",
			      @"NSOutlineView", @"GormNSOutlineView",
			      @"NSWindow", @"NSPanel",
			      @"NSMenuItem", @"NSMenuSeparator",
			      @"NSMenuItem", @"GSMenuSeparator",
			      nil];
      _excludedKeys =
	[[NSArray alloc] initWithObjects:
			 @"servicesProvider",
                         @"scriptingProperties",
			 @"servicesMenu",
			 @"nextResponder",
                         @"nextKeyView", @"previousKeyView", @"controlView",
                         @"interfaceStyle", @"userInterfaceLayoutDirection",
                         @"layerContentsRedrawPolicy", @"layerContentsPlacement",
                         @"collectionBehavior", @"autoPositionMask",
                         @"entryType", @"nextState", @"gradientType",
                         @"showsStateBy", @"highlightsBy",
			 @"supermenu",
			 @"attributedStringValue",
			 @"menuView", @"menu",
			 @"attributedAlternateTitle",
			 @"attributedTitle",
			 @"miniwindowImage",
			 @"menuItem",
			 @"titleCell",
			 @"target",
			 @"action",
			 @"textContainer",
			 @"subviews",
			 @"selectedRanges",
			 @"linkTextAttributes",
			 @"typingAttributes",
			 @"defaultParagraphStyle",
			 @"tableView",
			 @"previousText",
			 @"nextText",
			 @"needsDisplay",
			 @"postsFrameChangedNotifications",
			 @"postsBoundsChangedNotifications",
			 @"menuRepresentation",
			 @"submenu",
			 @"cornerView",
			 @"prototype",
			 @"keyCell",
			 @"isLenient",
			 @"toolbar",
			 @"cellBackgroundColor",
			 nil];
    }
}

/**
 * Archives a Gorm document, following the same error-reporting contract as
 * the GUX serialization API used by the GUX plugin.
 */
+ (NSData *) dataWithGormDocument: (GormDocument *)doc
                classNameMappings: (NSDictionary *)classNameMappings
                 errorDescription: (NSString **)errorDescription
{
  NSData *data = nil;

  if (errorDescription != NULL)
    *errorDescription = nil;
  NS_DURING
    {
      GormXIBArchiver *archiver = AUTORELEASE([[self alloc]
        initForWritingWithGormDocument: doc
                     classNameMappings: classNameMappings]);
      data = [archiver archivedData];
    }
  NS_HANDLER
    {
      if (errorDescription != NULL)
        *errorDescription = [[localException reason] copy];
      data = nil;
    }
  NS_ENDHANDLER

  return data;
}

/**
 * Initialize with GormDocument object to parse the XML from or into.
 */
- (instancetype) initForWritingWithGormDocument: (GormDocument *)doc
                               classNameMappings: (NSDictionary *)classNameMappings
{
  self = [super init];
  if (self != nil)
    {
      ASSIGN(_gormDocument, doc);
      _classNameMappings = [classNameMappings copy];
      _mappingDictionary = [[NSMutableDictionary alloc] init];
      _allIdentifiers = [[NSMutableArray alloc] init];
      _emittedIdentifiers = [[NSMutableSet alloc] init];
      _objectToIdentifier = RETAIN([NSMapTable weakToWeakObjectsMapTable]);
      _nextIdentifier = 1;
    }
  return self;
}

- (void) dealloc
{
  DESTROY(_gormDocument);
  DESTROY(_mappingDictionary);
  DESTROY(_allIdentifiers);
  DESTROY(_emittedIdentifiers);
  DESTROY(_objectToIdentifier);
  DESTROY(_classNameMappings);

  [super dealloc];
}

- (NSString *) _convertName: (NSString *)name
{
  NSString *className = name;

  // NSLog(@"Name = %@", name);

  if ([_classNameMappings objectForKey: name] != nil)
    {
      className = [_classNameMappings objectForKey: name];
    }
  else if ([_mappedClassNames objectForKey: name] != nil)
    {
      className = [_mappedClassNames objectForKey: name];
      // NSLog(@"%@ => %@", name, className);
    }

  NSString *result = className;

  // XIB element names omit design-tool and framework prefixes. Explicit
  // archive mappings above normally remove the design class in one step;
  // retain sequential normalization for objects from third-party palettes.
  if ([result hasPrefix: @"Gorm"])
    result = [result substringFromIndex: 4];
  if ([result hasPrefix: @"NS"] || [result hasPrefix: @"GS"])
    result = [result substringFromIndex: 2];

  // Lowercase the first letter of the class to make the element name
  result = [result lowercaseFirstCharacter];

  // Map certain names to XIB equivalents...
  if ([result isEqualToString: @"objectProxy"])
    {
      result = @"customObject";
    }

  // NSLog(@"Result = %@", result);

  return result;
}

- (BOOL) _isSameClass: (NSString *)className1
		  and: (NSString *)className2
{
  NSString *cc1 = [self _convertName: className1];
  NSString *cc2 = [self _convertName: className2];

  return [cc1 isEqualToString: cc2];
}

- (NSString *) _createIdentifierForObject: (id)obj
{
  NSString *result = nil;

  if (obj != nil)
    {
      result = [_objectToIdentifier objectForKey: obj];
      if (result == nil)
	{
	  if ([obj isKindOfClass: [GormObjectProxy class]])
	    {
	      NSString *className = [obj className];

	      if ([className isEqualToString: @"NSApplication"])
		{
		  result = @"-3";
		  return result;
		}
	      else if ([className isEqualToString: @"NSOwner"])
		{
		  result = @"-2";
		  return result;
		}
	      else if ([className isEqualToString: @"NSFirst"])
		{
		  result = @"-1";
		  return result;
		}
	    }
	  else if([obj isKindOfClass: [GormFilesOwner class]])
	    {
	      result = @"-2";
	      return result;
	    }
	  else if([obj isKindOfClass: [GormFirstResponder class]])
	    {
	      result = @"-1";
	      return result;
	    }
	  else
	    {
	      result = [_gormDocument nameForObject: obj];
	    }

	  // Encoding
	  NSString *originalName = AUTORELEASE([result copy]);
	  NSString *stackedResult = [NSString stringWithFormat: @"%@%@%@%@", result,
					      result, result, result];  // kludge...
	  //
	  result = [stackedResult hexString];
	  result = [result splitString];

	  // Object names are not necessarily unique.  Fall back to an ID from
	  // the same allocator used by connections and synthetic XIB objects.
	  if ([_allIdentifiers containsObject: result])
	    {
	      result = [self _createUniqueIdentifier];
	    }
	  else
	    {
	      [_allIdentifiers addObject: result];
	    }

	  if (originalName != nil)
	    {
	      // Map the name...
	      [_mappingDictionary setObject: originalName
				     forKey: result];
	    }

	  // Record the mapping of obj -> identifier...
	  [_objectToIdentifier setObject: result
				  forKey: obj];
	}
    }

  return result;
}

- (NSString *) _createUniqueIdentifier
{
  NSString *result = nil;

  do
    {
      NSString *value = [NSString stringWithFormat: @"%08lX",
				       (unsigned long)_nextIdentifier++];
      result = [value splitString];
    }
  while ([_allIdentifiers containsObject: result]);

  [_allIdentifiers addObject: result];
  return result;
}

- (BOOL) _isSingletonObject: (id)obj
{
  NSEnumerator *en = [_singletonObjects objectEnumerator];
  NSString *className = nil;

  while ((className = [en nextObject]) != nil)
    {
      Class singletonClass = NSClassFromString(className);

      if (singletonClass != Nil && [obj isKindOfClass: singletonClass])
	{
	  return YES;
	}
    }

  return NO;
}

- (NSString *) _userLabelForObject: (id)obj
{
  NSString *result = nil;

  if ([obj isKindOfClass: [GormObjectProxy class]])
    {
      NSString *className = [obj className];

      if ([className isEqualToString: @"NSApplication"])
	{
	  result = @"Application";
	}
      else if ([className isEqualToString: @"NSOwner"])
	{
	  result = @"File's Owner";
	}
      else if ([className isEqualToString: @"NSFirst"])
	{
	  result = @"First Responder";
	}
    }

  return result;
}

- (void) _createPlaceholderObjects: (NSXMLElement *)elem
{
  NSXMLElement *co = nil;
  NSXMLNode *attr = nil;
  GormFilesOwner *filesOwner = [_gormDocument filesOwner];
  NSString *ownerClassName = [filesOwner className];

  // File's Owner...
  co = [NSXMLNode elementWithName: @"customObject"];
  attr = [NSXMLNode attributeWithName: @"id" stringValue: @"-2"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"userLabel" stringValue: @"File's Owner"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"customClass" stringValue: ownerClassName];
  [co addAttribute: attr];
  [elem addChild: co];
  [self _addAllConnections: co fromObject: filesOwner];

  // First Responder
  co = [NSXMLNode elementWithName: @"customObject"];
  attr = [NSXMLNode attributeWithName: @"id" stringValue: @"-1"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"userLabel" stringValue: @"First Responder"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"customClass" stringValue: @"FirstResponder"];
  [co addAttribute: attr];
  [elem addChild: co];
  // Runtime loaders expect Owner, First Responder, then Application.
  // Application...
  co = [NSXMLNode elementWithName: @"customObject"];
  attr = [NSXMLNode attributeWithName: @"id" stringValue: @"-3"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"userLabel" stringValue: @"Application"];
  [co addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"customClass" stringValue: @"NSObject"];
  [co addAttribute: attr];
  [elem addChild: co];


}

- (NSArray *) _propertiesFromMethods: (NSArray *)methods
			   forObject: (id)obj
{
  NSEnumerator *en = [methods objectEnumerator];
  NSString *name = nil;
  NSMutableArray *result = [NSMutableArray array];

  while ((name = [en nextObject]) != nil)
    {
      if ([name isEqualToString: @"set"] == NO) // this is the [NSFont set] method... skip...
	{
	  NSString *substring = [name substringToIndex: 3];
	  if ([substring isEqualToString: @"set"])
	    {
	      NSString *os = [[name substringFromIndex: 3]
			       stringByReplacingOccurrencesOfString: @":"
							 withString: @""];
	      NSString *s = [os lowercaseFirstCharacter];
	      NSString *iss = [NSString stringWithFormat: @"is%@", os];

	      if ([methods containsObject: s])
		{
		  SEL sel = NSSelectorFromString(s);
		  if (sel != NULL)
		    {
		      NSDebugLog(@"selector = %@",s);
		      if ([obj respondsToSelector: sel]) // if it has a normal getting, fine...
			{
			  [result addObject: s];
			}
		    }
		}
	      else if ([methods containsObject: iss])
		{
		  NSDebugLog(@"***** retrying with getter name: %@", iss);
		  SEL sel = NSSelectorFromString(iss);
		  if (sel != nil)
		    {
		      if ([obj respondsToSelector: sel])
			{
			  NSDebugLog(@"Added... %@", iss);
			  [result addObject: iss];
			}
		    }
		}
	    }
	}
    }

  return result;
}

- (void) _addRect: (NSRect)r toElement: (NSXMLElement *)elem withName: (NSString *)name
{
  NSXMLElement *rectElem = [NSXMLNode elementWithName: @"rect"];
  NSXMLNode *attr = nil;

  attr = [NSXMLNode attributeWithName: @"key" stringValue: name];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"x" stringValue: [NSString stringWithFormat: @"%.17g", (double)r.origin.x]];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"y" stringValue: [NSString stringWithFormat: @"%.17g", (double)r.origin.y]];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"width" stringValue: [NSString stringWithFormat: @"%.17g", (double)r.size.width]];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"height" stringValue: [NSString stringWithFormat: @"%.17g", (double)r.size.height]];
  [rectElem addAttribute: attr];

  [elem addChild: rectElem];
}

- (void) _addSize: (NSSize)size toElement: (NSXMLElement *)elem withName: (NSString *)name
{
  NSXMLElement *rectElem = [NSXMLNode elementWithName: @"size"];
  NSXMLNode *attr = nil;

  attr = [NSXMLNode attributeWithName: @"key" stringValue: name];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"width" stringValue: [NSString stringWithFormat: @"%.17g", (double)size.width]];
  [rectElem addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"height" stringValue: [NSString stringWithFormat: @"%.17g", (double)size.height]];
  [rectElem addAttribute: attr];

  [elem addChild: rectElem];
}

- (void) _addPoint: (NSPoint)point toElement: (NSXMLElement *)elem withName: (NSString *)name
{
  NSXMLElement *pointElem = [NSXMLNode elementWithName: @"point"];

  [pointElem addAttribute: [NSXMLNode attributeWithName: @"key" stringValue: name]];
  [pointElem addAttribute: [NSXMLNode attributeWithName: @"x"
					 stringValue: [NSString stringWithFormat: @"%.17g", (double)point.x]]];
  [pointElem addAttribute: [NSXMLNode attributeWithName: @"y"
					 stringValue: [NSString stringWithFormat: @"%.17g", (double)point.y]]];
  [elem addChild: pointElem];
}

- (void) _addKeyEquivalent: (NSString *)ke toElement: (NSXMLElement *)elem
{
  if ([ke isEqualToString: @""] == NO)
    {
      NSCharacterSet *cs = [NSCharacterSet alphanumericCharacterSet];
      unichar c = [ke characterAtIndex: 0];

      if ([cs characterIsMember: c])
	{
	  NSXMLNode *attr = [NSXMLNode attributeWithName: @"keyEquivalent" stringValue: ke];
	  [elem addAttribute: attr];
	}

      NSDebugLog(@"elem = %@", elem);
    }
}

- (void) _addKeyEquivalentModifierMask: (NSUInteger)mask toElement: (NSXMLElement *)elem
{
  NSXMLNode *attr = nil;

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wtautological-bitwise-compare"
  NSDebugLog(@"keyEquivalentModifierMask = %ld, element = %@", mask, elem);
  if ([elem attributeForName: @"keyEquivalent"] != nil)
    {
      if (mask & NSCommandKeyMask)
	{
	  attr = [NSXMLNode attributeWithName: @"command" stringValue: @"YES"];
	  [elem addAttribute: attr];
	}
      if (mask & NSShiftKeyMask)
	{
	  attr = [NSXMLNode attributeWithName: @"shift" stringValue: @"YES"];
	  [elem addAttribute: attr];
	}
      if (mask & NSControlKeyMask)
	{
	  attr = [NSXMLNode attributeWithName: @"control" stringValue: @"YES"];
	  [elem addAttribute: attr];
	}
      if (mask & NSAlternateKeyMask)
	{
	  attr = [NSXMLNode attributeWithName: @"option" stringValue: @"YES"];
	  [elem addAttribute: attr];
	}
    }
#pragma GCC diagnostic pop
}

- (void) _addWindowStyleMask: (NSUInteger)mask toElement: (NSXMLElement *)elem
{
  NSXMLNode *attr = nil;

  NSDebugLog(@"styleMask = %ld, element = %@", mask, elem);

  NSXMLElement *styleMaskElem = [NSXMLNode elementWithName: @"windowStyleMask"];

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wtautological-bitwise-compare"
  if (mask & NSWindowStyleMaskTitled)
    {
      attr = [NSXMLNode attributeWithName: @"titled" stringValue: @"YES"];
      [styleMaskElem addAttribute: attr];
    }
  if (mask & NSWindowStyleMaskClosable)
    {
      attr = [NSXMLNode attributeWithName: @"closable" stringValue: @"YES"];
      [styleMaskElem addAttribute: attr];
    }
  if (mask & NSWindowStyleMaskMiniaturizable)
    {
      attr = [NSXMLNode attributeWithName: @"miniaturizable" stringValue: @"YES"];
      [styleMaskElem addAttribute: attr];
    }
  if (mask & NSWindowStyleMaskResizable)
    {
      attr = [NSXMLNode attributeWithName: @"resizable" stringValue: @"YES"];
      [styleMaskElem addAttribute: attr];
    }
#pragma GCC diagnostic pop

  attr = [NSXMLNode attributeWithName: @"key" stringValue: @"styleMask"];
  [styleMaskElem addAttribute: attr];

  [elem addChild: styleMaskElem];
}

- (void) _addButtonType: (NSString *)buttonTypeString toElement: (NSXMLElement *)elem
{
  NSXMLNode *attr = nil;

  [elem removeAttributeForName: @"type"];
  attr = [NSXMLNode attributeWithName: @"type" stringValue: buttonTypeString];
  [elem addAttribute: attr];

  if ([buttonTypeString isEqualToString: @"check"]
      || [buttonTypeString isEqualToString: @"radio"])
    {
      [elem removeAttributeForName: @"imagePosition"];
      attr = [NSXMLNode attributeWithName: @"imagePosition" stringValue: @"left"];
      [elem addAttribute: attr];
    }
}

- (void) _addAlignment: (NSUInteger)alignment toElement: (NSXMLElement *)elem
{
  NSXMLNode *attr = nil;
  NSString *string = nil;

  switch (alignment)
    {
    case NSLeftTextAlignment:
      string = @"left";
      break;
    case NSRightTextAlignment:
      string = @"right";
      break;
    case NSCenterTextAlignment:
      string = @"center";
      break;
    case NSJustifiedTextAlignment:
      string = @"justified";
      break;
    case NSNaturalTextAlignment:
      string = @"natural";
      break;
    }

  attr = [NSXMLNode attributeWithName: @"alignment" stringValue: string];
  [elem addAttribute: attr];
}

- (void) _addBezelStyleForObject: (id)obj
		       toElement: (NSXMLElement *)elem
{
  NSString *result = nil;
  NSXMLNode *attr = nil;

  if ([obj isKindOfClass: [NSButtonCell class]])
    {
      NSBezelStyle bezel = (NSBezelStyle)[obj bezelStyle] - 1;
      NSArray *bezelTypeArray = [NSArray arrayWithObjects:
					   @"rounded",
					 @"regularSquare",
					 @"thick",
					 @"thicker",
					 @"disclosure",
					 @"shadowlessSquare",
					 @"circular",
					 @"texturedSquare",
					 @"helpButton",
					 @"smallSquare",
					 @"texturedRounded",
					 @"roundRect",
					 @"recessed",
					 @"roundedDisclosure",
					 @"next",
					 @"pushButton",
					 @"smallIconButton",
					 @"mediumIconButton",
					 @"largeIconButton", nil];
      if (bezel >= 0 && bezel <= 18)
	{
	  result = [bezelTypeArray objectAtIndex: bezel];
	}
    }
  else if ([obj isKindOfClass: [NSTextFieldCell class]])
    {
      NSTextFieldBezelStyle bezel = (NSTextFieldBezelStyle)[obj bezelStyle];
      NSArray *bezelTypeArray = [NSArray arrayWithObjects:
					   @"square",
					 @"rounded", nil];

      if (bezel >= 0 && bezel <= 1)
	{
	  result = [bezelTypeArray objectAtIndex: bezel];
	}
    }

  if (result != nil)
    {
      attr = [NSXMLNode attributeWithName: @"bezelStyle" stringValue: result];
      [elem addAttribute: attr];
    }
}

- (void) _addBorderStyle: (BOOL)bordered toElement: (NSXMLElement *)elem
{
  if (bordered)
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: @"borderStyle" stringValue: @"border"];
      [elem addAttribute: attr];
    }
}

- (void) _addAutoresizingMask: (NSAutoresizingMaskOptions)m toElement: (NSXMLElement *)elem
{
  if (m != 0)
    {
      NSXMLElement *autoresizingMaskElem = [NSXMLNode elementWithName: @"autoresizingMask"];
      NSXMLNode *attr = nil;

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wtautological-bitwise-compare"
      if (m & NSViewWidthSizable)
	{
	  attr = [NSXMLNode attributeWithName: @"widthSizable" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
      if (m & NSViewHeightSizable)
	{
	  attr = [NSXMLNode attributeWithName: @"heightSizable" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
      if (m & NSViewMaxXMargin)
	{
	  attr = [NSXMLNode attributeWithName: @"flexibleMaxX" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
      if (m & NSViewMaxYMargin)
	{
	  attr = [NSXMLNode attributeWithName: @"flexibleMaxY" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
      if (m & NSViewMinXMargin)
	{
	  attr = [NSXMLNode attributeWithName: @"flexibleMinX" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
      if (m & NSViewMinYMargin)
	{
	  attr = [NSXMLNode attributeWithName: @"flexibleMinY" stringValue: @"YES"];
	  [autoresizingMaskElem addAttribute: attr];
	}
#pragma GCC diagnostic pop

      attr = [NSXMLNode attributeWithName: @"key" stringValue: @"autoresizingMask"];
      [autoresizingMaskElem addAttribute: attr];

      [elem addChild: autoresizingMaskElem];
    }
}

- (void) _addTitlePosition: (NSTitlePosition)p toElement: (NSXMLElement *)elem
{
  NSString *result = nil;

  switch (p)
    {
    case NSNoTitle:
      result = @"noTitle";
      break;
    case NSAboveTop:
      result = @"aboveTop";
      break;
    case NSAtTop:
      break;
    case NSBelowTop:
      result = @"belowTop";
      break;
    case NSAboveBottom:
      result = @"aboveBottom";
      break;
    case NSAtBottom:
      result = @"atBottom";
      break;
    case NSBelowBottom:
      result = @"belowBottom";
      break;
    }

  if (result != nil)
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: @"titlePosition" stringValue: result];
      [elem addAttribute: attr];
    }
}

- (void) _addTableColumns: (NSArray *)cols toElement: (NSXMLElement *)elem
{
  if ([cols count] > 0)
    {
      NSXMLElement *tblColElem = [NSXMLNode elementWithName: @"tableColumns"];
      NSEnumerator *en = [cols objectEnumerator];
      id col = nil;

      // NSLog(@"cols = %@", cols);
      while ((col = [en nextObject]) != nil)
	{
	  [self _collectObjectsFromObject: col
			       withParent: tblColElem];
	}

      [elem addChild: tblColElem];
    }
}

- (void) _addBoolean: (BOOL)flag withName: (NSString *)name  toElement: (NSXMLElement *)elem
{
  if (flag == YES)
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: name
					 stringValue: @"YES"];
      [elem addAttribute: attr];

      // Somewhat kludgy fix for button border problem...
      if ([name isEqualToString: @"bordered"])
	{
	  attr = [NSXMLNode attributeWithName: @"borderStyle"
				  stringValue: @"border"];
	  [elem addAttribute: attr];
	}
    }
}

- (void) _addFloat: (CGFloat)f withName: (NSString *)name  toElement: (NSXMLElement *)elem
{
  NSString *val = [NSString stringWithFormat: @"%.1f",f];
  NSXMLNode *attr = [NSXMLNode attributeWithName: name
				     stringValue: val];
  [elem addAttribute: attr];
}

- (void) _addString: (NSString *)val withName: (NSString *)name  toElement: (NSXMLElement *)elem
{
  if (val != nil && [val isEqualToString: @""] == NO)
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: name
					 stringValue: val];
      [elem addAttribute: attr];
    }
}

- (void) _addCellsFromMatrix: (NSMatrix *)matrix toElement: (NSXMLElement *)elem
{
  NSUInteger itemsPerCol = [matrix numberOfColumns];
  NSUInteger itemsPerRow = [matrix numberOfRows];
  NSUInteger c = 0;
  NSUInteger r = 0;
  NSArray *cells = [matrix cells];
  NSUInteger count = [cells count];
  NSUInteger i = 0;
  NSXMLElement *cellsElem = [NSXMLNode elementWithName: @"cells"];
  NSString *cellClass = nil;

  /* Matrix geometry is independent of its outer view frame. These accessors
   * can have ABI-specific struct encodings, so do not rely on reflection. */
  [self _addSize: [matrix cellSize] toElement: elem withName: @"cellSize"];
  [self _addSize: [matrix intercellSpacing] toElement: elem withName: @"intercellSpacing"];

  NSDebugLog(@"cells = %@\nelem = %@", [matrix cells], elem);
  NSDebugLog(@"Matrix: col = %ld x row = %ld", itemsPerCol, itemsPerRow);

  if (count > 0)
    {
      [elem addChild: cellsElem];
      for (c = 0; c < itemsPerCol; c++)
	{
	  NSXMLElement *columnElem = [NSXMLNode elementWithName: @"column"];

	  for (r = 0; r < itemsPerRow; r++)
	    {
	      id cell = nil;

	      i = (r * itemsPerCol) + c;

	      // If we go past the end of the array...
	      if (i >= count)
		{
		  continue;
		}

	      cell = [cells objectAtIndex: i];
	      if (cellClass == nil)
		{
		  cellClass = NSStringFromClass([cell class]);
		}

	      [self _collectObjectsFromObject: cell
				   withParent: columnElem];
	    }
	  [cellsElem addChild: columnElem];
	}
    }

  // Add the cell class, so that it doesn't crash on reload...
  if (cellClass != nil)
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: @"cellClass" stringValue: cellClass];
      [elem addAttribute: attr];
    }
  else
    {
      NSXMLNode *attr = [NSXMLNode attributeWithName: @"cellClass" stringValue: @"NSButtonCell"];
      [elem addAttribute: attr];
    }
}

- (void) _addHoldingPrioritiesForSplitView: (NSSplitView *)sv toElement: (NSXMLElement *)elem
{
  NSUInteger count = [[sv subviews] count];
  NSXMLElement *holdingPrioritiesElement = [NSXMLNode elementWithName: @"holdingPriorities"];
  NSUInteger i = 0;

  for (i = 0; i < count; i++)
    {
      NSXMLElement *realElement = [NSXMLNode elementWithName: @"real"];
      NSXMLNode *attr = [NSXMLNode attributeWithName: @"value" stringValue: @"250"]; // default value

      [realElement addAttribute: attr];
      [holdingPrioritiesElement addChild: realElement];
    }

  [elem addChild: holdingPrioritiesElement];
}

- (void) _addProperty: (NSString *)name
	     withType: (NSString *)type
	    toElement: (NSXMLElement *)elem
	   fromObject: (id)obj
{
  NSString *objClassName = NSStringFromClass([obj class]);

  if ([_excludedKeys containsObject: name])
    {
      NSDebugLog(@"skipping %@", name);
      return; // do not process anything in the excluded key list...
    }

  if ([_skipClass containsObject: objClassName] || objClassName == nil)
    {
      return;
    }

  /* XIB recreates the browser's cells and columns. NSBrowserCell is not
   * exported, so references to its cell/prototype would also dangle. */
  if ([obj isKindOfClass: [NSBrowser class]]
      && ([name isEqualToString: @"cell"]
          || [name isEqualToString: @"cellPrototype"]))
    return;

  /* Ruler getters lazily create views; do not create invisible runtime
   * objects while exporting an ordinary scroll view. */
  if ([obj isKindOfClass: [NSScrollView class]]
      && ([name isEqualToString: @"horizontalRulerView"]
          || [name isEqualToString: @"verticalRulerView"])
      && ![obj rulersVisible])
    return;
  if ([name isEqualToString: @"cell"]
      && ([obj isKindOfClass: [NSTableView class]]
          || [obj isKindOfClass: [NSScroller class]]))
    return; // These controls do not store an inherited NSControl cell in XIB.

  /* Legacy GNUstep view archives do not initialize alphaValue, leaving
   * otherwise visible palette controls at zero. Cocoa honors that value and
   * makes the exported controls invisible. Match the GUX compatibility repair
   * without mutating the document. Preserve meaningful nonzero opacity and
   * leave window alpha (which has a separate archive contract) alone. */
  if ([name isEqualToString: @"alphaValue"]
      && [obj isKindOfClass: [NSView class]])
    {
      CGFloat alpha = [obj alphaValue];
      [self _addFloat: alpha <= 0.0 ? 1.0 : alpha
            withName: name toElement: elem];
      return;
    }

  /* NSMatrix inherits NSControl.cell, but XIB persists its cells by row and
   * column. The inherited cell is an implementation detail, not a child. */
  if ([name isEqualToString: @"cell"] && [obj isKindOfClass: [NSMatrix class]])
    return;
  if ([obj isKindOfClass: [NSMatrix class]]
      && ([name isEqualToString: @"cellSize"]
          || [name isEqualToString: @"intercellSpacing"]))
    return; // Written once with the matrix's cells.

  /* NSCell.type is a content-kind enum, whereas XIB buttonCell.type is a
   * button-behavior enum. Never let reflective property discovery overwrite
   * the latter with NSTextCellType (1). */
  if ([name isEqualToString: @"type"] && [obj isKindOfClass: [NSCell class]])
    {
      if ([obj isKindOfClass: [NSButtonCell class]])
        [self _addButtonType: [obj buttonTypeString] toElement: elem];
      return;
    }

  if ([name isEqualToString: @"alignment"])
    {
      [self _addAlignment: [obj alignment] toElement: elem];
      return;
    }
  if ([name isEqualToString: @"titleAlignment"]
      && [obj isKindOfClass: [NSFormCell class]])
    {
      NSXMLElement *title = [NSXMLNode elementWithName: @"title"];
      [self _addAlignment: [obj titleAlignment] toElement: title];
      [elem addAttribute: [NSXMLNode attributeWithName: name
        stringValue: [[title attributeForName: @"alignment"] stringValue]]];
      return;
    }
  if ([name isEqualToString: @"bezelStyle"])
    {
      [self _addBezelStyleForObject:
        [obj respondsToSelector: @selector(cell)] ? [obj cell] : obj
                         toElement: elem];
      return;
    }

  /* XIB uses symbolic tokens, not the integer values used by AppKit's
   * accessors. Empty tokens denote the schema default, which is omitted.
   * Keep this before the generic integer/NSNumber paths. KVC boxes the
   * actual return type, including signed NSMixedState, without an IMP cast. */
  {
    static NSDictionary *enums = nil;
    NSString *tokens;
    if (enums == nil)
      enums = [[NSDictionary alloc] initWithObjectsAndKeys:
        @"regular small mini", @"controlSize",
        @"default blue graphite clear", @"controlTint",
        @"default none exterior", @"focusRingType",
        @"wordWrapping charWrapping clipping truncatingHead truncatingTail truncatingMiddle", @"lineBreakMode",
        @"proportionallyDown axesIndependently none proportionallyUpOrDown", @"imageScaling",
        @"none only left right bottom top overlaps", @"imagePosition",
        @"noArrow arrowAtCenter arrowAtBottom", @"arrowPosition",
        @"minX minY maxX maxY", @"preferredEdge",
        @"primary secondary separator oldStyle custom", @"boxType",
        @"none line bezel groove", @"borderType",
        @"radio highlight list track", @"mode",
        @"light dark raised lowered", @"backgroundStyle",
        @"retained nonretained buffered", @"backingType", nil];
    tokens = [enums objectForKey: name];
    if ([obj isKindOfClass: [NSImageView class]]
        || [obj isKindOfClass: [NSImageCell class]])
      {
        if ([name isEqualToString: @"imageAlignment"])
          tokens = @"center top topLeft topRight left bottom bottomLeft bottomRight right";
        else if ([name isEqualToString: @"imageFrameStyle"])
          tokens = @"none photo grayBezel groove button";
      }
    if ([name isEqualToString: @"selectionGranularity"]
        && [obj isKindOfClass: [NSTextView class]])
      tokens = @" word paragraph"; // Character selection is the omitted default.
    if ([obj isKindOfClass: [NSTableView class]])
      {
        if ([name isEqualToString: @"columnAutoresizingStyle"])
          tokens = @"none uniform sequential reverseSequential lastColumnOnly firstColumnOnly";
        else if ([name isEqualToString: @"rowSizeStyle"])
          tokens = @"custom small medium large";
        else if ([name isEqualToString: @"selectionHighlightStyle"])
          {
            NSInteger style = [obj selectionHighlightStyle];
            NSString *token = style == NSTableViewSelectionHighlightStyleNone ? @"none"
              : style == NSTableViewSelectionHighlightStyleRegular ? @"regular"
              : style == NSTableViewSelectionHighlightStyleSourceList ? @"sourceList" : nil;
            if (token == nil)
              [NSException raise: NSInvalidArgumentException
                          format: @"Unsupported selection highlight style: %ld", (long)style];
            [elem removeAttributeForName: name];
            [elem addAttribute: [NSXMLNode attributeWithName: name stringValue: token]];
            return;
          }
      }
    if ([obj isKindOfClass: [NSScrollView class]])
      {
        if ([name isEqualToString: @"horizontalScrollElasticity"]
            || [name isEqualToString: @"verticalScrollElasticity"])
          tokens = @" none allowed"; // Omit automatic (the XIB default).
        else if ([name isEqualToString: @"scrollerKnobStyle"])
          tokens = @" dark light";
      }
    if ([obj isKindOfClass: [NSScroller class]])
      {
        if ([name isEqualToString: @"knobStyle"])
          tokens = @" dark light";
        else if ([name isEqualToString: @"arrowsPosition"])
          tokens = @"default default none"; // Cocoa has no min-end variant.
      }
    if ([name isEqualToString: @"scrollerStyle"]
        && ([obj isKindOfClass: [NSScrollView class]]
            || [obj isKindOfClass: [NSScroller class]]))
      tokens = @"legacy overlay";
    if ([name isEqualToString: @"orientation"]
        && [obj isKindOfClass: [NSRulerView class]])
      tokens = @"horizontal vertical";
    if ([name isEqualToString: @"columnResizingType"]
        && [obj isKindOfClass: [NSBrowser class]])
      tokens = @" auto user"; // No resizing is the omitted schema default.
    if ([obj isKindOfClass: [NSSlider class]]
        || [obj isKindOfClass: [NSSliderCell class]])
      {
        if ([name isEqualToString: @"sliderType"])
          tokens = @"linear circular";
        else if ([name isEqualToString: @"tickMarkPosition"])
          tokens = @"below above";
      }
    /* "style" has different enum domains on different AppKit classes. */
    if ([name isEqualToString: @"style"]
        && [obj isKindOfClass: [NSProgressIndicator class]])
      tokens = @"bar spinning";
    if (tokens != nil || [name isEqualToString: @"state"]
        || [name isEqualToString: @"baseWritingDirection"]
        || [name isEqualToString: @"titleBaseWritingDirection"])
      {
        NSInteger value = [[obj valueForKey: name] integerValue];
        NSString *token = nil;
        if ([name isEqualToString: @"state"])
          {
            if (value == NSOnState) token = @"on";
            else if (value == NSMixedState) token = @"mixed";
            else if (value == NSOffState) token = @"";
          }
        else if ([name isEqualToString: @"baseWritingDirection"]
                 || [name isEqualToString: @"titleBaseWritingDirection"])
          {
            if (value == -1) token = @"";
            else if (value == 0) token = @"leftToRight";
            else if (value == 1) token = @"rightToLeft";
          }
        else if ([name isEqualToString: @"controlTint"])
          {
            /* NSControlTint is sparse: default=0, blue=1, graphite=6, clear=7. */
            if (value == 0) token = @"default";
            else if (value == 1) token = @"blue";
            else if (value == 6) token = @"graphite";
            else if (value == 7) token = @"clear";
          }
        else
          {
            NSArray *values = [tokens componentsSeparatedByString: @" "];
            if (value >= 0 && (NSUInteger)value < [values count])
              token = [values objectAtIndex: value];
          }
        if (token == nil)
          [NSException raise: NSInvalidArgumentException
                      format: @"Unsupported XIB enum %@.%@ = %ld",
                              objClassName, name, (long)value];
        [elem removeAttributeForName: name];
        if ([token length] != 0
            && !([name isEqualToString: @"backingType"] && value == NSBackingStoreBuffered)
            && !([name isEqualToString: @"imageScaling"]
                 && [obj isKindOfClass: [NSButtonCell class]]
                 && value == NSImageScaleNone))
          [elem addAttribute: [NSXMLNode attributeWithName: name stringValue: token]];
        return;
      }
  }

  if ([name isEqualToString: @"cells"]
      && [obj isKindOfClass: [NSMatrix class]])
    {
      [self _addCellsFromMatrix: obj toElement: elem];
      return;
    }

  // Skip image and alternateImage properties for check/radio button cells - type attribute handles this
  if (([name isEqualToString: @"image"] || [name isEqualToString: @"alternateImage"])
      && [obj isKindOfClass: [NSButtonCell class]])
    {
      NSString *buttonTypeString = [obj buttonTypeString];
      if ([buttonTypeString isEqualToString: @"check"]
	  || [buttonTypeString isEqualToString: @"radio"])
	{
	  // Ensure the type attribute is set correctly in the XML
	  [self _addButtonType: buttonTypeString toElement: elem];
	  return; // Don't encode the GSSwitch/GSRadio images for check/radio buttons
	}
    }

  if ([type isEqualToString: @"id"]) // clz != nil) // type is a class
    {
      SEL s = NSSelectorFromString(name);

      if (s != NULL)
	{
	  if ([obj respondsToSelector: s])
	    {
	      id o = [obj performSelector: s];
	      if (o != nil)
		{
		  NSString *newName = [_methodToKeyName objectForKey: name];

		  if (newName != nil)
		    {
		      name = newName;
		    }

		  if ([o isKindOfClass: [NSString class]]
		      || [o isKindOfClass: [NSNumber class]])
		    {
		      if ([o isKindOfClass: [NSString class]]
			  && [_valueMapping objectForKey: o] != nil)
			{
			  o = [_valueMapping objectForKey: o];
			}
		      else if ([o isKindOfClass: [NSNumber class]])
			{
			  o = [o stringValue];
			}

		      if ([name isEqualToString: @"keyEquivalent"])
			{
			  [self _addKeyEquivalent: o
					toElement: elem];
			}
		      else if (o != nil && [o isEqualToString: @""] == NO)
			{
			  NSXMLNode *attr = [NSXMLNode attributeWithName: name
							     stringValue: o];
			  [elem addAttribute: attr];
			}
		    }
		  else if ([o isKindOfClass: [NSArray class]])
		    {
		      NSXMLElement *collection = [NSXMLNode elementWithName: name];
		      NSEnumerator *objectEnumerator = [o objectEnumerator];
		      id member = nil;

		      while ((member = [objectEnumerator nextObject]) != nil)
			[self _collectObjectsFromObject: member withParent: collection];
		      if ([collection childCount] > 0)
			[elem addChild: collection];
		    }
		  else
		    {
		      NSString *className = NSStringFromClass([o class]);

		      if ([self _isSingletonObject: o] == NO
			  || [_externallyReferencedClasses containsObject: className])
			{
			  NSString *ident = [self _createIdentifierForObject: o];
			  NSXMLNode *attr = [NSXMLNode attributeWithName: name
							     stringValue: ident];
			  [elem addAttribute: attr];
			}

		      if ([_skipCollectionForKey containsObject: name] == NO)
			{
			  [self _collectObjectsFromObject: o
						   forKey: name
					       withParent: elem];
			}
		    }
		}
	    }
	}
    }
  else if ([type isEqualToString: @"NSRect"])
    {
      SEL sel = NSSelectorFromString(name);
      if (sel != NULL)
	{
	  IMP imp = [obj methodForSelector: sel];

	  if (imp != NULL)
	    {
	      NSRect f = ((NSRect (*)(id, SEL))imp)(obj, sel);
	      [self _addRect: f toElement: elem withName: name];

	    }
	}
    }
  else if ([type isEqualToString: @"NSSize"])
    {

	SEL sel = NSSelectorFromString(name);
	if (sel != NULL)
	{
	  IMP imp = [obj methodForSelector: sel];

	  if (imp != NULL)
	    {
	      NSSize s = ((NSSize (*)(id, SEL))imp)(obj, sel);
	      [self _addSize: s toElement: elem withName: name];
	    }
	}
    }
  else if ([type isEqualToString: @"NSPoint"])
    {
      SEL sel = NSSelectorFromString(name);
      IMP imp = (sel != NULL) ? [obj methodForSelector: sel] : NULL;

      if (imp != NULL)
	[self _addPoint: ((NSPoint (*)(id, SEL))imp)(obj, sel)
		 toElement: elem withName: name];
    }
  else if ([type isEqualToString: @"CGFloat"])
    {
      NSString *keyName = name;
      SEL sel = NSSelectorFromString(name);
      if (sel != NULL)
	{
	  IMP imp = [obj methodForSelector: sel];

	  if (imp != NULL)
	    {
	      CGFloat f = ((CGFloat (*)(id, SEL))imp)(obj, sel);

	      [self _addFloat: f
		     withName: keyName
		    toElement: elem];
	    }
	}
    }
  else if ([type isEqualToString: @"float"])
    {
      SEL sel = NSSelectorFromString(name);
      IMP imp = (sel != NULL) ? [obj methodForSelector: sel] : NULL;

      if (imp != NULL)
	{
	  float f = ((float (*)(id, SEL))imp)(obj, sel);
	  [self _addFloat: (CGFloat)f withName: name toElement: elem];
	}
    }
  else if ([type isEqualToString: @"BOOL"] || [type isEqualToString: @"bool"])
    {
      NSString *keyName = name;

      if ([name length] > 2 && [name hasPrefix: @"is"])
	{
	  keyName = [name substringFromIndex: 2];
	  keyName = [keyName lowercaseFirstCharacter];
	}

      SEL sel = NSSelectorFromString(name);
      if (sel != NULL)
	{
	  IMP imp = [obj methodForSelector: sel];

	  if (imp != NULL)
	    {
	      BOOL f = ((BOOL (*)(id, SEL))imp)(obj, sel);

	      [self _addBoolean: f
		       withName: keyName
		      toElement: elem];
	    }
	}
    }
  else if ([name isEqualToString: @"keyEquivalentModifierMask"])
    {
      NSUInteger k = [obj keyEquivalentModifierMask];
      [self _addKeyEquivalentModifierMask: k toElement: elem];
    }
  else if ([name isEqualToString: @"buttonType"])
    {
      NSString *buttonTypeString = [obj buttonTypeString];
      [self _addButtonType: buttonTypeString
		 toElement: elem];
    }
  else if ([name isEqualToString: @"autoresizingMask"])
    {
      NSAutoresizingMaskOptions m = [obj autoresizingMask];
      [self _addAutoresizingMask: m
		       toElement: elem];
    }
  else if ([name isEqualToString: @"alignment"] && [obj respondsToSelector: @selector(cell)] == NO)
    {
      [self _addAlignment: [obj alignment]
		toElement: elem];
    }
  else if ([name isEqualToString: @"bezelStyle"] && [obj respondsToSelector: @selector(cell)] == NO)
    {
      [self _addBezelStyleForObject: obj
			  toElement: elem];
    }
  else if ([name isEqualToString: @"isBordered"] && [obj respondsToSelector: @selector(cell)] == NO)
    {
      BOOL bordered = [obj isBordered];
      NSDebugLog(@"Handling isBordered...");
      [self _addBorderStyle: bordered
		  toElement: elem];
    }
  else if ([name isEqualToString: @"titlePosition"])
    {
      NSTitlePosition p = [obj titlePosition];
      [self _addTitlePosition: p
		    toElement: elem];
    }
  else if ([type isEqualToString: @"char"]
	   || [type isEqualToString: @"int"]
	   || [type isEqualToString: @"short"]
	   || [type isEqualToString: @"long"]
	   || [type isEqualToString: @"long long"])
    {
      SEL sel = NSSelectorFromString(name);
      IMP imp = (sel != NULL) ? [obj methodForSelector: sel] : NULL;

      if (imp != NULL)
	{
	  long long value;
	  if ([type isEqualToString: @"char"])
	    value = ((char (*)(id, SEL))imp)(obj, sel);
	  else if ([type isEqualToString: @"short"])
	    value = ((short (*)(id, SEL))imp)(obj, sel);
	  else if ([type isEqualToString: @"int"])
	    value = ((int (*)(id, SEL))imp)(obj, sel);
	  else if ([type isEqualToString: @"long"])
	    value = ((long (*)(id, SEL))imp)(obj, sel);
	  else
	    value = ((long long (*)(id, SEL))imp)(obj, sel);
	  [elem addAttribute: [NSXMLNode attributeWithName: name
					 stringValue: [NSString stringWithFormat: @"%lld", value]]];
	}
    }
  else if ([type isEqualToString: @"unsigned int"]
	   || [type isEqualToString: @"unsigned short"]
	   || [type isEqualToString: @"unsigned long"]
	   || [type isEqualToString: @"unsigned long long"])
    {
      SEL sel = NSSelectorFromString(name);
      IMP imp = (sel != NULL) ? [obj methodForSelector: sel] : NULL;

      if (imp != NULL)
	{
	  unsigned long long value;
	  if ([type isEqualToString: @"unsigned short"])
	    value = ((unsigned short (*)(id, SEL))imp)(obj, sel);
	  else if ([type isEqualToString: @"unsigned int"])
	    value = ((unsigned int (*)(id, SEL))imp)(obj, sel);
	  else if ([type isEqualToString: @"unsigned long"])
	    value = ((unsigned long (*)(id, SEL))imp)(obj, sel);
	  else
	    value = ((unsigned long long (*)(id, SEL))imp)(obj, sel);
	  [elem addAttribute: [NSXMLNode attributeWithName: name
					 stringValue: [NSString stringWithFormat: @"%llu", value]]];
	}
    }
}

- (void) _addPropertiesFromArray: (NSArray *)props toElement: (NSXMLElement *)elem fromObject: (id)obj
{
  if ([props count] > 0)
    {
      NSEnumerator *en = [props objectEnumerator];
      NSString *name = nil;

      while ((name = [en nextObject]) != nil)
	{
	  SEL sel = NSSelectorFromString(name);
	  if (sel != NULL)
	    {
	      if ([obj respondsToSelector: sel] == NO)
		continue;

	      if ([_excludedKeys containsObject: name])
		continue;

	      NSMethodSignature *sig = [obj methodSignatureForSelector: sel];
	      if (sig != NULL)
		{
		  const char *ctype = [sig methodReturnType];
		  if (ctype != NULL)
		    {
		      NSString *ctypeString = [NSString stringWithCString: ctype
								 encoding: NSUTF8StringEncoding];
		      NSString *type = [_signatures objectForKey: ctypeString];

		      if (type != nil)
			{
			  [self _addProperty: name withType: type toElement: elem fromObject: obj];
			}
		    }
		}
	    }
	}
    }
}

- (void) _addAllProperties: (NSXMLElement *)elem fromObject: (id)obj
{
  /* Combo-box view and cell have different XIB contracts. Forwarding
   * accessors on NSComboBox are not attributes of the view element. */
  if ([obj isKindOfClass: [NSComboBox class]])
    {
      [self _addPropertiesFromArray: [@"cell alphaValue isHidden autoresizingMask toolTip"
        componentsSeparatedByString: @" "] toElement: elem fromObject: obj];
      [elem removeAttributeForName: @"cell"]; // The keyed child supplies it.
      return;
    }
  if ([obj isKindOfClass: [NSComboBoxCell class]])
    {
      [self _addPropertiesFromArray:
        [@"font textColor backgroundColor alignment controlSize controlTint focusRingType isEnabled isEditable isSelectable isScrollable drawsBackground lineBreakMode stringValue tag refusesFirstResponder sendsActionOnEndEditing completes usesDataSource numberOfVisibleItems hasVerticalScroller"
          componentsSeparatedByString: @" "] toElement: elem fromObject: obj];
      return;
    }
  NSArray *methods = GSObjCMethodNames(obj, YES);
  NSArray *props = [self _propertiesFromMethods: methods forObject: obj];

  [self _addPropertiesFromArray: props toElement: elem fromObject: obj];
  NSDebugLog(@"methods = %@", props);
}

- (void) _addAllNonProperties: (NSXMLElement *)elem fromObject: (id)obj
{
  if ([obj isKindOfClass: [NSComboBoxCell class]])
    {
      /* objectValues has no setter, so reflective property discovery misses
       * it. Items are inline strings, not separate IB objects with IDs. */
      if (![obj usesDataSource])
        {
          NSXMLElement *values = [NSXMLNode elementWithName: @"objectValues"];
          for (id value in [obj objectValues])
            {
              if (![value isKindOfClass: [NSString class]])
                [NSException raise: NSInvalidArgumentException
                            format: @"XIB combo-box items must be strings, got %@",
                                    NSStringFromClass([value class])];
              [values addChild: [NSXMLNode elementWithName: @"string" stringValue: value]];
            }
          [elem addChild: values];
        }
      return;
    }
  /* cells has no setter and is not a discoverable property. Dispatch by
   * inheritance: NSForm (and custom matrix subclasses) needs the same grid
   * and geometry as NSMatrix. The exact-name table below misses subclasses. */
  if ([obj isKindOfClass: [NSMatrix class]])
    {
      [self _addCellsFromMatrix: obj toElement: elem];
      return;
    }
  NSString *className = NSStringFromClass([obj class]);
  if (className != nil)
    {
      NSArray *props = [_nonProperties objectForKey: className];

      [self _addPropertiesFromArray: props toElement: elem fromObject: obj];
    }
}

- (void) _addAllConnections: (NSXMLElement *)elem fromObject: (id)obj
{
  // Action / Control connectors...
  NSArray *connectors = [_gormDocument connectorsForSource: obj
						   ofClass: [NSNibControlConnector class]];
  if ([connectors count] > 0)
    {
      NSXMLElement *conns = [NSXMLNode elementWithName: @"connections"];
      NSEnumerator *en = [connectors objectEnumerator];
      NSNibControlConnector *action = nil;

      // Get actions...
      while ((action = [en nextObject]) != nil)
	{
	  NSString *targetId = [self _createIdentifierForObject: [action destination]];

	  if ([targetId isEqualToString: @""] == NO && targetId != nil)
	    {
	      NSDebugLog(@"action = %@", action);
	      NSXMLElement *actionElem = [NSXMLNode elementWithName: @"action"];
	      NSXMLNode *attr = [NSXMLNode attributeWithName: @"selector"
						 stringValue: [action label]];
	      [actionElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"target"
				      stringValue: targetId];
	      [actionElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"id"
			      stringValue: [self _createUniqueIdentifier]];
	      [actionElem addAttribute: attr];

	      [conns addChild: actionElem];
	    }
	}

      [elem addChild: conns];
    }

  // Outlets...
  connectors = [_gormDocument connectorsForSource: obj
					  ofClass: [NSNibOutletConnector class]];

  NSDebugLog(@"outlet connectors = %@, for obj = %@", connectors, obj);
  if ([connectors count] > 0)
    {
      NSXMLElement *conns = [NSXMLNode elementWithName: @"connections"];
      NSEnumerator *en = [connectors objectEnumerator];
      NSNibOutletConnector *outlet = nil;

      // Get outlets...
      while ((outlet = [en nextObject]) != nil)
	{
	  NSString *destinationId = [self _createIdentifierForObject: [outlet destination]];

	  if([destinationId isEqualToString: @""] == NO && destinationId != nil)
	    {
	      NSDebugLog(@"outlet = %@", outlet);
	      BOOL collection = [outlet isKindOfClass:
                NSClassFromString(@"GSOutletCollectionConnector")];
              NSXMLElement *outletElem = [NSXMLNode elementWithName:
                collection ? @"outletCollection" : @"outlet"];
	      NSXMLNode *attr = [NSXMLNode attributeWithName: @"property"
						 stringValue: [outlet label]];
	      [outletElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"destination"
				      stringValue: destinationId];
	      [outletElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"id"
			      stringValue: [self _createUniqueIdentifier]];
	      [outletElem addAttribute: attr];

	      [conns addChild: outletElem];
	    }
	}

      [elem addChild: conns];
    }

  // Get binding connectors...
  connectors = [_gormDocument connectorsForSource: obj
					  ofClass: [NSNibBindingConnector class]];

  NSDebugLog(@"binding connectors = %@, for obj = %@", connectors, obj);
  if ([connectors count] > 0)
    {
      NSXMLElement *conns = [NSXMLNode elementWithName: @"connections"];
      NSEnumerator *en = [connectors objectEnumerator];
      NSNibBindingConnector *binding = nil;

      // Get bindings...
      while ((binding = [en nextObject]) != nil)
	{
	  NSString *destinationId = [self _createIdentifierForObject: [binding destination]];

	  if([destinationId isEqualToString: @""] == NO && destinationId != nil)
	    {
	      NSDebugLog(@"binding = %@", binding);
	      // Connector
	      NSXMLElement *elem = [NSXMLNode elementWithName: @"binding"];

	      // Name
	      NSXMLNode *attr = [NSXMLNode attributeWithName: @"name"
						 stringValue: [binding binding]];
	      [elem addAttribute: attr];

	      // Destination..
	      attr = [NSXMLNode attributeWithName: @"destination"
				      stringValue: destinationId];
	      [elem addAttribute: attr];

	      // KeyPath..
	      attr = [NSXMLNode attributeWithName: @"keyPath"
				      stringValue: [binding keyPath]];
	      [elem addAttribute: attr];

	      // id...
	      attr = [NSXMLNode attributeWithName: @"id"
			      stringValue: [self _createUniqueIdentifier]];
	      [elem addAttribute: attr];

	      [conns addChild: elem];
	    }
	}

      [elem addChild: conns];
    }
}

// This method recursively navigates the entire object tree and emits XML
- (void) _collectObjectsFromObject: (id)obj
			    forKey: (NSString *)keyName
			withParent: (NSXMLElement *)pNode
{
  BOOL needsColorFallback = NO;

  /* Font identity and size are read-only properties and cannot be discovered
   * by pairing setters with getters. An empty font element is not a complete
   * XIB font description. */
  if ([obj isKindOfClass: [NSFont class]])
    {
      NSFont *font = obj;
      NSXMLElement *element = [NSXMLNode elementWithName: @"font"];
      if (keyName != nil)
        [element addAttribute: [NSXMLNode attributeWithName: @"key"
                                              stringValue: keyName]];
      if ([font isEqual: [NSFont systemFontOfSize: [font pointSize]]])
        [element addAttribute: [NSXMLNode attributeWithName: @"metaFont"
                                              stringValue: @"system"]];
      else if ([font isEqual: [NSFont boldSystemFontOfSize: [font pointSize]]])
        [element addAttribute: [NSXMLNode attributeWithName: @"metaFont"
                                              stringValue: @"systemBold"]];
      else
        {
          [element addAttribute: [NSXMLNode attributeWithName: @"name"
                                                stringValue: [font fontName]]];
          [element addAttribute: [NSXMLNode attributeWithName: @"family"
                                                stringValue: [font familyName]]];
        }
      [element addAttribute: [NSXMLNode attributeWithName: @"size"
        stringValue: [NSString stringWithFormat: @"%.17g", (double)[font pointSize]]]];
      [pNode addChild: element];
      return;
    }

  // Some legacy archives contain placeholder NSColor instances with no color
  // space or a GNUstep-only color space.  Remember those so they can be
  // represented by a safe non-nil XIB color below.
  if ([obj isKindOfClass: [NSColor class]])
    {
      NSString *colorSpaceName = [obj colorSpaceName];

      if (colorSpaceName == nil
	  || [_valueMapping objectForKey: colorSpaceName] == nil)
	{
	  needsColorFallback = YES;
	}
    }

  NSString *ident = [self _createIdentifierForObject: obj];

  if (ident != nil)
    {
      NSXMLElement *parentNode = pNode;
      NSString *className = NSStringFromClass([obj class]);
      BOOL isSeparatorItem = ([obj isKindOfClass: [NSMenuItem class]]
			      && [(NSMenuItem *)obj isSeparatorItem]);

      if ([_skipClass containsObject: className])
	{
	  return;
	}

      // Non-singleton objects are definitions in the XIB object graph.  The
      // recursive traversal can encounter one through more than one property,
      // but its ID must be emitted only once.
      if ([self _isSingletonObject: obj] == NO)
	{
	  if ([_emittedIdentifiers containsObject: ident])
	    {
	      return;
	    }
	  [_emittedIdentifiers addObject: ident];
	}

      NSString *elementName = [self _convertName: className];
      // NSLog(@"elementName = %@", elementName);
      NSXMLElement *elem = [NSXMLNode elementWithName: elementName];
      NSXMLNode *attr = nil;

      // If the object is a singleton, then there is no need for the id to be presented.
      if ([self _isSingletonObject: obj] == NO)
	{
	  attr = [NSXMLNode attributeWithName: @"id" stringValue: ident];
	  [elem addAttribute: attr];
	}

      NSString *name = [_gormDocument nameForObject:  obj];
      NSString *userLabel = [self _userLabelForObject: obj];
      if (userLabel != nil)
	{
	  attr = [NSXMLNode attributeWithName: @"userLabel" stringValue: userLabel];
	  [elem addAttribute: attr];
	}

      // Add key to elem...
      if (keyName != nil && [keyName isEqualToString: @""] == NO)
	{
	  attr = [NSXMLNode attributeWithName: @"key" stringValue: keyName];
	  [elem addAttribute: attr];
	}

      if ([obj isKindOfClass: [GormObjectProxy class]] ||
	  [obj respondsToSelector: @selector(className)])
	{
	  if ([self _isSameClass: className and: [obj className]] == NO)
	    {
	      className = [obj className];
	      attr = [NSXMLNode attributeWithName: @"customClass" stringValue: className];
	      [elem addAttribute: attr];
	    }
	}

      if (isSeparatorItem)
	{
	  attr = [NSXMLNode attributeWithName: @"isSeparatorItem"
				 stringValue: @"YES"];
	  [elem addAttribute: attr];
	  [parentNode addChild: elem];
	  return;
	}

      // Add all of the connections for a given object...
      if (![obj isKindOfClass: [NSTableHeaderCell class]])
        [self _addAllConnections: elem fromObject: obj];

      // Add all properties, then add the element to the parent...
      [self _addAllProperties: elem fromObject: obj];

      // Add some items that are not actually properties, but should be reflected in the XML...
      [self _addAllNonProperties: elem fromObject: obj];

      /* Tick-position values are aliased: below/left = 0, above/right = 1.
       * Use the owning slider's geometry: a cell's isVertical can still be
       * -1 until it has been drawn. Do not draw or mutate it during export. */
      if ([obj isKindOfClass: [NSSlider class]])
        {
          NSRect bounds = [obj bounds];
          BOOL vertical = bounds.size.height > bounds.size.width;
          NSString *position = [obj tickMarkPosition] == NSTickMarkBelow
            ? (vertical ? @"left" : @"below")
            : (vertical ? @"right" : @"above");
          for (NSXMLElement *sliderCell in [elem elementsForName: @"sliderCell"])
            {
              [sliderCell removeAttributeForName: @"tickMarkPosition"];
              [sliderCell addAttribute: [NSXMLNode
                attributeWithName: @"tickMarkPosition" stringValue: position]];
            }
        }

      /* XIB encodes both NSCell border flags in a single borderStyle token.
       * Emit this after reflective properties so getter order cannot replace
       * borderAndBezel with border, or omit a bezeled text field's border. */
      if ([obj isKindOfClass: [NSCell class]])
        {
          BOOL bordered = [obj isBordered];
          BOOL bezeled = [obj isBezeled];
          [elem removeAttributeForName: @"borderStyle"];
          if (bordered || bezeled)
            [elem addAttribute: [NSXMLNode attributeWithName: @"borderStyle"
              stringValue: bordered ? (bezeled ? @"borderAndBezel" : @"border") : @"bezel"]];
        }

      if ([obj isKindOfClass: [NSButtonCell class]])
        {
          NSButtonCell *cell = obj;
          NSString *buttonType = [cell buttonTypeString];
          [self _addButtonType: buttonType toElement: elem];
          NSUInteger highlights = [cell highlightsBy];
          NSUInteger shows = [cell showsStateBy];
          NSXMLElement *behavior = [NSXMLNode elementWithName: @"behavior"];
          [behavior addAttribute: [NSXMLNode attributeWithName: @"key"
                                                 stringValue: @"behavior"]];
          NSDictionary *flags = [NSDictionary dictionaryWithObjectsAndKeys:
            [NSNumber numberWithBool: (highlights & NSPushInCellMask) != 0], @"pushIn",
            [NSNumber numberWithBool: (shows & NSContentsCellMask) != 0], @"changeContents",
            [NSNumber numberWithBool: (shows & NSChangeBackgroundCellMask) != 0], @"changeBackground",
            [NSNumber numberWithBool: (shows & NSChangeGrayCellMask) != 0], @"changeGray",
            [NSNumber numberWithBool: (highlights & NSContentsCellMask) != 0], @"lightByContents",
            [NSNumber numberWithBool: (highlights & NSChangeBackgroundCellMask) != 0], @"lightByBackground",
            [NSNumber numberWithBool: (highlights & NSChangeGrayCellMask) != 0], @"lightByGray",
            [NSNumber numberWithBool: ![cell imageDimsWhenDisabled]], @"doesNotDimImage", nil];
          for (NSString *key in [[flags allKeys] sortedArrayUsingSelector: @selector(compare:)])
            if ([[flags objectForKey: key] boolValue])
              [behavior addAttribute: [NSXMLNode attributeWithName: key stringValue: @"YES"]];
          [elem addChild: behavior];
        }

      // Concrete NSColor implementations vary between GNUstep backends and
      // releases.  Interface Builder requires every color, particularly a
      // color-well value, to decode to a non-nil NSColor.
      if ([obj isKindOfClass: [NSColor class]]
	  && (needsColorFallback
	      || [elem attributeForName: @"colorSpace"] == nil))
	{
	  NSArray *componentNames = [NSArray arrayWithObjects:
	    @"colorSpace", @"whiteComponent", @"redComponent",
	    @"greenComponent", @"blueComponent", @"cyanComponent",
	    @"magentaComponent", @"yellowComponent", @"blackComponent",
	    @"alphaComponent", @"name", @"catalog", nil];
	  NSEnumerator *componentEnumerator = [componentNames objectEnumerator];
	  NSString *componentName = nil;

	  while ((componentName = [componentEnumerator nextObject]) != nil)
	    {
	      [elem removeAttributeForName: componentName];
	    }
	  [elem addAttribute: [NSXMLNode attributeWithName: @"whiteComponent"
					       stringValue: @"0.0"]];
	  [elem addAttribute: [NSXMLNode attributeWithName: @"colorSpace"
					       stringValue: @"calibratedWhite"]];
	}

      // Move this to its grandfather node... XIB files seem to expect this in the scroll view...
      if ([obj isKindOfClass: [NSScrollView class]])
	{
	  NSClipView *cv = [obj contentView];
	  NSArray *sv = [cv subviews];

	  if ([sv count] > 0)
	    {
	      id view = [[cv subviews] objectAtIndex: 0];

	      if ([view respondsToSelector: @selector(headerView)])
		{
		  id hv = [view headerView];
		  [self _collectObjectsFromObject: hv
					   forKey: nil
				       withParent: elem];
		}
	    }
	}

      // Don't add the MainMenu directly, since we need to wrap it.. NSMenu...
      if ([name isEqualToString: @"NSMenu"] == NO)
	{
	  [parentNode addChild: elem];
	}

      // For each different class, recurse through the structure as needed.

      // For NSMenu, there is a special case, since it needs to be contained in another menu.
      if ([obj isKindOfClass: [NSMenu class]])
	{
	  NSArray *items = [obj itemArray];
	  NSEnumerator *en = [items objectEnumerator];
	  id item = nil;

	  if ([name isEqualToString: @"NSMenu"])
	    {
	      NSXMLNode *systemMenuAttr = [NSXMLNode attributeWithName: @"systemMenu" stringValue: @"apple"];
	      [elem addAttribute: systemMenuAttr];

	      NSXMLElement *mainMenuElem = [NSXMLNode elementWithName: @"menu"];

	      attr = [NSXMLNode attributeWithName: @"id" stringValue: [self _createUniqueIdentifier]];
	      [mainMenuElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"systemMenu" stringValue: @"main"];
	      [mainMenuElem addAttribute: attr];

	      attr = [NSXMLNode attributeWithName: @"title" stringValue: @"Main Menu"];
	      [mainMenuElem addAttribute: attr];

	      NSXMLElement *mainItemsElem = [NSXMLNode elementWithName: @"items"];
	      [mainMenuElem addChild: mainItemsElem];

	      NSXMLElement *mainMenuItem = [NSXMLNode elementWithName: @"menuItem"];
	      [mainItemsElem addChild: mainMenuItem];
	      attr = [NSXMLNode attributeWithName: @"id" stringValue: [self _createUniqueIdentifier]];
	      [mainMenuItem addAttribute: attr];
	      attr = [NSXMLNode attributeWithName: @"title" stringValue: [obj title]];
	      [mainMenuItem addAttribute: attr];

	      [mainMenuItem addChild: elem]; // Now add the node, since we have inserted the proper system menu

	      [parentNode addChild: mainMenuElem];
	    }

	  // Add submenu attribute...
	  attr = [NSXMLNode attributeWithName: @"key" stringValue: @"submenu"];
	  [elem addAttribute: attr];

	  // Add services menu...
	  if (obj == [_gormDocument servicesMenu])
	    {
	      attr = [NSXMLNode attributeWithName: @"systemMenu" stringValue: @"services"];
	      [elem addAttribute: attr];
	    }

	  NSXMLElement *itemsElem = [NSXMLNode elementWithName: @"items"];
	  while ((item = [en nextObject]) != nil)
	    {
	      [self _collectObjectsFromObject: item
				   withParent: itemsElem];
	    }
	  [elem addChild: itemsElem]; // Add to parent element...
	}
      else if ([obj isKindOfClass: [NSMenuItem class]])
	{
	  NSMenu *sm = [obj submenu];
	  if (sm != nil)
	    {
	      [self _collectObjectsFromObject: sm
				   withParent: elem];
	    }
	}
      // Handle special case for popup, we need to add the selected item, and contain them
      // in a "menu" instance which doesn't exist on GNUstep...
      else if ([obj isKindOfClass: [NSPopUpButtonCell class]])
	{
	  NSArray *items = [obj itemArray];
	  NSEnumerator *en = [items objectEnumerator];
	  id item = nil;
	  NSXMLElement *menuElem = [NSXMLNode elementWithName: @"menu"];
	  NSXMLElement *itemsElem = [NSXMLNode elementWithName: @"items"];
	  NSXMLNode *attr = nil;

	  attr = [NSXMLNode attributeWithName: @"key" stringValue: @"menu"];
	  [menuElem addAttribute: attr];

	  attr = [NSXMLNode attributeWithName: @"id" stringValue: [self _createUniqueIdentifier]];
	  [menuElem addAttribute: attr];

	  attr = [NSXMLNode attributeWithName: @"key" stringValue: @"cell"];
	  [elem addAttribute: attr];

	  id selectedItem = [obj selectedItem];
	  if (selectedItem != nil)
	    {
	      NSString *selectedItemId = [self _createIdentifierForObject: selectedItem];
	      attr = [NSXMLNode attributeWithName: @"selectedItem" stringValue: selectedItemId];
	      while ((item = [en nextObject]) != nil)
		{
		  [self _collectObjectsFromObject: item
				       withParent: itemsElem];
		}
	      [elem addAttribute: attr];
	    }

	  [menuElem addChild: itemsElem];
	  [elem addChild: menuElem]; // Add to parent element...
	}
      else if ([obj isKindOfClass: [NSTableHeaderView class]])
	{
	  NSXMLNode *attr = [NSXMLNode attributeWithName: @"key" stringValue: @"headerView"];
	  [elem addAttribute: attr];
	}
      else if ([obj isKindOfClass: [NSWindow class]])
	{
	  NSRect s = [[NSScreen mainScreen] frame];
	  NSRect c = [obj contentRectForFrameRect: [obj frame]];
	  NSUInteger m = [obj styleMask];

	  [self _addWindowStyleMask: m toElement: elem];
	  [self _addRect: c toElement: elem withName: @"contentRect"];
	  [self _addRect: s toElement: elem withName: @"screenRect"];

	  // Handle toolbar if one is set
	  if ([obj respondsToSelector: @selector(toolbar)])
	    {
	      NSToolbar *toolbar = [obj toolbar];
	      if (toolbar != nil)
		{
		  NSXMLNode *idAttr = [NSXMLNode attributeWithName: @"id"
				       stringValue: [self _createUniqueIdentifier]];
		  NSXMLElement *toolbarElem = [NSXMLNode elementWithName: @"toolbar"];
		  NSXMLNode *keyAttr = [NSXMLNode attributeWithName: @"key" stringValue: @"toolbar"];

		  [toolbarElem addAttribute: idAttr];
		  [toolbarElem addAttribute: keyAttr];

		  NSString *toolbarIdentifier = [toolbar identifier];
		  if (toolbarIdentifier != nil)
		    {
		      NSXMLNode *idAttr = [NSXMLNode attributeWithName: @"identifier" stringValue: toolbarIdentifier];
		      [toolbarElem addAttribute: idAttr];
		    }

		  // Add toolbar display mode
		  NSToolbarDisplayMode displayMode = [toolbar displayMode];
		  NSString *displayModeStr = nil;
		  switch (displayMode)
		    {
		    case NSToolbarDisplayModeDefault:
		      displayModeStr = @"default";
		      break;
		    case NSToolbarDisplayModeIconAndLabel:
		      displayModeStr = @"iconAndLabel";
		      break;
		    case NSToolbarDisplayModeIconOnly:
		      displayModeStr = @"iconOnly";
		      break;
		    case NSToolbarDisplayModeLabelOnly:
		      displayModeStr = @"labelOnly";
		      break;
		    }
		  if (displayModeStr != nil)
		    {
		      NSXMLNode *modeAttr = [NSXMLNode attributeWithName: @"displayMode" stringValue: displayModeStr];
		      [toolbarElem addAttribute: modeAttr];
		    }

		  // Add toolbar size mode
		  NSToolbarSizeMode sizeMode = [toolbar sizeMode];
		  NSString *sizeModeStr = nil;
		  switch (sizeMode)
		    {
		    case NSToolbarSizeModeDefault:
		      sizeModeStr = @"default";
		      break;
		    case NSToolbarSizeModeRegular:
		      sizeModeStr = @"regular";
		      break;
		    case NSToolbarSizeModeSmall:
		      sizeModeStr = @"small";
		      break;
		    }
		  if (sizeModeStr != nil)
		    {
		      NSXMLNode *sizeAttr = [NSXMLNode attributeWithName: @"sizeMode" stringValue: sizeModeStr];
		      [toolbarElem addAttribute: sizeAttr];
		    }

		  // Add visible flag
		  if ([toolbar isVisible])
		    {
		      NSXMLNode *visibleAttr = [NSXMLNode attributeWithName: @"visible" stringValue: @"YES"];
		      [toolbarElem addAttribute: visibleAttr];
		    }

		  // Add allows customization flag
		  if ([toolbar allowsUserCustomization])
		    {
		      NSXMLNode *customAttr = [NSXMLNode attributeWithName: @"allowsUserCustomization" stringValue: @"YES"];
		      [toolbarElem addAttribute: customAttr];
		    }

		  // Add autosaves configuration flag
		  if ([toolbar autosavesConfiguration])
		    {
		      NSXMLNode *autosaveAttr = [NSXMLNode attributeWithName: @"autosavesConfiguration" stringValue: @"YES"];
		      [toolbarElem addAttribute: autosaveAttr];
		    }

		  // Add allowedItemIdentifiers array
		  NSMutableDictionary *referencesDictionary = [NSMutableDictionary dictionary];
		  if ([toolbar respondsToSelector: @selector(allowedItemIdentifiers)])
		    {
		      NSArray *allowedIdentifiers = [toolbar allowedItemIdentifiers];
		      if (allowedIdentifiers != nil && [allowedIdentifiers count] > 0)
			{
			  NSXMLElement *allowedElem = [NSXMLNode elementWithName: @"allowedToolbarItems"];
			  NSEnumerator *en = [allowedIdentifiers objectEnumerator];
			  NSString *identifier = nil;

			  while ((identifier = [en nextObject]) != nil)
			    {
			      NSString *theId = [self _createUniqueIdentifier];
			      NSXMLElement *itemElem = [NSXMLNode elementWithName: @"toolbarItem"];
			      NSXMLNode *identElem = [NSXMLNode attributeWithName: @"implicitItemIdentifier" stringValue: identifier];
			      NSXMLNode *attr = [NSXMLNode attributeWithName: @"id"
								 stringValue: theId];

			      [referencesDictionary setObject: theId forKey: identifier];
			      [itemElem addAttribute: attr];
			      [itemElem addAttribute: identElem];

			      // GNUstep toolbars retain identifiers rather than the
			      // delegate-created item definitions.  Ask the delegate for
			      // the definition when one is available so custom labels,
			      // images, views, sizing, and connections survive export.
			      id delegate = [toolbar delegate];
			      SEL itemSelector = @selector(toolbar:itemForItemIdentifier:willBeInsertedIntoToolbar:);
			      if (delegate != nil && [delegate respondsToSelector: itemSelector])
				{
				  NSToolbarItem *toolbarItem =
				    [delegate toolbar: toolbar
				      itemForItemIdentifier: identifier
				      willBeInsertedIntoToolbar: NO];
				  if (toolbarItem != nil)
				    {
				      [self _addAllConnections: itemElem fromObject: toolbarItem];
				      [self _addAllProperties: itemElem fromObject: toolbarItem];
				    }
				}
			      [allowedElem addChild: itemElem];
			    }

			  [toolbarElem addChild: allowedElem];
			}
		    }

		  // Add defaultItemIdentifiers array
		  if ([toolbar respondsToSelector: @selector(defaultItemIdentifiers)])
		    {
		      NSArray *defaultIdentifiers = [toolbar defaultItemIdentifiers];
		      if (defaultIdentifiers != nil && [defaultIdentifiers count] > 0)
			{
			  NSXMLElement *defaultElem = [NSXMLNode elementWithName: @"defaultToolbarItems"];
			  NSEnumerator *en = [defaultIdentifiers objectEnumerator];
			  NSString *identifier = nil;

			  while ((identifier = [en nextObject]) != nil)
			    {
			      NSString *refId = [referencesDictionary objectForKey: identifier];
			      NSXMLElement *itemElem = [NSXMLNode elementWithName: @"toolbarItem"];
			      NSXMLNode *identElem = [NSXMLNode attributeWithName: @"reference" stringValue: refId];

			      [itemElem addAttribute: identElem];
			      [defaultElem addChild: itemElem];
			    }

			  [toolbarElem addChild: defaultElem];
			}
		    }

		  [elem addChild: toolbarElem];
		}
	    }

	  [self _collectObjectsFromObject: [obj contentView]
			       withParent: elem];
	}
      else if ([obj isKindOfClass: [NSPanel class]])
	{
	  NSString *className = NSStringFromClass([obj class]);

	  if ([className isEqualToString: @"GormNSPanel"])
	    {
	      className = @"NSPanel";
	    }

	  NSXMLNode *attr = [NSXMLNode attributeWithName: @"customClass" stringValue: className];
	  [elem addAttribute: attr];
	}
      else if ([obj isKindOfClass: [NSView class]]) // && [obj resondsToSelect: @selector(contentView)] == NO)
	{
	  id sv = [obj superview];

	  if (obj == [[obj window] contentView])
	    {
	      NSXMLNode *contentViewAttr = [NSXMLNode attributeWithName: @"key" stringValue: @"contentView"];
	      [elem addAttribute: contentViewAttr];
	    }

	  if ([sv respondsToSelector: @selector(contentView)])
	    {
	      if ([sv contentView] == obj)
		{
		  NSXMLNode *contentViewAttr = [NSXMLNode attributeWithName: @"key" stringValue: @"contentView"];
		  [elem addAttribute: contentViewAttr];
		}
	    }

	  if ([obj respondsToSelector: @selector(frame)])
	    {
	      NSRect f = [obj frame];
	      [self _addRect: f toElement: elem withName: @"frame"];
	    }

	  if ([obj respondsToSelector: @selector(contentView)])
	    {
	      NSView *cv = [obj contentView];
	      [self _collectObjectsFromObject: cv
				   withParent: elem];
	    }
	  else
	    {
	      /* Browser columns/scrollers are runtime implementation details,
               * not document subviews. Cocoa creates its own on loading. */
	      if ([obj isKindOfClass: [NSTabView class]] == NO
                  && [obj isKindOfClass: [NSBrowser class]] == NO)
		{
		  NSArray *subviews = [obj subviews];

		  if ([subviews count] > 0)
		    {
		      NSEnumerator *en = [subviews objectEnumerator];
		      id v = nil;
		      NSXMLElement *subviewsElement = [NSXMLNode elementWithName: @"subviews"];

		      while ((v = [en nextObject]) != nil)
			{
			  [self _collectObjectsFromObject: v
					       withParent: subviewsElement];
			}
		      [elem addChild: subviewsElement];
		    }
		}
	    }

	  if ([obj respondsToSelector: @selector(tabViewItems)])
	    {
	      NSArray *items = [obj tabViewItems];

	      if ([items count] > 0)
		{
		  NSEnumerator *en = [items objectEnumerator];
		  id v = nil;
		  NSXMLElement *itemsElement = [NSXMLNode elementWithName: @"tabViewItems"];

		  while ((v = [en nextObject]) != nil)
		    {
		      [self _collectObjectsFromObject: v
					   withParent: itemsElement];
		    }
		  [elem addChild: itemsElement];
		}
	    }
	}

      // Add the holding priorities for NSSplitView.  GNUstep doesn't have these so we need to generate it...
      if ([obj isKindOfClass: [NSSplitView class]])
	{
	  [self _addHoldingPrioritiesForSplitView: obj toElement: elem];
	}

      if ([obj respondsToSelector: @selector(tableColumns)])
	{
	  [self _addTableColumns: [obj tableColumns]
			 toElement: elem];
	}
    }
}

- (void) _collectObjectsFromObject: (id)obj
			withParent: (NSXMLElement  *)node
{
  [self _collectObjectsFromObject: obj
			   forKey: nil
		       withParent: node];
}


- (void) _buildXIBDocumentWithParentNode: (NSXMLElement *)parentNode
{
  NSEnumerator *en = [[_gormDocument topLevelObjects] objectEnumerator];
  id o = nil;

  [_gormDocument deactivateEditors];
  NS_DURING
    {
      while ((o = [en nextObject]) != nil)
	{
	  [self _collectObjectsFromObject: o
				   withParent: parentNode];
	}
    }
  NS_HANDLER
    {
      [_gormDocument reactivateEditors];
      [localException raise];
    }
  NS_ENDHANDLER;
  [_gormDocument reactivateEditors];
}

- (NSData *) archivedData
{
  NSString *plugInId = @"com.apple.InterfaceBuilder.CocoaPlugin";
  NSString *typeId = @"com.apple.InterfaceBuilder3.Cocoa.XIB";
  NSString *toolVersion = @"21507";

  // Data may be requested more than once from an archiver. Track definitions
  // per output document, including the three placeholders emitted below.
  [_emittedIdentifiers removeAllObjects];
  [_emittedIdentifiers addObject: @"-3"];
  [_emittedIdentifiers addObject: @"-2"];
  [_emittedIdentifiers addObject: @"-1"];

  // Build root element...
  NSXMLElement *rootElement = [NSXMLNode elementWithName: @"document"];
  NSXMLNode *attr = [NSXMLNode attributeWithName: @"type"
				     stringValue: typeId];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"version" stringValue: @"3.0"];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"toolsVersion" stringValue: toolVersion];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"targetRuntime" stringValue: @"MacOSX.Cocoa"];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"useAutolayout" stringValue: @"YES"];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"propertyAccessControl" stringValue: @"none"];
  [rootElement addAttribute: attr];

  attr = [NSXMLNode attributeWithName: @"customObjectInstantiationMethod" stringValue: @"direct"];
  [rootElement addAttribute: attr];

  // Build dependencies...
  NSXMLElement *dependencies = [NSXMLNode elementWithName: @"dependencies"];
  NSXMLElement *deployment = [NSXMLNode elementWithName: @"deployment"];
  attr = [NSXMLNode attributeWithName: @"identifier" stringValue: @"macosx"];
  [deployment addAttribute: attr];
  [dependencies addChild: deployment];

  NSXMLElement *plugIn = [NSXMLNode elementWithName: @"plugIn"];
  attr = [NSXMLNode attributeWithName: @"identifier" stringValue: plugInId];
  [plugIn addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"version" stringValue: toolVersion];
  [plugIn addAttribute: attr];
  [dependencies addChild: plugIn];

  NSXMLElement *capability = [NSXMLNode elementWithName: @"capability"];
  attr = [NSXMLNode attributeWithName: @"name" stringValue: @"documents saved in the Xcode 8 format"];
  [capability addAttribute: attr];
  attr = [NSXMLNode attributeWithName: @"minToolsVersion" stringValue: @"8"];
  [capability addAttribute: attr];
  [dependencies addChild: capability];
  [rootElement addChild: dependencies];

  NSXMLDocument *xibDocument = [NSXMLNode documentWithRootElement: rootElement];
  NSXMLElement *objects = [NSXMLNode elementWithName: @"objects"];

  // Add placeholder objects to XIB
  [self _createPlaceholderObjects: objects];

  // add body to document...
  [rootElement addChild: objects];

  // Recursively build the XIB document from the GormDocument...
  [self _buildXIBDocumentWithParentNode: objects];

  NSData *data = [xibDocument XMLDataWithOptions: NSXMLNodePrettyPrint | NSXMLDocumentTidyXML | NSXMLNodeCompactEmptyElement ];

  // NSXMLDocument does not remove XML 1.0 control characters from attribute
  // values.  Legacy nibs can contain bytes such as ESC in display strings,
  // which produces a document that no XML parser (including ibtool) accepts.
  NSMutableString *xml = AUTORELEASE([[NSMutableString alloc]
				       initWithData: data
				       encoding: NSUTF8StringEncoding]);
  NSMutableCharacterSet *invalidCharacters =
    AUTORELEASE([[NSCharacterSet controlCharacterSet] mutableCopy]);
  NSRange range;

  [invalidCharacters removeCharactersInString: @"\t\n\r"];
  while ((range = [xml rangeOfCharacterFromSet: invalidCharacters]).location
	 != NSNotFound)
    {
      [xml deleteCharactersInRange: range];
    }
  data = [xml dataUsingEncoding: NSUTF8StringEncoding];

  return data;
}

@end
