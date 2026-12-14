#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>
#import <spawn.h>
#import <sys/wait.h>
#import <substrate.h>

#define ACC_PREFS_PATH @"/var/mobile/Library/Preferences/com.sebas.accentcolor.plist"
#define ACC_NOTIFY_NAME "com.sebas.accentcolor.prefnoti"
#define ACC_OVERLAY_TAG 0xACCE55
#define ACC_DEFAULT_HEX @"5AC8FA"

#define ACC_ACCESSIBILITY_DOMAIN CFSTR("com.apple.Accessibility")

/*
 * Private SpringBoard classes from iOS 7.1. We only declare what we use.
 */
@interface _UIBackdropView : UIView
@end

@interface SBControlCenterContentContainerView : UIView
@property (nonatomic, retain) _UIBackdropView *backdropView;
@property (nonatomic, retain) UIView *contentView;
@end

@interface SBNotificationCenterViewController : UIViewController
@property (nonatomic, readonly) _UIBackdropView *backdropView;
@end

@interface SBHUDView : UIView
@end

@interface SBDockView : UIView
@end

@interface SBFolderView : UIView
@end

@interface SBFolderIconImageView : UIView
@end


/* Declared locally: the pane controller lives in the Settings process. */
@interface PSListController : UIViewController
@end

typedef NS_ENUM(NSInteger, ACCSurface) {
    ACCSurfaceControlCenter,
    ACCSurfaceNotificationCenter,
    ACCSurfaceVolumeHUD,
    ACCSurfaceDock,
    ACCSurfaceFolder,
};

static BOOL gEnabled = YES;
static BOOL gApplyControlCenter = YES;
static BOOL gApplyNotificationCenter = YES;
static BOOL gApplyVolumeHUD = YES;
static BOOL gApplyDock = YES;
static BOOL gApplyFolders = YES;
static BOOL gLegibility = YES;
static BOOL gSameColorForAll = YES;
static CGFloat gOpacity = 0.8f;

/* Global (also used as fallback). */
static UIColor *gAccentColor = nil;
static BOOL gUseGradient = NO;
static NSString *gGradientSpec = nil;

/* Per-surface overrides when SameColorForAll is off. */
static UIColor *gCCColor = nil;
static BOOL gCCUseGradient = NO;
static NSString *gCCGradientSpec = nil;
static UIColor *gNCColor = nil;
static BOOL gNCUseGradient = NO;
static NSString *gNCGradientSpec = nil;
static UIColor *gDockColor = nil;
static BOOL gDockUseGradient = NO;
static NSString *gDockGradientSpec = nil;
static UIColor *gFolderColor = nil;
static BOOL gFolderUseGradient = NO;
static NSString *gFolderGradientSpec = nil;

/* Cached effective colors for label contrast decisions. */
static UIColor *gEffectiveDockColor = nil;
static UIColor *gEffectiveHUDColor = nil;
static UIColor *gEffectiveCCColor = nil;
static UIColor *gEffectiveNCColor = nil;

static Class gVolumeHUDClass = Nil;
static CFAbsoluteTime gLastPrefsLoad = 0.0;

#pragma mark - Color parsing

static UIColor *ACCColorFromHex(NSString *hex) {
    if (![hex isKindOfClass:[NSString class]]) return nil;

    NSString *string = [hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([string hasPrefix:@"#"]) {
        string = [string substringFromIndex:1];
    } else if ([string hasPrefix:@"0x"] || [string hasPrefix:@"0X"]) {
        string = [string substringFromIndex:2];
    }

    if (string.length == 3) {
        unichar r = [string characterAtIndex:0];
        unichar g = [string characterAtIndex:1];
        unichar b = [string characterAtIndex:2];
        string = [NSString stringWithFormat:@"%C%C%C%C%C%C", r, r, g, g, b, b];
    }

    if (string.length != 6) return nil;

    unsigned int value = 0;
    NSScanner *scanner = [NSScanner scannerWithString:string];
    if (![scanner scanHexInt:&value] || !scanner.isAtEnd) return nil;

    return [UIColor colorWithRed:((value >> 16) & 0xFF) / 255.0f
                           green:((value >> 8) & 0xFF) / 255.0f
                            blue:(value & 0xFF) / 255.0f
                           alpha:1.0f];
}

static CGFloat ACCColorLuminance(UIColor *color) {
    CGFloat r = 0.5f, g = 0.5f, b = 0.5f, a = 1.0f;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat white = 0.5f;
        if ([color getWhite:&white alpha:&a]) return white;
        return 0.5f;
    }
    return 0.2126f * r + 0.7152f * g + 0.0722f * b;
}

static UIColor *ACCDarkenedColor(UIColor *color, CGFloat amount) {
    CGFloat r = 0.0f, g = 0.0f, b = 0.0f, a = 1.0f;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat white = 0.0f;
        if ([color getWhite:&white alpha:&a]) {
            CGFloat factor = 1.0f - ((amount < 0.0f) ? 0.0f : ((amount > 0.85f) ? 0.85f : amount));
            return [UIColor colorWithWhite:white * factor alpha:a];
        }
        return color;
    }
    if (amount < 0.0f) amount = 0.0f;
    if (amount > 0.85f) amount = 0.85f;
    CGFloat factor = 1.0f - amount;
    return [UIColor colorWithRed:r * factor green:g * factor blue:b * factor alpha:a];
}

static BOOL ACCColorIsLight(UIColor *color) {
    return ACCColorLuminance(color) > 0.58f;
}

