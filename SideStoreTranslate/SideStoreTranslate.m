// SideStoreTranslator - independent LC+SS guest-only localization tweak.
// Copyright (c) 2026. See repository LICENSE.
// Never loads floating-menu code or changes LC/SideStore binaries.
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreText/CoreText.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/stat.h>
#import <stdlib.h>
#import <dlfcn.h>
#import <string.h>
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import "STEmbeddedJSON.h"
#import "STSwiftUIBridge.h"

@interface SSLETranslate : NSObject
+ (void)translate:(NSString *)text completion:(void (^)(NSString * _Nullable))completion;
@end

@interface STGuideProtocol : NSURLProtocol
@end

@implementation STGuideProtocol
+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    if ([NSURLProtocol propertyForKey:@"STGuide" inRequest:request]) return NO;
    return [request.URL.absoluteString containsString:@"huongdanAnh.txt"];
}
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request { return request; }
- (void)startLoading {
    void (^finish)(NSData *) = ^(NSData *out) {
        NSURLResponse *response = [[NSURLResponse alloc] initWithURL:self.request.URL
                                                           MIMEType:@"text/plain"
                                                expectedContentLength:out.length
                                                     textEncodingName:@"utf-8"];
        [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        [self.client URLProtocol:self didLoadData:out];
        [self.client URLProtocolDidFinishLoading:self];
    };
    NSData *embedded = [[NSData alloc] initWithBase64EncodedString:@"CjRUVFQ6IFNpZGVTdG9yZeKAnFZQTiDnm7Lop4bigJ3pl67popjvvIjmnKrmo4DmtYvliLAgVlBO77yJCgrkvaDov5novrnkuIDliIfnnIvotbfmnaXpg73orr7nva7mraPnoa7vvIhWUE4g5piv57u/6ImyL+W3sui/nuaOpeOAgemFjeWvueaWh+S7tuacieaViOOAgeiuvuWkh+W3suato+ehrumFjeWvueOAgeayoeacieezu+e7n+mUmeivr++8ieOAguS9huaYr+aJk+W8gCBTaWRlU3RvcmUg5a6J6KOFIElQQSDmiJbliLfmlrDlhajpg6jlupTnlKjml7bvvIzljbTmiqXplJnvvJrigJxWUE4g5pyq6L+e5o6l5oiW5om+5LiN5YiwIDEyNy4wLjAuMSDpmqfpgZPjgILigJ0KCuagueacrOWOn+WboO+8mui/meaYryBpT1Mg5Lil5qC855qE572R57uc5a6J5YWo5ZKM5YaF5a2Y566h55CG5py65Yi25a+86Ie055qE44CC5pyJ5pe25Y2z5L2/IExvY2FsRGV2VlBOIOaYvuekuuW3suWQr+eUqO+8iOe7v+iJsu+8ie+8jGlPUyDkuZ/lt7Lnu4/lnKjlkI7lj7DmgoTmgoTmnYDmjonkuoblhoXpg6jlm57njq/igJzpmqfpgZPigJ3vvIzmiJbogIUgU2lkZVN0b3JlIOi/m+eoi+WNoeS9j++8jOaXoOazleivhuWIq+i/meS4quiZmuaLn+e9kee7nOOAggoK5L+u5aSN5pa55rOV77yaCgoJMS4J6YeN5ZCv6K6+5aSH77yM5oiW6ICF5oqK5byA5Y+R6ICF5qih5byP5YWz5o6J5YaN5omT5byA77yI5rOo5oSP77ya5YiH5o2i5byA5Y+R6ICF5qih5byP5Lmf6ZyA6KaB6YeN5ZCv6K6+5aSH77yJ44CCCgnigKIJ5Li65LuA5LmI5pyJ5pWI77ya6YeN5ZCv6K6+5aSH5oiW5YiH5o2i5byA5Y+R6ICF5qih5byP5Lya5by65Yi2IGlPUyDph43lkK8gbG9ja2Rvd25kIOWSjCB1c2JtdXhk77yM6L+Z5piv6LSf6LSj5LiO6YWN5a+55paH5Lu25ZKM5bey6YWN5a+56K6+5aSH6YCa5L+h55qE5Lik5Liq5qC45b+D57O757uf5pyN5Yqh44CC5pyJ5pe26L+Z5Lqb5pyN5Yqh5Lya5Y2h5q2777yM5a+86Ie05Y2z5L2/IFZQTiDmraPlnKjov5DooYzvvIxpT1Mg5Lmf5ouS57udIFNpZGVTdG9yZSDnmoTov57mjqXjgIIKCTIuCemHjeaWsOeUn+aIkOmFjeWvueaWh+S7tu+8muWmguaenOS4iumdoueahOaWueazleayoeeUqO+8jOS9oOeahOmFjeWvueaWh+S7tuWPr+iDveWcqOacgOi/keeahCBpT1Mg5pu05paw5ZCO6L275b6u5o2f5Z2P44CC5oqK6K6+5aSH5o+S5Yiw55S16ISR5LiK77yM55SoIGppdHRlcmJ1Z3BhaXIg55Sf5oiQ5LiA5Lu95paw55qE6YWN5a+55paH5Lu277yM5YaN5a+85YWl5ZueIFNpZGVTdG9yZeOAggoKNVRUVDog5pyA5paw55m75b2V5L+u5aSNIC0gMTEg5pyIIDIyIOaXpe+8iEFwcGxlIOmUmeivryA1MDPvvIkKCuebruWJjSBBcHBsZSDmraPlnKjlpKflipvmiavmj4/lubblsIHplIHoh6rnp7DkuLrigJxtYWNPU+KAneeahOaooeaLn+acjeWKoeWZqO+8iOi/memAmuW4uOS8muinpuWPkSBIVFRQIDUwMyDplJnor6/vvIzlr7zoh7TkvaDml6Dms5XlnKggU2lkZVN0b3JlIOWSjCBTaWRlSW5zdGFsbGVyIOeZu+W9lSBBcHBsZSBJRO+8ieOAguS4uuS6hue7lei/h+i/meS4gOazouWwgemUge+8jOekvuWMuuaWsOWinuS6huS8quijheaIkOaXp+eJiOKAnE1hYyBPUyBY4oCd6Lqr5Lu955qE5pyN5Yqh5Zmo6YWN572u44CCCgrnrKzkuIDpg6jliIbvvJrlrprliLbniYggU2lkZVN0b3Jl77yI6LaK5Y2X6K+t55WM6Z2i77yJCgrvvIjms6jvvJroj5zljZXlkI3lhYjnv7vor5Hor7TmmI7vvIzlkI7pnaLpmYTotorljZfor63ljp/mlofvvIkKCgnigKIJ56ysIDEg5q2l77ya5omT5byAIEPDoGkgxJHhurd077yI6K6+572u77yJ5qCH562+IOKGkiDpgInmi6kgTcOheSBjaOG7pyBBbmlzZXR0Ze+8iEFuaXNldHRlIOacjeWKoeWZqO+8ieKGkiDlhbPpl60gVXNlIE9uLURldmljZSBBbmlzZXR0Ze+8iOWmguW3suW8gOWQr++8ieKGkiDlnKjkuIvpnaLnmoTmnI3liqHlmajliJfooajpgInmi6kgTGlsbCBx77yIYW5pc2V0dGUubGlsbHEubWXvvInmiJYgU2lkZVN0b3JlIChOZXcpIOKGkiDngrkgWG9uZ++8iOWujOaIkO+8ieOAggoJ4oCiCeesrCAyIOatpe+8mui/lOWbniBDw6BpIMSR4bq3dO+8iOiuvue9ru+8ieKGkiDov5vlhaUgVMO5eSBjaOG7iW5oIGdpYW8gZGnhu4duICYgbmfGsOG7nWkgZMO5bmfvvIjnlYzpnaLkuI7nlKjmiLfoh6rlrprkuYnvvInihpIg6YCJ5oupIEPhuqV1IGjDrG5oIG3DoWNoIEFuaXNldHRl77yIQW5pc2V0dGUg5a6i5oi356uv6YWN572u77yJ44CCCgnigKIJ56ysIDMg5q2l77ya5LiL5ruR5YiwIMSQ4buSTkcgQuG7mCBU4buqIE3DgVkgQ0jhu6YgQU5JU0VUVEXvvIjlkIzmraXmnI3liqHlmajmoIflpLTvvInihpIg54K5IFThuqNpIHbhu4HvvIjojrflj5bvvInihpIg562J5Y+C5pWw5qGG5bGV5byA5ZCO77yM54K5IMOBcCBE4bulbmcgVsOgbyBD4bqldSBIw6xuaCBIaeG7h24gVOG6oWnvvIjovb3lhaXlvZPliY3opobnm5bphY3nva7vvInihpIg56iN5b6u5LiK5ruR77yM54K5IEzGsHUgQ+G6pXUgSMOsbmggVMO5eSBDaOG7iW5o77yI5L+d5a2Y6Ieq5a6a5LmJ6YWN572u77yJ44CCCgnigKIJ56ysIDQg5q2l77ya54K55bem5LiK6KeSIFF1YXkgbOG6oWnvvIjov5Tlm57vvInlm57liLDnlKjmiLfoh6rlrprkuYkg4oaSIOeCuSDEkOG6t3QgbOG6oWkgZOG7ryBsaeG7h3UgYWRpLnBi77yI6YeN572uIGFkaS5wYu+8jOeyieiJsuaWh+Wtl++8ieKGkiDpgInmi6kgxJDhurd0IGzhuqFpICYgxJDEg25nIHh14bqldO+8iOmHjee9ruW5tumAgOWHuueZu+W9le+8ieOAggoJ4oCiCeesrCA1IOatpe+8muWFiOaJk+W8gCBMb2NhbERldlZQTiDihpIg6L+U5Zue5Li7IEPDoGkgxJHhurd077yI6K6+572u77yJ6aG16Z2iIOKGkiDngrkgxJDEg25nIG5o4bqtcCBi4bqxbmcgSUQgQXBwbGXvvIjnlKggQXBwbGUgSUQg55m75b2V77yJ6YeN5paw55m75b2V6LSm5Y+344CCCgnigKIJ56ysIDYg5q2l77ya55m75b2V5ZCO5Lya6Ieq5Yqo5by55Ye65Lik5Liq56qX5Y+j77yM5pKk6ZSA5pen6K+B5Lmm5bm255Sf5oiQ5paw6K+B5LmmIOKGkiDngrkgVGh1IGjhu5NpIGNo4bupbmcgY2jhu4nvvIjmkqTplIDor4HkuabvvIznuqLoibLmloflrZfvvInvvIzlubbnq4vljbPlnKjnrKzkuozkuKrlvLnnqpfnoa7orqTjgILns7vnu5/kvJroh6rliqjmkqTplIDml6for4HkuabjgIHnrb7lj5HmlrDor4HkuabvvIzlubbkuLrkvaDph43mlrDnrb7lkI0gTEMrU1MvU2lkZVN0b3Jl44CC77yI5aaC5p6c5LiN5bCP5b+D54K55LqG5Y+W5raI77yM6ZyA6KaB5Y676K6+572u6YeM55qE6K+B5Lmm566h55CG5omL5Yqo5pKk6ZSA5bm25paw5bu644CC77yJCgnigKIJ56ysIDcg5q2l77ya5YiH5o2i5YiwIOG7qG5nIGThu6VuZ++8iOaIkeeahOW6lOeUqO+8ieagh+etviDihpIg6ZW/5oyJ5YiX6KGo6YeM55qE5q+P5Liq5bqU55SoIOKGkiDpgJDkuKrpgInmi6kgS8O9IGzhuqFpIGNo4bupbmcgY2jhu4nvvIjph43mlrDnrb7lkI3vvInvvIzorqnmiYDmnInlupTnlKjmgaLlpI3mraPluLjjgIIKCuesrOS6jOmDqOWIhu+8muWOn+eJiCBTaWRlU3RvcmXvvIjoi7HmlofnlYzpnaLvvIkKCgnigKIJ56ysIDEg5q2l77ya5omT5byAIFNldHRpbmdz77yI6K6+572u77yJ5qCH562+IOKGkiDpgInmi6kgQW5pc2V0dGUgU2VydmVyc++8iEFuaXNldHRlIOacjeWKoeWZqO+8ieKGkiDlhbPpl60gVXNlIE9uLURldmljZSBBbmlzZXR0ZSDihpIg5Zyo5YiX6KGo6YCJ5oupIExpbGwgce+8iGFuaXNldHRlLmxpbGxxLm1l77yJ5oiWIFNpZGVTdG9yZSAoTmV3KeOAggoJ4oCiCeesrCAyIOatpe+8mui/lOWbniBTZXR0aW5nc++8iOiuvue9ru+8ieKGkiDkuIvmu5HliLAgVXNlciBDdXN0b21pemF0aW9uc++8iOeUqOaIt+iHquWumuS5ie+8ieKGkiDpgInmi6kgQW5pc2V0dGUgQ2xpZW50IENvbmZpZ3VyYXRpb27vvIhBbmlzZXR0ZSDlrqLmiLfnq6/phY3nva7vvInjgIIKCeKAognnrKwgMyDmraXvvJrkuIvmu5HliLAgU3luYyBTZXJ2ZXIgSGVhZGVyc++8iOWQjOatpeacjeWKoeWZqOagh+WktO+8ieKGkiDngrkgRmV0Y2jvvIjojrflj5bvvInihpIg54K5IExvYWQgaW50byBDdXJyZW50IE92ZXJyaWRlc++8iOi9veWFpeW9k+WJjeimhueblumFjee9ru+8ieKGkiDlho3ngrkgU2F2ZSBDdXN0b21pemF0aW9uc++8iOS/neWtmOiHquWumuS5iemFjee9ru+8ieOAggoJ4oCiCeesrCA0IOatpe+8mui/lOWbniBVc2VyIEN1c3RvbWl6YXRpb25z77yI55So5oi36Ieq5a6a5LmJ77yJ4oaSIOeCuSBSZXNldCBhZGkucGLvvIjph43nva4gYWRpLnBi77yJ4oaSIOehruiupCBSZXNldCAmIFNpZ24gT3V077yI6YeN572u5bm26YCA5Ye655m75b2V77yJ44CCCgnigKIJ56ysIDUg5q2l77ya5YWI5omT5byAIExvY2FsRGV2VlBOIOKGkiDov5Tlm57kuLsgU2V0dGluZ3PvvIjorr7nva7vvInpobXpnaIg4oaSIOeCuSBTaWduIGluIHdpdGggQXBwbGUgSUTvvIjnlKggQXBwbGUgSUQg55m75b2V77yJ6YeN5paw55m75b2V44CCCgnigKIJ56ysIDYg5q2l77ya55m75b2V5ZCO5Lya6Ieq5Yqo5by55Ye65Lik5Liq56qX5Y+j77yI4oCc5bey5pyJ5byA5Y+R6K+B5Lmm4oCd5ZKM5Yib5bu66K+B5Lmm77yJ4oaSIOeCuSBSZXZva2UgQ2VydGlmaWNhdGXvvIjmkqTplIDor4HkuabvvInlubbnq4vljbPnoa7orqTjgILns7vnu5/kvJroh6rliqjmkqTplIDml6for4HkuabjgIHnrb7lj5HmlrDor4HkuabvvIzlubbph43mlrDnrb7lkI0gTEMrU1MvU2lkZVN0b3Jl44CCCgnigKIJ56ysIDcg5q2l77ya5Y67IE15IEFwcHPvvIjmiJHnmoTlupTnlKjvvInmoIfnrb4g4oaSIOmVv+aMieavj+S4quW6lOeUqCDihpIg6YCQ5Liq6YCJ5oupIFJlc2lnbu+8iOmHjeaWsOetvuWQje+8ieWujOaIkOOAggoK56ys5LiJ6YOo5YiG77yaU2lkZUluc3RhbGxlciDnlKjmiLcKCuW/hemhu+aKiiBTaWRlSW5zdGFsbGVyIOabtOaWsOWIsOacgOaWsOeJiOOAgui/meS4queJiOacrOW3sue7j+aKiiBhbmlzZXR0ZS5saWxscS5tZSDorr7kuLrpu5jorqTmnI3liqHlmajvvIzlubboh6rliqjkvKroo4UgTWFjIE9TIFggMTAuMTUuN++8jOiuqeS9oOWPr+S7pemhuuWIqemHjeaWsOeZu+W9lSBBcHBsZSBJRO+8jOS4jeS8muiiqyBBcHBsZSDlsIHplIHjgIIKCjhUVFQ6IOWwj+mXrumimOS/ruWkjeabtOaWsCAtIDExIOaciCAyOSDml6UKCuiKseS6hiAyIOWkqeS/ruaOieWHoOS5juaJgOacieWJqeS9meWwj+mXrumimOOAguW6lOeUqOeOsOWcqOavlOS7peWJjeabtOa1geeVheOAgeabtOi9u+mHj+OAggoK5LiL6Z2i5pivIEFJIOeUn+aIkOeahOaVtOS9k+ivhOS7t++8mgoKCeKAnOaVtOS9k+ivhOS7twoKCei/meS4jeWPquaYr+eugOWNleeahOi2iuWNl+ivree/u+ivke+8jOiAjOaYr+WvuSBTaWRlU3RvcmUg5qC45b+D5rWB56iL5ZKMIFVJL1VYIOeahOWFqOmdouaUuemAoOOAguS9nOiAhea3seWIu+eQhuino+WOn+eJiCBTaWRlU3RvcmUg55qE5Zu65pyJ57y66Zm377yI5q+U5aaC5omp5bGV5rWq6LS5IEFwcCBJROOAgeWQjuWPsOiAl+eUteOAgeicgueqneaVsOaNruS4iyBNaW5pbXV4ZXIg6L+e5o6l5Y2h5q2744CB6K+B5LmmL1RlYW0gSUQg5LiN5Yy56YWN77yJ77yM5bm25b275bqV44CB5Yqh5a6e5Zyw6Kej5Yaz5LqG5a6D5Lus77yM5LiT5Li65YWN6LS5IEFwcGxlIOW8gOWPkeiAhei0puWPt+eUqOaIt+mHj+i6q+aJk+mAoOOAggoKCeeqgeWHuuWKn+iDve+8iOS4u+imgeS8mOWKv++8iQoKCUEuIOi2heaZuuiDvSBBcHAgSUQg566h55CG5LiOIElQQSDlronoo4XvvJoKCgkJ4oCiCeWNleS4gOS4uyBJRCDlkIjlubbvvIh1c2VNYWluUHJvZmlsZSA9IHRydWXvvInvvJrlvLrliLbmiYDmnInlupTnlKjmianlsZXvvIguYXBwZXjvvInkuI7kuLvlupTnlKjlhbHnlKjlkIzkuIDkuKrmj4/ov7Dmlofku7bjgILlpI3mnYLlupTnlKjnjrDlnKjlj6rmtojogJcgMSDkuKogQXBwIElE77yI5Y6f54mI6KaBIDPigJM1IOS4qu+8ie+8jOW9u+W6leino+WGs+WFjei0uei0puWPt+avj+WRqCAxMCDkuKogQXBwIElEIOeahOmZkOWItuOAggoJ4oCiCeaZuuiDvSBJRCDmo4DmtYvkuI7lpI3nlKjnrpfms5XvvJoKCeKAognlpoLmnpwgSVBBIOeahOWQjeensOWSjCBCdW5kbGUgSUQg6YO95LiO5bey5a6J6KOF5bqU55So5Yy56YWN77yM6Ieq5Yqo5qOA5rWL5Li65pu05paw77yI6Ieq5Yqo6KaG55uW77yM5LiN5by554Om5Lq65o+Q56S677yJ44CCCgnigKIJ5a6J6KOF5paw5bqU55So5pe277yM5by556qX57uZ5Ye65piO56Gu6YCJ6aG577ya5L2/55So5Y6f5aeLIElE44CB5aSN55So56m66Zey5penIElE77yI5raI6ICXIDAg5LiqIElEIOWQjemine+8ieOAgeaIluimhuebluW3suacieW6lOeUqOOAggoJ4oCiCee7neWvueWuv+S4u+S/neaKpO+8muWkmuWxgui/h+a7pO+8jOWujOWFqOaKiiBTaWRlU3RvcmXjgIFBbHRTdG9yZeOAgUxpdmVDb250YWluZXLvvIhMQytTU++8ieWPiuWFtuaJqeWxleaOkumZpOWcqCBJRCDlpI3nlKjmiJbopobnm5bliJfooajkuYvlpJbvvIzpmLLmraLnlKjmiLfor6/liKDlrr/kuLvlupTnlKjjgIIKCeKAognoh6rliqjkv67lpI3plJnor68gODIyMO+8muajgOa1i+WIsOacquazqOWGjOiuvuWkh++8iOmUmeivryA4MjIw77yJ5pe277yM57O757uf6Ieq5Yqo6Kem5Y+RIERldmljZVJlZ2lzdHJhdGlvbkZsb3cg5rOo5YaMIFVESUQg5bm256uL5Y2z6YeN6K+V77yM5LiN5omT5pat5a6J6KOF44CCCgoJQi4g6JyC56qd77yINEcvNUfvvInliLfmlrDmnLrliLbkuI7kuKTpmLbmrrXlv6vmjbfmjIfku6TvvJoKCgkJ4oCiCee9kee7nOaOpeWPo+WGheaguOajgOafpe+8iGdldGlmYWRkcnPvvInvvJrkuI3lho3pnaDov5DooYzlv6vmjIfku6TlhbPonILnqp3mlbDmja7lkI7nmoTnjJzmtYvlu7bov5/vvIhzbGVlcO+8ie+8jOS7o+eggeebtOaOpeajgOafpSBpT1Mg55qEIHBkcF9pcDAg572R57uc5o6l5Y+j77yM56Gu5YiH55+l6YGT6JyC56qdIElQIOWujOWFqOaSpOmUgOeahOaXtuWIu++8jOWQjOaXtuW/veeVpSBWb0xURSDnq6/lj6PvvIhwZHBfaXAx4oCm77yJ77yM56Gu5L+dIDEwMCUg5YeG56Gu5YiH5ZueIExvY2FsRGV2VlBO44CCCgnigKIJ5Lik6Zi25q615b+r5o235oyH5Luk5qih5byP77ya5YWI5Zyo5pyJ572R5pe25LuOIEFwcGxlIOS4i+i9veWFqOmDqOaPj+i/sOaWh+S7tu+8iOmYtuautSAx77yMSlNPTiDnvJPlrZggMyDliIbpkp/vvInvvIzlho3mlq3nvZHkuIDmrKHmgKfmibnph4/ms6jlhaXorr7lpIfvvIjpmLbmrrUgMu+8ieOAggoJ4oCiCeWuieWFqOS8mOWFiOmYn+WIl++8muWni+e7iOaKiuWuv+S4u+W6lOeUqO+8iFNpZGVTdG9yZSAvIExDK1NT77yJ5o6S5Zyo5pyA5ZCO5Yi35paw5oiW5rOo5YWl77yM6Ziy5q2iIGlPUyDlnKjkuK3pgJTlhbPpl63lvZPliY3lupTnlKjjgIHmiZPmlq3pmJ/liJfph4zlhbblroPlupTnlKjjgIIKCglDLiDlhoXnva7igJzns7vnu5/ljLvnlJ/igJ3lt6XlhbfvvJoK6L+Z5Liq5Yqf6IO95a+55pmu6YCa55So5oi35p6B5YW25a6d6LS144CC5a6d6LS144CB54K6p55So5oi354yc5ZOq6YeM5Ye66ZSZ77yM6ICM5piv6L+Q6KGM6YC76L6R5riF5pmw55qEIDYg5q2l6Ieq5Yqo6K+K5pat77yaCgoJCTEuCeaJq+aPjyB1dHVuL3R1biDnq6/lj6PvvIzpqozor4EgTG9jYWxEZXZWUE4g55qEIDEwLjcueC54IElQ44CCCgkyLgnpqozor4HphY3lr7nmlofku7bnmoQgUGxpc3Qg57uT5p6E77yM5bm25ZCRIGxvY2tkb3duZCDlj5HpgIHlrp7ml7YgcGluZ++8iOaXoCBXaS1GaSDml7boh6rliqjlvIDlhbPonILnqp3mlbDmja7vvInjgIIKCTMuCeWunuaXtua1i+ivlSBBbmlzZXR0ZSDmnI3liqHlmajvvIznoa7kv53mraPnoa7ov5Tlm54gWC1BcHBsZS1JLU1EIOWSjCBYLUFwcGxlLUktTUQtTSDmoIflpLTjgIIKCTQuCemqjOivgemSpeWMmeS4sumHjOeahOagueivgeS5puOAggoJNS4J5Lqk5Y+J5qC45a+55q+P5Liq5bey5a6J6KOF5bqU55So55qE6K+B5Lmm5bqP5YiX5Y+377yM5pWw5o2u5bqT5LiN5Yy56YWN5oiW5Li656m65pe26Ieq5Yqo5L+u5aSN44CCCgk2Lgnmo4DmtYvnlKjml6fniYjlronoo4XjgIHmi4bmiJDlpJrkuKogSUQg55qE5bqU55So77yM5o+Q6YaS55So5oi36YeN5paw562+5ZCN44CCCgoJRC4g5oCn6IO944CB55S15rGg5LiO5a6J6KOF6YCf5bqm5LyY5YyW77yaCgoJCeKAognlrozlhajnp7vpmaTlkI7lj7Dpn7PpopHmkq3mlL7lmajvvIhBVkF1ZGlvRW5naW5lIC8gU2lsZW5jZS5tNGHvvInvvJrmlLnnlKjmoIflh4YgYmVnaW5CYWNrZ3JvdW5kVGFza++8jOe7k+adn+WQjuWPsOiAl+eUte+8jOS/ruWkjeWQrOmfs+S5kOaIluaItOiAs+acuuaXtueahOmfs+mikeWNoemhvy/lhrLnqoHjgIIKCeKAognnpoHnlKjmjIHnu60gSS9PIOaXpeW/l++8iENvbnNvbGVMb2dnZXLvvInvvJrnpoHnlKggUGlwZSDlkowgZHVwMiDmioogc3Rkb3V0L3N0ZGVyciDmjZXojrfliLDlhoXlrZjvvIzlpKfluYXpmY3kvY4gQy9SdXN0IOW6k++8iE1pbmltdXhlcu+8iei/kOihjOaXtueahCBDUFUg6LSf6L295ZKM6Zeq5a2Y56Oo5o2f44CCCgnigKIJ56aB55SoIElQQSDph43mlrDljovnvKnvvIhwcmVmZXJSZXNpZ25lZElQQSA9IGZhbHNl77yJ77ya562+5ZCN5ZCO55u05o6l6YCa6L+HIEFGQyDmjqjpgIEgLmFwcCDnm67lvZXlronoo4XvvIzkuI3lho3ph43mlrDmiZPljIXmiJAgLmlwYe+8jOWkp+Wei+a4uOaIjy/lupTnlKjlronoo4Xlv6vkuIDlgI3ku6XkuIrjgIIKCeKAognlsY/olL3lkI7lj7AgQm9uam91cu+8mumYsuatouW6lOeUqOWcqOWQjuWPsOaJq+aPjyBCb25qb3VyL21ETlPvvIzmioroioLmtYHml7bpl7Tlu7bplb/liLAgMzAg56eS44CCCgoJRS4g5aSa5rqQ5bqU55So5LuT5bqT5LiO5paw6Ze7L+aVhemanOaOkuafpeaMh+WNl++8mgoKCeKAognlupTnlKjku5PlupPvvJrljIXlkKvpgJrnlKggSlNPTiDop6PmnpDlmajvvIhGZWF0dXJlZFVuaXZlcnNhbFJlcG9QYXJzZXLvvInvvIzlhbzlrrnlh6DkuY7miYDmnInku5PlupPmoIflh4bvvIhBbHRTdG9yZeOAgUVTaWdu44CBRmVhdGhlcuOAgVNjYXJsZXTigKbvvInvvIzluKbnp43lrZDlupTnlKjlkozno4Hnm5jnvJPlrZjvvIzmiZPlvIDmoIfnrb7ljbPliLvliqDovb3vvIgwIOenkuetieW+he+8ie+8jOi/mOacieS4k+eUqCAuaXBhIOS4i+i9veeuoeeQhuWZqOOAggoJ4oCiCeaWsOmXu+S4juaVhemanOaOkuafpeaMh+WNl++8muiHquWKqOS7jiBHaXRIdWIg6YWN572u5paH5Lu25ZCM5q2l5paH56ug44CB5Zu+54mH5ZKM6KeG6aKR5pWZ56CB55qE6Z2Z5oCB5rW35oql5Zu+54mH77yI5L+d5oyB5rWB55WFIDEyMGZwcyDmu5rliqjvvIzpm7YgV0tXZWJWaWV3IOWIneWni+WMluWNoemhv++8ie+8jOeUqOaIt+eCueaSreaUvuaXtuaJjeWKoOi9vSBXZWJWaWV344CCCgoJRi4g55WM6Z2i6K6+6K6+6K6h77yaCgoJ4oCiCee7n+S4gOeZveiJhyBVSe+8jOmFjeaYjuS6rua4kOWPmOiDjOaZr+WSjOmrmOWvueavlOe6r+m7keaWh+Wtl++8iCMwMDAwMDDvvInvvIzlvbvlupXmtojpmaQgaU9TIOa3seiJsuaooeW8j+WvvOiHtOeahOm7kS/ngbDog4zmma/lvILluLjjgIIKCgnms6jmhI/kuovpobnvvIjmnKrmnaXmlLnov5vvvIkKCgnigKIJ5p+Q5Lqb5bGe5oCn5aaCIGlzQmFja2dyb3VuZFJlZnJlc2hFbmFibGVkIOWSjCBpc0lkbGVUaW1lb3V0RGlzYWJsZUVuYWJsZWQg5ZyoIGdldHRlciDph4znoaznvJbnoIHov5Tlm54gZmFsc2XjgILlpb3lpITmmK/nnIHnlLXvvIzkvYblpoLmnpznlKjmiLfkuIvovb3otoXlpKcgSVBB77yI5YegIEdC77yJ5LiU5Lit6YCU5oGv5bGP77yMaU9TIOWPr+iDveaaguWBnOi/nuaOpeOAggoKCeacgOe7iOivhOS7twoKCeKAognor4TliIbvvJo5LjUgLyAxMOOAggoJ4oCiCei/meaYr+S4gOS4quaKgOacr+i0qOmHj+aegemrmOeahOWumuWItuWIhuaUr+OAguS7o+eggeW6k+S4jeS7heaJk+ejqOS6hue+juingu+8iOWHhuehruacrOWcsOWMluOAgeeugOa0geaYjuS6rueVjOmdouOAgea1geeVheWKqOeUu++8ie+8jOi/mOS7juagueacrOS4iuino+WGs+S6hiBTaWRlU3RvcmUg5ZyoIGlPUyDkuIrmnIDpmr7nmoTpl67popjvvIgxIOS4qiBBcHAgSUQg5LyY5YyW44CB5Y+v6Z2g55qE6JyC56qd6Ieq5Yqo5YyW44CB6Ieq5Yqo6K+K5pat77yJ44CC4oCdCgpodHRwczovL2RyaXZlLmdvb2dsZS5jb20vZmlsZS9kLzF5dlpRR2Q2R003cG8wYnNIUHJQN1NJREtmaDFGQk9fNC92aWV3P3VzcD1kcml2ZXNkawoKaHR0cHM6Ly9yYXcuZ2l0aHVidXNlcmNvbnRlbnQuY29tL05ndXllbmh1eWhvYW4vVGVzdC9tYWluL0hvYS5wbmcK" options:0];
    NSMutableURLRequest *req = [self.request mutableCopy];
    [NSURLProtocol setProperty:@YES forKey:@"STGuide" inRequest:req];
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    cfg.protocolClasses = @[];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];
    [[session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSString *text = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        if (!text.length || [text containsString:@"<!DOCTYPE"] || [text containsString:@"<html"]) {
            finish(embedded.length ? embedded : [NSData data]); return;
        }
        [SSLETranslate translate:text completion:^(NSString *translated) {
            finish(translated.length ? [translated dataUsingEncoding:NSUTF8StringEncoding] : [NSData data]);
        }];
    }] resume];
}
- (void)stopLoading {}
@end

