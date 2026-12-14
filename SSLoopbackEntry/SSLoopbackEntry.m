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
@interface SSLETranslate : NSObject
+ (void)translate:(NSString *)text completion:(void (^)(NSString * _Nullable))completion;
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
    void (^finish)(NSData *) = ^(NSData *out) {
        NSURLResponse *r = [[NSURLResponse alloc] initWithURL:self.request.URL
            MIMEType:@"text/plain" expectedContentLength:out.length textEncodingName:@"utf-8"];
        [self.client URLProtocol:self didReceiveResponse:r cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:out];
        [self.client URLProtocolDidFinishLoading:self];
    };
    NSData *embedded = [[NSData alloc] initWithBase64EncodedString:@"CjRUVFQ6IFNpZGVTdG9yZeKAnFZQTiDnm7Lop4bigJ3pl67popjvvIjmnKrmo4DmtYvliLAgVlBO77yJCgrkvaDov5novrnkuIDliIfnnIvotbfmnaXpg73orr7nva7mraPnoa7vvIhWUE4g5piv57u/6ImyL+W3sui/nuaOpeOAgemFjeWvueaWh+S7tuacieaViOOAgeiuvuWkh+W3suato+ehrumFjeWvueOAgeayoeacieezu+e7n+mUmeivr++8ieOAguS9huaYr+aJk+W8gCBTaWRlU3RvcmUg5a6J6KOFIElQQSDmiJbliLfmlrDlhajpg6jlupTnlKjml7bvvIzljbTmiqXplJnvvJrigJxWUE4g5pyq6L+e5o6l5oiW5om+5LiN5YiwIDEyNy4wLjAuMSDpmqfpgZPjgILigJ0KCuagueacrOWOn+WboO+8mui/meaYryBpT1Mg5Lil5qC855qE572R57uc5a6J5YWo5ZKM5YaF5a2Y566h55CG5py65Yi25a+86Ie055qE44CC5pyJ5pe25Y2z5L2/IExvY2FsRGV2VlBOIOaYvuekuuW3suWQr+eUqO+8iOe7v+iJsu+8ie+8jGlPUyDkuZ/lt7Lnu4/lnKjlkI7lj7DmgoTmgoTmnYDmjonkuoblhoXpg6jlm57njq/igJzpmqfpgZPigJ3vvIzmiJbogIUgU2lkZVN0b3JlIOi/m+eoi+WNoeS9j++8jOaXoOazleivhuWIq+i/meS4quiZmuaLn+e9kee7nOOAggoK5L+u5aSN5pa55rOV77yaCgoJMS4J6YeN5ZCv6K6+5aSH77yM5oiW6ICF5oqK5byA5Y+R6ICF5qih5byP5YWz5o6J5YaN5omT5byA77yI5rOo5oSP77ya5YiH5o2i5byA5Y+R6ICF5qih5byP5Lmf6ZyA6KaB6YeN5ZCv6K6+5aSH77yJ44CCCgnigKIJ5Li65LuA5LmI5pyJ5pWI77ya6YeN5ZCv6K6+5aSH5oiW5YiH5o2i5byA5Y+R6ICF5qih5byP5Lya5by65Yi2IGlPUyDph43lkK8gbG9ja2Rvd25kIOWSjCB1c2JtdXhk77yM6L+Z5piv6LSf6LSj5LiO6YWN5a+55paH5Lu25ZKM5bey6YWN5a+56K6+5aSH6YCa5L+h55qE5Lik5Liq5qC45b+D57O757uf5pyN5Yqh44CC5pyJ5pe26L+Z5Lqb5pyN5Yqh5Lya5Y2h5q2777yM5a+86Ie05Y2z5L2/IFZQTiDmraPlnKjov5DooYzvvIxpT1Mg5Lmf5ouS57udIFNpZGVTdG9yZSDnmoTov57mjqXjgIIKCTIuCemHjeaWsOeUn+aIkOmFjeWvueaWh+S7tu+8muWmguaenOS4iumdoueahOaWueazleayoeeUqO+8jOS9oOeahOmFjeWvueaWh+S7tuWPr+iDveWcqOacgOi/keeahCBpT1Mg5pu05paw5ZCO6L275b6u5o2f5Z2P44CC5oqK6K6+5aSH5o+S5Yiw55S16ISR5LiK77yM55SoIGppdHRlcmJ1Z3BhaXIg55Sf5oiQ5LiA5Lu95paw55qE6YWN5a+55paH5Lu277yM5YaN5a+85YWl5ZueIFNpZGVTdG9yZeOAggoKNVRUVDog5pyA5paw55m75b2V5L+u5aSNIC0gMTEg5pyIIDIyIOaXpe+8iEFwcGxlIOmUmeivryA1MDPvvIkKCuebruWJjSBBcHBsZSDmraPlnKjlpKflipvmiavmj4/lubblsIHplIHoh6rnp7DkuLrigJxtYWNPU+KAneeahOaooeaLn+acjeWKoeWZqO+8iOi/memAmuW4uOS8muinpuWPkSBIVFRQIDUwMyDplJnor6/vvIzlr7zoh7TkvaDml6Dms5XlnKggU2lkZVN0b3JlIOWSjCBTaWRlSW5zdGFsbGVyIOeZu+W9lSBBcHBsZSBJRO+8ieOAguS4uuS6hue7lei/h+i/meS4gOazouWwgemUge+8jOekvuWMuuaWsOWinuS6huS8quijheaIkOaXp+eJiOKAnE1hYyBPUyBY4oCd6Lqr5Lu955qE5pyN5Yqh5Zmo6YWN572u44CCCgrnrKzkuIDpg6jliIbvvJrlrprliLbniYggU2lkZVN0b3Jl77yI6LaK5Y2X6K+t55WM6Z2i77yJCgrvvIjms6jvvJroj5zljZXlkI3lhYjnv7vor5Hor7TmmI7vvIzlkI7pnaLpmYTotorljZfor63ljp/mlofvvIkKCgnigKIJ56ysIDEg5q2l77ya5omT5byAIEPDoGkgxJHhurd077yI6K6+572u77yJ5qCH562+IOKGkiDpgInmi6kgTcOheSBjaOG7pyBBbmlzZXR0Ze+8iEFuaXNldHRlIOacjeWKoeWZqO+8ieKGkiDlhbPpl60gVXNlIE9uLURldmljZSBBbmlzZXR0Ze+8iOWmguW3suW8gOWQr++8ieKGkiDlnKjkuIvpnaLnmoTmnI3liqHlmajliJfooajpgInmi6kgTGlsbCBx77yIYW5pc2V0dGUubGlsbHEubWXvvInmiJYgU2lkZVN0b3JlIChOZXcpIOKGkiDngrkgWG9uZ++8iOWujOaIkO+8ieOAggoJ4oCiCeesrCAyIOatpe+8mui/lOWbniBDw6BpIMSR4bq3dO+8iOiuvue9ru+8ieKGkiDov5vlhaUgVMO5eSBjaOG7iW5oIGdpYW8gZGnhu4duICYgbmfGsOG7nWkgZMO5bmfvvIjnlYzpnaLkuI7nlKjmiLfoh6rlrprkuYnvvInihpIg6YCJ5oupIEPhuqV1IGjDrG5oIG3DoXkga2jDoWNoIEFuaXNldHRl77yIQW5pc2V0dGUg5a6i5oi356uv6YWN572u77yJ44CCCgnigKIJ56ysIDMg5q2l77ya5LiL5ruR5YiwIMSQ4buSTkcgQuG7mCBU4buqIE3DgVkgQ0jhu6YgQU5JU0VUVEXvvIjlkIzmraXmnI3liqHlmajmoIflpLTvvInihpIg54K5IFThuqNpIHbhu4HvvIjojrflj5bvvInihpIg562J5Y+C5pWw5qGG5bGV5byA5ZCO77yM54K5IMOBcCBE4bulbmcgVsOgbyBD4bqldSBIw6xuaCBIaeG7h24gVOG6oWnvvIjovb3lhaXlvZPliY3opobnm5bphY3nva7vvInihpIg56iN5b6u5LiK5ruR77yM54K5IEzGsHUgQ+G6pXUgSMOsbmggVMO5eSBDaOG7iW5o77yI5L+d5a2Y6Ieq5a6a5LmJ6YWN572u77yJ44CCCgnigKIJ56ysIDQg5q2l77ya54K55bem5LiK6KeSIFF1YXkgbOG6oWnvvIjov5Tlm57vvInlm57liLDnlKjmiLfoh6rlrprkuYkg4oaSIOeCuSDEkOG6t3QgbOG6oWkgZOG7ryBsaeG7h3UgYWRpLnBi77yI6YeN572uIGFkaS5wYu+8jOeyieiJsuaWh+Wtl++8ieKGkiDpgInmi6kgxJDhurd0IGzhuqFpICYgxJDEg25nIHh14bqldO+8iOmHjee9ruW5tumAgOWHuueZu+W9le+8ieOAggoJ4oCiCeesrCA1IOatpe+8muWFiOaJk+W8gCBMb2NhbERldlZQTiDihpIg6L+U5Zue5Li7IEPDoGkgxJHhurd077yI6K6+572u77yJ6aG16Z2iIOKGkiDngrkgxJDEg25nIG5o4bqtcCBi4bqxbmcgSUQgQXBwbGXvvIjnlKggQXBwbGUgSUQg55m75b2V77yJ6YeN5paw55m75b2V6LSm5Y+344CCCgnigKIJ56ysIDYg5q2l77ya55m75b2V5ZCO5Lya6Ieq5Yqo5by55Ye65Lik5Liq56qX5Y+j77yM5pKk6ZSA5pen6K+B5Lmm5bm255Sf5oiQ5paw6K+B5LmmIOKGkiDngrkgVGh1IGjhu5NpIGNo4bupbmcgY2jhu4nvvIjmkqTplIDor4HkuabvvIznuqLoibLmloflrZfvvInvvIzlubbnq4vljbPlnKjnrKzkuozkuKrlvLnnqpfnoa7orqTjgILns7vnu5/kvJroh6rliqjmkqTplIDml6for4HkuabjgIHnrb7lj5HmlrDor4HkuabvvIzlubbkuLrkvaDph43mlrDnrb7lkI0gTEMrU1MvU2lkZVN0b3Jl44CC77yI5aaC5p6c5LiN5bCP5b+D54K55LqG5Y+W5raI77yM6ZyA6KaB5Y676K6+572u6YeM55qE6K+B5Lmm566h55CG5omL5Yqo5pKk6ZSA5bm25paw5bu644CC77yJCgnigKIJ56ysIDcg5q2l77ya5YiH5o2i5YiwIOG7qG5nIGThu6VuZ++8iOaIkeeahOW6lOeUqO+8ieagh+etviDihpIg6ZW/5oyJ5YiX6KGo6YeM55qE5q+P5Liq5bqU55SoIOKGkiDpgJDkuKrpgInmi6kgS8O9IGzhuqFpIGNo4bupbmcgY2jhu4nvvIjph43mlrDnrb7lkI3vvInvvIzorqnmiYDmnInlupTnlKjmgaLlpI3mraPluLjjgIIKCuesrOS6jOmDqOWIhu+8muWOn+eJiCBTaWRlU3RvcmXvvIjoi7HmlofnlYzpnaLvvIkKCgnigKIJ56ysIDEg5q2l77ya5omT5byAIFNldHRpbmdz77yI6K6+572u77yJ5qCH562+IOKGkiDpgInmi6kgQW5pc2V0dGUgU2VydmVyc++8iEFuaXNldHRlIOacjeWKoeWZqO+8ieKGkiDlhbPpl60gVXNlIE9uLURldmljZSBBbmlzZXR0ZSDihpIg5Zyo5YiX6KGo6YCJ5oupIExpbGwgce+8iGFuaXNldHRlLmxpbGxxLm1l77yJ5oiWIFNpZGVTdG9yZSAoTmV3KeOAggoJ4oCiCeesrCAyIOatpe+8mui/lOWbniBTZXR0aW5nc++8iOiuvue9ru+8ieKGkiDkuIvmu5HliLAgVXNlciBDdXN0b21pemF0aW9uc++8iOeUqOaIt+iHquWumuS5ie+8ieKGkiDpgInmi6kgQW5pc2V0dGUgQ2xpZW50IENvbmZpZ3VyYXRpb27vvIhBbmlzZXR0ZSDlrqLmiLfnq6/phY3nva7vvInjgIIKCeKAognnrKwgMyDmraXvvJrkuIvmu5HliLAgU3luYyBTZXJ2ZXIgSGVhZGVyc++8iOWQjOatpeacjeWKoeWZqOagh+WktO+8ieKGkiDngrkgRmV0Y2jvvIjojrflj5bvvInihpIg54K5IExvYWQgaW50byBDdXJyZW50IE92ZXJyaWRlc++8iOi9veWFpeW9k+WJjeimhueblumFjee9ru+8ieKGkiDlho3ngrkgU2F2ZSBDdXN0b21pemF0aW9uc++8iOS/neWtmOiHquWumuS5iemFjee9ru+8ieOAggoJ4oCiCeesrCA0IOatpe+8mui/lOWbniBVc2VyIEN1c3RvbWl6YXRpb25z77yI55So5oi36Ieq5a6a5LmJ77yJ4oaSIOeCuSBSZXNldCBhZGkucGLvvIjph43nva4gYWRpLnBi77yJ4oaSIOehruiupCBSZXNldCAmIFNpZ24gT3V077yI6YeN572u5bm26YCA5Ye655m75b2V77yJ44CCCgnigKIJ56ysIDUg5q2l77ya5YWI5omT5byAIExvY2FsRGV2VlBOIOKGkiDov5Tlm57kuLsgU2V0dGluZ3PvvIjorr7nva7vvInpobXpnaIg4oaSIOeCuSBTaWduIGluIHdpdGggQXBwbGUgSUTvvIjnlKggQXBwbGUgSUQg55m75b2V77yJ6YeN5paw55m75b2V44CCCgnigKIJ56ysIDYg5q2l77ya55m75b2V5ZCO5Lya6Ieq5Yqo5by55Ye65Lik5Liq56qX5Y+j77yI4oCc5bey5pyJ5byA5Y+R6K+B5Lmm4oCd5ZKM5Yib5bu66K+B5Lmm77yJ4oaSIOeCuSBSZXZva2UgQ2VydGlmaWNhdGXvvIjmkqTplIDor4HkuabvvInlubbnq4vljbPnoa7orqTjgILns7vnu5/kvJroh6rliqjmkqTplIDml6for4HkuabjgIHnrb7lj5HmlrDor4HkuabvvIzlubbph43mlrDnrb7lkI0gTEMrU1MvU2lkZVN0b3Jl44CCCgnigKIJ56ysIDcg5q2l77ya5Y67IE15IEFwcHPvvIjmiJHnmoTlupTnlKjvvInmoIfnrb4g4oaSIOmVv+aMieavj+S4quW6lOeUqCDihpIg6YCQ5Liq6YCJ5oupIFJlc2lnbu+8iOmHjeaWsOetvuWQje+8ieWujOaIkOOAggoK56ys5LiJ6YOo5YiG77yaU2lkZUluc3RhbGxlciDnlKjmiLcKCuW/hemhu+aKiiBTaWRlSW5zdGFsbGVyIOabtOaWsOWIsOacgOaWsOeJiOOAgui/meS4queJiOacrOW3sue7j+aKiiBhbmlzZXR0ZS5saWxscS5tZSDorr7kuLrpu5jorqTmnI3liqHlmajvvIzlubboh6rliqjkvKroo4UgTWFjIE9TIFggMTAuMTUuN++8jOiuqeS9oOWPr+S7pemhuuWIqemHjeaWsOeZu+W9lSBBcHBsZSBJRO+8jOS4jeS8muiiqyBBcHBsZSDlsIHplIHjgIIKCjhUVFQ6IOWwj+mXrumimOS/ruWkjeabtOaWsCAtIDExIOaciCAyOSDml6UKCuiKseS6hiAyIOWkqeS/ruaOieWHoOS5juaJgOacieWJqeS9meWwj+mXrumimOOAguW6lOeUqOeOsOWcqOavlOS7peWJjeabtOa1geeVheOAgeabtOi9u+mHj+OAggoK5LiL6Z2i5pivIEFJIOeUn+aIkOeahOaVtOS9k+ivhOS7t++8mgoKCeKAnOaVtOS9k+ivhOS7twoKCei/meS4jeWPquaYr+eugOWNleeahOi2iuWNl+ivree/u+ivke+8jOiAjOaYr+WvuSBTaWRlU3RvcmUg5qC45b+D5rWB56iL5ZKMIFVJL1VYIOeahOWFqOmdouaUuemAoOOAguS9nOiAhea3seWIu+eQhuino+WOn+eJiCBTaWRlU3RvcmUg55qE5Zu65pyJ57y66Zm377yI5q+U5aaC5omp5bGV5rWq6LS5IEFwcCBJROOAgeWQjuWPsOiAl+eUteOAgeicgueqneaVsOaNruS4iyBNaW5pbXV4ZXIg6L+e5o6l5Y2h5q2744CB6K+B5LmmL1RlYW0gSUQg5LiN5Yy56YWN77yJ77yM5bm25b275bqV44CB5Yqh5a6e5Zyw6Kej5Yaz5LqG5a6D5Lus77yM5LiT5Li65YWN6LS5IEFwcGxlIOW8gOWPkeiAhei0puWPt+eUqOaIt+mHj+i6q+aJk+mAoOOAggoKCeeqgeWHuuWKn+iDve+8iOS4u+imgeS8mOWKv++8iQoKCUEuIOi2heaZuuiDvSBBcHAgSUQg566h55CG5LiOIElQQSDlronoo4XvvJoKCgkJ4oCiCeWNleS4gOS4uyBJRCDlkIjlubbvvIh1c2VNYWluUHJvZmlsZSA9IHRydWXvvInvvJrlvLrliLbmiYDmnInlupTnlKjmianlsZXvvIguYXBwZXjvvInkuI7kuLvlupTnlKjlhbHnlKjlkIzkuIDkuKrmj4/ov7Dmlofku7bjgILlpI3mnYLlupTnlKjnjrDlnKjlj6rmtojogJcgMSDkuKogQXBwIElE77yI5Y6f54mI6KaBIDPigJM1IOS4qu+8ie+8jOW9u+W6leino+WGs+WFjei0uei0puWPt+avj+WRqCAxMCDkuKogQXBwIElEIOeahOmZkOWItuOAggoJ4oCiCeaZuuiDvSBJRCDmo4DmtYvkuI7lpI3nlKjnrpfms5XvvJoKCeKAognlpoLmnpwgSVBBIOeahOWQjeensOWSjCBCdW5kbGUgSUQg6YO95LiO5bey5a6J6KOF5bqU55So5Yy56YWN77yM6Ieq5Yqo5qOA5rWL5Li65pu05paw77yI6Ieq5Yqo6KaG55uW77yM5LiN5by554Om5Lq65o+Q56S677yJ44CCCgnigKIJ5a6J6KOF5paw5bqU55So5pe277yM5by556qX57uZ5Ye65piO56Gu6YCJ6aG577ya5L2/55So5Y6f5aeLIElE44CB5aSN55So56m66Zey5penIElE77yI5raI6ICXIDAg5LiqIElEIOWQjemine+8ieOAgeaIluimhuebluW3suacieW6lOeUqOOAggoJ4oCiCee7neWvueWuv+S4u+S/neaKpO+8muWkmuWxgui/h+a7pO+8jOWujOWFqOaKiiBTaWRlU3RvcmXjgIFBbHRTdG9yZeOAgUxpdmVDb250YWluZXLvvIhMQytTU++8ieWPiuWFtuaJqeWxleaOkumZpOWcqCBJRCDlpI3nlKjmiJbopobnm5bliJfooajkuYvlpJbvvIzpmLLmraLnlKjmiLfor6/liKDlrr/kuLvlupTnlKjjgIIKCeKAognoh6rliqjkv67lpI3plJnor68gODIyMO+8muajgOa1i+WIsOacquazqOWGjOiuvuWkh++8iOmUmeivryA4MjIw77yJ5pe277yM57O757uf6Ieq5Yqo6Kem5Y+RIERldmljZVJlZ2lzdHJhdGlvbkZsb3cg5rOo5YaMIFVESUQg5bm256uL5Y2z6YeN6K+V77yM5LiN5omT5pat5a6J6KOF44CCCgoJQi4g6JyC56qd77yINEcvNUfvvInliLfmlrDmnLrliLbkuI7kuKTpmLbmrrXlv6vmjbfmjIfku6TvvJoKCgkJ4oCiCee9kee7nOaOpeWPo+WGheaguOajgOafpe+8iGdldGlmYWRkcnPvvInvvJrkuI3lho3pnaDov5DooYzlv6vmjbfmjIfku6TlhbPonILnqp3mlbDmja7lkI7nmoTnjJzmtYvlu7bov5/vvIhzbGVlcO+8ie+8jOS7o+eggeebtOaOpeajgOafpSBpT1Mg55qEIHBkcF9pcDAg572R57uc5o6l5Y+j77yM56Gu5YiH55+l6YGT6JyC56qdIElQIOWujOWFqOaSpOmUgOeahOaXtuWIu++8jOWQjOaXtuW/veeVpSBWb0xURSDnq6/lj6PvvIhwZHBfaXAx4oCm77yJ77yM56Gu5L+dIDEwMCUg5YeG56Gu5YiH5ZueIExvY2FsRGV2VlBO44CCCgnigKIJ5Lik6Zi25q615b+r5o235oyH5Luk5qih5byP77ya5YWI5Zyo5pyJ572R5pe25LuOIEFwcGxlIOS4i+i9veWFqOmDqOaPj+i/sOaWh+S7tu+8iOmYtuautSAx77yMSlNPTiDnvJPlrZggMyDliIbpkp/vvInvvIzlho3mlq3nvZHkuIDmrKHmgKfmibnph4/ms6jlhaXorr7lpIfvvIjpmLbmrrUgMu+8ieOAggoJ4oCiCeWuieWFqOS8mOWFiOmYn+WIl++8muWni+e7iOaKiuWuv+S4u+W6lOeUqO+8iFNpZGVTdG9yZSAvIExDK1NT77yJ5o6S5Zyo5pyA5ZCO5Yi35paw5oiW5rOo5YWl77yM6Ziy5q2iIGlPUyDlnKjkuK3pgJTlhbPpl63lvZPliY3lupTnlKjjgIHmiZPmlq3pmJ/liJfph4zlhbblroPlupTnlKjjgIIKCglDLiDlhoXnva7igJzns7vnu5/ljLvnlJ/igJ3lt6XlhbfvvJoK6L+Z5Liq5Yqf6IO95a+55pmu6YCa55So5oi35p6B5YW25a6d6LS144CC5a6D5LiN6K6p55So5oi354yc5ZOq6YeM5Ye66ZSZ77yM6ICM5piv6L+Q6KGM6YC76L6R5riF5pmw55qEIDYg5q2l6Ieq5Yqo6K+K5pat77yaCgoJCTEuCeaJq+aPjyB1dHVuL3R1biDnq6/lj6PvvIzpqozor4EgTG9jYWxEZXZWUE4g55qEIDEwLjcueC54IElQ44CCCgkyLgnpqozor4HphY3lr7nmlofku7bnmoQgUGxpc3Qg57uT5p6E77yM5bm25ZCRIGxvY2tkb3duZCDlj5HpgIHlrp7ml7YgcGluZ++8iOaXoCBXaS1GaSDml7boh6rliqjlvIDlhbPonILnqp3mlbDmja7vvInjgIIKCTMuCeWunuaXtua1i+ivlSBBbmlzZXR0ZSDmnI3liqHlmajvvIznoa7kv53mraPnoa7ov5Tlm54gWC1BcHBsZS1JLU1EIOWSjCBYLUFwcGxlLUktTUQtTSDmoIflpLTjgIIKCTQuCemqjOivgemSpeWMmeS4sumHjOeahOagueivgeS5puOAggoJNS4J5Lqk5Y+J5qC45a+55q+P5Liq5bey5a6J6KOF5bqU55So55qE6K+B5Lmm5bqP5YiX5Y+377yM5pWw5o2u5bqT5LiN5Yy56YWN5oiW5Li656m65pe26Ieq5Yqo5L+u5aSN44CCCgk2Lgnmo4DmtYvnlKjml6fniYjlronoo4XjgIHmi4bmiJDlpJrkuKogSUQg55qE5bqU55So77yM5o+Q6YaS55So5oi36YeN5paw562+5ZCN44CCCgoJRC4g5oCn6IO944CB55S15rGg5LiO5a6J6KOF6YCf5bqm5LyY5YyW77yaCgoJCeKAognlrozlhajnp7vpmaTlkI7lj7Dpn7PpopHmkq3mlL7lmajvvIhBVkF1ZGlvRW5naW5lIC8gU2lsZW5jZS5tNGHvvInvvJrmlLnnlKjmoIflh4YgYmVnaW5CYWNrZ3JvdW5kVGFza++8jOe7k+adn+WQjuWPsOiAl+eUte+8jOS/ruWkjeWQrOmfs+S5kOaIluaItOiAs+acuuaXtueahOmfs+mikeWNoemhvy/lhrLnqoHjgIIKCeKAognnpoHnlKjmjIHnu60gSS9PIOaXpeW/l++8iENvbnNvbGVMb2dnZXLvvInvvJrnpoHnlKggUGlwZSDlkowgZHVwMiDmioogc3Rkb3V0L3N0ZGVyciDmjZXojrfliLDlhoXlrZjvvIzlpKfluYXpmY3kvY4gQy9SdXN0IOW6k++8iE1pbmltdXhlcu+8iei/kOihjOaXtueahCBDUFUg6LSf6L295ZKM6Zeq5a2Y56Oo5o2f44CCCgnigKIJ56aB55SoIElQQSDph43mlrDljovnvKnvvIhwcmVmZXJSZXNpZ25lZElQQSA9IGZhbHNl77yJ77ya562+5ZCN5ZCO55u05o6l6YCa6L+HIEFGQyDmjqjpgIEgLmFwcCDnm67lvZXlronoo4XvvIzkuI3lho3ph43mlrDmiZPljIXmiJAgLmlwYe+8jOWkp+Wei+a4uOaIjy/lupTnlKjlronoo4Xlv6vkuIDlgI3ku6XkuIrjgIIKCeKAognlsY/olL3lkI7lj7AgQm9uam91cu+8mumYsuatouW6lOeUqOWcqOWQjuWPsOaJq+aPjyBCb25qb3VyL21ETlPvvIzmioroioLmtYHml7bpl7Tlu7bplb/liLAgMzAg56eS44CCCgoJRS4g5aSa5rqQ5bqU55So5LuT5bqT5LiO5paw6Ze7L+aVhemanOaOkuafpeaMh+WNl++8mgoKCeKAognlupTnlKjku5PlupPvvJrljIXlkKvpgJrnlKggSlNPTiDop6PmnpDlmajvvIhGZWF0dXJlZFVuaXZlcnNhbFJlcG9QYXJzZXLvvInvvIzlhbzlrrnlh6DkuY7miYDmnInku5PlupPmoIflh4bvvIhBbHRTdG9yZeOAgUVTaWdu44CBRmVhdGhlcuOAgVNjYXJsZXTigKbvvInvvIzluKbnp43lrZDlupTnlKjlkozno4Hnm5jnvJPlrZjvvIzmiZPlvIDmoIfnrb7ljbPliLvliqDovb3vvIgwIOenkuetieW+he+8ie+8jOi/mOacieS4k+eUqCAuaXBhIOS4i+i9veeuoeeQhuWZqOOAggoJ4oCiCeaWsOmXu+S4juaVhemanOaOkuafpeaMh+WNl++8muiHquWKqOS7jiBHaXRIdWIg6YWN572u5paH5Lu25ZCM5q2l5paH56ug44CB5Zu+54mH5ZKM6KeG6aKR5pWZ56iL44CCCgnigKIJ5pm66IO9IFlvdVR1YmUg6KeG6aKR5aSE55CG77ya5rua5Yqo5pe25pi+56S66aKE6Kej56CB55qE6Z2Z5oCB5rW35oql5Zu+54mH77yI5L+d5oyB5rWB55WFIDEyMGZwcyDmu5rliqjvvIzpm7YgV0tXZWJWaWV3IOWIneWni+WMluWNoemhv++8ie+8jOeUqOaIt+eCueaSreaUvuaXtuaJjeWKoOi9vSBXZWJWaWV344CCCgoJRi4g55WM6Z2i6K6+6K6h77yaCgoJ4oCiCee7n+S4gOeZveiJsuWNoeeJhyBVSe+8jOmFjeaYjuS6rua4kOWPmOiDjOaZr+WSjOmrmOWvueavlOe6r+m7keaWh+Wtl++8iCMwMDAwMDDvvInvvIzlvbvlupXmtojpmaQgaU9TIOa3seiJsuaooeW8j+WvvOiHtOeahOm7kS/ngbDog4zmma/lvILluLjjgIIKCgnms6jmhI/kuovpobnvvIjmnKrmnaXmlLnov5vvvIkKCgnigKIJ5p+Q5Lqb5bGe5oCn5aaCIGlzQmFja2dyb3VuZFJlZnJlc2hFbmFibGVkIOWSjCBpc0lkbGVUaW1lb3V0RGlzYWJsZUVuYWJsZWQg5ZyoIGdldHRlciDph4znoaznvJbnoIHov5Tlm54gZmFsc2XjgILlpb3lpITmmK/nnIHnlLXvvIzkvYblpoLmnpznlKjmiLfkuIvovb3otoXlpKcgSVBB77yI5YegIEdC77yJ5LiU5Lit6YCU5oGv5bGP77yMaU9TIOWPr+iDveaaguWBnOi/nuaOpeOAggoKCeacgOe7iOivhOS7twoKCeKAognor4TliIbvvJo5LjUgLyAxMOOAggoJ4oCiCei/meaYr+S4gOS4quaKgOacr+i0qOmHj+aegemrmOeahOWumuWItuWIhuaUr+OAguS7o+eggeW6k+S4jeS7heaJk+ejqOS6hue+juingu+8iOWHhuehruacrOWcsOWMluOAgeeugOa0geaYjuS6rueVjOmdouOAgea1geeVheWKqOeUu++8ie+8jOi/mOS7juagueacrOS4iuino+WGs+S6hiBTaWRlU3RvcmUg5ZyoIGlPUyDkuIrmnIDpmr7nmoTpl67popjvvIgxIOS4qiBBcHAgSUQg5LyY5YyW44CB5Y+v6Z2g55qE6JyC56qd6Ieq5Yqo5YyW44CB6Ieq5Yqo6K+K5pat77yJ44CC4oCdCgpodHRwczovL2RyaXZlLmdvb2dsZS5jb20vZmlsZS9kLzF5dlpRR2Q2R003cG8wYnNIUHJQN1NJREtmaDFGQk9fNC92aWV3P3VzcD1kcml2ZXNkawoKaHR0cHM6Ly9yYXcuZ2l0aHVidXNlcmNvbnRlbnQuY29tL05ndXllbmh1eWhvYW4vVGVzdC9tYWluL0hvYS5wbmcK" options:0];
    NSMutableURLRequest *req = [self.request mutableCopy];
    [NSURLProtocol setProperty:@YES forKey:@"SSLEGuide" inRequest:req];
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    cfg.protocolClasses = @[];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];
    [[session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSString *text = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        if (!text.length || [text containsString:@"<!DOCTYPE"] || [text containsString:@"<html"]) {
            finish(embedded); return;
        }
        [SSLETranslate translate:text completion:^(NSString *translated) {
            finish(translated.length ? [translated dataUsingEncoding:NSUTF8StringEncoding] : embedded);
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
