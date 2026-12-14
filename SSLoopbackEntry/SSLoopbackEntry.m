// SSLoopbackEntry — adds a loopback (Connection Config) entry to SideStore
// settings inside LiveContainer 二合一 builds that ship without one.
//
// How it works:
// - Hooks UIViewController viewDidAppear; when the SideStore settings
//   screen appears, adds a "回环" button to its navigation bar.
// - Tapping it shows the current mode and lets the user switch between
//   LocalDevVPN (useLocalVPN=YES) and proxy loopback
//   (useLocalVPN=NO, RemoteServerIp/TunnelOverridePeerIp=10.7.0.1).
// - Keys verified against SideStore source:
//   UserDefaults.useLocalVPN  -> key "useLocalVPN" (#function), default YES
//   ConnectionConfig remote   -> key "RemoteServerIp", default 10.7.0.1
//   ConnectionConfig override -> key "TunnelOverridePeerIp"
// - SideStore reads these at launch / bind time, so the user must fully
//   quit and reopen after switching.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>
#import <stdlib.h>

static NSString *const kUseLocalVPNKey = @"useLocalVPN";
static NSString *const kRemoteServerIpKey = @"RemoteServerIp";
static NSString *const kTunnelOverridePeerIpKey = @"TunnelOverridePeerIp";
static NSString *const kLoopbackIP = @"10.7.0.1";
static const void *kButtonInstalledKey = &kButtonInstalledKey;

static BOOL SSLEUseLocalVPN(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if ([d objectForKey:kUseLocalVPNKey] == nil) return YES; // registered default
    return [d boolForKey:kUseLocalVPNKey];
}

static NSString *SSLELoopbackIP(void) {
    NSString *ip = [[NSUserDefaults standardUserDefaults] stringForKey:kRemoteServerIpKey];
    return ip.length ? ip : kLoopbackIP;
}

static void SSLEApplyMode(BOOL useLocalVPN) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:useLocalVPN forKey:kUseLocalVPNKey];
    if (!useLocalVPN) {
        NSString *ip = SSLELoopbackIP();
        [d setObject:ip forKey:kRemoteServerIpKey];
        [d setObject:ip forKey:kTunnelOverridePeerIpKey];
    }
    [d synchronize];
}

@interface SSLoopbackEntryHandler : NSObject
+ (instancetype)shared;
- (void)showPanelFrom:(UIViewController *)presenter;
- (void)ensureFloatingButton;
@end

@implementation SSLoopbackEntryHandler
+ (instancetype)shared {
    static SSLoopbackEntryHandler *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [SSLoopbackEntryHandler new]; });
    return instance;
}

- (NSArray<UIWindow *> *)allWindows {
    NSMutableArray *out = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        [out addObjectsFromArray:((UIWindowScene *)scene).windows];
    }
    return out;
}

- (void)ensureFloatingButton {
    [self startVisibilityTimer];
}

- (void)startVisibilityTimer {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSTimer *t = [NSTimer timerWithTimeInterval:0.15
                                             target:self
                                           selector:@selector(updateVisibility)
                                           userInfo:nil
                                            repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    });
}

- (BOOL)viewTree:(UIView *)v containsMarker:(NSArray<NSString *> *)markers depth:(int)depth {
    if (depth > 60) return NO;
    BOOL effectivelyVisible = YES;
    for (UIView *p = v; p; p = p.superview) {
        if (p.hidden || p.alpha <= 0.01) { effectivelyVisible = NO; break; }
    }
    if (effectivelyVisible) {
        NSMutableArray<NSString *> *texts = [NSMutableArray array];
        if ([v isKindOfClass:UILabel.class] && ((UILabel *)v).text) [texts addObject:((UILabel *)v).text];
        if ([v isKindOfClass:UIButton.class] && ((UIButton *)v).currentTitle) [texts addObject:((UIButton *)v).currentTitle];
        if (v.accessibilityLabel) [texts addObject:v.accessibilityLabel];
        if (v.accessibilityValue) [texts addObject:v.accessibilityValue];
        for (NSString *text in texts) {
            for (NSString *m in markers) {
                if ([text containsString:m]) {
                    UIWindow *win = v.window;
                    if (!win) return NO;
                    CGRect r = [v convertRect:v.bounds toView:win];
                    if (CGRectIntersectsRect(r, win.bounds) &&
                        r.size.width > 1 && r.size.height > 1) {
                        CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
                        UIView *hit = [win hitTest:c withEvent:nil];
                        for (UIView *p = hit; p; p = p.superview) {
                            if (p == v) return YES;
                        }
                        for (UIView *p = v; p; p = p.superview) {
                            if (p == hit) return YES;
                        }
                    }
                }
            }
        }
    }
    for (UIView *sub in v.subviews) {
        if (sub.tag == 0x53534C45) continue;
        if ([self viewTree:sub containsMarker:markers depth:depth + 1]) return YES;
    }
    return NO;
}