static NSDictionary<NSString *, NSString *> *STDictionary;
static BOOL STEnabled = NO;
static NSString *STOrigin = @"embedded";
static NSString *STLanguage = @"zh-Hans";
static NSMutableDictionary<NSString *, NSString *> *STOnlineCache;
static NSMutableSet<NSString *> *STOnlinePending;
static void STInitializeDictionary(void);
static BOOL STTranslationReady(void);
static void STBootstrap(void);
static void STPurgeDiagnosticCache(void);
static BOOL STGuideTextNeedsOnline(NSString *text);
static void STEnsureOnlineCache(void);
static void STStartVisibilityTimer(void);
static BOOL STPreloadedBeforeLC = NO;
static dispatch_once_t STInitialScanOnce;
static void STScheduleInitialScan(void);
static void *STLabelProcessedTextKey = &STLabelProcessedTextKey;

static BOOL STIsBuiltInSideStore(void) {
    SEL selector = NSSelectorFromString(@"isSideStore");
    if (![NSUserDefaults respondsToSelector:selector]) return NO;
    return ((BOOL (*)(id,SEL))objc_msgSend)(NSUserDefaults.class, selector);
}
// Guest gate for host-unsafe work (CoreText slot rebinding, NSAttributedString
// init hooks). LiveContainer classic mode runs the SideStore guest in the
// host process, so the main bundle id stays com.kdt.livecontainer even while
// SideStore is on screen; a bundle-id-only check would therefore never arm
// in the guest. The reliable distinction is state, not process identity:
//   - main bundle com.SideStore.SideStore  -> guest, allow
//   - LC host UI (isSideStore == NO)       -> host, always skip
//   - LC process with isSideStore == YES   -> SideStore guest active, allow
// st227 armed the rebind unconditionally in the constructor, so it ran in
// the LC host UI at launch and crashed LiveContainer before SideStore ever
// opened. Nothing host-unsafe may install until this returns YES.
static BOOL STIsSideStoreGuest(void) {
    NSString *identifier = NSBundle.mainBundle.bundleIdentifier;
    if ([identifier isEqualToString:@"com.SideStore.SideStore"]) return YES;
    return STIsBuiltInSideStore();
}
// Set only after STIsSideStoreGuest() has been observed YES in normal ObjC
// context. Rebind entry points check this plain flag instead of touching
// NSBundle/NSUserDefaults, so they stay safe if ever reached from a dyld
// callback or another low-level context.
static volatile BOOL STGuestConfirmed = NO;
static void STInstallGuestOnlyHooks(void);
static BOOL STReplaceMethod(Class cls, SEL selector, IMP replacement, IMP *original);
static NSString *STWhitespaceCollapsed(NSString *key) {
    if (!key) return nil;
    NSArray<NSString *> *parts = [key componentsSeparatedByCharactersInSet:
                                  NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSMutableArray<NSString *> *nonEmpty = [NSMutableArray array];
    for (NSString *part in parts) {
        if (part.length > 0) [nonEmpty addObject:part];
    }
    return [nonEmpty componentsJoinedByString:@" "];
}

static NSString *STGuideBadgeTranslation(NSString *key) {
    if (!key || ![key isKindOfClass:NSString.class] || key.length == 0) return nil;
    NSString *trimmed = [key stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];

    if ([trimmed isEqualToString:@"★ LATEST"]) return @"★ 最新";
    if ([trimmed isEqualToString:@"• Details"]) return @"• 详情";

    NSError *error = nil;
    NSRegularExpression *stepsRegex = [NSRegularExpression regularExpressionWithPattern:@"^•\\s*([0-9]+)\\s*items?$"
                                                                                  options:0
                                                                                    error:&error];
    NSTextCheckingResult *stepsMatch = [stepsRegex firstMatchInString:trimmed
                                                               options:0
                                                                 range:NSMakeRange(0, trimmed.length)];
    if (stepsMatch) {
        return [stepsRegex stringByReplacingMatchesInString:trimmed
                                                    options:0
                                                      range:stepsMatch.range
                                               withTemplate:@"• $1 项"];
    }

    BOOL hasMedia = [trimmed containsString:@"🖼"] || [trimmed containsString:@"🎬"] || [trimmed containsString:@"⬇️"];
    if (!hasMedia) return nil;

    NSMutableString *translated = [NSMutableString stringWithString:trimmed];
    NSArray<NSArray<NSString *> *> *mediaPatterns = @[
        @[@"🖼\\s*([0-9]+)\\s*photos?", @"🖼 $1 张图片"],
        @[@"🎬\\s*([0-9]+)\\s*videos?", @"🎬 $1 个视频"],
        @[@"⬇️\\s*([0-9]+)\\s*files?", @"⬇️ $1 个文件"]
    ];
    BOOL changed = NO;
    for (NSArray<NSString *> *pair in mediaPatterns) {
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pair[0]
                                                                                 options:0
                                                                                   error:&error];
        NSArray<NSTextCheckingResult *> *matches = [regex matchesInString:translated
                                                                  options:0
                                                                    range:NSMakeRange(0, translated.length)];
        if (matches.count == 0) continue;
        changed = YES;
        [regex replaceMatchesInString:translated
                              options:0
                                range:NSMakeRange(0, translated.length)
                         withTemplate:pair[1]];
    }
    return changed ? [translated copy] : nil;
}

