/* Regression coverage for collection metadata and runtime archive graphs. */
#import "Testing.h"
#import <AppKit/AppKit.h>
#import <GormCore/GormCore.h>

/* Command-line tests have no application document-type plist. */
@interface GormDocument (CollectionTestTypes)

@end

@implementation GormDocument (CollectionTestTypes)

+ (BOOL) isNativeType: (NSString *)type
{
  return YES;
}

@end

/* Fail inside native archiving, after temporary connections were installed. */
@interface CollectionEncodingFailure : NSObject <NSCoding>
@end

@implementation CollectionEncodingFailure

- (void) encodeWithCoder: (NSCoder *)coder
{
  [NSException raise: NSInvalidArgumentException format: @"Test encoding failure"];
}

- (id) initWithCoder: (NSCoder *)coder
{
  return [super init];
}

@end

@interface CollectionHost : NSObject
{
@public
  GormDocument *document;
  id destination;
}

@end

@implementation CollectionHost

- (id) activeDocument { return document; }

- (id) classManager { return [document classManager]; }

- (id) connectDestination { return destination; }

- (BOOL) isConnecting { return YES; }

- (BOOL) isInTool { return YES; }

- (id) palettesManager { return nil; }

- (id) selectionOwner { return nil; }

- (BOOL) shouldBreakConnectionsModifyingLabel: (NSString *)name
                                   isAction: (BOOL)action
                                   prompted: (BOOL)prompted
{
  return YES;
}

- (void) displayConnectionBetween: (id)source and: (id)target {}

@end

@interface GormConnectionInspector (CollectionTests)

- (void) _internalCall: (NSBrowser *)browser;

@end

static void selectOutlet(GormConnectionInspector *inspector, NSString *name)
{
  NSBrowser *browser = [inspector valueForKey: @"newBrowser"];

  [browser setPath: [@"/" stringByAppendingString: name]];
  [inspector _internalCall: browser];
}

static NSNibConnector *addConnection(GormDocument *doc, Class cls,
                                     id destination, NSString *label)
{
  NSNibConnector *connector = AUTORELEASE([[cls alloc] init]);

  [connector setSource: [doc filesOwner]];
  [connector setDestination: destination];
  [connector setLabel: label];
  [doc addConnector: (id)connector];
  return connector;
}