static UIColor *ACCReadableTextColor(UIColor *background) {
    /* On dark tints use white text; on light tints use black text. */
    return ACCColorIsLight(background) ? [UIColor colorWithWhite:0.08f alpha:1.0f] : [UIColor whiteColor];
}

/* "GRAD:AABBCC-DDEEFF;v" -> both colors. The prefix used to be left in the
 * first HEX, which made every gradient parse fail and left clear overlays. */
static void ACCParseGradientSpec(NSString *spec, UIColor **outA, UIColor **outB, BOOL *outVertical) {
    if (outA) *outA = nil;
    if (outB) *outB = nil;
    if (outVertical) *outVertical = YES;
    if (![spec isKindOfClass:[NSString class]]) return;

    NSString *body = spec;
    if ([body hasPrefix:@"GRADIENT:"]) {
        body = [body substringFromIndex:9];
    } else if ([body hasPrefix:@"GRAD:"]) {
        body = [body substringFromIndex:5];
    }

    NSArray *parts = [body componentsSeparatedByString:@";"];
    NSString *colorsPart = parts[0];
    NSString *dirPart = parts.count > 1 ? [parts[1] lowercaseString] : @"v";
    NSArray *hexes = [colorsPart componentsSeparatedByString:@"-"];
    if (hexes.count < 2) return;

    UIColor *a = ACCColorFromHex(hexes[0]);
    UIColor *b = ACCColorFromHex(hexes[1]);
    if (!a || !b) return;
    if (outA) *outA = a;
    if (outB) *outB = b;
    if (outVertical) *outVertical = ![dirPart isEqualToString:@"h"];
}

/* Stronger for the small volume HUD, gentler elsewhere. */
static CGFloat ACCLegibilityAmount(ACCSurface surface, CGFloat luminance) {
    if (!gLegibility) return 0.0f;
    CGFloat amount = 0.0f;
    switch (surface) {
        case ACCSurfaceVolumeHUD:
            amount = 0.38f + 0.34f * luminance;
            break;
        case ACCSurfaceNotificationCenter:
            amount = 0.14f + 0.24f * luminance;
            break;
        case ACCSurfaceFolder:
            amount = 0.08f + 0.18f * luminance;
            break;
        case ACCSurfaceDock:
            amount = 0.06f + 0.14f * luminance;
            break;
        case ACCSurfaceControlCenter:
        default:
            amount = 0.0f;
            break;
    }
    if (amount < 0.0f) amount = 0.0f;
    if (amount > 0.78f) amount = 0.78f;
    return amount;
}

static BOOL ACCIsGradientSpec(NSString *spec) {
    return [spec isKindOfClass:[NSString class]] &&
        ([spec hasPrefix:@"GRAD:"] || [spec hasPrefix:@"GRADIENT:"]);
}

/* Parse a pref value. No ObjC objects in structs (unsafe under ARC). */
static NSString *ACCGradientSpecFromPref(NSString *pref) {
    if (!ACCIsGradientSpec(pref)) return nil;
    UIColor *ga = nil, *gb = nil;
    BOOL gv = YES;
    ACCParseGradientSpec(pref, &ga, &gb, &gv);
    if (ga && gb) return [pref copy];
    return nil;
}

static UIColor *ACCColorFromPref(NSString *pref) {
    if (![pref isKindOfClass:[NSString class]] || pref.length == 0) return nil;
    if (ACCIsGradientSpec(pref)) {
        UIColor *ga = nil, *gb = nil;
        BOOL gv = YES;
        ACCParseGradientSpec(pref, &ga, &gb, &gv);
        return ga; /* gradient base; nil when invalid */
    }
    return ACCColorFromHex(pref);
}

static void ACCColorForSurface(ACCSurface surface, UIColor *__strong *outColor, BOOL *outGradient, NSString *__strong *outSpec) {
    UIColor *color = gAccentColor;
    BOOL grad = gUseGradient;
    NSString *spec = gGradientSpec;

    if (!gSameColorForAll) {
        switch (surface) {
            case ACCSurfaceControlCenter:
                if (gCCColor) { color = gCCColor; grad = gCCUseGradient; spec = gCCGradientSpec; }
                break;
            case ACCSurfaceNotificationCenter:
                if (gNCColor) { color = gNCColor; grad = gNCUseGradient; spec = gNCGradientSpec; }
                break;
            case ACCSurfaceDock:
                if (gDockColor) { color = gDockColor; grad = gDockUseGradient; spec = gDockGradientSpec; }
                break;
            case ACCSurfaceVolumeHUD:
            case ACCSurfaceFolder:
            default:
                break;
        }
    }

    if (outColor) *outColor = color;
    if (outGradient) *outGradient = grad && spec.length > 0;
    if (outSpec) *outSpec = spec;
}

static UIColor *ACCTintForSurface(ACCSurface surface) {
    UIColor *color = nil;
    ACCColorForSurface(surface, &color, NULL, NULL);
    if (!color) return color;
    return ACCDarkenedColor(color, ACCLegibilityAmount(surface, ACCColorLuminance(color)));
}

/* A translucent HUD stays too bright under white text even after darkening,
 * so legibility makes the HUD tint fully opaque. */
static CGFloat ACCAlphaForSurface(ACCSurface surface) {
    if (gLegibility && surface == ACCSurfaceVolumeHUD) return 1.0f;
    return gOpacity;
}

#pragma mark - Preferences