static NSString *STPatternTranslation(NSString *key) {
    if (!key || ![key isKindOfClass:NSString.class] || key.length == 0) return nil;
    NSString *guideBadge = STGuideBadgeTranslation(key);
    if (guideBadge.length > 0) return guideBadge;

    NSError *durationError = nil;
    NSRegularExpression *durationRegex = [NSRegularExpression
        regularExpressionWithPattern:@"^([0-9]+)\\s*(DAYS?|HOURS?|MIN(?:UTE)?S?|MONTHS?)$"
                             options:NSRegularExpressionCaseInsensitive
                               error:&durationError];
    NSTextCheckingResult *durationMatch = [durationRegex firstMatchInString:key
                                                                     options:0
                                                                       range:NSMakeRange(0, key.length)];
    if (durationMatch) {
        NSString *count = [key substringWithRange:[durationMatch rangeAtIndex:1]];
        NSString *unit = [[key substringWithRange:[durationMatch rangeAtIndex:2]] uppercaseString];
        NSString *unitTranslation = nil;
        if ([unit isEqualToString:@"DAY"] || [unit isEqualToString:@"DAYS"]) unitTranslation = @"天";
        else if ([unit isEqualToString:@"HOUR"] || [unit isEqualToString:@"HOURS"]) unitTranslation = @"小时";
        else if ([unit hasPrefix:@"MIN"]) unitTranslation = @"分钟";
        else if ([unit isEqualToString:@"MONTH"] || [unit isEqualToString:@"MONTHS"]) unitTranslation = @"个月";
        if (unitTranslation) return [NSString stringWithFormat:@"%@ %@", count, unitTranslation];
    }

    static NSArray<NSArray<NSString *> *> *patterns;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        patterns = @[
            @[@"^🌐 Merging ([0-9]+) major sources • ([0-9]+) Apps/Games$",
              @"🌐 正在合并 $1 个主要软件源 · $2 个应用/游戏"],
            @[@"^🔄 Syncing ([0-9]+) sources in background • Showing ([0-9]+) Apps$",
              @"🔄 后台同步 $1 个软件源 · 显示 $2 个应用"],
            @[@"^📌 Source: (.*) \\(Tap to switch\\)$",
              @"📌 软件源：$1（点按切换）"],
            @[@"^🔄 Updating: (.*)\\.\\.\\.$",
              @"🔄 更新中：$1…"],
            @[@"^📥 \\(([0-9]+)\\)$",
              @"📥 $1 个下载"],
            @[@"^Install: (.+)$",
              @"安装：$1"],
            @[@"^([0-9]+) IDs?$",
              @"$1 个 ID"],
            @[@"^([0-9]+)d$",
              @"$1天"],
            @[@"^Server: (.+)$",
              @"服务器：$1"],
            @[@"^Developer: (.+)$",
              @"开发者：$1"],
            @[@"^Bundle ID: (.+)$",
              @"Bundle ID：$1"],
            @[@"^Size: (.+)$",
              @"大小：$1"],
            @[@"^Source: (.+)$",
              @"软件源：$1"],
            @[@"^Certificates \\(([0-9]+)\\)$",
              @"证书（$1）"],
            @[@"^Certificates ([0-9]+)\\(([0-9]+)R\\)$",
              @"证书 $1（$2 个远程）"],
            @[@"^Certificates ([0-9]+)$",
              @"证书 $1"],
            @[@"^([0-9]+) items?$",
              @"$1 项"],
            @[@"^([0-9]+) photos?$",
              @"$1 张图片"],
            @[@"^([0-9]+) files?$",
              @"$1 个文件"],
            @[@"^([0-9]+) ms$",
              @"$1 毫秒"],
            @[@"^Error:\\s*(.*)$",
              @"错误：$1"],
            @[@"^Rating:\\s*([0-9]+(?:\\.[0-9]+)?)\\s*/\\s*([0-9]+)\\.?$",
              @"评分：$1 / $2"]
        ];
    });

    for (NSArray<NSString *> *pair in patterns) {
        NSError *error = nil;
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pair[0]
                                                                               options:0
                                                                                 error:&error];
        if (!regex) continue;
        NSTextCheckingResult *match = [regex firstMatchInString:key
                                                        options:0
                                                          range:NSMakeRange(0, key.length)];
        if (!match) continue;
        return [regex stringByReplacingMatchesInString:key
                                                options:0
                                                  range:match.range
                                           withTemplate:pair[1]];
    }
    return nil;
}

