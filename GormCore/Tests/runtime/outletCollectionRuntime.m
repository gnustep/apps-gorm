/* Runtime regression helper deliberately linked without GormCore. */
#import <AppKit/AppKit.h>

@interface CollectionImageView : NSImageView
@end
@implementation CollectionImageView
@end

@interface CollectionOwner : NSObject
{
  NSArray *multipleUIItems;
  id singleItem;
}

- (NSArray *) multipleUIItems;
- (void) setMultipleUIItems: (NSArray *)items;
- (id) singleItem;
- (void) setSingleItem: (id)item;

@end

@implementation CollectionOwner

- (NSArray *) multipleUIItems
{
  return multipleUIItems;
}

- (void) setMultipleUIItems: (NSArray *)items
{
  ASSIGNCOPY(multipleUIItems, items);
}

- (id) singleItem
{
  return singleItem;
}

- (void) setSingleItem: (id)item
{
  ASSIGN(singleItem, item);
}

- (void) dealloc
{
  DESTROY(multipleUIItems);
  DESTROY(singleItem);
  [super dealloc];
}

@end

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];

  [NSApplication sharedApplication];
  if (argc == 4 && strcmp(argv[1], "runtime") == 0)
    {
      CollectionOwner *owner = AUTORELEASE([[CollectionOwner alloc] init]);
      NSNib *nib = AUTORELEASE([[NSNib alloc] initWithContentsOfURL:
        [NSURL fileURLWithPath: [NSString stringWithUTF8String: argv[2]]]]);
      NSArray *roots = nil;
      BOOL loaded = [nib instantiateWithOwner: owner topLevelObjects: &roots];
      NSArray *items = [owner multipleUIItems];
      BOOL valid = NSClassFromString(@"GormDocument") == Nil
        && NSClassFromString(@"GSOutletCollectionConnector") != Nil
        && loaded && [items count] == (strcmp(argv[3], "extended") == 0 ? 4 : 2)
        && [items objectAtIndex: 0] == [owner singleItem]
        && [items objectAtIndex: 0] != [items objectAtIndex: 1]
        && [[items objectAtIndex: 0] isKindOfClass: [NSImageView class]]
        && [[items objectAtIndex: 1] isKindOfClass: [NSImageView class]]
        && (strcmp(argv[3], "custom") != 0
            || [[items objectAtIndex: 1] isMemberOfClass:
              [CollectionImageView class]])
        && NSEqualRects([[items objectAtIndex: 0] frame],
                        NSMakeRect(10, 20, 40, 50));
      if (valid && strcmp(argv[3], "extended") == 0)
        valid = [items objectAtIndex: 2] == owner
          && [[items objectAtIndex: 3] isKindOfClass: [NSWindow class]];
      /* Break the deliberate owner-as-member reference before teardown. */
      [owner setMultipleUIItems: nil];
      if (!valid)
        NSLog(@"Runtime collection invalid: loaded=%d, items=%@, scalar=%@",
              loaded, items, [owner singleItem]);
      RELEASE(pool);
      return valid ? 0 : 1;
    }

  RELEASE(pool);
  return 1;
}