static BOOL freshProcess(NSString *mode, NSString *path, NSString *type)
{
  NSTask *task = AUTORELEASE([[NSTask alloc] init]);
  NSString *executable = [[[NSProcessInfo processInfo] arguments]
    objectAtIndex: 0];

  if (![executable isAbsolutePath])
    executable = [[[NSFileManager defaultManager] currentDirectoryPath]
      stringByAppendingPathComponent: executable];
  executable = [executable stringByStandardizingPath];
  if ([mode isEqual: @"runtime"])
    executable = [[[[executable stringByDeletingLastPathComponent]
      stringByDeletingLastPathComponent] stringByDeletingLastPathComponent]
      stringByAppendingPathComponent: @"runtime/obj/outletCollectionRuntime"];
  [task setLaunchPath: executable];
  [task setArguments: [NSArray arrayWithObjects: mode, path, type, nil]];
  [task launch];
  [task waitUntilExit];
  return [task terminationStatus] == 0;
}

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
  Class collectionClass = NSClassFromString(@"GSOutletCollectionConnector");
  GormPluginManager *plugins;

  [NSApplication sharedApplication];
  CollectionHost *toolHost = AUTORELEASE([[CollectionHost alloc] init]);
  [NSApp setDelegate: toolHost];

  plugins = AUTORELEASE([[GormPluginManager alloc] init]);
  (void)plugins;
  if (argc == 4 && strcmp(argv[1], "convert") == 0)
    {
      NSString *input = [NSString stringWithUTF8String: argv[2]];
      GormDocument *doc = [GormDocumentIO readDocumentFromFile: input ofType:
        [NSString stringWithUTF8String: argv[3]] policy: nil error: NULL];
      NSArray *types = [NSArray arrayWithObjects:
        @"GSGormFileType", @"GSNibFileType", @"GSXibFileType", nil];
      NSArray *extensions = [NSArray arrayWithObjects:
        @"gorm", @"nib", @"xib", nil];
      BOOL valid = doc != nil;
      NSUInteger index;

      for (index = 0; valid && index < [types count]; index++)
        {
          NSString *type = [types objectAtIndex: index];
          NSString *output = [[input stringByAppendingString: @"-converted"]
            stringByAppendingPathExtension: [extensions objectAtIndex: index]];
          valid = [GormDocumentIO writeDocument: doc toFile: output
            ofType: type error: NULL]
            && freshProcess(@"reopen", output, type)
            && freshProcess(@"runtime", output, type);
        }
      RELEASE(pool);
      return valid ? 0 : 1;
    }

  if (argc == 4 && strcmp(argv[1], "reopen") == 0)
    {
      GormDocument *doc = [GormDocumentIO readDocumentFromFile:
        [NSString stringWithUTF8String: argv[2]] ofType:
        [NSString stringWithUTF8String: argv[3]] policy: nil error: NULL];
      NSArray *connections = [doc connectorsForSource: [doc filesOwner]
        ofClass: collectionClass];
      BOOL valid = doc != nil && [connections count] == 2
        && [[doc classManager] outletCollectionClass: @"multipleUIItems"
          forClassNamed: [[doc filesOwner] className]] != nil;
      if (valid)
        {
          id first = [[connections objectAtIndex: 0] destination];
          id second = [[connections objectAtIndex: 1] destination];
          valid = first != second && [doc nameForObject: first] != nil
            && [doc nameForObject: second] != nil;
          [doc removeConnector: [connections objectAtIndex: 0]];
          valid = valid && [[doc connectorsForSource: [doc filesOwner]
            ofClass: collectionClass] count] == 1;
        }
      if (!valid)
        NSLog(@"Reopened collection invalid: %@", connections);
      RELEASE(pool);
      return valid ? 0 : 1;
    }

  START_SET("Outlet collections")
  PASS(collectionClass != Nil, "GUI runtime collection connector is available")

  GormDocument *doc = AUTORELEASE([[GormDocument alloc] init]);
  GormClassManager *manager = [doc classManager];
  NSString *directory = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  NSString *header = [directory stringByAppendingPathComponent: @"Owner.h"];
  [[NSFileManager defaultManager] createDirectoryAtPath: directory
    withIntermediateDirectories: YES attributes: nil error: NULL];
  [@"@interface CollectionOwner : NSObject\n"
    @"@property (strong) IBOutletCollection(NSImageView) NSArray *multipleUIItems;\n"
    @"@property (retain) IBOutlet NSImageView *singleItem;\n@end\n"
    writeToFile: header atomically: YES encoding: NSUTF8StringEncoding error: NULL];
  PASS([manager parseHeader: header], "collection header imports successfully")
  PASS([[manager outletCollectionClass: @"multipleUIItems"
    forClassNamed: @"CollectionOwner"] isEqual: @"NSImageView"],
    "class manager retains collection element type")
  [manager addClassNamed: @"CollectionChild" withSuperClassNamed: @"CollectionOwner"
    withActions: nil withOutlets: nil];
  PASS([[manager outletCollectionClass: @"multipleUIItems"
    forClassNamed: @"CollectionChild"] isEqual: @"NSImageView"],
    "collection metadata follows inheritance")
  [[doc filesOwner] setClassName: @"CollectionOwner"];

  NSView *root = AUTORELEASE([[NSView alloc]
    initWithFrame: NSMakeRect(0, 0, 200, 150)]);
  NSImageView *first = AUTORELEASE([[NSImageView alloc]
    initWithFrame: NSMakeRect(10, 20, 40, 50)]);
  NSImageView *second = AUTORELEASE([[NSImageView alloc]
    initWithFrame: NSMakeRect(70, 20, 40, 50)]);
  [root addSubview: first];
  [root addSubview: second];
  [doc attachObject: root toParent: nil];
  CollectionHost *host = AUTORELEASE([[CollectionHost alloc] init]);
  host->document = doc;
  host->destination = first;
  [NSApp setDelegate: host];
  GormConnectionInspector *inspector =
    [[GormConnectionInspector alloc] init];
  [inspector setObject: [doc filesOwner]];
  selectOutlet(inspector, @"multipleUIItems");
  [inspector ok: nil];
  host->destination = second;
  [inspector setObject: [doc filesOwner]];
  selectOutlet(inspector, @"multipleUIItems");
  PASS([[[inspector okButton] title] isEqual: @"Connect"],
       "a new destination remains connectable on a populated collection")
  [inspector ok: nil];
  selectOutlet(inspector, @"multipleUIItems");
  PASS([[[inspector okButton] title] isEqual: @"Disconnect"],
       "selecting an existing member offers disconnection")
  [inspector ok: nil];
  PASS([[doc connectorsForSource: [doc filesOwner]
    ofClass: collectionClass] count] == 1,
       "disconnect removes only the selected collection member")
  selectOutlet(inspector, @"multipleUIItems");
  [inspector ok: nil];
  [NSApp setDelegate: toolHost];
  RELEASE(inspector);
  addConnection(doc, collectionClass, first, @"multipleUIItems");
  addConnection(doc, [NSNibOutletConnector class], first, @"singleItem");
  PASS([[doc connectorsForSource: [doc filesOwner]
    ofClass: collectionClass] count] == 2,
    "collection connections preserve two members and reject duplicates")

  NSArray *originalConnections = [NSArray arrayWithArray: [doc connections]];
  NSDictionary *originalNames = [NSDictionary dictionaryWithDictionary:
    [doc nameTable]];
  CollectionEncodingFailure *failure = AUTORELEASE(
    [[CollectionEncodingFailure alloc] init]);
  [[doc nameTable] setObject: failure forKey: @"EncodingFailure"];
  [doc rebuildObjToNameMapping];
  NSError *failureError = nil;
  PASS(![GormDocumentIO writeDocument: doc toFile:
    [directory stringByAppendingPathComponent: @"failure.gorm"]
    ofType: @"GSGormFileType" error: &failureError] && failureError != nil,
    "an encoding exception reports a failed save")
  [[doc nameTable] removeObjectForKey: @"EncodingFailure"];
  [doc rebuildObjToNameMapping];
  PASS([[doc connections] isEqual: originalConnections]
    && [[doc nameTable] isEqual: originalNames]
    && [[originalConnections lastObject] source] == [doc filesOwner]
    && [[originalConnections lastObject] destination] == first,
    "failed native saving restores connector identities, endpoints and names")

  NSArray *types = [NSArray arrayWithObjects:
    @"GSGormFileType", @"GSNibFileType", @"GSXibFileType", nil];
  NSArray *extensions = [NSArray arrayWithObjects: @"gorm", @"nib", @"xib", nil];
  NSUInteger index;
  for (index = 0; index < [types count]; index++)
    {
      NSString *type = [types objectAtIndex: index];
      NSString *path = [directory stringByAppendingPathComponent:
        [@"Collection" stringByAppendingPathExtension:
          [extensions objectAtIndex: index]]];
      NSError *error = nil;
      BOOL saved = [GormDocumentIO writeDocument: doc toFile: path
        ofType: type error: &error];
      PASS(saved, "%s saves the collection: %s", [type UTF8String],
        [[error description] UTF8String])
      PASS(saved && freshProcess(@"reopen", path, type),
        "%s reopens editable members in a fresh process", [type UTF8String])
      PASS(saved && freshProcess(@"runtime", path, type),
        "%s loads both members and preserves scalar identity at runtime",
        [type UTF8String])
      PASS(saved && freshProcess(@"convert", path, type),
        "%s collection input converts to all three editable/runtime formats",
        [type UTF8String])
      PASS([[doc connectorsForSource: [doc filesOwner]
        ofClass: collectionClass] count] == 2,
        "saving restores editable connector objects")
      PASS([[doc connections] isEqual: originalConnections]
        && [[doc nameTable] isEqual: originalNames]
        && [[originalConnections lastObject] source] == [doc filesOwner]
        && [[originalConnections lastObject] destination] == first,
        "successful saving restores names and original connector identities")
    }
  [manager addClassNamed: @"CollectionImageView"
    withSuperClassNamed: @"NSImageView" withActions: nil withOutlets: nil];
  [manager setCustomClass: @"CollectionImageView"
    forName: [doc nameForObject: second]];
  NSString *customPath = [directory stringByAppendingPathComponent:
    @"CustomCollection.gorm"];
  PASS([GormDocumentIO writeDocument: doc toFile: customPath
    ofType: @"GSGormFileType" error: NULL]
    && freshProcess(@"reopen", customPath, @"GSGormFileType")
    && freshProcess(@"runtime", customPath, @"custom"),
    "native collections preserve custom member classes and reopen editable members")
  [manager removeCustomClassForName: [doc nameForObject: second]];
  [@"@interface NSView (CollectionCategory)\n"
    @"@property (retain) IBOutletCollection(NSImageView) NSArray *extraItems;\n"
    @"@end\n" writeToFile: header atomically: YES
    encoding: NSUTF8StringEncoding error: NULL];
  PASS([manager parseHeader: header], "collection categories import")
  GormDocument *metadataDoc = AUTORELEASE([[GormDocument alloc] init]);
  GormClassManager *metadata = [metadataDoc classManager];
  PASS([metadata loadCustomClassesWithData: [manager data]]
    && [[metadata allOutletsForClassNamed: @"NSView"]
      containsObject: @"extraItems"]
    && [[metadata outletCollectionClass: @"extraItems"
      forClassNamed: @"NSView"] isEqual: @"NSImageView"],
    "native metadata retains category collection declarations")
  metadataDoc = AUTORELEASE([[GormDocument alloc] init]);
  metadata = [metadataDoc classManager];
  PASS([metadata loadNibFormatCustomClassesWithData: [manager nibData]]
    && [[metadata allOutletsForClassNamed: @"NSView"] containsObject: @"extraItems"]
    && [[metadata outletCollectionClass: @"extraItems"
      forClassNamed: @"NSView"] isEqual: @"NSImageView"],
    "NIB metadata retains category collection declarations")

  NSNibConnector *external = addConnection(doc, collectionClass,
    [doc filesOwner], @"multipleUIItems");
  NSWindow *window = AUTORELEASE([[NSWindow alloc]
    initWithContentRect: NSMakeRect(0, 0, 100, 100)
    styleMask: NSTitledWindowMask backing: NSBackingStoreBuffered defer: NO]);
  [window setReleasedWhenClosed: NO];
  [doc attachObject: window toParent: nil];
  NSNibConnector *windowMember = addConnection(doc, collectionClass, window,
    @"multipleUIItems");
  for (index = 0; index < [types count]; index++)
    {
      NSString *type = [types objectAtIndex: index];
      NSString *path = [directory stringByAppendingPathComponent:
        [@"Extended" stringByAppendingPathExtension:
          [extensions objectAtIndex: index]]];
      PASS([GormDocumentIO writeDocument: doc toFile: path ofType: type
        error: NULL] && freshProcess(@"runtime", path, @"extended"),
        "%s resolves window templates and owner collection members",
        [type UTF8String])
    }
  [doc removeConnector: (id)external];
  [doc removeConnector: (id)windowMember];

  NSError *exportError = nil;
  NSString *unsupported = [directory stringByAppendingPathComponent: @"bad.gux"];
  PASS(![GormDocumentIO writeDocument: doc toFile: unsupported
    ofType: @"GSGuxFileType" error: &exportError] && exportError != nil,
    "unsupported exporters reject collection graphs rather than losing members")
  PASS([GormDocumentIO writeDocument: doc toFile:
    [directory stringByAppendingPathComponent: @"retry.gorm"]
    ofType: @"GSGormFileType" error: NULL],
    "a rejected export leaves the document usable for native saving")
  [manager replaceOutlet: @"multipleUIItems" withOutlet: @"renamedItems"
    forClassNamed: @"CollectionOwner"];
  PASS([[manager outletCollectionClass: @"renamedItems"
    forClassNamed: @"CollectionOwner"] isEqual: @"NSImageView"]
    && [manager outletCollectionClass: @"multipleUIItems"
      forClassNamed: @"CollectionOwner"] == nil,
    "renaming an outlet moves its collection metadata")
  [manager removeOutlet: @"renamedItems" fromClassNamed: @"CollectionOwner"];
  PASS([manager outletCollectionClass: @"renamedItems"
    forClassNamed: @"CollectionOwner"] == nil,
    "removing an outlet removes its collection metadata")

  if (getenv("GORM_KEEP_COLLECTION_TEST_FILES") == NULL)
    [[NSFileManager defaultManager] removeItemAtPath: directory error: NULL];
  else
    NSLog(@"Collection fixtures: %@", directory);
  [doc closeAllEditors];
  END_SET("Outlet collections")
  RELEASE(pool);
  return 0;
}