static BOOL ACCBoolFromPrefs(NSDictionary *prefs, NSString *key, BOOL fallback) {
    id value = [prefs objectForKey:key];
    return value ? [value boolValue] : fallback;
}

static BOOL gReduceTransparencyPrefLoaded = NO;
static BOOL gReduceTransparencyPrefValue = NO;

/* Only apply on explicit user pref changes (never on SpringBoard startup).
 * Applying during boot caused a safe-mode loop. */
static void ACCApplyReduceTransparencyPref(NSDictionary *prefs) {
    @try {
        id value = [prefs objectForKey:@"SystemReduceTransparency"];
        if (!value) return; /* never override the user's system setting unless asked */
        BOOL enabled = [value boolValue];
        if (gReduceTransparencyPrefLoaded && gReduceTransparencyPrefValue == enabled) return;
        gReduceTransparencyPrefLoaded = YES;
        gReduceTransparencyPrefValue = enabled;
        CFPreferencesSetAppValue(CFSTR("EnhancedBackgroundContrastEnabled"), enabled ? kCFBooleanTrue : kCFBooleanFalse, ACC_ACCESSIBILITY_DOMAIN);
        CFPreferencesAppSynchronize(ACC_ACCESSIBILITY_DOMAIN);
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                            CFSTR("com.apple.accessibility.EnhanceBackgroundContrastChanged"),
                                            NULL, NULL, YES);
    } @catch (__unused id e) {}
}

static void ACCLoadPrefs(void) {
    @try {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:ACC_PREFS_PATH];
    if (![prefs isKindOfClass:[NSDictionary class]]) prefs = nil;

    gEnabled = ACCBoolFromPrefs(prefs, @"Enabled", YES);
    gApplyControlCenter = ACCBoolFromPrefs(prefs, @"ApplyControlCenter", YES);
    gApplyNotificationCenter = ACCBoolFromPrefs(prefs, @"ApplyNotificationCenter", YES);
    gApplyVolumeHUD = ACCBoolFromPrefs(prefs, @"ApplyVolumeHUD", YES);
    gApplyDock = ACCBoolFromPrefs(prefs, @"ApplyDock", YES);
    gApplyFolders = ACCBoolFromPrefs(prefs, @"ApplyFolders", YES);
    gLegibility = ACCBoolFromPrefs(prefs, @"Legibility", YES);
    gSameColorForAll = ACCBoolFromPrefs(prefs, @"SameColorForAll", YES);

    id opacityValue = [prefs objectForKey:@"Opacity"];
    if (opacityValue) {
        CGFloat opacity = [opacityValue floatValue];
        if (opacity < 0.0f) opacity = 0.0f;
        if (opacity > 1.0f) opacity = 1.0f;
        gOpacity = opacity;
    } else {
        gOpacity = 0.8f;
    }

    NSString *hexPref = [prefs objectForKey:@"HexColor"];
    if (![hexPref isKindOfClass:[NSString class]] || hexPref.length == 0) {
        hexPref = ACC_DEFAULT_HEX;
    }

    gGradientSpec = ACCGradientSpecFromPref(hexPref);
    gUseGradient = (gGradientSpec != nil);
    gAccentColor = ACCColorFromPref(hexPref);
    if (!gAccentColor) {
        gAccentColor = ACCColorFromHex(ACC_DEFAULT_HEX);
        gUseGradient = NO;
        gGradientSpec = nil;
    }

    /* Per-surface values fall back to the global one. */
    NSString *ccPref = [prefs objectForKey:@"HexColorCC"];
    NSString *ncPref = [prefs objectForKey:@"HexColorNC"];
    NSString *dockPref = [prefs objectForKey:@"HexColorDock"];
    NSString *folderPref = [prefs objectForKey:@"HexColorFolder"];
    if (![ccPref isKindOfClass:[NSString class]] || ccPref.length == 0) ccPref = hexPref;
    if (![ncPref isKindOfClass:[NSString class]] || ncPref.length == 0) ncPref = hexPref;
    if (![dockPref isKindOfClass:[NSString class]] || dockPref.length == 0) dockPref = hexPref;
    if (![folderPref isKindOfClass:[NSString class]] || folderPref.length == 0) folderPref = hexPref;

    gCCGradientSpec = ACCGradientSpecFromPref(ccPref);
    gCCUseGradient = (gCCGradientSpec != nil);
    gCCColor = ACCColorFromPref(ccPref);
    gNCGradientSpec = ACCGradientSpecFromPref(ncPref);
    gNCUseGradient = (gNCGradientSpec != nil);
    gNCColor = ACCColorFromPref(ncPref);
    gDockGradientSpec = ACCGradientSpecFromPref(dockPref);
    gDockUseGradient = (gDockGradientSpec != nil);
    gDockColor = ACCColorFromPref(dockPref);
    gFolderGradientSpec = ACCGradientSpecFromPref(folderPref);
    gFolderUseGradient = (gFolderGradientSpec != nil);
    gFolderColor = ACCColorFromPref(folderPref);

    if (!gCCColor) { gCCColor = gAccentColor; gCCUseGradient = gUseGradient; gCCGradientSpec = gGradientSpec; }
    if (!gNCColor) { gNCColor = gAccentColor; gNCUseGradient = gUseGradient; gNCGradientSpec = gGradientSpec; }
    if (!gDockColor) { gDockColor = gAccentColor; gDockUseGradient = gUseGradient; gDockGradientSpec = gGradientSpec; }
    if (!gFolderColor) { gFolderColor = gAccentColor; gFolderUseGradient = gUseGradient; gFolderGradientSpec = gGradientSpec; }

    /* Cache effective colors for label contrast. */
    gEffectiveHUDColor = ACCTintForSurface(ACCSurfaceVolumeHUD) ?: gAccentColor;
    gEffectiveDockColor = ACCTintForSurface(ACCSurfaceDock) ?: gAccentColor;
    gEffectiveCCColor = ACCTintForSurface(ACCSurfaceControlCenter) ?: gAccentColor;
    gEffectiveNCColor = ACCTintForSurface(ACCSurfaceNotificationCenter) ?: gAccentColor;

    /* Do NOT apply Reduce Transparency here: it can trigger a boot loop. */

    gLastPrefsLoad = CFAbsoluteTimeGetCurrent();
    } @catch (__unused id e) {
        /* Never crash SpringBoard over prefs parsing. */
        if (!gAccentColor) gAccentColor = ACCColorFromHex(ACC_DEFAULT_HEX);
        gLastPrefsLoad = CFAbsoluteTimeGetCurrent();
    }
}