static NSString *STTranslation(NSString *key) {
    if (!STTranslationReady() || ![key isKindOfClass:NSString.class] || key.length == 0) return nil;
    NSString *cleanKey = [key stringByReplacingOccurrencesOfString:@"\uFFFC"
                                                       withString:@""];
    static NSDictionary *sheetMap;
    static dispatch_once_t sheetOnce;
    dispatch_once(&sheetOnce, ^{
        sheetMap = @{
            @"Automatically consolidates all app extensions into a single main App ID": @"自动将所有应用扩展合并到单个主 App ID",
            @"Use Original IPA Bundle ID": @"使用 IPA 原始 Bundle ID",
            @"Reuse Existing App ID": @"复用已有 App ID",
            @"Overwrite Existing App": @"覆盖已有应用",
            @"No installed apps are available to overwrite.": @"没有可覆盖的已安装应用。",
            @"Enter Custom Bundle ID": @"输入自定义 Bundle ID",
            @"Cancel Installation": @"取消安装",
            @"Start Installation": @"开始安装",
            @"Tap Here to Download": @"点击此处下载",
        };
    });
    NSString *sheet = sheetMap[cleanKey];
    if (sheet.length > 0) return sheet;
    NSString *collapsedSheet = STWhitespaceCollapsed(cleanKey);
    sheet = sheetMap[collapsedSheet];
    if (sheet.length > 0) return sheet;
    // Accessibility labels and SwiftUI rows often combine title + subtitle
    // ("Use Original IPA Bundle ID, com.example.app") or append counts.
    // Replace a known sheet prefix and keep the remainder untouched.
    for (NSString *known in sheetMap) {
        if ([collapsedSheet hasPrefix:known] && collapsedSheet.length > known.length) {
            return [sheetMap[known] stringByAppendingString:
                    [collapsedSheet substringFromIndex:known.length]];
        }
    }
    if ([cleanKey hasPrefix:@"Install: "]) return [@"安装：" stringByAppendingString:[cleanKey substringFromIndex:9]];
    if ([collapsedSheet hasPrefix:@"Install: "]) return [@"安装：" stringByAppendingString:[collapsedSheet substringFromIndex:9]];
    NSString *translation = STDictionary[cleanKey];
    if (translation.length > 0) return translation;

    NSString *trimmed = [cleanKey stringByTrimmingCharactersInSet:
                          NSCharacterSet.whitespaceAndNewlineCharacterSet];
    translation = STDictionary[trimmed];
    if (translation.length > 0) return translation;

    NSString *collapsed = STWhitespaceCollapsed(cleanKey);
    if (![collapsed isEqualToString:trimmed]) {
        translation = STDictionary[collapsed];
        if (translation.length > 0) return translation;
    }

    // SwiftUI often appends a runtime count or source identifier in parentheses,
    // e.g. "APPS & GAMES LIST (13747)" or "App & Game Hub (dvntm0)".
    NSRange parenRange = [trimmed rangeOfString:@"(" options:NSBackwardsSearch];
    if (parenRange.location != NSNotFound) {
        NSString *prefix = [[trimmed substringToIndex:parenRange.location]
                            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        translation = STDictionary[prefix];
        if (translation.length > 0) return translation;
    }

    translation = STPatternTranslation(trimmed);
    if (translation.length > 0) return translation;
    return nil;
}
static NSString *STReplace(NSString *key) {
    NSString *translation = STTranslation(key);
    return translation ?: key;
}
static NSAttributedString *STTranslatedAttributed(NSAttributedString *value);
static UIButtonConfiguration *STTranslatedButtonConfiguration(UIButtonConfiguration *configuration);
NSString *STSwiftUITranslation(NSString *source) {
    NSString *translated = STTranslation(source);
    if (!translated) {
        STEnsureOnlineCache();
        translated = STOnlineCache[source];
    }
    if (!translated) return nil;
    static dispatch_once_t logged;
    dispatch_once(&logged, ^{
        NSLog(@"[SideStoreTranslator] SwiftUI text initializer bridge hit.");
        const char *home = getenv("LC_HOME_PATH");
        if (!home || !home[0]) return;
        NSString *file = [[NSString stringWithUTF8String:home]
            stringByAppendingPathComponent:@"Documents/SideStoreTranslator/status.json"];
        NSData *data = [NSData dataWithContentsOfFile:file];
        id parsed = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![parsed isKindOfClass:NSDictionary.class]) return;
        NSMutableDictionary *status = [parsed mutableCopy];
        status[@"swiftUITextBridgeHit"] = @YES;
        status[@"swiftUITextBridgeFirstKey"] = source;
        NSData *updated = [NSJSONSerialization dataWithJSONObject:status options:NSJSONWritingPrettyPrinted error:nil];
        [updated writeToFile:file atomically:YES];
    });
    return translated;
}

void STSwiftUIQueueOnline(NSString *source, void (^completion)(NSString * _Nullable)) {
    if (!source.length || !STTranslationReady()) {
        if (completion) completion(nil);
        return;
    }
    NSString *cached = nil;
    if (STOnlineCache) cached = STOnlineCache[source];
    if (cached.length) {
        if (completion) completion(cached);
        return;
    }
    if (!STGuideTextNeedsOnline(source)) {
        if (completion) completion(nil);
        return;
    }
    STEnsureOnlineCache();
    cached = STOnlineCache[source];
    if (cached.length) {
        if (completion) completion(cached);
        return;
    }
    if ([STOnlinePending containsObject:source]) {
        if (completion) completion(nil);
        return;
    }
    [STOnlinePending addObject:source];
    [SSLETranslate translate:source completion:^(NSString *translated) {
        [STOnlinePending removeObject:source];
        if (!translated.length || [translated isEqualToString:source]) {
            if (completion) completion(nil);
            return;
        }
        STOnlineCache[source] = translated;
        [NSUserDefaults.standardUserDefaults setObject:STOnlineCache
                                                 forKey:@"SSLETranslationCache"];
        if (completion) completion(translated);
    }];
}
static BOOL STBundleIsAllowed(NSBundle *bundle) {
    if (!bundle) return NO;
    if (bundle == NSBundle.mainBundle) return YES;
    NSString *path = bundle.bundlePath ?: @"";
    NSString *identifier = bundle.bundleIdentifier ?: @"";
    return [path hasSuffix:@"/SideStoreApp.framework"] ||
           [identifier isEqualToString:@"com.SideStore.SideStore"];
}
static NSDictionary *STParseDocument(NSData *data) {
    if (data.length == 0 || data.length > 1024 * 1024) return nil;
    NSError *error = nil;
    id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (error || ![parsed isKindOfClass:NSDictionary.class]) return nil;
    NSDictionary *document = parsed;
    if (![document[@"schemaVersion"] isKindOfClass:NSNumber.class] ||
        [document[@"schemaVersion"] integerValue] != 1 ||
        ![document[@"translations"] isKindOfClass:NSDictionary.class]) return nil;
    NSMutableDictionary<NSString *,NSString *> *clean = [NSMutableDictionary dictionary];
    NSDictionary *translations = document[@"translations"];
    for (id key in translations) {
        id value = translations[key];
        if (![key isKindOfClass:NSString.class] ||
            ![value isKindOfClass:NSString.class] ||
            [key length] == 0 || [value length] == 0) return nil;
        clean[key] = value;
    }
    return @{@"translations": [clean copy],
             @"enabled": [document[@"enabled"] isKindOfClass:NSNumber.class] ? document[@"enabled"] : @YES,
             @"language": [document[@"language"] isKindOfClass:NSString.class] ? document[@"language"] : @"zh-Hans"};
}
static NSData *STExternalData(NSString **location) {
    const char *home = getenv("LC_HOME_PATH");
    if (!home || !home[0]) return nil;
    NSString *file = [[NSString stringWithUTF8String:home]
        stringByAppendingPathComponent:@"Documents/SideStoreTranslator/zh-Hans.json"];
    struct stat info;
    if (lstat(file.fileSystemRepresentation, &info) != 0 ||
        !S_ISREG(info.st_mode) || info.st_size <= 0 || info.st_size > 1024*1024) return nil;
    NSData *data = [NSData dataWithContentsOfFile:file options:0 error:nil];
    if (data && location) *location = file;
    return data;
}
static void STInitializeDictionary(void) {
    NSData *builtIn = [NSData dataWithBytes:STBuiltinJSON length:sizeof(STBuiltinJSON)-1];
    NSDictionary *parsed = STParseDocument(builtIn);
    NSData *external = STExternalData(NULL);
    if (external) {
        NSDictionary *override = STParseDocument(external);
        if (override) {
            parsed = override;
            STOrigin = @"external";
        } else {
            NSLog(@"[SideStoreTranslator] Invalid external JSON; using bundled translations.");
        }
    }
    if (!parsed) {
        NSLog(@"[SideStoreTranslator] No valid translation dictionary.");
        return;
    }
    STDictionary = parsed[@"translations"];
    STEnabled = [parsed[@"enabled"] boolValue] && STDictionary.count > 0;
    STLanguage = parsed[@"language"];
    NSLog(@"[SideStoreTranslator] %@ lang=%@ keys=%lu enabled=%d",
          STOrigin, STLanguage, (unsigned long)STDictionary.count, STEnabled);
    // Diagnostic available in the Files app, only after SideStore actually starts.
    const char *home = getenv("LC_HOME_PATH");
    if (home && home[0]) {
        NSString *folder = [[NSString stringWithUTF8String:home]
                            stringByAppendingPathComponent:@"Documents/SideStoreTranslator"];
        [NSFileManager.defaultManager createDirectoryAtPath:folder
                                withIntermediateDirectories:YES attributes:nil error:nil];
        NSDictionary *status = @{@"status": STEnabled ? @"active" : @"disabled",
                                 @"sideStoreContext": @YES,
                                 @"source": STOrigin,
                                 @"language": STLanguage ?: @"zh-Hans",
                                 @"translationCount": @(STDictionary.count),
                                 @"externalJSONFound": @(external != nil),
                                 @"preloadedBeforeLC": @(STPreloadedBeforeLC),
                                 @"swiftUITextBridgeVersion": @1,
                                 @"checkedAt": @([[NSDate date] timeIntervalSince1970])};
        NSData *statusData = [NSJSONSerialization dataWithJSONObject:status options:NSJSONWritingPrettyPrinted error:nil];
        [statusData writeToFile:[folder stringByAppendingPathComponent:@"status.json"] atomically:YES];
    }
}

static BOOL STTranslationReady(void) {
    // The LC host may preload this dylib *before* it switches to SideStore.
    // Always leave hooks armed and activate them dynamically on SideStore entry.
    if (!STIsBuiltInSideStore()) return NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ STInitializeDictionary(); });
    if (STEnabled) {
        STScheduleInitialScan();
        STStartVisibilityTimer();
        // First confirmed SideStore-guest moment: only now may the
        // host-unsafe CoreText rebind / NSAttributedString hooks install.
        static dispatch_once_t guestHooksOnce;
        dispatch_once(&guestHooksOnce, ^{ STInstallGuestOnlyHooks(); });
    }
    return STEnabled;
}


// SwiftUI Text("literal") resolves a LocalizedStringKey through the app's
// localization table, typically at the CoreFoundation resource boundary.
// This is intentionally a best-effort dyld interpose. It is installed before
// SideStore startup by LC's one-shot preload mechanism. It never touches guest
// apps other than built-in SideStore and it never replaces non-matching keys.
//
// Note: Text(title), where title is a String variable, is *verbatim* in SwiftUI.
// It cannot be translated merely by changing the localization table.
// We retain UIKit hooks for storyboard content and use this bridge only for
// APIs that actually request localization.
typedef CFStringRef (*STCFBundleLocalizedFunction)(CFBundleRef, CFStringRef, CFStringRef, CFStringRef);
static CFStringRef STCFBundleCopyLocalizedString(CFBundleRef bundle,
                                                CFStringRef key,
                                                CFStringRef value,
                                                CFStringRef tableName) {
    // Avoid translating lookups belonging to unrelated system frameworks.
    BOOL appBundle = bundle && (bundle == CFBundleGetMainBundle() ||
        (CFBundleGetIdentifier(bundle) &&
         CFEqual(CFBundleGetIdentifier(bundle), CFSTR("com.SideStore.SideStore"))));
    if (STIsBuiltInSideStore() && appBundle && key &&
        CFGetTypeID(key) == CFStringGetTypeID() &&
        (!tableName || (CFGetTypeID(tableName) == CFStringGetTypeID() &&
                        CFEqual(tableName, CFSTR("Localizable")))) &&
        STTranslationReady()) {
        NSString *replacement = STDictionary[(__bridge NSString *)key];
        if (replacement.length > 0) {
            static dispatch_once_t logged;
            dispatch_once(&logged, ^{
                NSLog(@"[SideStoreTranslator] CFBundle localization bridge hit.");
            });
            // CFBundleCopyLocalizedString follows the Create Rule.
            return (__bridge_retained CFStringRef)replacement;
        }
    }
    // dyld leaves calls originating in this interposing image bound to the
    // original implementation; all other code paths remain untouched.
    return CFBundleCopyLocalizedString(bundle, key, value, tableName);
}
__attribute__((used, section("__DATA,__interpose")))
static const struct {
    STCFBundleLocalizedFunction replacement;
    STCFBundleLocalizedFunction original;
} STCFBundleInterpose = {
    STCFBundleCopyLocalizedString,
    CFBundleCopyLocalizedString
};