- (UIView *)findMarkerView:(UIView *)v markers:(NSArray<NSString *> *)markers depth:(int)depth {
    if (depth > 60) return nil;
    BOOL effectivelyVisible = YES;
    for (UIView *p = v; p; p = p.superview) {
        if (p.hidden || p.alpha <= 0.01) { effectivelyVisible = NO; break; }
    }
    if (effectivelyVisible && v.tag != 0x53534C45) {
        NSMutableArray<NSString *> *texts = [NSMutableArray array];
        if ([v isKindOfClass:UILabel.class] && ((UILabel *)v).text) [texts addObject:((UILabel *)v).text];
        if ([v isKindOfClass:UIButton.class] && ((UIButton *)v).currentTitle) [texts addObject:((UIButton *)v).currentTitle];
        if (v.accessibilityLabel) [texts addObject:v.accessibilityLabel];
        if (v.accessibilityValue) [texts addObject:v.accessibilityValue];
        for (NSString *text in texts) {
            for (NSString *m in markers) {
                if ([text containsString:m]) return v;
            }
        }
    }
    for (UIView *sub in v.subviews) {
        if (sub.tag == 0x53534C45) continue;
        UIView *found = [self findMarkerView:sub markers:markers depth:depth + 1];
        if (found) return found;
    }
    return nil;
}

static BOOL ssleBadgeFixed = NO;
static int ssleAutoTranslateFound = 0;
static int ssleGuideHits = 0;
static NSMutableDictionary<NSString *, NSString *> *ssleTranslationCache;
static NSMutableSet<NSString *> *ssleTranslationPending;
static BOOL ssleIconFixed = NO;
static BOOL ssleSawDiagnosticFail = NO;
static BOOL sslePromptedAirplaneOn = NO;
static BOOL sslePromptedAirplaneOff = NO;