static void ACCRefreshPrefsIfNeeded(void) {
    if (CFAbsoluteTimeGetCurrent() - gLastPrefsLoad > 0.5) {
        ACCLoadPrefs();
    }
}

static void ACCApplyControlCenter(SBControlCenterContentContainerView *containerView);
static void ACCApplyVolumeHUD(SBHUDView *hudView);
static void ACCApplyDock(SBDockView *dockView);
static void ACCApplyFolder(SBFolderView *folderView);
static void ACCApplyFolderIcon(SBFolderIconImageView *iconView);
static void ACCApplyReadableLabels(UIView *root, UIColor *background);

/* Re-tints already visible surfaces (mainly the Dock and open folders) so a
 * change in Settings is reflected without a respring. */
static void ACCRefreshVisibleSurfaces(void) {
    @try {
    Class dockClass = NSClassFromString(@"SBDockView");
    Class folderClass = NSClassFromString(@"SBFolderView");
    Class folderIconClass = NSClassFromString(@"SBFolderIconImageView");
    Class hudClass = NSClassFromString(@"SBHUDView");
    Class controlCenterClass = NSClassFromString(@"SBControlCenterContentContainerView");

    NSMutableArray *stack = [NSMutableArray array];
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return;
    for (UIWindow *window in [app windows]) {
        if (window) [stack addObject:window];
    }

    NSUInteger visited = 0;
    while (stack.count > 0 && visited < 1200) {
        UIView *view = [stack lastObject];
        [stack removeLastObject];
        visited++;

        /* Force a layout pass first: the hooked layoutSubviews rebuilds the
         * background views, then we tint the final hierarchy. */
        if (dockClass && [view isKindOfClass:dockClass]) {
            [view setNeedsLayout];
            [view layoutIfNeeded];
            ACCApplyDock((SBDockView *)view);
        } else if (folderClass && [view isKindOfClass:folderClass]) {
            [view setNeedsLayout];
            [view layoutIfNeeded];
            ACCApplyFolder((SBFolderView *)view);
        } else if (folderIconClass && [view isKindOfClass:folderIconClass]) {
            [view setNeedsLayout];
            [view layoutIfNeeded];
            ACCApplyFolderIcon((SBFolderIconImageView *)view);
        } else if (hudClass && [view isKindOfClass:hudClass]) {
            [view setNeedsLayout];
            [view layoutIfNeeded];
            ACCApplyVolumeHUD((SBHUDView *)view);
        } else if (controlCenterClass && [view isKindOfClass:controlCenterClass]) {
            [view setNeedsLayout];
            [view layoutIfNeeded];
            ACCApplyControlCenter((SBControlCenterContentContainerView *)view);
        }

        [stack addObjectsFromArray:view.subviews];
    }
    } @catch (__unused id e) {}
}

static void ACCPrefsChanged(CFNotificationCenterRef center,
                            void *observer,
                            CFStringRef name,
                            const void *object,
                            CFDictionaryRef userInfo) {
    ACCLoadPrefs();
    /* Apply the system Reduce Transparency toggle only on explicit changes. */
    @try {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:ACC_PREFS_PATH];
        if ([prefs isKindOfClass:[NSDictionary class]]) ACCApplyReduceTransparencyPref(prefs);
    } @catch (__unused id e) {}

    static BOOL refreshScheduled = NO;
    if (refreshScheduled) return;
    refreshScheduled = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        refreshScheduled = NO;
        ACCRefreshVisibleSurfaces();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            ACCRefreshVisibleSurfaces();
        });
    });
}

#pragma mark - Runtime helpers

/* MSHookIvar dereferences without checking, so look the ivar up first. */
static id ACCGetIvar(id object, const char *name) {
    if (!object) return nil;
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    if (!ivar) return nil;
    void *pointer = (char *)(__bridge void *)object + ivar_getOffset(ivar);
    __unsafe_unretained id value = *(__unsafe_unretained id *)pointer;
    return value;
}

/* A view can exist but be hidden (for example a blur replaced by an opaque
 * background when Reduce Transparency is on). */
static BOOL ACCViewIsShown(UIView *view) {
    return view != nil && view.superview != nil && !view.hidden && view.alpha > 0.02f;
}