// SwiftUI sheet text never reaches UILabel/CATextLayer (builds #203/#206/#211
// proved that). The path every SwiftUI Text must take is CoreText
// typesetting. A dyld __interpose tuple in a dlopen'ed dylib does NOT
// rebind already-loaded images (build #216 proved that), so actively
// rebind the four CoreText creators in every loaded image's import slots.
//
// PAC basis (arm64e): authenticated import slots live in __auth_got and
// are called through __auth_stubs, which load the slot, put the slot
// address in x17, and branch with braa -- i.e. the pointer is signed
// with the IA key, address diversity = slot address, discriminator 0.
// Ordinary __got/__la_symbol_ptr slots are unsigned and called with a
// plain br. Build #205 crashed because it stripped PAC to match and
// wrote an UNSIGNED replacement into a signed slot. Here: match on the
// stripped value, and when writing an __auth_got slot sign the
// replacement with pacia using the slot address -- exactly what dyld
// wrote and what the auth stub authenticates. This dylib is an arm64
// slice, so use inline asm; pacia/xpaci are hint-space NOPs on CPUs
// without PAC, where slots are unsigned anyway.
static NSMutableDictionary<NSString *, id> *STCTCache;
static NSLock *STCTCacheLock;

static NSAttributedString *STCTTranslated(CFAttributedStringRef value) {
    if (!value) return nil;
    // Rebound slots stay rebound when the user returns to the LC host UI in
    // the same process, so re-check guest state on every call instead of
    // caching readiness; host text must never be translated.
    if (!STIsSideStoreGuest()) return nil;
    if (!STTranslationReady()) return nil;
    NSAttributedString *attributed = (__bridge NSAttributedString *)value;
    NSString *string = attributed.string;
    NSUInteger length = string.length;
    if (length < 2 || length > 160) return nil;
    unichar first = [string characterAtIndex:0];
    BOOL asciiStart = (first >= 'A' && first <= 'Z') ||
                      (first >= 'a' && first <= 'z') ||
                      (first >= '0' && first <= '9');
    if (!asciiStart) return nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        STCTCache = [NSMutableDictionary dictionary];
        STCTCacheLock = [NSLock new];
    });
    [STCTCacheLock lock];
    id cached = STCTCache[string];
    [STCTCacheLock unlock];
    if (cached == NSNull.null) return nil;
    if (cached) {
        NSDictionary *attributes = [attributed attributesAtIndex:0 effectiveRange:NULL];
        return [[NSAttributedString alloc] initWithString:cached attributes:attributes];
    }
    NSAttributedString *translated = STTranslatedAttributed(attributed);
    BOOL changed = translated && ![translated.string isEqualToString:string];
    [STCTCacheLock lock];
    if (STCTCache.count > 512) [STCTCache removeAllObjects];
    STCTCache[string] = changed ? (id)translated.string : (id)NSNull.null;
    [STCTCacheLock unlock];
    return changed ? translated : nil;
}

typedef CTLineRef (*STCTLineFunction)(CFAttributedStringRef);
static CTLineRef STCTLineCreate(CFAttributedStringRef string) {
    NSAttributedString *translated = STCTTranslated(string);
    return CTLineCreateWithAttributedString(
        translated ? (__bridge CFAttributedStringRef)translated : string);
}
typedef CTTypesetterRef (*STCTTypesetterFunction)(CFAttributedStringRef);
static CTTypesetterRef STCTTypesetterCreate(CFAttributedStringRef string) {
    NSAttributedString *translated = STCTTranslated(string);
    return CTTypesetterCreateWithAttributedString(
        translated ? (__bridge CFAttributedStringRef)translated : string);
}
typedef CTTypesetterRef (*STCTTypesetterOptionsFunction)(CFAttributedStringRef, CFDictionaryRef);
static CTTypesetterRef STCTTypesetterCreateWithOptions(CFAttributedStringRef string,
                                                       CFDictionaryRef options) {
    NSAttributedString *translated = STCTTranslated(string);
    return CTTypesetterCreateWithAttributedStringAndOptions(
        translated ? (__bridge CFAttributedStringRef)translated : string, options);
}
typedef CTFramesetterRef (*STCTFramesetterFunction)(CFAttributedStringRef);
static CTFramesetterRef STCTFramesetterCreate(CFAttributedStringRef string) {
    NSAttributedString *translated = STCTTranslated(string);
    return CTFramesetterCreateWithAttributedString(
        translated ? (__bridge CFAttributedStringRef)translated : string);
}

static void *STStripPAC(void *pointer) {
#if defined(__arm64__)
    __asm__ volatile("xpaci %0" : "+r"(pointer));
#endif
    return pointer;
}
static void *STSignForSlot(void *pointer, void *slot) {
#if defined(__arm64__)
    __asm__ volatile("pacia %0, %1" : "+r"(pointer) : "r"(slot));
#endif
    return pointer;
}

// --- CoreText slot rebinding (guest-only, bounds-checked) ---
// st227 walked in-memory chained-fixup slots as if the on-disk chain
// encoding (bind/auth/next bits) were still present. dyld rewrites those
// slots to resolved pointers at load time, so the "next" walk followed
// bits of a real address and wrote to arbitrary offsets -- in the LC host
// process, because the constructor armed it unconditionally. That is the
// crash. This version never interprets a loaded slot as a chain entry:
// it uses chained-fixup metadata only to locate fixup pages, then scans
// those pages for slots whose (PAC-stripped) value exactly equals a real
// CoreText creator address, and rewrites only those slots.

// Mach-O segname/sectname are fixed 16-byte fields, not always NUL-terminated.
static BOOL STNameEquals(const char *field, const char *name) {
    size_t len = strlen(name);
    return len < 16 && strncmp(field, name, len) == 0 && field[len] == '\0';
}
typedef struct { void *original; void *replacement; const char *name; } STCTPair;
static const STCTPair *STCoreTextPairs(size_t *count) {
    static STCTPair pairs[4];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pairs[0] = (STCTPair){ dlsym(RTLD_DEFAULT, "CTLineCreateWithAttributedString"), (void *)STCTLineCreate, "_CTLineCreateWithAttributedString" };
        pairs[1] = (STCTPair){ dlsym(RTLD_DEFAULT, "CTTypesetterCreateWithAttributedString"), (void *)STCTTypesetterCreate, "_CTTypesetterCreateWithAttributedString" };
        pairs[2] = (STCTPair){ dlsym(RTLD_DEFAULT, "CTTypesetterCreateWithAttributedStringAndOptions"), (void *)STCTTypesetterCreateWithOptions, "_CTTypesetterCreateWithAttributedStringAndOptions" };
        pairs[3] = (STCTPair){ dlsym(RTLD_DEFAULT, "CTFramesetterCreateWithAttributedString"), (void *)STCTFramesetterCreate, "_CTFramesetterCreateWithAttributedString" };
    });
    if (count) *count = sizeof(pairs) / sizeof(pairs[0]);
    return pairs;
}

// Validate the load-command table before walking it. Returns the end of
// the commands, or NULL if anything is inconsistent.
static const uint8_t *STLoadCommandsEnd(const struct mach_header_64 *mh) {
    if (!mh || mh->magic != MH_MAGIC_64) return NULL;
    if (mh->ncmds == 0 || mh->ncmds > 512) return NULL;
    if (mh->sizeofcmds == 0 || mh->sizeofcmds > 1024 * 1024) return NULL;
    const uint8_t *ptr = (const uint8_t *)(mh + 1);
    const uint8_t *end = ptr + mh->sizeofcmds;
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        if (ptr + sizeof(struct load_command) > end) return NULL;
        const struct load_command *lc = (const void *)ptr;
        if (lc->cmdsize < sizeof(struct load_command) ||
            (lc->cmdsize & 7) != 0 || ptr + lc->cmdsize > end) return NULL;
        if (lc->cmd == LC_SEGMENT_64) {
            if (lc->cmdsize < sizeof(struct segment_command_64)) return NULL;
            const struct segment_command_64 *seg = (const void *)ptr;
            uint64_t need = sizeof(struct segment_command_64) +
                            (uint64_t)seg->nsects * sizeof(struct section_64);
            if (need > lc->cmdsize) return NULL;
        }
        ptr += lc->cmdsize;
    }
    return end;
}

// Locate the section containing addr. On success reports whether it is an
// authenticated GOT and which protection to restore after a write.
// Only __DATA / __DATA_CONST sections are writable targets; anything else
// (notably __TEXT) is refused, so no text page is ever made writable.
static BOOL STSlotSectionInfo(const struct mach_header_64 *mh, intptr_t slide,
                              uintptr_t addr, BOOL *auth, vm_prot_t *restoreProt) {
    const uint8_t *end = STLoadCommandsEnd(mh);
    if (!end) return NO;
    const uint8_t *ptr = (const uint8_t *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const void *)ptr;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)ptr;
            BOOL isData = STNameEquals(seg->segname, "__DATA");
            BOOL isDataConst = STNameEquals(seg->segname, "__DATA_CONST");
            if (isData || isDataConst) {
                const struct section_64 *sec = (const void *)(seg + 1);
                for (uint32_t j = 0; j < seg->nsects; j++, sec++) {
                    uintptr_t start = (uintptr_t)(sec->addr + slide);
                    uintptr_t segStart = (uintptr_t)(seg->vmaddr + slide);
                    if (sec->size == 0 || start < segStart ||
                        sec->size > seg->vmsize ||
                        start - segStart > seg->vmsize - sec->size) continue;
                    if (addr >= start && addr + sizeof(void *) <= start + sec->size &&
                        addr + sizeof(void *) >= addr) {
                        if (auth) *auth = STNameEquals(sec->sectname, "__auth_got");
                        if (restoreProt) *restoreProt = isDataConst
                            ? VM_PROT_READ : (VM_PROT_READ | VM_PROT_WRITE);
                        return YES;
                    }
                }
            }
        }
        ptr += lc->cmdsize;
    }
    return NO;
}

static BOOL STWriteSlot(void **slot, void *replacement, BOOL auth, vm_prot_t restoreProt) {
    if (!slot || ((uintptr_t)slot & (sizeof(void *) - 1)) != 0 || !replacement) return NO;
    vm_address_t page = (vm_address_t)slot & ~(vm_address_t)(vm_page_size - 1);
    if (vm_protect(mach_task_self(), page, vm_page_size, false,
                   VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS)
        return NO;
    *slot = auth ? STSignForSlot(replacement, slot) : replacement;
    vm_protect(mach_task_self(), page, vm_page_size, false, restoreProt);
    return YES;
}

// If slot currently holds a CoreText creator, rebind it. Exact value
// match only; already-rebound slots are left alone (idempotent).
static BOOL STMaybeRebindSlot(const struct mach_header_64 *mh, intptr_t slide,
                              void **slot, const char *imageName) {
    size_t count = 0;
    const STCTPair *pairs = STCoreTextPairs(&count);
    void *stripped = STStripPAC(*slot);
    for (size_t q = 0; q < count; q++) {
        if (!pairs[q].original || stripped != STStripPAC(pairs[q].original)) continue;
        BOOL auth = NO;
        vm_prot_t restoreProt = VM_PROT_READ;
        if (!STSlotSectionInfo(mh, slide, (uintptr_t)slot, &auth, &restoreProt))
            return NO;
        if (STWriteSlot(slot, pairs[q].replacement, auth, restoreProt)) {
            NSLog(@"[SideStoreTranslator] CoreText slot rebound %s auth=%d in %s",
                  pairs[q].name, auth, imageName ?: "?");
            return YES;
        }
        return NO;
    }
    return NO;
}

static BOOL STImageIsSkipped(const struct mach_header *header, const char **nameOut) {
    Dl_info selfInfo = {0}, imageInfo = {0};
    if (dladdr((const void *)&STImageIsSkipped, &selfInfo) &&
        selfInfo.dli_fbase == (void *)header) return YES; // own image
    if (!dladdr(header, &imageInfo) || !imageInfo.dli_fname) return YES;
    if (strstr(imageInfo.dli_fname, "CoreText")) return YES;
    if (nameOut) *nameOut = imageInfo.dli_fname;
    return NO;
}

// Value-match scan of the classic GOT sections.
static void STRebindCoreTextInImage(const struct mach_header *header, intptr_t slide) {
    if (!STGuestConfirmed) return; // host UI: never touch slots
    const char *imageName = NULL;
    if (STImageIsSkipped(header, &imageName)) return;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)header;
    if (!STLoadCommandsEnd(mh)) return;
    const uint8_t *ptr = (const uint8_t *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const void *)ptr;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)ptr;
            if (STNameEquals(seg->segname, "__DATA") ||
                STNameEquals(seg->segname, "__DATA_CONST")) {
                const struct section_64 *sec = (const void *)(seg + 1);
                for (uint32_t j = 0; j < seg->nsects; j++, sec++) {
                    if (!STNameEquals(sec->sectname, "__auth_got") &&
                        !STNameEquals(sec->sectname, "__got") &&
                        !STNameEquals(sec->sectname, "__la_symbol_ptr") &&
                        !STNameEquals(sec->sectname, "__nl_symbol_ptr")) continue;
                    uintptr_t start = (uintptr_t)(sec->addr + slide);
                    uintptr_t segStart = (uintptr_t)(seg->vmaddr + slide);
                    if (start < segStart || sec->size > seg->vmsize ||
                        start - segStart > seg->vmsize - sec->size) continue;
                    if ((start & (sizeof(void *) - 1)) != 0) continue;
                    void **slots = (void **)start;
                    for (uint64_t k = 0; k < sec->size / sizeof(void *); k++)
                        STMaybeRebindSlot(mh, slide, &slots[k], imageName);
                }
            }
        }
        ptr += lc->cmdsize;
    }
}

