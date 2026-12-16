#import <Foundation/Foundation.h>

// Called by Swift using the imported C/Objective-C ABI, never a Swift symbol cast.
// nil means disabled, outside SideStore, or no exact dictionary entry.
FOUNDATION_EXPORT NSString * _Nullable STSwiftUITranslation(NSString * _Nonnull source);

// Online queue entry for SwiftUI Text(String) runtime values. The bridge returns
// the cached translation immediately when available; otherwise it keeps the
// original text and the completion fires on the main queue after translation.
FOUNDATION_EXPORT void STSwiftUIQueueOnline(NSString * _Nonnull source,
                                            void (^ _Nullable completion)(NSString * _Nullable));