static UIView *ACCFindSubviewOfClass(UIView *view, Class cls, NSUInteger depth) {
    if (!view || !cls || depth == 0) return nil;
    for (UIView *subview in view.subviews) {
        if ([subview isKindOfClass:cls]) return subview;
        UIView *found = ACCFindSubviewOfClass(subview, cls, depth - 1);
        if (found) return found;
    }
    return nil;
}

/*
 * The rounded shape is sometimes drawn by a child layer instead of the view
 * itself (Dock and folder backgrounds). Take the biggest corner radius we can
 * find nearby so the tint matches the blur underneath.
 */
static CGFloat ACCEffectiveRadius(UIView *view, CGFloat fallback, NSUInteger depth) {
    if (!view) return fallback;
    CGFloat radius = view.layer.cornerRadius;
    if (radius > fallback) fallback = radius;
    if (depth == 0) return fallback;
    for (UIView *subview in view.subviews) {
        fallback = ACCEffectiveRadius(subview, fallback, depth - 1);
    }
    return fallback;
}

#pragma mark - Overlay

/* Direct child lookup: viewWithTag: recurses, which would confuse containers. */
static UIView *ACCOverlayIn(UIView *view) {
    if (!view) return nil;
    for (UIView *subview in view.subviews) {
        if (subview.tag == ACC_OVERLAY_TAG) return subview;
    }
    return nil;
}

static void ACCRemoveOverlayFrom(UIView *view) {
    UIView *overlay = ACCOverlayIn(view);
    if (overlay) [overlay removeFromSuperview];
}

static void ACCRemoveOverlaysExcept(UIView *keep, UIView *a, UIView *b, UIView *c, UIView *d) {
    UIView *views[4] = {a, b, c, d};
    for (int i = 0; i < 4; i++) {
        UIView *view = views[i];
        if (view && view != keep) ACCRemoveOverlayFrom(view);
    }
}

static UIView *ACCMakeSolidOverlay(void) {
    UIView *overlay = [[UIView alloc] init];
    overlay.tag = ACC_OVERLAY_TAG;
    overlay.userInteractionEnabled = NO;
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    return overlay;
}

/* One place for both solid and gradient tints: no transparent overlay is ever
 * left behind, and legibility is applied to gradients too. */
static void ACCApplyTintToOverlay(UIView *overlayView, CGRect bounds, CGFloat radius, ACCSurface surface) {
    if (!overlayView) return;

    UIColor *baseColor = nil;
    BOOL useGradient = NO;
    NSString *spec = nil;
    ACCColorForSurface(surface, &baseColor, &useGradient, &spec);
    if (!baseColor) baseColor = gAccentColor ?: ACCColorFromHex(ACC_DEFAULT_HEX);

    CAGradientLayer *grad = nil;
    UIColor *ca = nil, *cb = nil;
    BOOL vertical = YES;

    if (useGradient && spec) {
        ACCParseGradientSpec(spec, &ca, &cb, &vertical);
        if (!ca || !cb) ca = nil;
    }

    if (ca && cb) {
        CGFloat amount = ACCLegibilityAmount(surface,
            (ACCColorLuminance(ca) + ACCColorLuminance(cb)) / 2.0f);
        ca = ACCDarkenedColor(ca, amount);
        cb = ACCDarkenedColor(cb, amount);

        for (CALayer *layer in [overlayView.layer.sublayers copy]) {
            if ([layer.name isEqualToString:@"ACGradient"]) [layer removeFromSuperlayer];
        }
        grad = [CAGradientLayer layer];
        grad.name = @"ACGradient";
        [overlayView.layer insertSublayer:grad atIndex:0];
        grad.frame = CGRectMake(0, 0, bounds.size.width, bounds.size.height);
        grad.colors = @[ (id)ca.CGColor, (id)cb.CGColor ];
        grad.startPoint = CGPointMake(0, 0);
        grad.endPoint = vertical ? CGPointMake(0, 1) : CGPointMake(1, 0);
        grad.cornerRadius = radius;
        grad.masksToBounds = (radius > 0.0f);
        overlayView.backgroundColor = [UIColor clearColor];
    } else {
        for (CALayer *layer in [overlayView.layer.sublayers copy]) {
            if ([layer.name isEqualToString:@"ACGradient"]) [layer removeFromSuperlayer];
        }
        UIColor *solid = ACCDarkenedColor(baseColor, ACCLegibilityAmount(surface, ACCColorLuminance(baseColor)));
        overlayView.backgroundColor = solid ?: ACCColorFromHex(ACC_DEFAULT_HEX);
    }

    overlayView.layer.cornerRadius = radius;
    overlayView.layer.masksToBounds = (radius > 0.0f);
}

/*
 * Blurred surfaces: the tint goes inside the _UIBackdropView (so its masks and
 * rounded corners clip the color). If the surface content is a child of the
 * backdrop the overlay stays below it; if content is a sibling the overlay is
 * placed in the parent, right above the backdrop and below the content.
 */