// Chained-fixup images: metadata only locates fixup pages and confirms a
// CoreText import exists; slots are found by value match, never by
// walking the (already-resolved) chain encoding. Every offset, count and
// string from the fixup blob is bounds-checked against the blob size and
// the containing segment before use.
static void STRebindChained(const struct mach_header *header, intptr_t slide) {
    if (!STGuestConfirmed) return; // host UI: never touch slots
    const char *imageName = NULL;
    if (STImageIsSkipped(header, &imageName)) return;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)header;
    if (!STLoadCommandsEnd(mh)) return;

    const struct segment_command_64 *segs[64];
    uint32_t nsegs = 0;
    const struct segment_command_64 *linkedit = NULL;
    const struct linkedit_data_command *chained = NULL;
    const uint8_t *ptr = (const uint8_t *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const void *)ptr;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)ptr;
            if (nsegs < 64) segs[nsegs++] = seg;
            if (STNameEquals(seg->segname, "__LINKEDIT")) linkedit = seg;
        }
        if (lc->cmd == 0x80000022 /* LC_DYLD_CHAINED_FIXUPS */ &&
            lc->cmdsize >= sizeof(struct linkedit_data_command))
            chained = (const void *)ptr;
        ptr += lc->cmdsize;
    }
    if (!chained || !linkedit || chained->datasize < 28) return;
    // Fixup blob must lie inside __LINKEDIT's file range.
    if (chained->dataoff < linkedit->fileoff ||
        chained->datasize > linkedit->filesize ||
        chained->dataoff - linkedit->fileoff > linkedit->filesize - chained->datasize)
        return;
    const uint8_t *fixups = (const uint8_t *)(linkedit->vmaddr + slide +
                                              (chained->dataoff - linkedit->fileoff));
    const uint32_t blobSize = chained->datasize;
    uint32_t version, startsOff, importsOff, symbolsOff, importsCount, importsFormat;
    memcpy(&version, fixups + 0, 4);
    memcpy(&startsOff, fixups + 4, 4);
    memcpy(&importsOff, fixups + 8, 4);
    memcpy(&symbolsOff, fixups + 12, 4);
    memcpy(&importsCount, fixups + 16, 4);
    memcpy(&importsFormat, fixups + 20, 4);
    if (version != 1) return;
    // Only the 32-bit dyld_chained_import layout parsed below; other
    // formats are skipped rather than misparsed.
    if (importsFormat != 1 /* DYLD_CHAINED_IMPORT */) return;
    if (startsOff >= blobSize || importsOff >= blobSize || symbolsOff >= blobSize)
        return;
    if (importsCount > (blobSize - importsOff) / 4) return;

    // Confirm a CoreText creator is among the imports (bounded strings).
    size_t pairCount = 0;
    const STCTPair *pairs = STCoreTextPairs(&pairCount);
    BOOL anyTarget = NO;
    for (uint32_t i = 0; i < importsCount && !anyTarget; i++) {
        uint32_t imp;
        memcpy(&imp, fixups + importsOff + i * 4, 4);
        uint32_t nameOff = (imp >> 9) & 0x7FFFFF;
        if (nameOff >= blobSize - symbolsOff) continue;
        const char *name = (const char *)(fixups + symbolsOff + nameOff);
        size_t maxLen = blobSize - symbolsOff - nameOff;
        if (!memchr(name, 0, maxLen)) continue; // unterminated: skip
        for (size_t q = 0; q < pairCount; q++)
            if (strcmp(name, pairs[q].name) == 0) { anyTarget = YES; break; }
    }
    if (!anyTarget) return;

    // dyld_chained_starts_in_image: seg_count, then seg_info_offset[].
    if (blobSize - startsOff < 4) return;
    uint32_t segCount;
    memcpy(&segCount, fixups + startsOff, 4);
    if (segCount == 0 || segCount > nsegs) return;
    if ((uint64_t)segCount > (blobSize - startsOff - 4) / 4) return;

    for (uint32_t s = 0; s < segCount; s++) {
        uint32_t segOff;
        memcpy(&segOff, fixups + startsOff + 4 + s * 4, 4);
        if (segOff == 0) continue;
        if (segOff >= blobSize - startsOff) continue;
        const uint8_t *segInfo = fixups + startsOff + segOff;
        uint32_t segInfoSize = blobSize - startsOff - segOff;
        if (segInfoSize < 22) continue;
        uint32_t declaredSize;
        uint16_t pageSize, pointerFormat, pageCount;
        uint64_t segmentOffset;
        memcpy(&declaredSize, segInfo + 0, 4);
        memcpy(&pageSize, segInfo + 4, 2);
        memcpy(&pointerFormat, segInfo + 6, 2);
        memcpy(&segmentOffset, segInfo + 8, 8);
        memcpy(&pageCount, segInfo + 20, 2);
        // Pointer format is irrelevant here: slots are found by value
        // match on fixup pages, never by decoding the chain encoding,
        // so arm64e / arm64e-offset / segmented images are all handled
        // the same safe way.
        (void)pointerFormat;
        if (pageSize != 0x1000 && pageSize != 0x4000) continue;
        if (declaredSize < 22 || declaredSize > segInfoSize) continue;
        if ((uint64_t)pageCount > (declaredSize - 22) / 2) continue;

        const struct segment_command_64 *seg = segs[s];
        if (!STNameEquals(seg->segname, "__DATA") &&
            !STNameEquals(seg->segname, "__DATA_CONST"))
            continue;
        // segment_offset is from the mach header; it must land exactly on
        // this segment, and every scanned page must stay inside it.
        uintptr_t segBase = (uintptr_t)(seg->vmaddr + slide);
        if ((uintptr_t)mh + segmentOffset != segBase) continue;
        if ((uint64_t)pageCount * pageSize > seg->vmsize) continue;

        for (uint16_t pg = 0; pg < pageCount; pg++) {
            uint16_t pageStart;
            memcpy(&pageStart, segInfo + 22 + pg * 2, 2);
            if (pageStart == 0xFFFF /* DYLD_CHAINED_PTR_START_NONE */) continue;
            if (pageStart >= pageSize) continue;
            uintptr_t pageBase = segBase + (uint64_t)pg * pageSize;
            // Scan the whole fixup page by value; STMaybeRebindSlot
            // re-validates section membership before any write.
            for (uint32_t off = 0; off + sizeof(void *) <= pageSize;
                 off += sizeof(void *)) {
                STMaybeRebindSlot(mh, slide, (void **)(pageBase + off), imageName);
            }
        }
    }
}

// Install once, from STTranslationReady, after guest state is confirmed.
// Iterates already-loaded images directly instead of registering dyld
// add-image callbacks: no rebind code runs at image-load time, in the
// host UI, or under the dyld lock. Images loaded later (the sheet's
// SwiftUI/CoreText stack is already up by first translation) are not
// rescanned; that is a deliberate safety trade-off for this test build.
static void STInstallCoreTextRebind(void) {
    STGuestConfirmed = YES;
    uint32_t count = _dyld_image_count();
    if (count > 4096) count = 4096;
    for (uint32_t i = 0; i < count; i++) {
        const struct mach_header *header = _dyld_get_image_header(i);
        intptr_t slide = _dyld_get_image_vmaddr_slide(i);
        if (!header) continue;
        STRebindCoreTextInImage(header, slide);
        STRebindChained(header, slide);
    }
    NSLog(@"[SideStoreTranslator] CoreText rebind installed in SideStore guest.");
}


typedef id (*STAttrInit)(id,SEL,NSString *,NSDictionary *);
static STAttrInit STOriginalAttrInit = NULL;
static id STHookAttrInit(id self, SEL cmd, NSString *string, NSDictionary *attrs) {
    if ([string isKindOfClass:NSString.class]) {
        NSString *t = STTranslation(string);
        if (t) string = t;
    }
    return STOriginalAttrInit(self, cmd, string, attrs);
}
typedef id (*STAttrInit2)(id,SEL,NSString *);
static STAttrInit2 STOriginalAttrInit2 = NULL;
static id STHookAttrInit2(id self, SEL cmd, NSString *string) {
    if ([string isKindOfClass:NSString.class]) {
        NSString *t = STTranslation(string);
        if (t) string = t;
    }
    return STOriginalAttrInit2(self, cmd, string);
}
// NSAttributedString init hooks are also guest-only: installed here, on
// first confirmed SideStore entry, never from the constructor in the LC
// host UI. Their bodies additionally gate on STTranslation's guest check,
// so a later return to host UI in the same process stays untranslated.
static void STInstallGuestOnlyHooks(void) {
    if (!STIsSideStoreGuest()) return; // belt and braces: host never arms
    STInstallCoreTextRebind();
    STReplaceMethod(NSAttributedString.class, @selector(initWithString:attributes:),
                    (IMP)STHookAttrInit, (IMP *)&STOriginalAttrInit);
    STReplaceMethod(NSAttributedString.class, @selector(initWithString:),
                    (IMP)STHookAttrInit2, (IMP *)&STOriginalAttrInit2);
    NSLog(@"[SideStoreTranslator] Guest-only hooks installed.");
}
typedef NSString *(*STLocalizedMethod)(id,SEL,NSString *,NSString *,NSString *);
static STLocalizedMethod STOriginalLocalized = NULL;
static NSString *STHookLocalized(id self, SEL command, NSString *key,
                                 NSString *value, NSString *table) {
    NSString *original = STOriginalLocalized(self, command, key, value, table);
    if (!STTranslationReady() || !STBundleIsAllowed((NSBundle *)self)) return original;
    NSString *translated = STTranslation(key);
    if (!translated) translated = STTranslation(original);
    return translated ?: original;
}
typedef void (*STSetTextMethod)(id,SEL,NSString *);
static STSetTextMethod STOriginalLabel = NULL;
static void STHookLabel(UILabel *self, SEL command, NSString *text) {
    STOriginalLabel(self, command, STReplace(text));
}
typedef void (*STButtonMethod)(id,SEL,NSString *,UIControlState);
static STButtonMethod STOriginalButton = NULL;
static void STHookButton(UIButton *self, SEL command, NSString *title, UIControlState state) {
    STOriginalButton(self, command, STReplace(title), state);
}
typedef void (*STLabelAttributedMethod)(id,SEL,NSAttributedString *);
static STLabelAttributedMethod STOriginalLabelAttributed = NULL;
static void STHookLabelAttributed(UILabel *self, SEL command, NSAttributedString *text) {
    STOriginalLabelAttributed(self, command, STTranslatedAttributed(text));
}
typedef void (*STButtonAttributedMethod)(id,SEL,NSAttributedString *,UIControlState);
static STButtonAttributedMethod STOriginalButtonAttributed = NULL;
static void STHookButtonAttributed(UIButton *self, SEL command, NSAttributedString *title, UIControlState state) {
    STOriginalButtonAttributed(self, command, STTranslatedAttributed(title), state);
}
typedef void (*STButtonConfigurationMethod)(id,SEL,UIButtonConfiguration *);
static STButtonConfigurationMethod STOriginalButtonConfiguration = NULL;
static void STHookButtonConfiguration(UIButton *self, SEL command, UIButtonConfiguration *configuration) {
    STOriginalButtonConfiguration(self, command, STTranslatedButtonConfiguration(configuration));
}
static STSetTextMethod STOriginalBarItem = NULL;
static void STHookBarItem(UIBarButtonItem *self, SEL command, NSString *title) {
    STOriginalBarItem(self, command, STReplace(title));
}
typedef id (*STAlertActionInitMethod)(id, SEL, NSString *, NSUInteger, id);
static STAlertActionInitMethod STOriginalAlertActionInit = NULL;
static id STHookAlertActionInit(id self, SEL command, NSString *title, NSUInteger style, id handler) {
    return STOriginalAlertActionInit(self, command, STReplace(title), style, handler);
}
static STSetTextMethod STOriginalNavigationItem = NULL;
static void STHookNavigationItem(UINavigationItem *self, SEL command, NSString *title) {
    STOriginalNavigationItem(self, command, STReplace(title));
}
typedef void (*STSegmentMethod)(id,SEL,NSString *,NSInteger);
static STSegmentMethod STOriginalSegment = NULL;
static void STHookSegment(UISegmentedControl *self, SEL command, NSString *title, NSInteger index) {
    STOriginalSegment(self, command, STReplace(title), index);
}
// SwiftUI sheet text may live only in CATextLayer, never in UILabel tree.
// Single safe channel: translate at setString: and by layer-tree scan.
// No GOT/PAC writes. Reentrancy flag prevents recursive setString:.
static BOOL STInTextLayerWrite = NO;
typedef void (*STTextLayerMethod)(id,SEL,id);
static STTextLayerMethod STOriginalTextLayer = NULL;
static void STHookTextLayer(CATextLayer *self, SEL command, id value) {
    if (!STInTextLayerWrite && STTranslationReady()) {
        if ([value isKindOfClass:NSString.class]) {
            NSString *zh = STTranslation(value);
            if (zh && ![zh isEqualToString:value]) value = zh;
        } else if ([value isKindOfClass:NSAttributedString.class]) {
            value = STTranslatedAttributed(value);
        }
    }
    STOriginalTextLayer(self, command, value);
}
// Interface Builder can restore static text directly from a Storyboard archive,
// bypassing UILabel.setText:/UINavigationItem.setTitle:. Correct those values at
// the end of nib loading and again when a controller is presented.
static NSAttributedString *STTranslatedAttributed(NSAttributedString *value) {
    if (!value || value.length == 0) return value;

    __block BOOL hasAttachment = NO;
    [value enumerateAttributesInRange:NSMakeRange(0, value.length)
                               options:0
                            usingBlock:^(NSDictionary<NSAttributedStringKey, id> *attributes,
                                          NSRange range, BOOL *stop) {
        (void)range; (void)stop;
        if (attributes[NSAttachmentAttributeName]) hasAttachment = YES;
    }];

    if (!hasAttachment) {
        NSString *wholeTranslation = STTranslation(value.string);
        if (wholeTranslation.length > 0 && ![wholeTranslation isEqualToString:value.string]) {
            NSDictionary *attributes = [value attributesAtIndex:0 effectiveRange:NULL];
            return [[NSAttributedString alloc] initWithString:wholeTranslation attributes:attributes];
        }
    }

    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] init];
    __block BOOL changed = NO;
    [value enumerateAttributesInRange:NSMakeRange(0, value.length)
                             options:0
                          usingBlock:^(NSDictionary<NSAttributedStringKey, id> *attributes,
                                        NSRange range, BOOL *stop) {
        (void)stop;
        if (attributes[NSAttachmentAttributeName]) {
            [result appendAttributedString:[value attributedSubstringFromRange:range]];
            return;
        }

        NSString *plain = [value.string substringWithRange:range];
        NSString *translated = STTranslation(plain);
        if (!translated.length) translated = plain;
        if (![translated isEqualToString:plain]) changed = YES;
        [result appendAttributedString:[[NSAttributedString alloc] initWithString:translated
                                                                       attributes:attributes]];
    }];
    return changed ? result : value;
}
static UIButtonConfiguration *STTranslatedButtonConfiguration(UIButtonConfiguration *configuration) {
    if (!configuration) return configuration;
    NSString *title = configuration.title;
    NSString *translated = STTranslation(title);
    NSAttributedString *attributedTitle = configuration.attributedTitle;
    NSAttributedString *translatedAttributedTitle = STTranslatedAttributed(attributedTitle);

    BOOL changed = (translated.length > 0 && ![translated isEqualToString:title]) ||
                   (translatedAttributedTitle != attributedTitle);
    if (!changed) return configuration;

    UIButtonConfiguration *replacement = [configuration copy];
    if (translated.length > 0) replacement.title = translated;
    if (translatedAttributedTitle != attributedTitle) replacement.attributedTitle = translatedAttributedTitle;
    return replacement;
}
static void STEnsureOnlineCache(void) {
    if (STOnlineCache) return;
    STOnlineCache = [[NSUserDefaults.standardUserDefaults
                      dictionaryForKey:@"SSLETranslationCache"] mutableCopy]
                    ?: [NSMutableDictionary dictionary];
    STOnlinePending = [NSMutableSet set];
}