- (void)updateVisibility {
    [self startVisibilityTimer];
    // Substring markers unique to the built-in SideStore settings page.
    static NSArray<NSString *> *markers;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        markers = @[@"设置与系统中心", @"Anisette 服务器", @"配对与已配对设备",
                    @"清除数据缓存", @"自定义并管理你的侧载体验"];
    });
    for (UIWindow *key in [self allWindows]) {
        UIView *btn = [key viewWithTag:0x53534C45];
        int hits = 0;
        for (NSString *m in markers) {
            if ([self viewTree:key containsMarker:@[m] depth:0]) hits++;
        }
        BOOL sideStoreTabs = [self viewTree:key containsMarker:@[@"修复问题"] depth:0] &&
                             [self viewTree:key containsMarker:@[@"我的应用"] depth:0];
        BOOL onLiveContainer = [self viewTree:key containsMarker:@[@"免 JIT 模式", @"液态边框与网格设置", @"多 LiveContainer", @"搜索模块", @"默认数据文件夹", @"多任务模式", @"JIT-less", @"LCAppUpdater", @"源管理"] depth:0];
        BOOL shouldShow = (hits >= 2 && sideStoreTabs && !onLiveContainer);
        if (!shouldShow) {
            NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:key];
            while (stack.count) {
                UIView *v = stack.lastObject;
                [stack removeLastObject];
                for (UIView *sub in [v.subviews copy]) {
                    if (sub.tag == 0x53534C45) [sub removeFromSuperview];
                    else [stack addObject:sub];
                }
            }
        } else {
            if (!btn) {
                UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
                b.tag = 0x53534C45;
                [b setTitle:@"回环" forState:UIControlStateNormal];
                [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
                b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
                b.backgroundColor = [UIColor colorWithRed:0.35 green:0.35 blue:0.95 alpha:0.92];
                b.layer.cornerRadius = 18;
                b.layer.zPosition = 9999;
                b.frame = CGRectMake(key.bounds.size.width - 80,
                                     key.bounds.size.height - 156, 64, 36);
                [b addTarget:self action:@selector(buttonTapped:)
                    forControlEvents:UIControlEventTouchUpInside];
                UIPanGestureRecognizer *pan =
                    [[UIPanGestureRecognizer alloc] initWithTarget:self
                                                            action:@selector(handlePan:)];
                [b addGestureRecognizer:pan];
                [key addSubview:b];
                btn = b;
            }
            btn.hidden = NO;
            [(UIButton *)btn setTitle:@"回环" forState:UIControlStateNormal];
            btn.backgroundColor = [UIColor colorWithRed:0.35 green:0.35 blue:0.95 alpha:0.92];
            [key bringSubviewToFront:btn];
        }
        ssleBadgeFixed = NO;
        ssleIconFixed = NO;
        [self relabelDiagnosticIn:key depth:0];
        ssleAutoTranslateFound = 0;
        [self autoTranslateIn:key depth:0];
        UILabel *dbg = [key viewWithTag:0x53534C44];
        if (!dbg) {
            dbg = [[UILabel alloc] initWithFrame:CGRectMake(16, 60, 260, 24)];
            dbg.tag = 0x53534C44;
            dbg.font = [UIFont boldSystemFontOfSize:13];
            dbg.textColor = UIColor.redColor;
            dbg.backgroundColor = [UIColor colorWithWhite:1 alpha:0.8];
            dbg.layer.zPosition = 10000;
            [key addSubview:dbg];
        }
        dbg.text = [NSString stringWithFormat:@"found=%d cache=%lu pending=%lu guide=%d",
            ssleAutoTranslateFound,
            (unsigned long)ssleTranslationCache.count,
            (unsigned long)ssleTranslationPending.count, ssleGuideHits];
        [key bringSubviewToFront:dbg];
    }
    [self probeLoopbackIfNeeded];
}

// --- Auto-translate long English labels (guide pages) ---
- (void)translateText:(NSString *)text completion:(void (^)(NSString *))completion {
    NSMutableArray<NSString *> *chunks = [NSMutableArray array];
    NSMutableString *cur = [NSMutableString string];
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *part in [text componentsSeparatedByString:@". "]) {
        NSString *rest = part;
        while (rest.length > 350) {
            NSRange cut = [rest rangeOfString:@" " options:NSBackwardsSearch
                range:NSMakeRange(0, 350)];
            NSUInteger at = cut.location == NSNotFound ? 350 : cut.location;
            [parts addObject:[rest substringToIndex:at]];
            rest = [rest substringFromIndex:at];
        }
        [parts addObject:rest];
    }
    for (NSString *part in parts) {
        if (cur.length + part.length > 350 && cur.length) {
            [chunks addObject:[cur copy]];
            [cur setString:@""];
        }
        if (cur.length) [cur appendString:@". "];
        [cur appendString:part];
    }
    if (cur.length) [chunks addObject:[cur copy]];
    NSMutableArray<NSString *> *results = [NSMutableArray array];
    for (NSUInteger i = 0; i < chunks.count; i++) [results addObject:@""];
    __block NSUInteger remaining = chunks.count;
    if (!remaining) { completion(nil); return; }
    [chunks enumerateObjectsUsingBlock:^(NSString *chunk, NSUInteger idx, BOOL *stop) {
        NSString *q = [chunk stringByAddingPercentEncodingWithAllowedCharacters:
            NSCharacterSet.URLQueryAllowedCharacterSet];
        NSString *urlString = [NSString stringWithFormat:
            @"https://api.mymemory.translated.net/get?q=%@&langpair=en%%7Czh-CN", q];
        NSURL *url = [NSURL URLWithString:urlString];
        [[[NSURLSession sharedSession] dataTaskWithURL:url
            completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            dispatch_async(dispatch_get_main_queue(), ^{
                NSString *translated = chunk;
                if (data) {
                    NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data
                        options:0 error:nil];
                    NSString *t = json[@"responseData"][@"translatedText"];
                    if ([t isKindOfClass:NSString.class] && t.length &&
                        ![t containsString:@"MYMEMORY WARNING"] && ![t containsString:@"QUERY LENGTH LIMIT"]) translated = t;
                }
                results[idx] = translated;
                if (--remaining == 0) completion([results componentsJoinedByString:@""]);
            });
        }] resume];
    }];
}