static void ACCApplyBlurSurface(UIView *backdrop, UIView *content, UIView *coverSibling,
                                ACCSurface surface, UIView *extraA, UIView *extraB) {
    if (!ACCViewIsShown(backdrop)) return;

    UIView *parent = backdrop.superview;
    UIView *container = backdrop;
    BOOL overlayInParent = NO;
    BOOL belowContent = NO;

    if (content && content.superview == backdrop) {
        container = backdrop;
        belowContent = YES;
    } else if (parent && content && content.superview == parent) {
        container = parent;
        overlayInParent = YES;
        belowContent = YES;
    }

    ACCRemoveOverlaysExcept(container, parent, backdrop, extraA, extraB);

    UIView *overlay = ACCOverlayIn(container);
    if (!overlay) overlay = ACCMakeSolidOverlay();

    overlay.alpha = ACCAlphaForSurface(surface);

    if (overlayInParent) {
        overlay.frame = backdrop.frame;
        CGFloat r = backdrop.layer.cornerRadius;
        ACCApplyTintToOverlay(overlay, overlay.bounds, r, surface);
        if (overlay.superview != container) [container addSubview:overlay];
        if (belowContent && content) {
            [container insertSubview:overlay belowSubview:content];
        } else if (coverSibling && coverSibling.superview == container && coverSibling != backdrop) {
            [container insertSubview:overlay aboveSubview:coverSibling];
        } else {
            [container insertSubview:overlay aboveSubview:backdrop];
        }
    } else {
        overlay.frame = backdrop.bounds;
        CGFloat r = backdrop.layer.cornerRadius;
        ACCApplyTintToOverlay(overlay, overlay.bounds, r, surface);
        if (overlay.superview != container) [container addSubview:overlay];
        if (belowContent && content) {
            [container insertSubview:overlay belowSubview:content];
        } else {
            [container bringSubviewToFront:overlay];
        }
    }
}

/*
 * Opaque/plain surfaces (Reduce Transparency, Dock and folders): the tint is
 * added as a subview. atFront == YES for pure background views (their own
 * blur renderer is made of subviews); atFront == NO when the view also holds
 * content that must stay visible.
 */
static void ACCFillView(UIView *view, ACCSurface surface, CGFloat radiusOverride, BOOL atFront) {
    if (!view) return;

    UIView *overlay = ACCOverlayIn(view);
    if (!overlay) {
        overlay = ACCMakeSolidOverlay();
        if (atFront) {
            [view addSubview:overlay];
        } else {
            [view insertSubview:overlay atIndex:0];
        }
    } else if (overlay.superview != view) {
        if (atFront) {
            [view addSubview:overlay];
        } else {
            [view insertSubview:overlay atIndex:0];
        }
    } else if (atFront) {
        [view bringSubviewToFront:overlay];
    } else {
        [view insertSubview:overlay atIndex:0];
    }

    CGFloat radius = radiusOverride;
    if (radius < 0.0f) radius = ACCEffectiveRadius(view, 0.0f, 2);
    if (radius < 0.0f) radius = 0.0f;

    overlay.frame = view.bounds;
    overlay.alpha = ACCAlphaForSurface(surface);
    ACCApplyTintToOverlay(overlay, overlay.bounds, radius, surface);
}

#pragma mark - Surfaces

static BOOL ACCSurfaceEnabled(ACCSurface surface) {
    UIColor *color = nil;
    ACCColorForSurface(surface, &color, NULL, NULL);
    if (!gEnabled || !color || gOpacity <= 0.001f) return NO;
    switch (surface) {
        case ACCSurfaceControlCenter: return gApplyControlCenter;
        case ACCSurfaceNotificationCenter: return gApplyNotificationCenter;
        case ACCSurfaceVolumeHUD: return gApplyVolumeHUD;
        case ACCSurfaceDock: return gApplyDock;
        case ACCSurfaceFolder: return gApplyFolders;
    }
    return NO;
}

static void ACCApplyControlCenter(SBControlCenterContentContainerView *containerView) {
    ACCRefreshPrefsIfNeeded();

    UIView *accessibility = ACCGetIvar(containerView, "_accessibilityBackgroundView");
    _UIBackdropView *backdrop = nil;
    if ([containerView respondsToSelector:@selector(backdropView)]) {
        backdrop = [containerView backdropView];
    }
    if (!backdrop) backdrop = ACCGetIvar(containerView, "_backdropView");
    UIView *content = ACCGetIvar(containerView, "_contentView");
    if (!content) content = containerView.contentView;
    UIView *backdropParent = backdrop.superview;
    BOOL on = ACCSurfaceEnabled(ACCSurfaceControlCenter);

    if (!on) {
        ACCRemoveOverlaysExcept(nil, containerView, accessibility, backdrop, backdropParent);
        return;
    }

    if (ACCViewIsShown(backdrop)) {
        ACCApplyBlurSurface(backdrop, content, accessibility,
                            ACCSurfaceControlCenter, containerView, accessibility);
    } else if (ACCViewIsShown(accessibility)) {
        ACCRemoveOverlaysExcept(accessibility, containerView, backdrop, backdropParent, nil);
        ACCFillView(accessibility, ACCSurfaceControlCenter, -1.0f, YES);
    } else {
        ACCRemoveOverlaysExcept(containerView, accessibility, backdrop, backdropParent, nil);
        ACCFillView(containerView, ACCSurfaceControlCenter, -1.0f, NO);
    }

    /* Label recolor intentionally disabled for CC (crash risk on some setups). */
}