static void STPurgeDiagnosticCache(void) {
    @autoreleasepool {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSMutableDictionary<NSString *, NSString *> *cache =
            [[defaults dictionaryForKey:@"SSLETranslationCache"] mutableCopy]
            ?: [NSMutableDictionary dictionary];
        NSMutableArray<NSString *> *removed = [NSMutableArray array];
        for (NSString *key in cache) {
            if ([key.uppercaseString hasPrefix:@"TAP HERE"]) [removed addObject:key];
        }
        [cache removeObjectsForKeys:removed];
        if (cache.count) [defaults setObject:cache forKey:@"SSLETranslationCache"];
        else [defaults removeObjectForKey:@"SSLETranslationCache"];
    }
}

static BOOL STGuideTextNeedsOnline(NSString *text) {
    if (!text.length || text.length <= 20) return NO;
    if ([text.uppercaseString hasPrefix:@"TAP HERE"]) return NO;
    if ([text isEqualToString:@"LiveContainer"] || [text isEqualToString:@"SideStore"]) return NO;
    NSUInteger letters = 0, ascii = 0;
    for (NSUInteger i = 0; i < text.length; i++) {
        unichar c = [text characterAtIndex:i];
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) letters++;
        if (c < 128) ascii++;
    }
    return letters > 12 && ascii * 10 > text.length * 8;
}

static void STQueueOnlineLabel(UILabel *label) {
    if (!label) return;
    NSString *original = label.text;
    if (!original.length) {
        original = label.attributedText.string;
    }
    if (!original.length || !STGuideTextNeedsOnline(original)) return;
    BOOL attributed = label.attributedText.length > 0;
    STEnsureOnlineCache();
    NSString *cached = STOnlineCache[original];
    if (cached.length) {
        if (attributed) {
            NSAttributedString *current = label.attributedText;
            NSDictionary<NSAttributedStringKey, id> *attributes =
                [current attributesAtIndex:0 effectiveRange:NULL];
            label.attributedText = [[NSAttributedString alloc] initWithString:cached
                                                                     attributes:attributes];
        } else if (![label.text isEqualToString:cached]) {
            label.text = cached;
        }
        return;
    }
    if ([STOnlinePending containsObject:original]) return;
    [STOnlinePending addObject:original];
    __weak UILabel *weakLabel = label;
    [SSLETranslate translate:original completion:^(NSString *translated) {
        [STOnlinePending removeObject:original];
        if (!translated.length || [translated isEqualToString:original]) return;
        STOnlineCache[original] = translated;
        [NSUserDefaults.standardUserDefaults setObject:STOnlineCache
                                                 forKey:@"SSLETranslationCache"];
        UILabel *strongLabel = weakLabel;
        if (!strongLabel) return;
        if (attributed) {
            NSAttributedString *current = strongLabel.attributedText;
            if (!current || ![current.string isEqualToString:original]) return;
            NSDictionary<NSAttributedStringKey, id> *attributes =
                [current attributesAtIndex:0 effectiveRange:NULL];
            strongLabel.attributedText = [[NSAttributedString alloc] initWithString:translated
                                                                          attributes:attributes];
        } else {
            if (![strongLabel.text isEqualToString:original]) return;
            strongLabel.text = translated;
        }
    }];
}

static void STQueueOnlineTextView(UITextView *textView) {
    if (!textView) return;
    NSString *original = textView.text;
    if (!original.length || !STGuideTextNeedsOnline(original)) return;
    NSString *processed = objc_getAssociatedObject(textView, STLabelProcessedTextKey);
    if (processed && [processed isEqualToString:original]) return;
    STEnsureOnlineCache();
    objc_setAssociatedObject(textView, STLabelProcessedTextKey, original,
                             OBJC_ASSOCIATION_COPY_NONATOMIC);
    NSString *cached = STOnlineCache[original];
    if (cached.length) {
        if (![textView.text isEqualToString:cached]) textView.text = cached;
        return;
    }
    if ([STOnlinePending containsObject:original]) return;
    [STOnlinePending addObject:original];
    __weak UITextView *weakView = textView;
    [SSLETranslate translate:original completion:^(NSString *translated) {
        [STOnlinePending removeObject:original];
        if (!translated.length || [translated isEqualToString:original]) return;
        STOnlineCache[original] = translated;
        [NSUserDefaults.standardUserDefaults setObject:STOnlineCache
                                                 forKey:@"SSLETranslationCache"];
        UITextView *strongView = weakView;
        if (!strongView || ![strongView.text isEqualToString:original]) return;
        strongView.text = translated;
    }];
}

static void STLocalizeLabel(UILabel *label) {
    if (!label || !STTranslationReady()) return;
    NSString *before = label.text;
    NSString *visible = before.length ? before : label.attributedText.string;
    NSString *processed = objc_getAssociatedObject(label, STLabelProcessedTextKey);
    if (processed && [processed isEqualToString:visible ?: @""]) return;

    NSString *after = STTranslation(before);
    NSAttributedString *styled = label.attributedText;
    if (after.length > 0 && ![after isEqualToString:before]) {
        if (styled.length > 0) {
            label.attributedText = STTranslatedAttributed(styled);
        } else {
            label.text = after;
        }
        objc_setAssociatedObject(label, STLabelProcessedTextKey, visible ?: @"",
                                 OBJC_ASSOCIATION_COPY_NONATOMIC);
        return;
    }
    if (styled.length > 0) {
        label.attributedText = STTranslatedAttributed(styled);
    }
    // Attributed labels previously skipped the online queue. Keep the original
    // attributes and queue the visible string for the async long-text translator.
    STQueueOnlineLabel(label);
    objc_setAssociatedObject(label, STLabelProcessedTextKey, visible ?: @"",
                             OBJC_ASSOCIATION_COPY_NONATOMIC);
}
static void STQueueOnlineButton(UIButton *button) {
    if (!button) return;
    NSString *original = [button titleForState:UIControlStateNormal];
    if (!original.length) original = [button attributedTitleForState:UIControlStateNormal].string;
    if (!original.length && button.configuration.title.length > 0) {
        original = button.configuration.title;
    }
    if (!original.length || !STGuideTextNeedsOnline(original)) return;

    NSString *processed = objc_getAssociatedObject(button, STLabelProcessedTextKey);
    if (processed && [processed isEqualToString:original]) return;
    STEnsureOnlineCache();
    objc_setAssociatedObject(button, STLabelProcessedTextKey, original,
                             OBJC_ASSOCIATION_COPY_NONATOMIC);

    NSString *cached = STOnlineCache[original];
    if (cached.length) {
        if (button.configuration) {
            UIButtonConfiguration *replacement = [button.configuration copy];
            replacement.title = cached;
            button.configuration = replacement;
        } else {
            [button setTitle:cached forState:UIControlStateNormal];
        }
        return;
    }
    if ([STOnlinePending containsObject:original]) return;
    [STOnlinePending addObject:original];

    __weak UIButton *weakButton = button;
    [SSLETranslate translate:original completion:^(NSString *translated) {
        [STOnlinePending removeObject:original];
        if (!translated.length || [translated isEqualToString:original]) return;
        STOnlineCache[original] = translated;
        [NSUserDefaults.standardUserDefaults setObject:STOnlineCache
                                                 forKey:@"SSLETranslationCache"];
        UIButton *strongButton = weakButton;
        if (!strongButton) return;
        NSString *current = [strongButton titleForState:UIControlStateNormal];
        if (!current.length) current = [strongButton attributedTitleForState:UIControlStateNormal].string;
        if (![current isEqualToString:original]) return;

        NSAttributedString *currentAttributed = [strongButton attributedTitleForState:UIControlStateNormal];
        if (strongButton.configuration) {
            UIButtonConfiguration *replacement = [strongButton.configuration copy];
            replacement.title = translated;
            strongButton.configuration = replacement;
        } else if (currentAttributed.length > 0) {
            NSDictionary<NSAttributedStringKey, id> *attributes =
                [currentAttributed attributesAtIndex:0 effectiveRange:NULL];
            [strongButton setAttributedTitle:[[NSAttributedString alloc] initWithString:translated
                                                                               attributes:attributes]
                                     forState:UIControlStateNormal];
        } else {
            [strongButton setTitle:translated forState:UIControlStateNormal];
        }
    }];
}

static void STLocalizeButton(UIButton *button) {
    if (!button || !STTranslationReady()) return;
    NSString *normalTitle = [button titleForState:UIControlStateNormal];
    if (!normalTitle.length && button.configuration.title.length > 0) {
        normalTitle = button.configuration.title;
    }
    NSString *processed = objc_getAssociatedObject(button, STLabelProcessedTextKey);
    if (processed && [processed isEqualToString:normalTitle ?: @""]) return;

    const UIControlState states[] = {UIControlStateNormal, UIControlStateSelected,
                                    UIControlStateHighlighted, UIControlStateDisabled};
    for (NSUInteger i = 0; i < sizeof(states) / sizeof(states[0]); ++i) {
        NSString *before = [button titleForState:states[i]];
        NSString *after = STTranslation(before);
        if (after && ![after isEqualToString:before]) {
            [button setTitle:after forState:states[i]];
        }
        NSAttributedString *attributedBefore = [button attributedTitleForState:states[i]];
        if (attributedBefore.length > 0) {
            NSAttributedString *attributedAfter = STTranslatedAttributed(attributedBefore);
            if (attributedAfter != attributedBefore) {
                [button setAttributedTitle:attributedAfter forState:states[i]];
            }
        }
        UIButtonConfiguration *configuration = button.configuration;
        if (configuration) {
            UIButtonConfiguration *replacement = STTranslatedButtonConfiguration(configuration);
            if (replacement != configuration) {
                button.configuration = replacement;
            }
        }
    }
    STQueueOnlineButton(button);
    objc_setAssociatedObject(button, STLabelProcessedTextKey, normalTitle ?: @"",
                             OBJC_ASSOCIATION_COPY_NONATOMIC);
}
static void STLocalizeViewTree(UIView *view) {
    if (!view || view.hidden || view.alpha <= 0.01) return;
    if ([view isKindOfClass:UILabel.class]) {
        STLocalizeLabel((UILabel *)view);
    } else if ([view isKindOfClass:UIButton.class]) {
        STLocalizeButton((UIButton *)view);
    } else if ([view isKindOfClass:UITextView.class]) {
        STQueueOnlineTextView((UITextView *)view);
    }
    for (UIView *child in view.subviews) {
        STLocalizeViewTree(child);
    }
}

static void STLocalizeViewControllerChrome(UIViewController *controller) {
    if (!controller) return;
    UINavigationItem *navigation = controller.navigationItem;
    if (navigation.title) navigation.title = STReplace(navigation.title);
    if (controller.title) controller.title = STReplace(controller.title);
    UITabBarItem *tab = controller.tabBarItem;
    if (tab.title) tab.title = STReplace(tab.title);
}

static void STScanViewControllerTree(UIViewController *controller) {
    if (!controller) return;
    if (controller.isViewLoaded) {
        STLocalizeViewTree(controller.view);
        STLocalizeViewControllerChrome(controller);
    }
    for (UIViewController *child in controller.childViewControllers) {
        STScanViewControllerTree(child);
    }
    UIViewController *presented = controller.presentedViewController;
    if (presented) STScanViewControllerTree(presented);
}

static NSArray<UIWindow *> *STAllWindows(void) {
    NSMutableArray<UIWindow *> *out = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (![out containsObject:window]) [out addObject:window];
        }
    }
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        if (![out containsObject:window]) [out addObject:window];
    }
    #pragma clang diagnostic pop
    return out;
}