- (void)autoTranslateIn:(UIView *)v depth:(int)depth {
    if (depth > 200) return;
    BOOL isLabel = [v isKindOfClass:UILabel.class];
    if (isLabel || v.accessibilityLabel.length > 25) {
        UILabel *label = isLabel ? (UILabel *)v : nil;
        NSString *text = isLabel ? (label.text ?: label.attributedText.string)
                                 : v.accessibilityLabel;
        if (text.length > 15) {
            NSUInteger letters = 0, ascii = 0;
            for (NSUInteger i = 0; i < text.length; i++) {
                unichar c = [text characterAtIndex:i];
                if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) letters++;
                if (c < 128) ascii++;
            }
            if (letters > 12 && ascii * 10 > text.length * 8) {
                ssleAutoTranslateFound++;
                if (!ssleTranslationCache) {
                    ssleTranslationCache = [[NSUserDefaults.standardUserDefaults
                        dictionaryForKey:@"SSLETranslationCache"] mutableCopy]
                        ?: [NSMutableDictionary dictionary];
                    ssleTranslationPending = [NSMutableSet set];
                }
                NSString *cached = ssleTranslationCache[text];
                if (cached.length) {
                    if (label) {
                        label.text = cached;
                    } else {
                        UILabel *overlay = [v viewWithTag:0x53534C46];
                        if (!overlay) {
                            overlay = [[UILabel alloc] initWithFrame:v.bounds];
                            overlay.tag = 0x53534C46;
                            overlay.numberOfLines = 0;
                            overlay.font = [UIFont systemFontOfSize:16];
                            overlay.backgroundColor = UIColor.whiteColor;
                            overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                            [v addSubview:overlay];
                        }
                        overlay.frame = v.bounds;
                        overlay.text = cached;
                    }
                } else if (![ssleTranslationPending containsObject:text]) {
                    [ssleTranslationPending addObject:text];
                    [self translateText:text completion:^(NSString *translated) {
                        [ssleTranslationPending removeObject:text];
                        if (translated.length && ![translated isEqualToString:text]) {
                            ssleTranslationCache[text] = translated;
                            [NSUserDefaults.standardUserDefaults
                                setObject:ssleTranslationCache
                                   forKey:@"SSLETranslationCache"];
                        }
                    }];
                }
            }
        }
    }
    for (UIView *sub in v.subviews) {
        if (sub.tag == 0x53534C45) continue;
        [self autoTranslateIn:sub depth:depth + 1];
    }
}

// --- Diagnostic item 1: show loopback status instead of LocalDevVPN ---
static volatile int ssleLoopbackOK = -1; // -1 unknown, 0 fail, 1 ok
static NSTimeInterval ssleLastProbe = 0;

- (void)probeLoopbackIfNeeded {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - ssleLastProbe < 3.0) return;
    ssleLastProbe = now;
    NSString *ip = SSLELoopbackIP();
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        int ok = 0;
        int fd = socket(AF_INET, SOCK_STREAM, 0);
        if (fd >= 0) {
            int flags = fcntl(fd, F_GETFL, 0);
            fcntl(fd, F_SETFL, flags | O_NONBLOCK);
            struct sockaddr_in addr = {0};
            addr.sin_family = AF_INET;
            addr.sin_port = htons(62078);
            inet_pton(AF_INET, ip.UTF8String, &addr.sin_addr);
            int r = connect(fd, (struct sockaddr *)&addr, sizeof(addr));
            if (r == 0) {
                ok = 1;
            } else if (errno == EINPROGRESS) {
                fd_set wf;
                FD_ZERO(&wf);
                FD_SET(fd, &wf);
                struct timeval tv = {1, 500000};
                if (select(fd + 1, NULL, &wf, NULL, &tv) > 0) {
                    int err = 0;
                    socklen_t len = sizeof(err);
                    getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len);
                    ok = (err == 0);
                }
            }
            close(fd);
        }
        ssleLoopbackOK = ok;
    });
}