static void ACCApplyNotificationCenter(SBNotificationCenterViewController *viewController) {
    ACCRefreshPrefsIfNeeded();

    UIView *root = viewController.view;
    UIView *background = ACCGetIvar(viewController, "_backgroundView");
    _UIBackdropView *backdrop = nil;
    if ([viewController respondsToSelector:@selector(backdropView)]) {
        backdrop = [viewController backdropView];
    }
    if (!backdrop) backdrop = ACCGetIvar(viewController, "_backdropView");
    UIView *content = ACCGetIvar(viewController, "_contentView");
    UIView *backdropParent = backdrop.superview;
    BOOL on = ACCSurfaceEnabled(ACCSurfaceNotificationCenter);

    if (!on) {
        ACCRemoveOverlaysExcept(nil, root, background, backdrop, backdropParent);
        return;
    }

    if (ACCViewIsShown(backdrop)) {
        ACCApplyBlurSurface(backdrop, content, nil,
                            ACCSurfaceNotificationCenter, root, background);
    } else if (ACCViewIsShown(background)) {
        ACCRemoveOverlaysExcept(background, root, backdrop, backdropParent, nil);
        ACCFillView(background, ACCSurfaceNotificationCenter, -1.0f, YES);
    } else {
        ACCRemoveOverlaysExcept(root, background, backdrop, backdropParent, nil);
        ACCFillView(root, ACCSurfaceNotificationCenter, -1.0f, NO);
    }

    /* Label recolor intentionally disabled for NC (crash risk on some setups). */
}

static void ACCApplyVolumeHUD(SBHUDView *hudView) {
    if (!gVolumeHUDClass) {
        gVolumeHUDClass = NSClassFromString(@"SBVolumeHUDView");
    }
    if (!gVolumeHUDClass || ![hudView isKindOfClass:gVolumeHUDClass]) return;

    ACCRefreshPrefsIfNeeded();

    _UIBackdropView *backdrop = ACCGetIvar(hudView, "_backdropView");
    UIView *backdropParent = backdrop.superview;
    BOOL on = ACCSurfaceEnabled(ACCSurfaceVolumeHUD);

    if (!on) {
        ACCRemoveOverlaysExcept(nil, hudView, backdrop, backdropParent, nil);
        return;
    }

    if (ACCViewIsShown(backdrop)) {
        ACCApplyBlurSurface(backdrop, nil, nil,
                            ACCSurfaceVolumeHUD, hudView, nil);
    } else {
        CGFloat radius = backdrop ? backdrop.layer.cornerRadius : 12.0f;
        if (radius <= 0.0f) radius = 12.0f;
        ACCRemoveOverlaysExcept(hudView, backdrop, backdropParent, nil, nil);
        ACCFillView(hudView, ACCSurfaceVolumeHUD, radius, NO);
    }

    /* Fix unreadable black volume text on dark tints. */
    UIColor *effective = ACCTintForSurface(ACCSurfaceVolumeHUD);
    if (effective) ACCApplyReadableLabels(hudView, effective);
}

static void ACCApplyDock(SBDockView *dockView) {
    ACCRefreshPrefsIfNeeded();

    UIView *background = ACCGetIvar(dockView, "_backgroundView");
    UIView *backgroundImage = ACCGetIvar(dockView, "_backgroundImageView");
    UIView *accessibility = ACCGetIvar(dockView, "_accessibilityBackgroundView");
    BOOL on = ACCSurfaceEnabled(ACCSurfaceDock);

    if (!on) {
        ACCRemoveOverlaysExcept(nil, dockView, background, backgroundImage, accessibility);
        return;
    }

    /* Fixed priority: switching targets mid-transition used to leave the
     * overlay on a hidden view, so the Dock never came back. Even if every
     * candidate is hidden we still tint a background view at the front; the
     * old fallback put it at index 0 of the Dock, behind the opaque blur. */
    UIView *target = nil;
    if (ACCViewIsShown(background)) target = background;
    else if (ACCViewIsShown(backgroundImage)) target = backgroundImage;
    else if (ACCViewIsShown(accessibility)) target = accessibility;
    else target = background ?: (backgroundImage ?: accessibility);

    if (target) {
        ACCRemoveOverlaysExcept(target, dockView, background, backgroundImage, accessibility);
        ACCFillView(target, ACCSurfaceDock, -1.0f, YES);
    } else {
        ACCRemoveOverlaysExcept(dockView, background, backgroundImage, accessibility, nil);
        ACCFillView(dockView, ACCSurfaceDock, -1.0f, NO);
    }


    /* Safe dock label contrast (bounded + try/catch). */
    @try {
        UIColor *effective = ACCTintForSurface(ACCSurfaceDock);
        if (effective) ACCApplyReadableLabels(dockView, effective);
    } @catch (__unused id e) {}
}

static void ACCApplyFolder(SBFolderView *folderView) {
    ACCRefreshPrefsIfNeeded();

    /* SBRootFolderView (the home screen) is a SBFolderView subclass without a
     * background ivar; the check also keeps us away from the Dock. */
    UIView *background = ACCGetIvar(folderView, "_backgroundView");
    if (!background) {
        /* Some iPad folder variants keep SBFolderBackgroundView as a plain
         * subview instead of an ivar. */
        background = ACCFindSubviewOfClass(folderView,
                                           NSClassFromString(@"SBFolderBackgroundView"), 3);
    }
    BOOL on = ACCSurfaceEnabled(ACCSurfaceFolder);

    if (!background) {
        if (!on) ACCRemoveOverlayFrom(folderView);
        return;
    }

    UIView *accessibility = ACCGetIvar(background, "_accessibilityBackgroundView");

    if (!on) {
        ACCRemoveOverlaysExcept(nil, folderView, background, accessibility, nil);
        return;
    }

    /* The icons live on the folder view, not inside this background view, so
     * the overlay can safely go on top of it in both blur and opaque modes. */
    ACCRemoveOverlaysExcept(background, folderView, accessibility, nil, nil);
    ACCFillView(background, ACCSurfaceFolder, -1.0f, YES);
}