static void STLocalizeAccessibility(id element, UIWindow *window, NSMutableSet *seen, int depth) {
    if (!element || depth > 40 || [seen containsObject:element]) return;
    [seen addObject:element];
    NSString *label = nil; CGRect frame = CGRectZero;
    @try { label = [element accessibilityLabel]; frame = [element accessibilityFrame]; } @catch (__unused id e) {}
    NSString *zh = label ? STTranslation([label stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]) : nil;
    if (zh && ![zh isEqualToString:label] && frame.size.width > 1 && frame.size.height > 1) {
        // Find the UILabel at this accessibility frame and rewrite it directly.
        NSMutableArray *stack = [NSMutableArray arrayWithObject:window];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([v isKindOfClass:UILabel.class]) {
                UILabel *lab = (UILabel *)v;
                NSString *txt = lab.text.length ? lab.text : lab.attributedText.string;
                if (txt.length && ![txt isEqualToString:zh]) {
                    CGRect r = [lab convertRect:lab.bounds toView:nil];
                    if (CGRectIntersectsRect(r, frame) &&
                        ([txt isEqualToString:label] || [label containsString:txt] || [txt containsString:label])) {
                        if (lab.attributedText.length && !lab.text.length) {
                            NSMutableAttributedString *as = [lab.attributedText mutableCopy];
                            [as replaceCharactersInRange:NSMakeRange(0, as.length) withString:zh];
                            lab.attributedText = as;
                        } else {
                            lab.text = zh;
                        }
                    }
                }
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    @try {
        NSArray *kids = [element accessibilityElements];
        for (id kid in kids) STLocalizeAccessibility(kid, window, seen, depth + 1);
    } @catch (__unused id e) {}
    if ([element isKindOfClass:UIView.class]) {
        for (UIView *child in [(UIView *)element subviews])
            STLocalizeAccessibility(child, window, seen, depth + 1);
    }
}

static void STLocalizeLayerTree(CALayer *layer, int depth) {
    if (!layer || depth > 60 || layer.hidden || layer.opacity <= 0.01) return;
    if ([layer isKindOfClass:CATextLayer.class]) {
        CATextLayer *textLayer = (CATextLayer *)layer;
        id value = textLayer.string;
        id zh = nil;
        if ([value isKindOfClass:NSString.class]) {
            NSString *t = STTranslation(value);
            if (t && ![t isEqualToString:value]) zh = t;
        } else if ([value isKindOfClass:NSAttributedString.class]) {
            NSAttributedString *t = STTranslatedAttributed(value);
            if (t && ![t.string isEqualToString:((NSAttributedString *)value).string]) zh = t;
        }
        if (zh) {
            STInTextLayerWrite = YES;
            textLayer.string = zh;
            STInTextLayerWrite = NO;
        }
    }
    for (CALayer *child in [layer.sublayers copy]) {
        STLocalizeLayerTree(child, depth + 1);
    }
}

static void STScanVisibleWindows(void) {
    if (!STTranslationReady()) return;
    for (UIWindow *window in STAllWindows()) {
        STScanViewControllerTree(window.rootViewController);
        STLocalizeViewTree(window);
        STLocalizeLayerTree(window.layer, 0);
        STLocalizeAccessibility(window, window, [NSMutableSet set], 0);
    }
}

static dispatch_source_t STVisibilityTimer;

static void STStartVisibilityTimer(void) {
    if (STVisibilityTimer) return;
    STVisibilityTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                              dispatch_get_main_queue());
    uint64_t interval = (uint64_t)(1.5 * NSEC_PER_SEC);
    dispatch_source_set_timer(STVisibilityTimer, dispatch_time(DISPATCH_TIME_NOW, interval),
                              interval, (uint64_t)(0.2 * NSEC_PER_SEC));
    dispatch_source_set_event_handler(STVisibilityTimer, ^{ STScanVisibleWindows(); });
    dispatch_resume(STVisibilityTimer);
}

static void STScheduleInitialScan(void) {
    dispatch_once(&STInitialScanOnce, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            STScanVisibleWindows();
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ STScanVisibleWindows(); });
        });
    });
}
typedef void (*STAwakeMethod)(id, SEL);
static STAwakeMethod STOriginalLabelAwake = NULL;
static void STHookLabelAwake(UILabel *self, SEL command) {
    STOriginalLabelAwake(self, command);
    STLocalizeLabel(self);
}
static STAwakeMethod STOriginalCellAwake = NULL;
static void STHookCellAwake(UITableViewCell *self, SEL command) {
    STOriginalCellAwake(self, command);
    if (STTranslationReady()) STLocalizeViewTree(self.contentView);
}
typedef void (*STControllerAppearanceMethod)(id, SEL, BOOL);
static STControllerAppearanceMethod STOriginalViewWillAppear = NULL;
static STControllerAppearanceMethod STOriginalViewDidAppear = NULL;

static void STHookViewWillAppear(UIViewController *self, SEL command, BOOL animated) {
    STOriginalViewWillAppear(self, command, animated);
    if (!STTranslationReady() || !self.isViewLoaded) return;
    STLocalizeViewTree(self.view);
    STLocalizeViewControllerChrome(self);
}

static void STHookViewDidAppear(UIViewController *self, SEL command, BOOL animated) {
    STOriginalViewDidAppear(self, command, animated);
    if (!STTranslationReady() || !self.isViewLoaded) return;
    STLocalizeViewTree(self.view);
    STLocalizeViewControllerChrome(self);
}

static BOOL STReplaceMethod(Class klass, SEL selector, IMP replacement, IMP *original) {
    Method method = class_getInstanceMethod(klass, selector);
    if (!method) return NO;
    IMP previous = method_getImplementation(method);
    if (!previous || previous == replacement) return NO;
    *original = previous;
    // When the selector is inherited, install a subclass override instead
    // of modifying the superclass implementation for every UIKit descendant.
    if (!class_addMethod(klass, selector, replacement, method_getTypeEncoding(method))) {
        method_setImplementation(method, replacement);
    }
    return YES;
}

typedef BOOL (*STClassicLaunchMethod)(id, SEL, NSUInteger);
static STClassicLaunchMethod STOriginalClassicLaunch = NULL;

// LC's Release entry point, LiveContainerMainC, reads this one-shot file
// before it loads LiveContainerShared.framework or applies Guest tweak policy.
// Never change SideStoreApp.framework, the Guest plist, or TweakLoader itself.
static BOOL STQueueSideStorePreload(void) {
    const char *homeC = getenv("LC_HOME_PATH");
    if (!homeC || !homeC[0]) return NO;
    NSString *home = [[NSString stringWithUTF8String:homeC] stringByResolvingSymlinksInPath];
    Dl_info image = {0};
    if (!dladdr((const void *)&STBootstrap, &image) || !image.dli_fname) return NO;
    NSString *library = [[[NSString stringWithUTF8String:image.dli_fname]
                          stringByStandardizingPath] stringByResolvingSymlinksInPath];
    NSString *trustedRoot = [[[home stringByAppendingPathComponent:@"Documents/Tweaks"]
                             stringByResolvingSymlinksInPath] stringByAppendingString:@"/"];
    if (!library || ![library hasPrefix:trustedRoot] ||
        ![library.pathExtension isEqualToString:@"dylib"] ||
        [library rangeOfString:@"\n"].location != NSNotFound ||
        [library rangeOfString:@"\r"].location != NSNotFound) return NO;
    struct stat st;
    if (lstat(library.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)) return NO;

    NSString *file = [home stringByAppendingPathComponent:@"Library/preloadLibraries.txt"];
    BOOL exists = [NSFileManager.defaultManager fileExistsAtPath:file];
    NSData *previousData = [NSData dataWithContentsOfFile:file];
    if (exists && !previousData) return NO;
    NSString *previous = previousData.length ?
        [[NSString alloc] initWithData:previousData encoding:NSUTF8StringEncoding] : @"";
    if (!previous) return NO;
    // Preserve pre-existing entries, including iOS 26+ MetalANGLE preloads.
    if ([[previous componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]
         containsObject:library]) return YES;
    NSMutableString *next = [previous mutableCopy];
    if (next.length && ![next hasSuffix:@"\n"]) [next appendString:@"\n"];
    [next appendFormat:@"%@\n", library];
    NSData *data = [next dataUsingEncoding:NSUTF8StringEncoding];
    return [data writeToFile:file options:NSDataWritingAtomic error:nil];
}

static BOOL STHookClassicLaunch(id self, SEL command, NSUInteger classicMode) {
    // LC sets this token immediately before restarting into built-in SideStore.
    if ([[NSUserDefaults.standardUserDefaults stringForKey:@"selected"]
         isEqualToString:@"builtinSideStore"]) {
        BOOL queued = STQueueSideStorePreload();
        NSLog(@"[SideStoreTranslator] Built-in SideStore preload queued=%d", queued);
    }
    return STOriginalClassicLaunch(self, command, classicMode);
}

static void STInstallHostLaunchHook(void) {
    SEL infoSel = NSSelectorFromString(@"guestAppInfo");
    SEL sideSel = NSSelectorFromString(@"isSideStore");
    if (![NSUserDefaults respondsToSelector:infoSel] ||
        ![NSUserDefaults respondsToSelector:sideSel]) return;
    id guest = ((id (*)(id, SEL))objc_msgSend)(NSUserDefaults.class, infoSel);
    BOOL sideStore = ((BOOL (*)(id, SEL))objc_msgSend)(NSUserDefaults.class, sideSel);
    if (guest || sideStore) return;
    Class utils = NSClassFromString(@"LCSharedUtils");
    if (!utils) return;
    if (STReplaceMethod(object_getClass(utils),
                        @selector(launchToGuestAppWithClassicMode:),
                        (IMP)STHookClassicLaunch, (IMP *)&STOriginalClassicLaunch)) {
        NSLog(@"[SideStoreTranslator] LC classic launch hook ready.");
    }
}
__attribute__((constructor))
static void STBootstrap(void) {
    // LC may load this dylib in its own host UI before SideStore starts.
    // Install hooks once, even in LC host mode; each hook checks isSideStore
    // at call time and is a no-op for LC UI and unrelated guest applications.
    // This constructor also runs *before* LiveContainerShared is loaded when
    // main.c preloads the dylib. Do not require isSideStore to exist yet.
    STPreloadedBeforeLC = ![NSUserDefaults respondsToSelector:NSSelectorFromString(@"isSideStore")];
    STPurgeDiagnosticCache();
    if (!STReplaceMethod(NSBundle.class, @selector(localizedStringForKey:value:table:),
                         (IMP)STHookLocalized, (IMP *)&STOriginalLocalized)) {
        NSLog(@"[SideStoreTranslator] Unable to install NSBundle localization hook.");
        return;
    }
    // Storyboard labels and UI elements that do not call NSLocalizedString.
    // Match only exact keys from our controlled dictionary. No string scanning,
    // no user-input fields, no editing of installed apps or signing data.
    STReplaceMethod(UILabel.class, @selector(setText:),
                    (IMP)STHookLabel, (IMP *)&STOriginalLabel);
    STReplaceMethod(UILabel.class, @selector(setAttributedText:),
                    (IMP)STHookLabelAttributed, (IMP *)&STOriginalLabelAttributed);
    STReplaceMethod(UIButton.class, @selector(setTitle:forState:),
                    (IMP)STHookButton, (IMP *)&STOriginalButton);
    STReplaceMethod(UIButton.class, @selector(setAttributedTitle:forState:),
                    (IMP)STHookButtonAttributed, (IMP *)&STOriginalButtonAttributed);
    STReplaceMethod(UIButton.class, @selector(setConfiguration:),
                    (IMP)STHookButtonConfiguration, (IMP *)&STOriginalButtonConfiguration);
    STReplaceMethod(UIBarButtonItem.class, @selector(setTitle:),
                    (IMP)STHookBarItem, (IMP *)&STOriginalBarItem);
    STReplaceMethod(object_getClass(UIAlertAction.class),
                    @selector(actionWithTitle:style:handler:),
                    (IMP)STHookAlertActionInit, (IMP *)&STOriginalAlertActionInit);
    STReplaceMethod(UINavigationItem.class, @selector(setTitle:),
                    (IMP)STHookNavigationItem, (IMP *)&STOriginalNavigationItem);
    STReplaceMethod(UISegmentedControl.class, @selector(setTitle:forSegmentAtIndex:),
                    (IMP)STHookSegment, (IMP *)&STOriginalSegment);
    STReplaceMethod(CATextLayer.class, @selector(setString:),
                    (IMP)STHookTextLayer, (IMP *)&STOriginalTextLayer);
    BOOL labelNibHook = STReplaceMethod(UILabel.class, @selector(awakeFromNib),
                                      (IMP)STHookLabelAwake, (IMP *)&STOriginalLabelAwake);
    BOOL cellNibHook = STReplaceMethod(UITableViewCell.class, @selector(awakeFromNib),
                                     (IMP)STHookCellAwake, (IMP *)&STOriginalCellAwake);
    BOOL appearanceHook = STReplaceMethod(UIViewController.class, @selector(viewWillAppear:),
                                        (IMP)STHookViewWillAppear,
                                        (IMP *)&STOriginalViewWillAppear);
    BOOL didAppearHook = STReplaceMethod(UIViewController.class, @selector(viewDidAppear:),
                    (IMP)STHookViewDidAppear,
                    (IMP *)&STOriginalViewDidAppear);
    STInstallHostLaunchHook();
    // Deliberately NOT armed here: CoreText slot rebinding and the
    // NSAttributedString init hooks are host-unsafe (st227 crashed
    // LiveContainer at launch). They install from STTranslationReady on
    // first confirmed SideStore-guest entry via STInstallGuestOnlyHooks.
    [NSURLProtocol registerClass:STGuideProtocol.class];
    NSLog(@"[SideStoreTranslator] Hooks armed; earlyPreload=%d storyboard(label=%d cell=%d appearance=%d didAppear=%d guideProtocol=yes)",
          STPreloadedBeforeLC, labelNibHook, cellNibHook, appearanceHook, didAppearHook);
}
