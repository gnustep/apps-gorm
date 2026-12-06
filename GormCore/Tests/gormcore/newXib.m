/* Regression coverage for saving newly constructed documents as XIB. */
#import "Testing.h"
#import <AppKit/AppKit.h>
#import <GormCore/GormCore.h>

static BOOL checkDocument(NSString *path)
{
  NSError *error = nil;
  GormDocument *doc = [GormDocumentIO readDocumentFromFile: path
    ofType: @"GSXibFileType" policy: nil error: &error];
  NSWindow *window = nil;
  [doc deactivateEditors];
  for (id object in [doc topLevelObjects])
    {
      if ([object isKindOfClass: [NSWindow class]]) window = object;
    }
  NSButton *button = [[[window contentView] subviews] lastObject];
  NSArray *connections = [doc connectorsForSource: button
    ofClass: [NSNibControlConnector class]];
  NSNibControlConnector *connection = [connections lastObject];
  BOOL valid = doc != nil && error == nil && window != nil
    && [[window title] isEqual: @"New window"]
    && NSEqualSizes([[window contentView] frame].size, NSMakeSize(300, 200))
    && [button isKindOfClass: [NSButton class]]
    && [[button title] isEqual: @"Save me"] && [button tag] == 42
    && NSEqualRects([button frame], NSMakeRect(20, 30, 100, 24))
    && [connections count] == 1 && [connection destination] == [doc firstResponder]
    && [[connection label] isEqual: @"save:"];
  [doc reactivateEditors];
  [doc closeAllEditors];
  return valid;
}

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  START_SET("New XIB documents")
  [NSApplication sharedApplication];
  NSBundle *framework = [NSBundle bundleForClass: [GormDocument class]];
  NSBundle *plugin = [NSBundle bundleWithPath:
    [framework pathForResource: @"Xib" ofType: @"plugin"]];
  NSLog(@"New XIB test plugin: %@", [plugin bundlePath]);
  PASS([plugin load], "load the XIB plugin from the framework under test")
  [GormWrapperBuilderFactory registerWrapperBuilderClass:
    NSClassFromString(@"GormXibWrapperBuilder")];
  [GormWrapperLoaderFactory registerWrapperLoaderClass:
    NSClassFromString(@"GormXibWrapperLoader")];
  if (argc == 2)
    {
      BOOL valid = checkDocument([NSString stringWithUTF8String: argv[1]]);
      [pool drain];
      return valid ? 0 : 1;
    }

  GormDocument *doc = [GormDocument new];
  PASS([doc fileName] == nil, "start with an unsaved document")
  NSFileWrapper *empty = [doc fileWrapperRepresentationOfType: @"GSXibFileType"];
  NSXMLDocument *xml = AUTORELEASE([[NSXMLDocument alloc]
    initWithData: [empty regularFileContents] options: 0 error: NULL]);
  PASS([[xml nodesForXPath: @"/document/objects/customObject" error: NULL] count] == 3,
       "an empty new document saves its three placeholders")

  NSWindow *window = [[GormNSWindow alloc]
    initWithContentRect: NSMakeRect(100, 100, 300, 200)
    styleMask: NSTitledWindowMask backing: NSBackingStoreBuffered defer: NO];
  NSPanel *panel = [[GormNSPanel alloc]
    initWithContentRect: NSMakeRect(450, 100, 160, 100)
    styleMask: NSTitledWindowMask backing: NSBackingStoreBuffered defer: NO];
  [window setReleasedWhenClosed: NO];
  [panel setReleasedWhenClosed: NO];
  [window setTitle: @"New window"];
  [panel setTitle: @"New panel"];
  NSButton *button = [[NSButton alloc] initWithFrame: NSMakeRect(20, 30, 100, 24)];
  [button setTitle: @"Save me"];
  [button setTag: 42];
  [[window contentView] addSubview: button];
  [doc attachObject: window toParent: nil];
  NSNibControlConnector *connection = [NSNibControlConnector new];
  [connection setSource: button];
  [connection setDestination: [doc firstResponder]];
  [connection setLabel: @"save:"];
  [doc addConnector: connection];

  NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[[NSProcessInfo processInfo] globallyUniqueString] stringByAppendingPathExtension: @"xib"]];
  NSError *error = nil;
  BOOL saved = [GormDocumentIO writeDocument: doc toFile: path
    ofType: @"GSXibFileType" error: &error];
  PASS(saved && error == nil, "new editor windows save without invoking scripting metadata")
  if (saved)
    {
      xml = AUTORELEASE([[NSXMLDocument alloc] initWithContentsOfURL:
        [NSURL fileURLWithPath: path] options: 0 error: NULL]);
      PASS(xml != nil && [[xml nodesForXPath: @"/document/objects/window" error: NULL] count] == 1,
           "the saved file is valid XML with its window")
      NSString *text = [xml XMLString];
      PASS([text rangeOfString: @"scriptingProperties"].location == NSNotFound
           && [text rangeOfString: @"GormNS"].location == NSNotFound,
           "scripting metadata and editor window classes are absent")
      NSTask *reader = [NSTask new];
      NSString *executable = [[[NSProcessInfo processInfo] arguments] objectAtIndex: 0];
      if (![executable isAbsolutePath])
        executable = [[[NSFileManager defaultManager] currentDirectoryPath]
          stringByAppendingPathComponent: executable];
      [reader setLaunchPath: executable];
      [reader setArguments: [NSArray arrayWithObject: path]];
      [reader launch];
      [reader waitUntilExit];
      PASS([reader terminationStatus] == 0,
           "a fresh process reopens window, title, geometry, control state and action identity")
      RELEASE(reader);
      [doc attachObject: panel toParent: nil];
      [button setTitle: @"Edited after save"];
      PASS([GormDocumentIO writeDocument: doc toFile: path
        ofType: @"GSXibFileType" error: &error], "the document can be edited, given a new panel and saved again")
    }
  [[NSFileManager defaultManager] removeItemAtPath: path error: NULL];
  [doc closeAllEditors];
  RELEASE(connection);
  RELEASE(button);
  RELEASE(window);
  RELEASE(panel);
  RELEASE(doc);
  END_SET("New XIB documents")
  RELEASE(pool);
  return argc == 2 ? 1 : 0;
}