- (void)maybePromptAirplane {
    NSString *title = nil, *msg = nil;
    if (ssleLoopbackOK == 0 && !sslePromptedAirplaneOn) {
        sslePromptedAirplaneOn = YES;
        title = @"流量下回环不通";
        msg = @"请先开飞行模式，再连 ClashMi Loopback，然后回来重新运行诊断。";
    } else if (ssleLoopbackOK == 1 && ssleSawDiagnosticFail && !sslePromptedAirplaneOff) {
        sslePromptedAirplaneOff = YES;
        title = @"回环已通";
        msg = @"现在可以关飞行模式了，关掉后继续续签。";
    } else {
        return;
    }
    UIWindow *win = nil;
    for (UIWindow *w in [self allWindows]) { if (!w.hidden) { win = w; break; } }
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if (!vc || [vc isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                     message:msg
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:alert animated:YES completion:nil];
}

- (void)relabelDiagnosticIn:(UIView *)v depth:(int)depth {
    if (depth > 20) return;
    if ([v isKindOfClass:UIImageView.class] && ssleLoopbackOK == 1 && !ssleIconFixed) {
        UIImageView *iv = (UIImageView *)v;
        CGFloat r = 0, g = 0, b = 0, a = 0;
        if ([iv.tintColor getRed:&r green:&g blue:&b alpha:&a] && r > 0.7 && g < 0.4) {
            ssleIconFixed = YES;
            iv.image = [UIImage systemImageNamed:@"checkmark.circle.fill"];
            iv.tintColor = [UIColor colorWithRed:0.1 green:0.6 blue:0.25 alpha:1];
        }
    }
    if ([v isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)v;
        NSString *t = label.text;
        if (t.length) {
            if ([t containsString:@"1. LocalDevVPN"]) {
                label.text = @"1. 回环连接";
            } else if ([t containsString:@"LocalDevVPN 未启用"] ||
                       [t containsString:@"回环未连接"] ||
                       [t containsString:@"回环已连接（"]) {
                label.text = ssleLoopbackOK == 1
                    ? [NSString stringWithFormat:@"回环已连接（%@ 通）", SSLELoopbackIP()]
                    : @"回环未连接：请连接回环";
                if (ssleLoopbackOK == 0) ssleSawDiagnosticFail = YES;
                [self maybePromptAirplane];
            } else if ([t isEqualToString:@"检测到问题"] && ssleLoopbackOK == 1 && !ssleBadgeFixed) {
                ssleBadgeFixed = YES;
                label.text = @"已通过";
                label.textColor = [UIColor colorWithRed:0.1 green:0.6 blue:0.25 alpha:1];
            } else if ([t containsString:@"LocalDevVPN Active"]) {
                label.text = [t stringByReplacingOccurrencesOfString:@"LocalDevVPN Active"
                                                           withString:@"回环已连接"];
            }
        }
    }
    for (UIView *sub in v.subviews) {
        if (sub.tag == 0x53534C45) continue;
        [self relabelDiagnosticIn:sub depth:depth + 1];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)g {
    UIView *v = g.view;
    CGPoint t = [g translationInView:v.superview];
    v.center = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    [g setTranslation:CGPointZero inView:v.superview];
}

- (void)buttonTapped:(id)sender {
    UIViewController *top = nil;
    if ([sender isKindOfClass:UIView.class]) {
        top = ((UIView *)sender).window.rootViewController;
    }
    if (!top) {
        for (UIWindow *w in [self allWindows]) {
            if (w.isKeyWindow) { top = w.rootViewController; break; }
        }
    }
    while (top.presentedViewController) top = top.presentedViewController;
    if ([top isKindOfClass:UINavigationController.class]) {
        top = ((UINavigationController *)top).topViewController;
    }
    if (top) [self showPanelFrom:top];
}

- (void)showPanelFrom:(UIViewController *)presenter {
    BOOL local = SSLEUseLocalVPN();
    NSString *remoteIp = [[NSUserDefaults standardUserDefaults] stringForKey:kRemoteServerIpKey];
    if (remoteIp.length == 0) remoteIp = kLoopbackIP;
    NSString *msg = local
        ? @"当前：Use Local VPN 开（走 LocalDevVPN）"
        : [NSString stringWithFormat:@"当前：Use Local VPN 关（代理回环 %@）", remoteIp];

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"连接配置 / 回环"
                                            message:msg
                                     preferredStyle:UIAlertControllerStyleActionSheet];

    [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"关 Use Local VPN（代理回环 %@）", SSLELoopbackIP()]
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *a) {
        SSLEApplyMode(NO);
        [self showRestartNoticeFrom:presenter
                               text:[NSString stringWithFormat:@"已关 Use Local VPN，Device IP 已设为 %@。\n请完全退出二合一再重新打开，然后开着代理点刷新。", SSLELoopbackIP()]];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"修改回环 IP（当前 %@）", SSLELoopbackIP()]
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *a) {
        [self showEditIPFrom:presenter];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"开 Use Local VPN（LocalDevVPN）"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *a) {
        SSLEApplyMode(YES);
        [self showRestartNoticeFrom:presenter
                               text:@"已开 Use Local VPN。\n请完全退出二合一再重新打开。"];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];

    alert.popoverPresentationController.sourceView = presenter.view;
    alert.popoverPresentationController.sourceRect =
        CGRectMake(CGRectGetMidX(presenter.view.bounds), 60, 1, 1);
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)showEditIPFrom:(UIViewController *)presenter {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"回环 IP"
                                            message:@"代理反射的 Device IP，默认 10.7.0.1"
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = SSLELoopbackIP();
        tf.keyboardType = UIKeyboardTypeDecimalPad;
        tf.placeholder = @"10.7.0.1";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存并关 Use Local VPN"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *a) {
        NSString *ip = [alert.textFields.firstObject.text
            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (ip.length == 0) ip = kLoopbackIP;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        [d setObject:ip forKey:kRemoteServerIpKey];
        [d setObject:ip forKey:kTunnelOverridePeerIpKey];
        [d synchronize];
        SSLEApplyMode(NO);
        [self showRestartNoticeFrom:presenter
                               text:[NSString stringWithFormat:@"回环 IP 已设为 %@，Use Local VPN 已关。\n请完全退出二合一再重新打开，然后开着代理点刷新。", ip]];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)showRestartNoticeFrom:(UIViewController *)presenter text:(NSString *)text {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"回环"
                                            message:text
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了"
                                              style:UIAlertActionStyleDefault
                                            handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}
@end

static BOOL SSLEIsSideStoreSettings(UIViewController *vc) {
    NSString *cls = NSStringFromClass(vc.class);
    if ([cls containsString:@"SettingsViewController"]) return YES;
    // Fallback: SideStore tab titles in this build are Chinese; the
    // settings tab root carries one of these titles.
    NSString *title = vc.navigationItem.title ?: vc.title;
    if ([title isEqualToString:@"设置"] || [title isEqualToString:@"Settings"]) {
        // Only inside the SideStore framework's navigation stack.
        return [cls hasPrefix:@"SideStore"] || vc.tabBarController != nil;
    }
    return NO;
}

static void SSLEInstallButton(UIViewController *vc) {
    if (objc_getAssociatedObject(vc, kButtonInstalledKey)) return;
    UIBarButtonItem *item =
        [[UIBarButtonItem alloc] initWithTitle:@"回环"
                                         style:UIBarButtonItemStylePlain
                                        target:[SSLoopbackEntryHandler shared]
                                        action:@selector(buttonTapped:)];
    NSMutableArray *items = [vc.navigationItem.rightBarButtonItems mutableCopy] ?: [NSMutableArray array];
    [items insertObject:item atIndex:0];
    vc.navigationItem.rightBarButtonItems = items;
    objc_setAssociatedObject(vc, kButtonInstalledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSLog(@"[SSLoopbackEntry] entry button installed on %@", NSStringFromClass(vc.class));
}

static void (*orig_viewDidAppear)(id, SEL, BOOL);
static void hooked_viewDidAppear(id self, SEL _cmd, BOOL animated) {
    orig_viewDidAppear(self, _cmd, animated);
    @try {
        // Custom SwiftUI settings hide the nav bar, so also keep a
        // floating button on the key window (installed once).
        [[SSLoopbackEntryHandler shared] ensureFloatingButton];
    } @catch (NSException *e) {
        NSLog(@"[SSLoopbackEntry] hook error: %@", e);
    }
}

// --- Guide interface: intercept huongdanAnh.txt, translate, return ---
@interface SSLoopbackEntryHandler (Guide)
- (void)translateText:(NSString *)text completion:(void (^)(NSString *))completion;
@end
@interface SSLEGuideProtocol : NSURLProtocol
@end
@implementation SSLEGuideProtocol
+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    if ([NSURLProtocol propertyForKey:@"SSLEGuide" inRequest:request]) return NO;
    return [request.URL.absoluteString containsString:@"huongdanAnh.txt"];
}
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request { return request; }
- (void)startLoading {
    ssleGuideHits++;
    NSMutableURLRequest *req = [self.request mutableCopy];
    [NSURLProtocol setProperty:@YES forKey:@"SSLEGuide" inRequest:req];
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    cfg.protocolClasses = @[];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];
    [[session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err || !data) {
            [self.client URLProtocol:self didFailWithError:err ?: [NSError errorWithDomain:@"SSLE" code:1 userInfo:nil]];
            return;
        }
        NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (!text.length) {
            [self.client URLProtocol:self didReceiveResponse:resp cacheStoragePolicy:NSURLCacheStorageNotAllowed];
            [self.client URLProtocol:self didLoadData:data];
            [self.client URLProtocolDidFinishLoading:self];
            return;
        }
        NSArray<NSString *> *lines = [text componentsSeparatedByString:@"\n"];
        NSMutableArray<NSString *> *outLines = [NSMutableArray array];
        for (NSUInteger i = 0; i < lines.count; i++) [outLines addObject:lines[i]];
        __block NSUInteger left = 0;
        for (NSString *line in lines) if (line.length > 25) left++;
        void (^finish)(void) = ^{
            NSString *translated = [outLines componentsJoinedByString:@"\n"];
            NSData *out = [translated dataUsingEncoding:NSUTF8StringEncoding];
            NSURLResponse *r = [[NSURLResponse alloc] initWithURL:self.request.URL
                MIMEType:@"text/plain" expectedContentLength:out.length textEncodingName:@"utf-8"];
            [self.client URLProtocol:self didReceiveResponse:r cacheStoragePolicy:NSURLCacheStorageNotAllowed];
            [self.client URLProtocol:self didLoadData:out];
            [self.client URLProtocolDidFinishLoading:self];
        };
        if (!left) { finish(); return; }
        [lines enumerateObjectsUsingBlock:^(NSString *line, NSUInteger idx, BOOL *stop) {
            if (line.length <= 25) return;
            [[SSLoopbackEntryHandler shared] translateText:line completion:^(NSString *t) {
                if (t.length) outLines[idx] = t;
                if (--left == 0) finish();
            }];
        }];
    }] resume];
}
- (void)stopLoading {}
@end

__attribute__((constructor))
static void SSLoopbackEntryInit(void) {
    @autoreleasepool {
        Method m = class_getInstanceMethod(UIViewController.class, @selector(viewDidAppear:));
        orig_viewDidAppear = (void *)method_getImplementation(m);
        method_setImplementation(m, (IMP)hooked_viewDidAppear);
        [NSURLProtocol registerClass:SSLEGuideProtocol.class];
        NSLog(@"[SSLoopbackEntry] loaded, useLocalVPN=%d", SSLEUseLocalVPN());
    }
}