/* Folder icon on the home screen (outside). */
static void ACCApplyFolderIcon(SBFolderIconImageView *iconView) {
    ACCRefreshPrefsIfNeeded();
    UIView *background = ACCGetIvar(iconView, "_backgroundView");
    if (!background) {
        background = ACCFindSubviewOfClass(iconView, NSClassFromString(@"SBFolderIconBackgroundView"), 2);
    }
    BOOL on = ACCSurfaceEnabled(ACCSurfaceFolder);
    if (!on) {
        if (background) ACCRemoveOverlayFrom(background);
        ACCRemoveOverlayFrom(iconView);
        return;
    }
    UIView *target = background ?: iconView;
    /* Remove stray overlay from the non-target view. */
    if (target == background) ACCRemoveOverlayFrom(iconView);
    else if (background) ACCRemoveOverlayFrom(background);
    ACCFillView(target, ACCSurfaceFolder, -1.0f, YES);
}

static void ACCApplyReadableLabels(UIView *root, UIColor *background) {
    if (!root || !background) return;
    @try {
        UIColor *text = ACCReadableTextColor(background);
        NSMutableArray *stack = [NSMutableArray arrayWithObject:root];
        NSUInteger visited = 0;
        while (stack.count > 0 && visited < 400) {
            UIView *v = [stack lastObject];
            [stack removeLastObject];
            visited++;
            if ([v isKindOfClass:[UILabel class]]) {
                UILabel *label = (UILabel *)v;
                if ([label respondsToSelector:@selector(setTextColor:)]) [label setTextColor:text];
                if ([label respondsToSelector:@selector(setShadowColor:)]) {
                    label.shadowColor = [text isEqual:[UIColor whiteColor]] ?
                        [UIColor colorWithWhite:0.0f alpha:0.35f] : [UIColor colorWithWhite:1.0f alpha:0.25f];
                }
            }
            NSArray *subs = nil;
            @try { subs = v.subviews; } @catch (__unused id e) { subs = nil; }
            if (subs.count) [stack addObjectsFromArray:subs];
        }
    } @catch (__unused id e) {
        /* Never crash SpringBoard over label recoloring. */
    }
}

#pragma mark - Hooks

%hook SBControlCenterContentContainerView

- (void)layoutSubviews {
    %orig;
    @try { ACCApplyControlCenter(self); } @catch (__unused id e) {}
}

- (void)controlCenterDidFinishTransition {
    %orig;
    @try { ACCApplyControlCenter(self); } @catch (__unused id e) {}
}

- (void)_updateBackground {
    %orig;
    @try { ACCApplyControlCenter(self); } @catch (__unused id e) {}
}

- (void)_accessibilityBackgroundContrastDidChange:(id)notification {
    %orig;
    @try { ACCApplyControlCenter(self); } @catch (__unused id e) {}
}

%end

%hook SBNotificationCenterViewController

- (void)_validateBackgroundViewIfNecessary {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

- (void)viewWillLayoutSubviews {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

- (void)hostDidPresent {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

- (void)hostDidDismiss {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

- (void)_backgroundContrastDidChange:(id)notification {
    %orig;
    @try { ACCApplyNotificationCenter(self); } @catch (__unused id e) {}
}

%end

%hook SBHUDView

- (void)layoutSubviews {
    %orig;
    @try { ACCApplyVolumeHUD(self); } @catch (__unused id e) {}
}

%end

%hook SBDockView

- (void)layoutSubviews {
    %orig;
    @try { ACCApplyDock(self); } @catch (__unused id e) {}
}

- (void)_backgroundContrastDidChange:(id)notification {
    %orig;
    @try { ACCApplyDock(self); } @catch (__unused id e) {}
}

- (void)wallpaperDidChangeForVariant:(long long)variant {
    %orig;
    @try { ACCApplyDock(self); } @catch (__unused id e) {}
}

%end

%hook SBFolderView

- (void)layoutSubviews {
    %orig;
    @try { ACCApplyFolder(self); } @catch (__unused id e) {}
}

- (void)prepareToOpen {
    %orig;
    @try { ACCApplyFolder(self); } @catch (__unused id e) {}
}

- (void)didAnimate {
    %orig;
    @try { ACCApplyFolder(self); } @catch (__unused id e) {}
}

- (void)_backgroundContrastDidChange:(id)notification {
    %orig;
    @try { ACCApplyFolder(self); } @catch (__unused id e) {}
}

%end

%hook SBFolderIconImageView

- (void)layoutSubviews {
    %orig;
    @try { ACCApplyFolderIcon(self); } @catch (__unused id e) {}
}

%end

/* The flat plist has no preference bundle, so the Respring button needs a
 * method on the Settings pane controller itself. A unique selector avoids
 * colliding with other tweaks that also add -respring. */
%hook PSListController

%new
- (void)accentColorRespring {
    pid_t pid = 0;
    char *const args[] = {(char *)"/usr/bin/killall", (char *)"-9", (char *)"backboardd", NULL};
    if (posix_spawn(&pid, "/usr/bin/killall", NULL, NULL, args, NULL) == 0) {
        waitpid(pid, NULL, 0);
    }
}

%end

%ctor {
    ACCLoadPrefs();

    CFNotificationCenterRef center = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(center,
                                    NULL,
                                    ACCPrefsChanged,
                                    CFSTR(ACC_NOTIFY_NAME),
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);

    %init;
}
